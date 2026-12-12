import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassScaffold, GlassScrollEdgeStyle;

import '../../services/ui_style.dart';
import 'adaptive_progressive_blur.dart';

/// 风格自适应页面骨架。
///
/// MD3：官方 [Scaffold]，参数逐字透传，行为与替换前完全一致。
/// Glass：[GlassScaffold]——官方规范强制用它替代 Scaffold，以自动处理
/// 玻璃导航栏的 z-order、滚动边缘渐隐与安全区。
///
/// MD3 专有的 bottomNavigationBar 在玻璃风格下映射为 GlassScaffold.bottomBar
/// （它接受任意 Widget，故 AdaptiveNavBar 的玻璃胶囊可直接放入）。
class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({
    super.key,
    this.appBar,
    this.body,
    this.bottomNavigationBar,
    this.backgroundColor,
    this.extendBody = false,
    this.resizeToAvoidBottomInset,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomSheet,
    this.drawer,
    this.endDrawer,
    this.edgeBlurTop,
    this.edgeBlurBottom = true,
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

  /// 顶部渐进模糊（状态栏 + 工具条）。null = 有 appBar 才铺。
  ///
  /// 不能无条件铺：像首页那样把大标题画在 body 顶部（无 appBar）的页面，
  /// 兜底模糊带会正好压住标题。需要它的自绘头部页面显式传 true。
  final bool? edgeBlurTop;

  /// 底部渐进模糊（底栏 / home indicator）。
  final bool edgeBlurBottom;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          // GlassScaffold 没有 drawer / endDrawer / FAB 槽位。这些页面元素
          // 在玻璃风格下仍以浮层形式保留：drawer 通过 Stack 覆盖在 body 上，
          // 避免功能丢失（规范禁止玻璃嵌玻璃，所以这里用普通叠层）。
          Widget? glassBody = body;
          if (drawer != null || endDrawer != null || floatingActionButton != null ||
              bottomSheet != null) {
            final layers = <Widget>[?glassBody];
            if (bottomSheet != null) layers.add(bottomSheet!);
            if (floatingActionButton != null) {
              layers.add(Align(
                alignment: _fabAlignment(floatingActionButtonLocation),
                child: floatingActionButton,
              ));
            }
            if (drawer != null) layers.add(drawer!);
            if (endDrawer != null) layers.add(endDrawer!);
            glassBody = Stack(children: layers);
          }
          // GlassScaffold 不是 Material widget，而业务页面里仍有大量
          // IconButton / Chip / CircularProgressIndicator 等 Material 控件
          // 需要 Material 祖先。用透明 Material 包裹 body（不绘制任何颜色，
          // 不影响玻璃视觉），一次性避免所有这类 "No Material widget found"
          // 崩溃，无需逐页替换控件。
          final materialBody = Material(
            type: MaterialType.transparency,
            child: glassBody ?? const SizedBox.shrink(),
          );

          // 渐进式边缘模糊：Apple 26/27 的顶栏与底栏不是「整块均匀模糊 +
          // 一条硬边收口」，而是靠栏一侧最糊、往内容方向逐渐变清晰，内容
          // 像溶进玻璃里。这里在 body 之上、导航栏之下（bodyOverlays）各铺
          // 一条同向渐变模糊带，覆盖「状态栏 + 栏体 + 一小段延伸」，于是
          // 栏下滚动的内容会自然消解，不再被切线截断。
          //
          // 模糊带放在 bodyOverlays 而不是自建 Stack：GlassScaffold 保证
          // 它永远在 body 之上、appBar/bottomBar 之下，z-order 与栏的玻璃
          // 折射互不干扰。
          final mq = MediaQuery.maybeOf(context);
          final topPad = mq?.padding.top ?? 0;
          final botPad = mq?.padding.bottom ?? 0;
          final appBarHeight = appBar?.preferredSize.height ?? 0;
          const bottomBarVisualHeight = 96.0;
          // 没有 appBar 的页面（首页、详情、分类、短剧 feed、阅读器…）自己
          // 在 body 里画头部，这里按 iOS 工具条 44 + 大标题留白给一个兜底
          // 高度，保证「内容滚到头部下方」时依然有渐变过渡，而不是硬切。
          final topBarSpan = appBarHeight > 0 ? appBarHeight : 56.0;
          final showTopBlur = edgeBlurTop ?? (appBarHeight > 0);
          final overlays = <Widget>[
            if (showTopBlur)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                // 覆盖状态栏 + 栏体，再向下多留一段让模糊自然收尾。
                height: topPad + topBarSpan + 36,
                child: const AdaptiveProgressiveBlur(
                  strongEdge: GlassBlurEdge.top,
                  maxSigma: 22,
                  falloff: 2.0,
                ),
              ),
            if (edgeBlurBottom && bottomNavigationBar != null)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: botPad + bottomBarVisualHeight + 36,
                child: const AdaptiveProgressiveBlur(
                  strongEdge: GlassBlurEdge.bottom,
                  maxSigma: 20,
                  falloff: 2.0,
                ),
              ),
          ];

          return GlassScaffold(
            appBar: appBar,
            body: materialBody,
            bottomBar: bottomNavigationBar,
            bodyOverlays: overlays,
            // 玻璃必须有可折射的内容才显出质感。纯色背景下顶栏/底栏的玻璃
            // 看起来就是实心色块——这与官方规范 Rule 1「玻璃浮在壁纸/渐变上」
            // 一致。用一层柔和的品牌色渐变壁纸作为折射底图；edge fade 的
            // 目标色仍用业务 backgroundColor，避免底部出现深色 wash。
            background: const _GlassWallpaper(),
            // 不再把业务的 palette 底色传给 GlassScaffold：它的 edge fade 会
            // 拿这个色当渐隐目标，在状态栏/顶栏区域画出一条偏粉的色带，
            // 与中性壁纸撞色。边缘过渡已由上面的渐进模糊带负责，这里关掉
            // 内置 edge fade，让底色只有一层、且是中性色。
            edgeFade: false,
            // 边缘模糊已由上面的 bodyOverlays 渐进带负责（Impeller 走官方
            // shader、Skia 走多层条带，两端一致）。这里只保留官方的软性
            // 颜色渐隐，避免与渐变模糊重复叠加成一层厚霜。
            edgeStyle: GlassScrollEdgeStyle.soft,
            extendBody: extendBody,
            resizeToAvoidBottomInset: resizeToAvoidBottomInset ?? true,
          );
        }
        return Scaffold(
          appBar: appBar,
          body: body,
          bottomNavigationBar: bottomNavigationBar,
          backgroundColor: backgroundColor,
          extendBody: extendBody,
          resizeToAvoidBottomInset: resizeToAvoidBottomInset,
          floatingActionButton: floatingActionButton,
          floatingActionButtonLocation: floatingActionButtonLocation,
          bottomSheet: bottomSheet,
          drawer: drawer,
          endDrawer: endDrawer,
        );
      },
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
/// 去「托」它——之前铺一层玫瑰金渐变反而让整页变成彩色底，与原生
/// 「内容为王、界面中性」的原则相反。
///
/// 这里保留极轻的上下明度差（顶端略亮），让大面积平色不至于呆板，
/// 但明度差控制在 2% 以内，肉眼读作纯色。
class _GlassWallpaper extends StatelessWidget {
  const _GlassWallpaper();

  @override
  Widget build(BuildContext context) {
    // 与 [AppleCanvas] 同一张底：系统分组背景灰 + 顶部一层极淡白雾。
    // 之前的暖米白渐变（#F7F5F3 → #F1EFED）会让「手环工具 / 听书模式」这类
    // 仍走 AdaptiveScaffold 的页面与 ApplePage 页面拼在一起时出现色差，
    // 一眼就能看出是两个体系。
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
