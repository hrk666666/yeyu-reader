import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../services/glass_breakpoints.dart';
import '../../services/ui_style.dart';
import '../adaptive/glass_bar_actions.dart';
import 'apple_ui.dart';

/// 玻璃版页面骨架。
///
/// 结构（iOS inline 标题）：
///
/// ```
/// ┌ 状态栏（内容从下面滚过去，背景延伸到屏幕最上沿）
/// ├ 玻璃工具条：返回 / 标题 / 操作按钮——**同一行**
/// ├ 内容（卡片、分组、列表）
/// └ 底部：内容一直铺到屏幕底端，只有底栏自己遵守安全区
/// ```
///
/// 两种模式：
/// * **slivers 模式**（[slivers]）：整页一个 CustomScrollView。
/// * **body 模式**（[body]）：[body] 自己滚动，骨架只负责顶栏、模糊与留白。
///
/// 标题与返回键同行是这一版改的关键：上一版把 34pt 大标题单独放一行，
/// 返回键孤零零悬在它上面一行，视线要在两行之间来回跳。现在标题就在
/// 工具条里，与返回键、操作按钮同一基线，内容也从工具条下沿开始。
///
/// [largeTitle] 仍保留给确实需要 iOS「大标题」排版的页面（滚动时标题
/// 缩进到工具条），但默认关闭。
class ApplePage extends StatefulWidget {
  const ApplePage({
    super.key,
    required this.title,
    this.slivers,
    this.body,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.barActions = const [],
    this.barLeading,
    this.showBack = true,
    this.titleTrailing,
    this.bottomBar,
    this.floatingAction,
    this.largeTitle = false,
    this.resizeToAvoidBottomInset = true,
    this.pinnedHeader,
    this.barBottom,
    this.fixedBody = false,
  }) : assert(slivers != null || body != null, 'ApplePage 需要 slivers 或 body');

  /// 工具条标题，同时用于语义标签。
  final String title;

  /// slivers 模式的内容。
  final List<Widget>? slivers;

  /// body 模式的内容（自身可滚动）。
  final Widget? body;

  /// 标题右侧的附带说明（大标题模式下显示在标题下方）。
  final String? subtitle;

  /// 大标题右侧的附加控件（例如筛选按钮）。
  final Widget? titleTrailing;

  /// 自定义返回位；为 null 且 [showBack] 为真时给玻璃返回按钮。
  final Widget? leading;

  final List<Widget> actions;

  /// 栏按钮的**数据**声明（官方数据项）。
  ///
  /// 优先于 [actions]：官方导航壳只托管数据项，任意 widget 进不了
  /// iPhone Duo 的右侧竖栏。新代码一律用这个。
  final List<GlassBarAction> barActions;

  /// 左侧按钮的**数据**声明（官方数据项）。
  ///
  /// 优先于 [leading]。数据项能被导航壳托管，因此能进 Duo 竖栏。
  final GlassBarAction? barLeading;
  final bool showBack;

  /// 固定在底部的内容（例如底栏、播放条），盖在滚动内容之上。
  final Widget? bottomBar;

  /// 右下角悬浮控件（FAB 的玻璃版）。
  final Widget? floatingAction;

  /// 是否使用 34pt 大标题（独占一行，滚动后缩进到工具条）。
  final bool largeTitle;

  final bool resizeToAvoidBottomInset;

  /// 骨架算出的顶部内缩（状态栏 + 导航栏 + 栏下分段）。
  ///
  /// 页面若给自己的滚动视图写了显式 `padding`（含 bottom 也算），就会失去
  /// MediaQuery 的 contentInset 语义，内容会被导航栏压住——这时用这个值
  /// 补上顶部内缩，两边口径一致。
  static double chromeTopOf(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final inStrip = GlassBreakpoints.hasVerticalStrip(context);
    return pad.top + (inStrip ? 0 : GlassMetrics.toolbarHeight);
  }

  /// body 模式下、标题与 body 之间固定插入的一块（例如搜索框、分段控件）。
  final Widget? pinnedHeader;

