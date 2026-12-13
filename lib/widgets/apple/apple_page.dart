import 'package:flutter/material.dart';

import '../../services/ui_style.dart';
import '../../theme/glass_theme.dart';
import '../adaptive/adaptive_progressive_blur.dart';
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
    this.showBack = true,
    this.titleTrailing,
    this.bottomBar,
    this.floatingAction,
    this.largeTitle = false,
    this.resizeToAvoidBottomInset = true,
    this.pinnedHeader,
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
  final bool showBack;

  /// 固定在底部的内容（例如底栏、播放条），盖在滚动内容之上。
  final Widget? bottomBar;

  /// 右下角悬浮控件（FAB 的玻璃版）。
  final Widget? floatingAction;

  /// 是否使用 34pt 大标题（独占一行，滚动后缩进到工具条）。
  final bool largeTitle;

  final bool resizeToAvoidBottomInset;

  /// body 模式下、标题与 body 之间固定插入的一块（例如搜索框、分段控件）。
  final Widget? pinnedHeader;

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
    const barHeight = GlassMetrics.toolbarHeight;
    final isSliverMode = widget.slivers != null;
    final showLargeTitle = widget.largeTitle;

    // 内容从工具条下沿开始；大标题模式再多留一点给标题。
    final topInset = pad.top + barHeight + (showLargeTitle ? 0 : 4);

    // 顶部渐进模糊只覆盖「状态栏 + 工具条 + 一点收尾」。静止时整条带
    // 不绘制（[ScrollEdgeBlur] 按滚动淡入），滚动时才把内容逐渐溶进玻璃。
    final blurHeight = pad.top + barHeight + (showLargeTitle ? 18 : 12);

    return AppleCanvas(
      child: Material(
        // 必须有 Material 祖先：页面里大量裸 Text / Icon / 分割线靠它下发
        // DefaultTextStyle。缺了它，任何没写 style 的 Text 会退到 Flutter
        // 的「无祖先」兜底样式——**红字 + 黄色荧光笔下划线**（搜索页
        // 「最近搜索」、评论区「53 条评论」就是这么来的）。
        type: MaterialType.transparency,
        child: DefaultTextStyle(
          style: GlassType.body.copyWith(color: scheme.onSurface),
          child: Stack(
        children: [
          Positioned.fill(
            child: isSliverMode
                ? CustomScrollView(
                    controller: _controller,
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.only(top: topInset),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            if (showLargeTitle)
                              AppleLargeTitle(
                                title: widget.title,
                                subtitle: widget.subtitle,
                                trailing: widget.titleTrailing,
                              ),
                            ...widget.slivers!,
                            SizedBox(
                              height:
                                  (widget.bottomBar != null ? 110 : 36) +
                                  pad.bottom,
                            ),
                          ]),
                        ),
                      ),
                    ],
                  )
                : Padding(
                    padding: EdgeInsets.only(top: topInset),
                    child: Column(
                      children: [
                        if (showLargeTitle)
                          AppleLargeTitle(
                            title: widget.title,
                            subtitle: widget.subtitle,
                            trailing: widget.titleTrailing,
                          ),
                        if (widget.pinnedHeader != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              GlassMetrics.pagePadding,
                              0,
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
                    ),
                  ),
          ),
          // 顶部渐进模糊带：静止不绘制，滚动后淡入（iOS scrollEdgeEffect）。
          Positioned.fill(
            child: ScrollEdgeBlur(
              offsetListenable: _offsetValue,
              height: blurHeight,
              maxSigma: 20,
              falloff: 2.2,
            ),
          ),
          // 玻璃工具条：返回 / 标题 / 操作同一行。
          Positioned(
            top: pad.top,
            left: 0,
            right: 0,
            height: barHeight,
            child: AppleGlassBar(
              title: widget.title,
              // 大标题常驻时，工具条标题只在内容滚起来后出现；
              // inline 模式下标题就是页面标题，常显。
              titleOpacity: showLargeTitle
                  ? (isSliverMode ? _titleT : (_offset > 12 ? 1 : 0))
                  : 1,
              leading:
                  widget.leading ??
                  (widget.showBack ? const AppleGlassBackButton() : null),
              actions: widget.actions,
            ),
          ),
          if (widget.floatingAction != null)
            Positioned(
              right: GlassMetrics.pagePadding,
              bottom: pad.bottom + 22,
              child: widget.floatingAction!,
            ),
          if (widget.bottomBar != null)
            Positioned(left: 0, right: 0, bottom: 0, child: widget.bottomBar!),
        ],
          ),
        ),
      ),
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
