// Adapted from Wenku8_Flutter (revision ebcd7f1):
//   lib/reader_tools.dart -> sheet header (title + glass close), chip choices
//   (`GlassChoiceGroup`) and the glass switch row (`AppControls.toggle`).
//
// fqapp keeps its own compact one-screen row layout, labels and semantics; only
// the surfaces become the shared Wenku8 glass controls.
//
// Mechanical substitutions:
// - `app_ui.dart` GlassIconButton -> shared `lib/widgets/wenku` export.
// - `AppControls.toggle` -> `GlassControls.toggle` with `plainFallback` (plain
//   Switch when the host disables glass or on e-ink).
// - `GlassChoiceGroup`'s compact chip -> `GlassControls.chip` so the existing
//   34 px row height and one-line chord layout are preserved.
// - The e-ink / high-contrast sheet disables the lens through PerformanceScope.

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../../services/reader_preferences.dart';
import '../../../services/ui_style.dart';
import '../../../theme/md3.dart';
import '../../wenku/wenku_ui.dart';
import '../reader_theme.dart';
import 'package:fqapp/widgets/adaptive/adaptive.dart';

/// 阅读设置面板里的取色来源：面板本身、点击区域编辑器等子界面共用当前
/// 阅读预设，避免在浅色面板上残留写死的白色 / 黑色。
class ReaderSettingsTheme extends InheritedWidget {
  const ReaderSettingsTheme({
    super.key,
    required this.preset,
    required super.child,
  });

  final ReaderThemePreset preset;

  static ReaderThemePreset of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ReaderSettingsTheme>()
          ?.preset ??
      ReaderThemePreset.light;

  @override
  bool updateShouldNotify(ReaderSettingsTheme oldWidget) =>
      oldWidget.preset != preset;
}

/// 面板骨架：拖动条 + 标题 + 关闭按钮 + 可滚动内容。
///
/// 视觉沿用上游 Wenku8 `ReaderTools` 标题栏（左标题、右玻璃关闭钮），
/// 内容区仍是 fqapp 自己的一屏排布。
///
/// 内容默认按一屏排布；小屏 / 大字号下退化为滚动，绝不裁切。
/// [maxHeightFactor] 是面板最多占屏高的比例。
///
/// 目录这类自带长列表的面板传 [body]：内容放进有界高度里自行滚动，
/// 列表底边就停在键盘上沿；其余面板继续用 [children] 走滚动视图。
class ReaderSettingsSheetFrame extends StatelessWidget {
  const ReaderSettingsSheetFrame({
    super.key,
    required this.preset,
    required this.title,
    required this.closeTooltip,
    required this.scrollKey,
    this.children = const [],
    this.body,
    this.actions = const [],
    this.maxHeightFactor = 0.82,
    this.onClose,
  });

  final ReaderThemePreset preset;
  final String title;
  final String closeTooltip;
  final Key scrollKey;
  final double maxHeightFactor;
  final List<Widget> children;

  /// 关闭前先执行：面板把尾随合并的最后一个值交给阅读页，避免关闭按钮
  /// 触发 pop 后、退出动画期间才 dispose 补发，导致这次保存漏掉终值。
  final VoidCallback? onClose;

  /// 标题右侧、关闭按钮之前的玻璃动作（目录的搜索 / 排序）。
  final List<Widget> actions;

  /// 有界正文：替代 [children] 的滚动视图，由内容自己管理滚动。
  final Widget? body;