  /// body 是否是**固定内容**（不滚动）。
  ///
  /// 滚动 body 靠 `MediaQuery` 的 contentInset 自动让开导航栏（内容能穿过
  /// 栏下被渐进模糊吃掉）；固定 body（工具页的一列说明 + 按钮）不吃
  /// contentInset，必须由骨架整体内缩，否则会被导航栏压住。
  final bool fixedBody;

  /// 贴在**导航栏下缘**的一条（iOS 的 `UINavigationBar` bottom 语义）。
  ///
  /// 分段控件放这里而不是放在内容顶部，能省掉一整行空白，也不会被滚动
  /// 内容压住——它是栏的一部分，跟着栏走。
  final PreferredSizeWidget? barBottom;

  @override
  State<ApplePage> createState() => _ApplePageState();
}

class _ApplePageState extends State<ApplePage> {
  final _controller = ScrollController();

  /// 统一的滚动偏移来源：sliver 模式由 [_controller] 喂，body 模式由
  /// [NotificationListener] 喂。模糊带只订阅它，不必关心滚动体归谁管。
  final _offsetValue = ValueNotifier<double>(0);
  double _offset = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  void _onScroll() {
    _applyOffset(_controller.hasClients ? _controller.offset : 0.0);
  }

  void _applyOffset(double v) {
    _offsetValue.value = v;
    // 只在跨过阈值时重建，避免每帧 setState。
    if ((v > 12) != (_offset > 12) || (v - _offset).abs() > 24) {
      setState(() => _offset = v);
    } else {
      _offset = v;
    }
  }

