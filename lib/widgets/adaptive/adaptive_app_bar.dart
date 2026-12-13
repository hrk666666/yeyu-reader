import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassAppBar, GlassAppBarSurfaceStyle, GlassBarItemBackground;

import '../../services/ui_style.dart';
import '../../theme/glass_theme.dart';
import 'glass_pinned_bar.dart';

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
  Size get preferredSize => Size.fromHeight(
        toolbarHeight + (bottom?.preferredSize.height ?? 0.0),
      );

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
          return GlassPinnedBar(
            routeTitle: _plainTitleOf(title),
            leading: leading,
            actions: actions ?? const [],
            // 这一栏的按钮多数是 Material 图标按钮（自带形状），不是玻璃
            // 面：壳不画胶囊，保持按钮自己的外观。
            background: GlassBarItemBackground.none,
            builder: (context, chrome) => GlassAppBar(
              // 官方把按钮画好放进 chrome；交接完成前是真按钮，之后是等大
              // 占位，布局不会跳。
              leading: chrome.leading,
              title: barTitle,
              actions: chrome.actions,
              centerTitle: centerTitle ?? true,
              backgroundColor: backgroundColor ?? const Color(0x00000000),
              toolbarHeight: toolbarHeight,
              bottom: bottom,
              // iOS 26 原生做法：顶栏本身完全透明，只留玻璃按钮；栏下的内容
              // 由 Scaffold 的渐进模糊带（AdaptiveProgressiveBlur）逐渐消解。
              // 这样顶栏没有常驻的厚模糊，也没有 1px 硬线，滚动时内容像溶进
              // 背景而不是撞上一条边界。
              //
              // 之前用 automatic（ios27 的 scroll-under 全宽模糊 + 发丝线），
              // 静止时栏下没有任何过渡，内容直接顶到状态栏；滚动时又会在
              // 渐变模糊之上再叠一层均匀模糊，形成厚霜。transparent 让模糊
              // 只由一条可控的渐变色带负责。
              surfaceStyle: GlassAppBarSurfaceStyle.transparent,
            ),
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
