import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show
        GlassBarItem,
        GlassBarItemBackground,
        GlassPinnedBarChrome,
        GlassPinnedBarChromeData;

/// 官方 pinned 顶栏的适配层。
///
/// iOS 26 的模型：**栏按钮属于导航栈，不属于某一个页面**。推送/弹出时
/// 按钮留在原地不动，只有页面内容在滑。官方实现是
/// [GlassNavigationShell]（装在 Navigator 之外）托管这些按钮，页面用
/// [GlassPinnedBarChrome] 把自己的按钮**以数据形式**注册一次。
///
/// 本项目的顶栏有两套实现（[AdaptiveAppBar] 与 `AppleGlassBar`），按钮
/// 都是 widget 而不是数据。这里提供一层转换：把「widget 按钮」包成
/// [GlassBarItem.custom]，并用 [GlassBarItemBackground.own] 声明
/// 「这个内容本身就是玻璃面」——官方文档明确说 own 用于「自带形状的内容
/// （头像、彩色徽标）」，我们的圆形玻璃按钮正是这种：让壳把胶囊形状
/// 交还给按钮自己画，避免壳在外面再套一层胶囊。
///
/// 官方文档同时指出：任意 widget **不能**被壳托管
/// （"arbitrary widgets cannot be hoisted to the shell"）。所以只有**按钮**
/// 走 pinned，标题、进度条这类内容仍然留在路由内随页面滑动——这也正是
/// iOS 的行为（只有栏按钮固定）。
///
/// 用法：
/// ```dart
/// GlassPinnedBar(
///   builder: (context, chrome) => MyBar(
///     leading: chrome.leading,
///     actions: chrome.actions,
///   ),
///   actions: [myGlassButton],
/// )
/// ```
class GlassPinnedBar extends StatelessWidget {
  const GlassPinnedBar({
    super.key,
    required this.builder,
    this.actions = const [],
    this.leading,
    this.backButton = true,
    this.onBack,
    this.routeTitle,
    this.leadingItemsSupplementBackButton = false,
    this.background = GlassBarItemBackground.none,
    this.leadingBackground,
    this.backgroundFor,
  });

  /// 画自己的栏。`chrome.leading` / `chrome.actions` 是官方解析好的槽位：
  /// 交接完成前装着真按钮，之后装着等大的占位，布局不会跳。
  final Widget Function(BuildContext context, GlassPinnedBarChromeData chrome)
      builder;

  /// 右侧玻璃按钮（widget 形态，会被包成 [GlassBarItem.custom]）。
  final List<Widget> actions;

  /// 左侧玻璃按钮。null 时由官方提供自动返回钮。
  final Widget? leading;

  /// 是否向壳提供自动返回钮。
  final bool backButton;

  /// 覆盖自动返回钮的默认动作。
  final VoidCallback? onBack;

  /// 该路由的纯文本标题（长按返回钮的历史菜单用）。
  final String? routeTitle;

  /// 左侧按钮与自动返回钮**并存**（默认 false：给了 left 就替换返回钮）。
  final bool leadingItemsSupplementBackButton;

  /// 右侧按钮的底衬方式。
  ///
  /// - [GlassBarItemBackground.none]：壳不画任何胶囊，按钮保留自己的形状。
  ///   非玻璃内容（Material 图标按钮）用这个。
  /// - [GlassBarItemBackground.own]：内容本身已是玻璃面，壳把形状交还
  ///   给内容自己画。圆形玻璃按钮用这个。
  final GlassBarItemBackground background;

  /// 左侧按钮的底衬方式，默认与 [background] 相同。
  final GlassBarItemBackground? leadingBackground;

  /// 逐个按钮决定底衬方式（不给则统一用 [background]）。
  ///
  /// 官方语义：**内容自带形状**的用 [GlassBarItemBackground.own]（壳把
  /// 胶囊形状交还给内容自己画）；普通内容用
  /// [GlassBarItemBackground.none]（壳不画任何底衬）。
  final GlassBarItemBackground Function(Widget child)? backgroundFor;

  @override
  Widget build(BuildContext context) {
    GlassBarItemBackground bgOf(Widget child) =>
        backgroundFor?.call(child) ?? background;
    final items = <GlassBarItem>[
      for (final a in actions) GlassBarItem.custom(child: a, background: bgOf(a)),
    ];
    return GlassPinnedBarChrome(
      enabled: _isRootNavigatorRoute(context),
      leading: leading == null
          ? const <GlassBarItem>[]
          : <GlassBarItem>[
              GlassBarItem.custom(
                child: leading!,
                background: leadingBackground ?? bgOf(leading!),
              ),
            ],
      actions: items,
      backButton: backButton,
      leadingItemsSupplementBackButton: leadingItemsSupplementBackButton,
      onBack: onBack,
      routeTitle: routeTitle,
      builder: builder,
    );
  }

  /// 只有根 Navigator 里的路由才注册给壳。
  ///
  /// 官方说明：壳给路由排名只在**同一个 Navigator 内**有意义；嵌套
  /// Navigator（如桌面端设置面板）自己的栈不应该混进来。本项目桌面端
  /// 设置区有一个内嵌 [Navigator]，这里按官方建议把它排除。
  bool _isRootNavigatorRoute(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == null) return false;
    final root = Navigator.of(context, rootNavigator: true);
    return identical(route.navigator, root);
  }
}