  /// body 模式：滚动体自持 controller，只能靠通知往上喂偏移。
  bool _onScrollNotification(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      _applyOffset(n.metrics.pixels);
    }
    return false;
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _controller.dispose();
    _offsetValue.dispose();
    super.dispose();
  }

  /// 大标题模式下工具条标题的淡入进度：0 → 透明，1 → 不透明。
  double get _titleT => ((_offset - 20) / 22).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final scheme = Theme.of(context).colorScheme;
    final isSliverMode = widget.slivers != null;
    final showLargeTitle = widget.largeTitle;

    // Duo 竖条下栏按钮在右侧 strip 里，内容区顶上没有 44pt 工具条，
    // 只让状态栏；否则会多空出一条栏高（页面看着"被推下去一截"）。
    final inStrip = GlassBreakpoints.hasVerticalStrip(context);
    final chromeTop =
        pad.top +
        (inStrip
            ? 0
            : GlassMetrics.toolbarHeight +
                  (widget.barBottom?.preferredSize.height ?? 0));

    // 标题在工具条里的淡入：大标题常驻时内容滚起来才出现，inline 模式常显。
    final double titleOpacity = showLargeTitle
        ? (isSliverMode ? _titleT : (_offset > 12 ? 1.0 : 0.0))
        : 1.0;

    // R5：全项目只保留**一套**顶栏实现——官方 `GlassAppBar.pinned`。
    // 按钮以 `GlassBarItem` 数据声明后，`GlassNavigationShell` 会把它们
    // hoist 到 Navigator 之上（R8）：切页时同一位置的图标是连续变形过去的，
    // 而不是每页各自重建再淡入。
    // 栏按钮尽量**数据化**成 `GlassBarItem.icon`：只有数据项才能被
    // GlassNavigationShell 搬进 Duo 右侧竖栏（库明确说任意 widget 不参与
    // hoist）。所以这里把项目里统一的 AppleGlassIconButton 拆成
    // icon/onTap 两个字段，而不是原样塞 custom。
    final barItems = <GlassBarItem>[
      // 数据项优先：页面显式声明的官方按钮。
      for (final action in widget.barActions) action.toItem(),
      // 历史 widget 入参：统一转换器会把认得出来的按钮转成数据项，
      // 于是它们同样能进 Duo 竖栏。
      ...glassBarItemsOf(widget.actions),
    ];

    final content = isSliverMode
        ? CustomScrollView(
            controller: _controller,
            // iOS 27 的 scroll-under：内容从栏下滚过去，栏自己渐变出雾面与
            // 发丝线。这里不再手写 ScrollEdgeBlur（A1 §6 的清理项）。
            //
            // 顶部内缩必须做在**滚动内容里**（SliverPadding），不能包在
            // 滚动视图外面：前者滚动时 padding 会一起滚走，内容于是能穿过
            // 栏下方，这才是「沉浸」；后者会让列表永远停在栏下沿，永远
            // 到不了屏幕顶端。
            slivers: [
              SliverPadding(
                padding: EdgeInsets.only(top: chromeTop),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (showLargeTitle)
                      AppleLargeTitle(
                        title: widget.title,
                        subtitle: widget.subtitle,
                        trailing: widget.titleTrailing,
                      ),
                    ...widget.slivers!,
                    // 尾部留白同样是「内容」，滚到底时最后一行能滑到底栏
                    // 与 Home Indicator 之间，而不是被栏永久压住。
                    SizedBox(
                      height:
                          (widget.bottomBar != null ? 110 : 36) + pad.bottom,
                    ),
                  ]),
                ),
              ),
            ],
          )
        : Column(
            children: [
              // 固定头部（大标题 / 分段控件）必须自己让开「状态栏 + 工具条」：
              // 它们不是滚动视图，吃不到下面那层 MediaQuery contentInset，
              // 否则会被栏压住半个（书架页顶部的分段控件就是这么被裁的）。
              if (showLargeTitle)
                Padding(
                  padding: EdgeInsets.only(top: chromeTop),
                  child: AppleLargeTitle(
                    title: widget.title,
                    subtitle: widget.subtitle,
                    trailing: widget.titleTrailing,
                  ),
                ),
              if (widget.pinnedHeader != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    GlassMetrics.pagePadding,
                    // 有大标题时它已经让过位，分段控件不要再加一次。
                    showLargeTitle ? 0 : chromeTop,
                    GlassMetrics.pagePadding,
                    10,
                  ),
                  child: widget.pinnedHeader!,
                ),
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScrollNotification,
                  child: widget.body!,
                ),
              ),
            ],
          );

    // 有返回键的二级页：标题紧贴返回键右侧（iOS 的左对齐 inline 标题），
    // 只有没有返回键的根页面才居中。
    final hasLeading = widget.leading != null || widget.showBack;

    return GlassScaffold(
      // 底色仍是 AppleCanvas 那张系统分组背景：GlassScaffold 只负责把
      // 导航层的 z-order、滚动边缘与安全区协调好，不接管品牌底色。
      background: AppleCanvas(child: const SizedBox.expand()),
      // 官方骨架：body 自动让开状态栏与工具条，内容滚到栏下时由栏自己
      // 渐变出雾面——这就是「固定标题不被洗白」的正确实现方式。
      appBar: GlassAppBar.pinned(
        // Duo 竖条：栏按钮进了右侧 strip，标题再留在内容区顶上就会和
        // 返回键分处两端（一个右上、一个左上），看着像两块乱跑的玻璃。
        // 官方在这种姿态下也只保留竖栏里的控件，标题不再单独占一行。
        title: titleOpacity <= 0 || GlassBreakpoints.hasVerticalStrip(context)
            ? null
            : Opacity(
                opacity: titleOpacity,
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassType.headline.copyWith(color: scheme.onSurface),
                ),
              ),
        leading: [
          if (widget.barLeading != null)
            widget.barLeading!.toItem()
          else if (widget.leading != null)
            glassBarItemOf(widget.leading!)
          else if (widget.showBack)
            GlassBarItem.icon(
              icon: const Icon(Icons.chevron_left_rounded, size: 26),
              onTap: () => Navigator.maybePop(context),
            ),
        ],
        actions: barItems,
        centerTitle: !hasLeading,
        // 栏左右内边距 12：返回键的玻璃圆钮命中区 44、视觉直径 36，
        // 用默认的 8 会让标题紧贴按钮（实测只剩 2pt 视觉缝）。
        padding: const EdgeInsets.symmetric(horizontal: 12),
        routeTitle: widget.title,
        bottom: widget.barBottom,
        // 栏自己不画厚模糊面：顶部的「渐进式模糊」交给 GlassScaffold 的
        // soft scroll-edge（内容越靠近顶端越虚，静止时完全不画）。
        // 这样标题、返回键、内容三者叠在一起时，只有内容被吃掉，栏保持
        // 通透——与参照图（FlowReader 各页）一致，也不会出现一条发丝线
        // 把页面从中间切开。
        surfaceStyle: GlassAppBarSurfaceStyle.transparent,
        // A4/桌面：`showBack` 由调用方按端决定；这里只忠实渲染。
        onBack: widget.showBack ? null : () {},
      ),
      // 顶部/底部的渐进模糊：soft = 与 iOS 26 `scrollEdgeEffectStyle(.soft)`
      // 同一观感，内容滚到栏区逐渐化开。
      topEdgeFade: true,
      bottomEdgeFade: true,
      edgeStyle: GlassScrollEdgeStyle.soft,
      maxSigma: 24,
      topEdgeFadeExtent: 28,
      bottomEdgeFadeExtent: 24,
      body: Material(
        // 页面里大量裸 Text / Icon / 分割线靠 Material 下发 DefaultTextStyle。
        // 缺了它，没写 style 的 Text 会退回 48pt 红字黄线的调试样式。
        type: MaterialType.transparency,
        // 顶部内缩通过 MediaQuery.padding 下发，而不是外面套 Padding：
        // `ListView/GridView` 在 `padding == null` 时会把 MediaQuery 的垂直
        // padding 变成自己的 `SliverPadding`（见 flutter/scroll_view.dart），
        // 于是首屏从栏下开始、滚动时内容又能穿过栏下方——这才是 iOS 的
        // contentInset 语义。外面套 Padding 会把这层关系切断，列表永远
        // 停在栏下沿，页面看着就不「沉浸」。
        child: Builder(
          builder: (context) {
            final strip = GlassBreakpoints.verticalStripInset(context);
            final stripOnLeft = GlassBreakpoints.verticalStripOnLeft(context);
            Widget wrapped = MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: MediaQuery.paddingOf(context).copyWith(
                  top: pad.top + GlassMetrics.toolbarHeight,
                  // strip 由下面的布局层让开，语义 padding 去掉它，避免双扣；
                  // 再补一条 gutter 当呼吸缝。
                  left: stripOnLeft ? 0 : pad.left,
                  right: stripOnLeft
                      ? pad.right
                      : pad.right +
                            GlassBreakpoints.contentRightGutter(context),
                ),
              ),
              child: DefaultTextStyle(
                style: GlassType.body.copyWith(color: scheme.onSurface),
                child: content,
              ),
            );
            if (widget.fixedBody) {
              // 固定内容：整体让开状态栏 + 导航栏（+ 栏下分段）。
              wrapped = Padding(
                padding: EdgeInsets.only(top: chromeTop),
                child: wrapped,
              );
            }
            if (strip == 0) return wrapped;
            // 布局层让开竖条：显式 padding 的页面不会读 MediaQuery，
            // 只靠语义 padding 会让正文铺到竖条底下。
            return Padding(
              padding: stripOnLeft
                  ? EdgeInsets.only(left: strip)
                  : EdgeInsets.only(right: strip),
              child: wrapped,
            );
          },
        ),
      ),
      // 悬浮元素走 bodyOverlays：它们要压在内容之上、又不参与底部栏的
      // 高度计算（底栏留白已在各页自己的 sliver 尾部处理）。
      bodyOverlays: [
        if (widget.floatingAction != null)
          Positioned(
            right: GlassMetrics.pagePadding,
            bottom: pad.bottom + 22,
            child: widget.floatingAction!,
          ),
        if (widget.bottomBar != null)
          Positioned(left: 0, right: 0, bottom: 0, child: widget.bottomBar!),
      ],
    );
  }
}

/// 只允许玻璃风格进入的断言包装。
///
/// 让页面写起来更省心：MD3 分支由原页面照旧负责，玻璃分支直接返回
/// [ApplePage]，两边互不干扰。
class GlassOnly extends StatelessWidget {
  const GlassOnly({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    assert(isGlassUi, 'GlassOnly 只在玻璃分支内使用');
    return child;
  }
}
