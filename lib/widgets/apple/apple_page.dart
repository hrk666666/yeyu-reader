import 'package:flutter/material.dart';

import '../../services/ui_style.dart';
import '../../theme/glass_theme.dart';
import '../adaptive/adaptive_progressive_blur.dart';
import 'apple_ui.dart';

/// 玻璃版页面骨架（两种模式）。
///
/// 这是「重写」而不是「换皮」的关键：MD3 的页面骨架是
/// `WenkuPage(header: ArchiveMasthead(...))`——档案纸氛围 + 悬浮玻璃头 +
/// 一张张开卡片；玻璃版换成 iOS 的结构：
///
/// ```
/// ┌ 状态栏（内容从下面滚过去）
/// ├ 玻璃工具条：返回 / 标题（滚动后淡入）/ 操作按钮
/// │
/// ├ 大标题 34pt（滚动后让位给工具条标题）
/// ├ 分组卡 白底 26 圆角
/// │   行 17pt + 13pt 副标题 + chevron
/// ├ 分组卡
/// ```
///
/// 两种模式：
/// * **slivers 模式**（[slivers]）：整页一个 CustomScrollView，大标题是滚动
///   列表的第一项，滚出视口后工具条标题淡入——原生「设置 / 图书」的做法。
/// * **body 模式**（[body]）：大标题固定在顶，[body] 自己滚动。用于 body 已
///   经是 ListView / GridView 的既有页面（重写时不必拆开原有滚动体）。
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
    this.largeTitle = true,
    this.resizeToAvoidBottomInset = true,
    this.pinnedHeader,
  }) : assert(slivers != null || body != null, 'ApplePage 需要 slivers 或 body');

  /// 工具条标题（滚动后淡入）。同时用于语义标签。
  final String title;

  /// slivers 模式的内容。
  final List<Widget>? slivers;

  /// body 模式的内容（自身可滚动）。
  final Widget? body;

  /// 大标题下的说明行（可选）。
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

  /// 是否使用大标题。
  final bool largeTitle;

  final bool resizeToAvoidBottomInset;

  /// body 模式下、大标题与 body 之间固定插入的一块（例如搜索框、分段控件）。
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
    if ((v > 28) != (_offset > 28) || (v - _offset).abs() > 24) {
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

  /// 工具条标题淡入进度：0 → 透明，1 → 完全不透明。
  double get _titleT => ((_offset - 20) / 22).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    const barHeight = GlassMetrics.toolbarHeight;
    final isSliverMode = widget.slivers != null;
    // 顶部的渐变模糊要盖住「状态栏 + 工具条」，并且在 sliver 模式下再向下
    // 延伸到大标题的位置——大标题随内容一起上移时会从模糊里淡出；body 模式
    // 下大标题是固定的，模糊必须停在它下沿，否则会把标题糊掉。
    // 模糊带只覆盖「状态栏 + 工具条 + 一点收尾」，大标题不再被常驻模糊盖住：
    // 静止时整条带不绘制（[ScrollEdgeBlur] 按滚动淡入），滚动时才把标题
    // 逐渐溶进玻璃。
    final blurHeight = pad.top + barHeight + 18;

    return AppleCanvas(
      child: Stack(
        children: [
          Positioned.fill(
            child: isSliverMode
                ? CustomScrollView(
                    controller: _controller,
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.only(top: pad.top + barHeight),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            if (widget.largeTitle)
                              AppleLargeTitle(
                                title: widget.title,
                                subtitle: widget.subtitle,
                                trailing: widget.titleTrailing,
                              )
                            else
                              const SizedBox(height: 6),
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
                    padding: EdgeInsets.only(top: pad.top + barHeight),
                    child: Column(
                      children: [
                        if (widget.largeTitle)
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
          // 渐进模糊带：静止不绘制，滚动后淡入（iOS scrollEdgeEffect）。
          Positioned.fill(
            child: ScrollEdgeBlur(
              offsetListenable: _offsetValue,
              height: blurHeight,
              maxSigma: 20,
              falloff: 2.2,
            ),
          ),
          // 玻璃工具条。
          Positioned(
            top: pad.top,
            left: 0,
            right: 0,
            height: barHeight,
            child: AppleGlassBar(
              title: widget.title,
              // body 模式下大标题常驻，工具条标题只在内容滚起来后出现。
              titleOpacity: isSliverMode ? _titleT : (_offset > 12 ? 1 : 0),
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
