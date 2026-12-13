import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassScaffold, GlassScrollEdgeStyle;

import '../../services/glass_breakpoints.dart';
import '../../services/ui_style.dart';

/// 风格自适应页面骨架。
///
/// MD3：官方 [Scaffold]，参数逐字透传，行为与替换前完全一致。
/// Glass：[GlassScaffold]——官方规范强制用它替代 Scaffold，以自动处理
/// 玻璃导航栏的 z-order、滚动边缘渐隐与安全区。
///
/// 玻璃风格下的两条沉浸规则：
/// * **背景延伸到屏幕最上沿与最下沿**（[extendBody] 默认 true），内容从
///   状态栏底下滚过去，弹窗与页面都铺到屏幕底端；只有顶栏/底栏自身按
///   安全区缩进。
/// * **只在顶部做渐进模糊**：`scrollEdgeEffect` 是顶栏语义，底部栏不需要
///   一层常驻雾；上一版在底栏上也铺了一条，滚动时会把最后一行内容糊掉，
///   观感像「页面没到底就糊了」。
class AdaptiveScaffold extends StatefulWidget {
  const AdaptiveScaffold({
    super.key,
    this.appBar,
    this.body,
    this.bottomNavigationBar,
    this.backgroundColor,
    this.extendBody = true,
    this.resizeToAvoidBottomInset,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomSheet,
    this.drawer,
    this.endDrawer,
    this.edgeBlurTop,
    this.edgeBlurBottom = false,
  });

  final PreferredSizeWidget? appBar;
  final Widget? body;
  final Widget? bottomNavigationBar;
  final Color? backgroundColor;
  final bool extendBody;
  final bool? resizeToAvoidBottomInset;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? bottomSheet;
  final Widget? drawer;
  final Widget? endDrawer;

  /// 顶部渐进模糊。null = 玻璃风格下无条件铺（所有页面都要）。
  ///
  /// 模糊带按滚动偏移淡入：静止在顶部时完全不绘制，标题不会被糊掉；
  /// 内容滚进顶栏区域后才逐渐显现（iOS `scrollEdgeEffect` 的默认行为）。
  final bool? edgeBlurTop;

  /// 底部渐进模糊。默认关闭——底部栏不需要边缘雾化。
  final bool edgeBlurBottom;

  @override
  State<AdaptiveScaffold> createState() => _AdaptiveScaffoldState();
}

