import 'package:flutter/material.dart';
import '../../services/ui_style.dart';
import 'adaptive_progressive_blur.dart';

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

    // GlassScaffold 没有 drawer / endDrawer / FAB 槽位。这些页面元素在
    // 玻璃风格下仍以浮层形式保留：通过 Stack 覆盖在 body 上，避免功能
    // 丢失（规范禁止玻璃嵌玻璃，所以这里用普通叠层）。
    Widget? glassBody = widget.body;
    if (drawer != null || endDrawer != null || fab != null || sheet != null) {
      final layers = <Widget>[?glassBody];
      if (sheet != null) layers.add(sheet);
      if (fab != null) {
        layers.add(Align(
          alignment: _fabAlignment(widget.floatingActionButtonLocation),
          child: fab,
        ));
      }
      if (drawer != null) layers.add(drawer);
      if (endDrawer != null) layers.add(endDrawer);
      glassBody = Stack(children: layers);
    }

    // GlassScaffold 不是 Material widget，而业务页面里仍有大量
    // IconButton / Chip / CircularProgressIndicator 等 Material 控件
    // 需要 Material 祖先；同时 Material 会下发 DefaultTextStyle，
    // 避免无样式 Text 退回 48pt 红字黄线的错误样式。
    final materialBody = Material(
      type: MaterialType.transparency,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: glassBody ?? const SizedBox.shrink(),
      ),
    );

    final mq = MediaQuery.maybeOf(context);
    final topPad = mq?.padding.top ?? 0;
    final appBarHeight = widget.appBar?.preferredSize.height ?? 0;
    // 页面自己画头部的（首页、详情、阅读器…）默认不铺全屏模糊带：
    // 这条带子铺在整个 body 之上，会连固定在顶部的标题一起洗掉。
    // 自己画头部的页面把带子铺在自己的 Stack 里（ApplePage / 详情页），
    // 只模糊滚动内容；只有真的用了 appBar 的页面才由骨架负责。
    final showTopBlur = widget.edgeBlurTop ?? (widget.appBar != null);
    // 没有 appBar 的页面（首页、详情、分类、短剧 feed、阅读器…）自己在
    // body 里画头部，按 iOS 工具条 44 给一个兜底高度，保证内容滚到头部
    // 下方时有渐变过渡而不是硬切。
    final topBarSpan = appBarHeight > 0 ? appBarHeight : 44.0;
    final blurHeight = topPad + topBarSpan + 14;

    final content = Stack(
      children: [
        // 玻璃必须有可折射的底：一张中性系统灰底（暗色纯黑）+ 顶部白雾。
        const Positioned.fill(child: _GlassWallpaper()),
        Positioned.fill(child: materialBody),
        // 顶部渐进模糊：静止不绘制、滚动淡入。底部不铺——底栏不是滚动
        // 边缘，铺一层雾只会把最后一行糊掉。
        if (showTopBlur)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: blurHeight,
            child: ScrollEdgeBlur(
              offsetListenable: _offset,
              height: blurHeight,
              maxSigma: 22,
              falloff: 2.0,
              fadeDistance: 44,
            ),
          ),
        if (widget.bottomNavigationBar != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(top: false, child: widget.bottomNavigationBar!),
          ),
      ],
    );

    return Scaffold(
      // 背景由 [_GlassWallpaper] 自己画；Scaffold 不能再压一层实色，
      // 否则沉浸的「内容铺到屏幕底端」就被这层底色截断了。
      backgroundColor: Colors.transparent,
      extendBody: widget.extendBody,
      resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset ?? true,
      // 不用 GlassScaffold：它的 scroll edge effect（soft/hard）会在 body
      // 顶部盖一层背景色渐变，把固定在顶部的标题一起洗白——首页「页屿」
      // 滚动后消失就是这么来的。顶部模糊由上面的 ScrollEdgeBlur 负责，
      // 只作用在滚动内容上，不碰固定头部。
      body: widget.appBar == null
          ? content
          : Column(
              children: [
                Padding(
                  padding: EdgeInsets.only(top: topPad),
                  child: widget.appBar!,
                ),
                Expanded(child: content),
              ],
            ),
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