  @override
  Widget build(BuildContext context) {
    return ReaderSettingsTheme(
      preset: preset,
      child: Builder(
        builder: (context) {
          // 墨水屏 / 高对比：任何插值动画都会留残影，统一退回轻量底板。
          // 玻璃：面板由官方 GlassModalSheet 提供玻璃表面，主题不再用阅读纸色
          // fromSeed（会把面板/控件染成粉棕），改全局中性主题。
          return Theme(
            data: isGlassUi
                ? Theme.of(context)
                : preset.theme(Theme.of(context)),
            child: Builder(
              builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          // 官方 modal sheet：28dp 顶圆角 + surfaceContainerLow。
          // 底色与圆角与外层 md3ShowModalSheet 一致，透明路由复用时也能
          // 自行成面；描边交给 surfaceTint，不再自发丝边。
          final surface = AdaptiveDecoratedBox(
            decoration: BoxDecoration(
              // 玻璃下透明：让官方 GlassModalSheet 的玻璃表面透出来，
              // 不再压纸色底。
              color: isGlassUi
                  ? Colors.transparent
                  : scheme.surfaceContainerLow,
              borderRadius: Md3Shape.sheetTop,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    MediaQuery.sizeOf(context).height * maxHeightFactor,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom:
                        MediaQuery.viewInsetsOf(context).bottom +
                        MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _header(context),
                      Flexible(
                        child: body != null
                            ? Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(0, 4, 0, 16),
                                child: body,
                              )
                            : SingleChildScrollView(
                                key: scrollKey,
                                padding:
                                    const EdgeInsets.fromLTRB(0, 4, 0, 16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: children,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          // 官方 skill：sheet 内密集控件（步进器 / 选项组 / 开关）
          // 用 solid 表面，避免玻璃套玻璃；面板本身仍是玻璃。
          if (!isGlassUi) return surface;
          return glass.InheritedGlassSurfaceStyle(
            surfaceStyle: glass.GlassSurfaceStyle.solid,
            child: surface,
          );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          ...actions,
          AdaptiveIconButton(
            tooltip: closeTooltip,
            icon: const Icon(Icons.close),
            onPressed: () {
              onClose?.call();
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

/// 一行设置：短标签 + 控件。标签允许换行，不截断。
class ReaderSettingsRow extends StatelessWidget {
  const ReaderSettingsRow({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 标签列统一按四个字宽（「左右边距」）留位，各行控件起点对齐；
    // 大字号时最多占行宽 35%，超出部分换行而不是挤压控件。
    final labelWidth = MediaQuery.textScalerOf(context).scale(13) * 4 + 4;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: labelWidth.clamp(0.0, constraints.maxWidth * 0.35),
              child: Text(
                label,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurface),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// 选项 chip：内容自适应宽度，不固定高度，放大字号时靠换行而不是裁切。
class ReaderSettingsChip extends StatelessWidget {
  const ReaderSettingsChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label, textAlign: TextAlign.center),
      selected: selected,
      onSelected: onTap == null ? null : (_) => onTap?.call(),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

/// chip 组：放得下时一行等分，放不下（窄屏、大字号）才换行。
class ReaderSettingsChipRow extends StatelessWidget {
  const ReaderSettingsChipRow({super.key, required this.children});

  final List<Widget> children;

  static const _gap = 6.0;

  /// 一个 chip 不被截断所需的最小宽度：最长标签按当前字号估算 + 左右内边距。
  double _minChipWidth(BuildContext context) {
    var longest = 2;
    for (final child in children) {
      if (child is ReaderSettingsChip && child.label.length > longest) {
        longest = child.label.length;
      }
    }
    return MediaQuery.textScalerOf(context).scale(12) * longest + 24;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final needed =
          _minChipWidth(context) * children.length +
          _gap * (children.length - 1);
      if (needed <= constraints.maxWidth) {
        return Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: _gap),
              Expanded(child: children[i]),
            ],
          ],
        );
      }
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      );
    },
  );
}

/// 开关行：标签左、开关右。
class ReaderSettingsSwitchRow extends StatelessWidget {
  const ReaderSettingsSwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                label,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurface),
              ),
            ),
          ),
          AdaptiveSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// − / 值 / + 步进器。加减按钮不做固定尺寸，随字号撑开。
class ReaderSettingsStepper extends StatelessWidget {
  const ReaderSettingsStepper({
    super.key,
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
    required this.decreaseTooltip,
    required this.increaseTooltip,
  });

  final String value;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final String decreaseTooltip;
  final String increaseTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // 玻璃下用官方 GlassStepper（− | + 双段玻璃、长按连发），数值仍显示在
    // 左侧。GlassStepper 的 min/max 只用来定方向，真实步进由业务回调决定。
    if (isGlassUi) {
      final parsed = double.tryParse(value);
      if (parsed != null) {
        return Align(
          alignment: Alignment.centerRight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 10),
              glass.GlassStepper(
                value: parsed,
                min: parsed - 1,
                max: parsed + 1,
                step: 1,
                onChanged: (v) {
                  if (v > parsed) {
                    onIncrease?.call();
                  } else {
                    onDecrease?.call();
                  }
                },
              ),
            ],
          ),
        );
      }
    }
    // 紧凑的胶囊步进器靠右放：− 值 + 挨在一起，不再横跨整行留大片空白。
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 168),
        child: AdaptiveDecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(Md3Shape.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AdaptiveIconButton(
                tooltip: decreaseTooltip,
                visualDensity: VisualDensity.compact,
                onPressed: onDecrease,
                icon: const Icon(Icons.remove, size: 16),
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 44),
                  child: Text(
                    value,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              AdaptiveIconButton(
                tooltip: increaseTooltip,
                visualDensity: VisualDensity.compact,
                onPressed: onIncrease,
                icon: const Icon(Icons.add, size: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 跳转子页 / 开启编辑器的行：标题 + 右箭头，无副标题。
class ReaderSettingsNavRow extends StatelessWidget {
  const ReaderSettingsNavRow({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurface),
              ),
            ),
            Icon(
              Icons.chevron_right,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// 分组小标题。
class ReaderSettingsSectionHeader extends StatelessWidget {
  const ReaderSettingsSectionHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Text(
        title,
        style: theme.textTheme.titleSmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// 分隔线。
class ReaderSettingsDivider extends StatelessWidget {
  const ReaderSettingsDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: AdaptiveDivider(
      height: 1,
      color: Theme.of(context).colorScheme.outlineVariant,
    ),
  );
}
