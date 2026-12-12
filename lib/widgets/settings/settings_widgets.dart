import 'package:flutter/material.dart';

import '../../services/app_theme.dart';
import '../../services/ui_style.dart';
import '../../theme/glass_theme.dart';
import '../../theme/md3.dart';
import '../adaptive/adaptive.dart';
import '../apple/apple_page.dart';
import '../apple/apple_ui.dart';
import '../home/home_back_button.dart';
import '../home/home_design.dart';
import '../home/home_shelf.dart';

/// 设置类页面的共享骨架。
///
/// 收敛点（审查结论）：4 套设置行 / 3 套卡片（20+0.6、18+1.0、16+0.6）/
/// 2 套开关（Material Switch、SwitchListTile）/ 5 种空错态。这里给出唯一
/// 一套：卡片圆角 [SettingsGroupCard.radius]、行高 52/64、行内标题 15sp、
/// 副标题 12.5sp，开关统一走 [SettingsSwitch]。颜色一律 `HomePalette`，
/// 墨水屏自动退化为纯黑白。

/// 设置页统一的 AppBar：画布色、无 elevation / surface tint、Lucide 返回。
///
/// 背景取 [HomePalette.canvas]，与 SettingsScaffold 的 body 同色；只设 body
/// 色的旧页面在 AppBar 与 body 之间不会再出现两色拼接。
PreferredSizeWidget settingsAppBar(
  BuildContext context, {
  required String title,
  List<Widget>? actions,
  PreferredSizeWidget? bottom,
}) {
  final theme = Theme.of(context);
  return AdaptiveAppBar(
    centerTitle: true,
    leadingWidth: 56,
    leading: const Padding(
      padding: EdgeInsets.only(left: 10),
      child: Center(child: HomeBackButton()),
    ),
    title: Text(title, style: theme.textTheme.titleLarge),
    actions: actions,
    bottom: bottom,
  );
}

/// 设置页外壳：画布底色 + [settingsAppBar]。
class SettingsScaffold extends StatelessWidget {
  const SettingsScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.bottom,
    this.resizeToAvoidBottomInset,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    if (isGlassUi) {
      // 玻璃版不用 Material AppBar：改成 iOS 的「大标题 + 玻璃工具条」。
      // body 由既有页面给出（自身可滚动），这里只换外壳与标题层级。
      return ApplePage(
        title: title,
        body: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GlassMetrics.pagePadding,
          ),
          child: body,
        ),
        actions: actions ?? const [],
        resizeToAvoidBottomInset: resizeToAvoidBottomInset ?? true,
      );
    }
    return AdaptiveScaffold(
      appBar: settingsAppBar(
        context,
        title: title,
        actions: actions,
        bottom: bottom,
      ),
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: body,
    );
  }
}

/// 设置分组卡片：surface 底 + 0.6dp line 描边 + 唯一圆角 token。
///
/// [children] 之间自动插入一条缩进 68dp 的分隔线（与 38dp 图标砖 +
/// 12dp 间距后的文字起点对齐）；放自定义内容时可用 [showDividers] 关掉。
class SettingsGroupCard extends StatelessWidget {
  const SettingsGroupCard({
    super.key,
    required this.children,
    this.showDividers = true,
  });

  /// 设置卡片的唯一圆角（M3 large）。
  static const double radius = Md3Shape.large;

  /// 行间分隔线的左侧缩进。
  static const double dividerIndent = 68;

  final List<Widget> children;
  final bool showDividers;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (isGlassUi) {
      // 玻璃版：iOS 分组卡——纯白 26 圆角，行间 0.5pt 发丝线，无描边无阴影。
      // 「灰底 + 白卡」本身就是层次，不需要 MD3 的 1dp line 去勾边。
      return AppleGroup(
        children: showDividers
            ? children
            : [_NoDividerGroup(children: children)],
      );
    }
    return AdaptiveCard(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0 && showDividers)
              AdaptiveDivider(
                height: 1,
                indent: dividerIndent,
                color: scheme.outlineVariant,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// [SettingsGroupCard] 在玻璃版里关掉分隔线时的容器（AppleGroup 会自动插线，
/// 这里用单元素包一层绕开）。
class _NoDividerGroup extends StatelessWidget {
  const _NoDividerGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

/// 一行设置：可选图标 / 38dp 图标砖 + 标题 + 副标题 + 尾部控件。
///
/// 尾部三选一：
/// * [trailing] 自定义（开关、按钮）；
/// * [value] + 自动 chevron（导航行）；
/// * 只给 [onTap] 时 auto chevron，用 [showChevron] 可关掉。
///
/// 最小高度 52dp（有副标题 64dp），大字号下随内容增高不裁切。
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconTile = false,
    this.trailing,
    this.value,
    this.onTap,
    this.enabled = true,
    this.showChevron,
  }) : assert(value == null || trailing == null, 'value 与 trailing 只能二选一');

  static const double minHeight = 52;
  static const double minHeightWithSubtitle = 64;

  final String title;
  final String? subtitle;