class _AdaptiveScaffoldState extends State<AdaptiveScaffold> {
  /// 玻璃分支的滚动偏移：body 里的滚动体自持 controller，只能靠通知喂。
  final _offset = ValueNotifier<double>(0);

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      _offset.value = n.metrics.pixels;
    }
    return false;
  }

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) return _buildGlass(context);
        return Scaffold(
          appBar: widget.appBar,
          body: widget.body,
          bottomNavigationBar: widget.bottomNavigationBar,
          backgroundColor: widget.backgroundColor,
          extendBody: widget.extendBody,
          resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
          floatingActionButton: widget.floatingActionButton,
          floatingActionButtonLocation: widget.floatingActionButtonLocation,
          bottomSheet: widget.bottomSheet,
          drawer: widget.drawer,
          endDrawer: widget.endDrawer,
        );
      },
    );
  }

  Widget _buildGlass(BuildContext context) {
    final drawer = widget.drawer;
    final endDrawer = widget.endDrawer;
    final fab = widget.floatingActionButton;
    final sheet = widget.bottomSheet;
    final scheme = Theme.of(context).colorScheme;

    // GlassScaffold 没有 drawer / endDrawer / FAB 槽位。这些页面元素在
    // 玻璃风格下仍以浮层形式保留（规范禁止玻璃嵌玻璃，所以这里用普通叠层）。
    final overlays = <Widget>[
      ?sheet,
      if (fab != null)
        Align(
          alignment: _fabAlignment(widget.floatingActionButtonLocation),
          child: fab,
        ),
      ?drawer,
      ?endDrawer,
    ];

    // GlassScaffold 不是 Material widget，而业务页面里仍有大量
    // IconButton / Chip / CircularProgressIndicator 等 Material 控件
    // 需要 Material 祖先；同时 Material 会下发 DefaultTextStyle，
    // 避免无样式 Text 退回 48pt 红字黄线的错误样式。
    // 顶部内缩走 MediaQuery 而不是外层 Padding：`ListView/GridView` 在
    // `padding == null` 时会把 MediaQuery 的垂直 padding 变成自己的
    // SliverPadding，于是首屏从栏下开始、滚动时内容又能穿过栏下方——
    // 这才是沉浸式的 contentInset。外面套 Padding 会让列表永远停在栏下沿。
    final topInset = widget.appBar == null
        ? 0.0
        : MediaQuery.paddingOf(context).top +
              widget.appBar!.preferredSize.height;

    Widget body = Material(
      type: MaterialType.transparency,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: widget.body ?? const SizedBox.shrink(),
      ),
    );
    // 顶部让开栏、右侧让开 Duo 竖条：两者都通过 MediaQuery 下发，
    // 页面里的 SafeArea / ListView 会自动吃到，不需要每页各写一遍。
    final pad = MediaQuery.paddingOf(context);
    final gutter = GlassBreakpoints.contentRightGutter(context);
    final strip = GlassBreakpoints.verticalStripInset(context);
    final stripOnLeft = GlassBreakpoints.verticalStripOnLeft(context);

    // Duo 竖条：布局层直接让出 strip 宽度。只在 MediaQuery 里加 padding
    // 对「自己写死 padding」的页面无效，正文会铺到竖条底下被压住。
    if (strip > 0) {
      body = Padding(
        padding: stripOnLeft
            ? EdgeInsets.only(left: strip)
            : EdgeInsets.only(right: strip),
        child: body,
      );
    }
    body = MediaQuery(
      data: MediaQuery.of(context).copyWith(
        // strip 已经由布局层让过，语义 padding 里去掉它，避免页内 SafeArea
        // 再扣一次（否则内容会被推离栏两倍距离）。
        padding: pad.copyWith(
          top: topInset > 0 ? topInset : pad.top,
          left: stripOnLeft ? 0 : pad.left,
          right: stripOnLeft ? pad.right : pad.right + gutter,
          bottom: pad.bottom,
        ),
      ),
      child: body,
    );

    // R5：全项目只剩**一套**页面骨架——官方 [GlassScaffold]。
    // 它一次接管四件事：z-order（栏永远压在内容上）、滚动边缘渐隐、
    // 安全区自动让位、以及两读共享背景采样。此前这里是 Material Scaffold +
    // 自绘 ScrollEdgeBlur，导致每个页面都得自己算一遍顶栏高度与模糊带，
    // 也是「固定标题被洗白」那类问题的根源。
    return GlassScaffold(
      // 玻璃必须有可折射的底：一张中性系统灰底（暗色纯黑）+ 顶部白雾。
      background: const _GlassWallpaper(),
      body: body,
      appBar: widget.appBar,
      bottomBar: widget.bottomNavigationBar,
      // iOS 27 的默认滚动边缘：内容接近栏时柔和消隐。
      edgeStyle: GlassScrollEdgeStyle.soft,
      // 顶部边缘只在「这一页真的用了顶栏」时淡入：自己画固定头部的页面
      // （首页、分类、详情、阅读器）由各自的 Stack 负责，否则那条渐变会把
      // 固定标题一起洗白——上一版就是因为这个才关掉官方 scroll-edge 的。
      topEdgeFade: widget.edgeBlurTop ?? (widget.appBar != null),
      // 与 ApplePage 同一组参数：同一种「内容化开」的观感，不因页面用了
      // 哪套骨架而不同。
      bottomEdgeFade: widget.bottomNavigationBar != null,
      maxSigma: 24,
      topEdgeFadeExtent: 28,
      bottomEdgeFadeExtent: 24,
      extendBody: widget.extendBody,
      resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
      backgroundColor: widget.backgroundColor ?? scheme.surface,
      bodyOverlays: overlays.isEmpty ? null : overlays,
    );
  }

  static Alignment _fabAlignment(FloatingActionButtonLocation? loc) {
    if (loc == null) return Alignment.bottomRight;
    if (loc == FloatingActionButtonLocation.centerFloat ||
        loc == FloatingActionButtonLocation.centerDocked) {
      return Alignment.bottomCenter;
    }
    if (loc == FloatingActionButtonLocation.startFloat ||
        loc == FloatingActionButtonLocation.startDocked ||
        loc == FloatingActionButtonLocation.startTop) {
      return Alignment.bottomLeft;
    }
    if (loc == FloatingActionButtonLocation.endTop) return Alignment.topRight;
    return Alignment.bottomRight;
  }
}

/// 玻璃风格的页面底色。
///
/// 按 Apple HIG 与原生 iOS 27 的实际做法：页面底色是**系统分组背景**
/// （浅灰 / 纯黑），内容卡片是**实心白**（暗色为深灰），玻璃只出现在
/// 导航与控制层。玻璃浮在白卡与灰底之间就能显出层次，不需要彩色底图
/// 去「托」它。
///
/// 这里保留极轻的上下明度差（顶端略亮），让大面积平色不至于呆板，
/// 但明度差控制在 2% 以内，肉眼读作纯色。
class _GlassWallpaper extends StatelessWidget {
  const _GlassWallpaper();

  @override
  Widget build(BuildContext context) {
    // 与 [AppleCanvas] 同一张底：系统分组背景灰 + 顶部一层极淡白雾。
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        gradient: dark
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(const Color(0x0DFFFFFF), scheme.surface),
                  scheme.surface,
                ],
                stops: const [0, 0.28],
              ),
      ),
    );
  }
}
