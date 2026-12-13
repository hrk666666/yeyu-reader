import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassAppBar, GlassBarItem;

import '../../services/ui_style.dart';
import 'glass_bar_actions.dart';
import '../apple/apple_ui.dart';

/// 风格自适应顶部栏。
///
/// MD3：官方 [AppBar]，所有原参数逐字透传，行为与替换前完全一致。
/// Glass：`liquid_glass_widgets` 的 [GlassAppBar]，同样实现
/// [PreferredSizeWidget]，可直接放进任意 `Scaffold.appBar`。
///
/// 参数集是两边字段的并集。MD3 专有字段（elevation / surfaceTintColor /
/// scrolledUnderElevation / foregroundColor / flexibleSpace / titleSpacing /
/// leadingWidth 等）在玻璃风格下自然省略——玻璃栏靠折射与滚动边缘渐隐
/// 表达层次，不需要 elevation。这样业务页把 `AppBar(` 换成
/// `AdaptiveAppBar(` 即可，无需改动任何一处调用。
class AdaptiveAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AdaptiveAppBar({
    super.key,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.title,
    this.actions,
    this.barActions = const [],
    this.barLeading,
    this.flexibleSpace,
    this.bottom,
    this.elevation,
    this.scrolledUnderElevation,
    this.shadowColor,
    this.surfaceTintColor,
    this.foregroundColor,
    this.backgroundColor,
    this.iconTheme,
    this.actionsIconTheme,
    this.centerTitle,
    this.titleSpacing,
    this.toolbarHeight = kToolbarHeight,
    this.leadingWidth,
    this.toolbarTextStyle,
    this.titleTextStyle,
  });

  final Widget? leading;
  final bool automaticallyImplyLeading;
  final Widget? title;
  final List<Widget>? actions;

  /// 栏按钮的**数据**声明（官方数据项）。
  ///
  /// 优先于 [actions]：官方导航壳只托管数据项，任意 widget 进不了
  /// iPhone Duo 的右侧竖栏。新代码一律用这个。
  final List<GlassBarAction> barActions;

  /// 左侧按钮的**数据**声明（官方数据项）。
  ///
  /// 优先于 [leading]。数据项能被导航壳托管，因此能进 Duo 竖栏。
  final GlassBarAction? barLeading;
  final Widget? flexibleSpace;
  final PreferredSizeWidget? bottom;
  final double? elevation;
  final double? scrolledUnderElevation;
  final Color? shadowColor;
  final Color? surfaceTintColor;
  final Color? foregroundColor;
  final Color? backgroundColor;
  final IconThemeData? iconTheme;
  final IconThemeData? actionsIconTheme;
  final bool? centerTitle;
  final double? titleSpacing;
  final double toolbarHeight;
  final double? leadingWidth;
  final TextStyle? toolbarTextStyle;
  final TextStyle? titleTextStyle;

  @override
  Size get preferredSize =>
      Size.fromHeight(toolbarHeight + (bottom?.preferredSize.height ?? 0.0));

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          // 标题字阶统一成 iOS 的 17pt 半粗：页面传进来的多半是 MD3 的
          // `Text('听书')`（14pt / w400），在玻璃栏里显得过小过轻，也不居中。
          // 用 DefaultTextStyle 覆盖，不改各调用点。
          final scheme = Theme.of(context).colorScheme;
          final barTitle = title == null
              ? null
              : DefaultTextStyle.merge(
                  style: GlassType.headline.copyWith(color: scheme.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  child: title!,
                );

          // 能数据化的按钮一律走 `GlassBarItem.icon`：只有数据项会被
          // GlassNavigationShell 搬进 Duo 右侧竖栏；自定义 widget 只能留在
          // 内容区（库不 hoist 任意 widget）。
          // 统一转换器：认得出来的按钮（玻璃圆钮 / 自适应图标钮 /
          // Material 图标钮）一律转成 `GlassBarItem.icon`，因此**都能进
          // Duo 右侧竖栏**；认不出来的（头像、进度、彩色徽标）留在内容区
          // ——这是库的边界，不是配置问题。
          GlassBarItem item(Widget child) => glassBarItemOf(child);

          // 二级页（能 pop 且没禁用自动返回）补一个返回钮。有了它，
          // 标题必须左对齐紧贴返回键右侧，而不是居中——居中的话标题会
          // 和返回键之间隔出一段空洞，右侧动作又贴着边，视觉重心全歪。
          final route = ModalRoute.of(context);
          final canPop = route?.canPop ?? false;
          final autoBack =
              leading == null &&
              barLeading == null &&
              automaticallyImplyLeading &&
              canPop;

          // R5/R8：全项目统一用官方 `GlassAppBar.pinned`。按钮声明为
          // `GlassBarItem` 数据后，`GlassNavigationShell` 能把它们提到
          // Navigator 之上，跨路由时同一位置的图标连续形变而不是各变各的。
          return GlassAppBar.pinned(
            title: barTitle,
            routeTitle: _plainTitleOf(title),
            // 有返回钮 / 有自定义 leading → 左对齐；根页面才居中。
            centerTitle:
                (centerTitle ?? true) &&
                !autoBack &&
                leading == null &&
                barLeading == null,
            leading: [
              if (barLeading != null)
                barLeading!.toItem()
              else if (leading != null)
                item(leading!)
              else if (autoBack)
                GlassBarItem.icon(
                  icon: const Icon(Icons.chevron_left_rounded, size: 26),
                  onTap: () => Navigator.maybePop(context),
                ),
            ],
            actions: [
              for (final a in barActions) a.toItem(),
              for (final a in actions ?? const <Widget>[]) item(a),
            ],
            backgroundColor: backgroundColor ?? const Color(0x00000000),
            toolbarHeight: toolbarHeight,
            bottom: bottom,
            // iOS 27 的 scroll-under：栏本身透明，内容滚到栏下才由官方骨架
            // 渐变出雾面与发丝线（GlassScaffold 自动协调）。手写模糊带已删。
            onBack: automaticallyImplyLeading && leading == null
                ? () => Navigator.maybePop(context)
                : null,
          );
        }
        return AppBar(
          leading: leading,
          automaticallyImplyLeading: automaticallyImplyLeading,
          title: title,
          actions: actions,
          flexibleSpace: flexibleSpace,
          bottom: bottom,
          elevation: elevation,
          scrolledUnderElevation: scrolledUnderElevation,
          shadowColor: shadowColor,
          surfaceTintColor: surfaceTintColor,
          foregroundColor: foregroundColor,
          backgroundColor: backgroundColor,
          iconTheme: iconTheme,
          actionsIconTheme: actionsIconTheme,
          centerTitle: centerTitle,
          titleSpacing: titleSpacing,
          toolbarHeight: toolbarHeight,
          leadingWidth: leadingWidth,
          toolbarTextStyle: toolbarTextStyle,
          titleTextStyle: titleTextStyle,
        );
      },
    );
  }

  /// 从标题 widget 里取纯文本，给官方导航壳的路由历史菜单用。
  static String? _plainTitleOf(Widget? title) {
    if (title is Text) {
      final trimmed = (title.data ?? title.textSpan?.toPlainText())?.trim();
      return (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
    }
    if (title is RichText) {
      final trimmed = title.text.toPlainText().trim();
      return trimmed.isNotEmpty ? trimmed : null;
    }
    return null;
  }
}