  /// 19dp 行内图标；[iconTile] 为 true 时改用 38dp soft 图标砖。
  final IconData? icon;
  final bool iconTile;
  final Widget? trailing;
  final String? value;
  final VoidCallback? onTap;
  final bool enabled;

  /// 缺省：有 [onTap] 时显示 chevron。
  final bool? showChevron;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (isGlassUi) {
      // 玻璃版行：17pt 标题 + 13pt 次级副标题 + 右侧值/chevron，
      // 行高 44 / 60，与原生设置的行几何一致。
      final tail = this.trailing ?? _glassTrailing(scheme);
      return Opacity(
        opacity: enabled ? 1 : 0.45,
        child: AppleRow(
          title: title,
          subtitle: subtitle,
          leading: icon == null ? null : _glassIcon(scheme),
          trailing: tail,
          showChevron: showChevron ?? (onTap != null && tail == null),
          onTap: enabled ? onTap : null,
        ),
      );
    }
    final trailing = this.trailing ?? _defaultTrailing(scheme);
    return Semantics(
      label: subtitle == null ? title : '$title，$subtitle',
      child: AdaptiveListTile(
        enabled: enabled,
        onTap: enabled ? onTap : null,
        leading: icon == null ? null : _icon(scheme),
        title: Text(
          title,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: enabled ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
        trailing: trailing,
      ),
    );
  }

  Widget? _glassIcon(ColorScheme scheme) {
    final icon = this.icon;
    if (icon == null) return null;
    if (!iconTile) {
      return Icon(icon, size: 20, color: scheme.onSurfaceVariant);
    }
    // 彩色图标砖：iOS 设置用色块承载语义（外观=蓝、数据=黄…），
    // 这里按行标题做稳定映射，同一功能在任何页面颜色一致。
    return AppleIconBadge(icon: icon, color: glassIconColor(title));
  }

  Widget? _glassTrailing(ColorScheme scheme) {
    if (value == null) return trailing;
    return AppleValue(value!);
  }

  Widget _icon(ColorScheme scheme) {
    final icon = this.icon!;
    if (!iconTile) {
      return Icon(icon, size: 19, color: scheme.onSurfaceVariant);
    }
    return AdaptiveContainer(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: Md3Shape.smallRadius,
      ),
      child: Icon(icon, size: 20, color: scheme.primary),
    );
  }

  Widget? _defaultTrailing(ColorScheme scheme) {
    final chevron = (showChevron ?? onTap != null)
        ? Icon(Icons.chevron_right, size: 18, color: scheme.onSurfaceVariant)
        : null;
    if (value == null && chevron == null) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value != null)
          Text(
            value!,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        if (value != null && chevron != null) const SizedBox(width: 4),
        ?chevron,
      ],
    );
  }
}

/// 设置页分区头：与 [HomeSectionHeader] 同一版式。
///
/// 设置页的 ListView 通常已经给了 16dp 水平内边距，[gutter] 默认 0，避免
/// 分区头再缩进一次；放在无内边距容器里时传 `homeGutter`。
class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader({
    super.key,
    required this.title,
    this.gutter = 0,
  });

  final String title;
  final double gutter;

  @override
  Widget build(BuildContext context) =>
      HomeSectionHeader(title: title, gutter: gutter);
}

/// 设置页开关：直接使用官方 [Switch]，选中 / 未选中 / 禁用态全部由
/// 主题（含墨水屏、OLED 的 ColorScheme 变体）接管，不再自绘轨道与滑块。
class SettingsSwitch extends StatelessWidget {
  const SettingsSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return AdaptiveSwitch(
      value: value,
      onChanged: onChanged,
      semanticLabel: semanticLabel,
    );
  }
}

/// 设置页确认框：取消 + 确认（破坏性操作确认键用书架同款删除红）。
///
/// 墨水屏下删除红不进入主题（纯黑白要求），改用 [HomePalette.ink] 黑字
/// 并给按钮加 1dp 黑描边：`secondaryContainer` 与对话框底色都是白色，
/// 没有描边按钮边界会和对话框融为一体。
/// 返回 true 仅当用户点了确认；点遮罩 / 返回键关闭按取消处理。
Future<bool> showSettingsConfirmDialog({
  required BuildContext context,
  required String title,
  String? message,
  String confirmLabel = '确定',
  String cancelLabel = '取消',
  bool destructive = false,
}) async {
  final confirmed = await adaptiveShowDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        shape: Md3Shape.dialogShape,
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        title: Text(title),
        content: message == null ? null : Text(message),
        actions: [
          AdaptiveButton.text(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(cancelLabel),
          ),
          AdaptiveButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: destructive
                ? FilledButton.styleFrom(foregroundColor: scheme.error)
                : einkModeNotifier.value
                    // 墨水屏：secondaryContainer 与对话框底同为白色，
                    // 1dp 黑描边保证按钮边界可辨（见上方注释）。
                    ? FilledButton.styleFrom(
                        side: const BorderSide(
                          color: Colors.black,
                          width: 1,
                        ),
                      )
                    : null,
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}
