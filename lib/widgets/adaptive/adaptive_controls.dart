import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../services/ui_style.dart';

/// 基础控件的风格自适应版本。
///
/// 每个控件都订阅 [uiStyleNotifier]：MD3 风格返回官方 Material 控件，
/// 玻璃风格返回 `liquid_glass_widgets` 对应控件。这样业务页只需把控件
/// 类名从 `Switch` 换成 `AdaptiveSwitch` 等，即可获得双风格能力，
/// 而所有业务逻辑、回调、状态保持完全不变。

/// 自适应开关。
class AdaptiveSwitch extends StatelessWidget {
  const AdaptiveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.inactiveThumbColor,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;
  final Color? inactiveThumbColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          return Semantics(
            label: semanticLabel,
            child: glass.GlassSwitch(
              value: value,
              onChanged: onChanged,
              activeColor: activeColor,
              semanticLabel: semanticLabel,
            ),
          );
        }
        return Semantics(
          label: semanticLabel,
          child: Switch(
            value: value,
            onChanged: onChanged,
            activeColor: activeColor,
            inactiveThumbColor: inactiveThumbColor,
          ),
        );
      },
    );
  }
}

/// 自适应图标按钮。
class AdaptiveIconButton extends StatelessWidget {
  const AdaptiveIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.iconSize,
    this.color,
    this.padding,
    this.semanticLabel,
    this.style,
    this.visualDensity,
    this.disabledColor,
    this.constraints,
    this.enableFeedback,
    this.splashColor,
    this.alignment,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double? iconSize;
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final String? semanticLabel;
  final ButtonStyle? style;
  final VisualDensity? visualDensity;
  final Color? disabledColor;
  final BoxConstraints? constraints;
  final bool? enableFeedback;
  final Color? splashColor;
  final AlignmentGeometry? alignment;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, uiStyle, _) {
        if (uiStyle.isGlass && icon is Icon) {
          final source = icon as Icon;
          return glass.GlassIconButton(
            icon: source,
            onPressed: onPressed,
            iconSize: iconSize ?? source.size,
            iconColor: color ?? source.color,
          );
        }
        return IconButton(
          icon: icon,
          onPressed: onPressed,
          tooltip: tooltip,
          iconSize: iconSize,
          color: color,
          padding: padding,
          style: style,
          visualDensity: visualDensity,
          disabledColor: disabledColor,
          constraints: constraints,
          enableFeedback: enableFeedback,
          splashColor: splashColor,
          alignment: alignment ?? Alignment.center,
        );
      },
    );
  }
}

/// 自适应卡片容器。
class AdaptiveCard extends StatelessWidget {
  const AdaptiveCard({
    super.key,
    this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.color,
    this.width,
    this.height,
    this.elevation,
    this.shape,
    this.clipBehavior,
    this.surfaceTintColor,
  });

  final Widget? child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final double? width;
  final double? height;
  final double? elevation;
  final ShapeBorder? shape;
  final Clip? clipBehavior;
  final Color? surfaceTintColor;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          // HIG 原文：Don't use Liquid Glass in the content layer。
          // 卡片属于内容层，玻璃只留给导航与控制层（顶栏、底栏、悬浮按钮）。
          // 参考原生 iOS 设置页/分组列表：卡片是**实心白**（暗色深灰），
          // 圆角约 20，无阴影；层次靠「白卡浮在灰底上」产生，而不是靠折射。
          //
          // 之前这里一律给 glass，导致设置、详情、统计等页的每一张卡都在
          // 折射背景，整页变成一层叠一层的雾，既违反规范也看不清内容。
          final scheme = Theme.of(context).colorScheme;
          final isDark = scheme.brightness == Brightness.dark;
          // 调用方常把「浅灰」写进 color（surfaceContainerHigh 之类）来拉开
          // 与底色的差；玻璃版里底色本身就是灰，再叠一层灰会变成脏色块。
          // 这些 surface 系一律落回白卡，只保留 error/secondary 这类语义色。
          final surfaceTokens = <Color?>[
            scheme.surface,
            scheme.surfaceContainerLowest,
            scheme.surfaceContainerLow,
            scheme.surfaceContainer,
            scheme.surfaceContainerHigh,
            scheme.surfaceContainerHighest,
          ];
          final tint = surfaceTokens.contains(color) ? null : color;
          return glass.GlassContainer.card(
            child: child,
            padding: padding,
            margin: margin,
            width: width,
            height: height,
            // 实心卡才需要显式底色；玻璃卡沿用库内按明暗解析的折射色。
            color: tint ??
                (isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF)),
            surfaceStyle: glass.GlassSurfaceStyle.solid,
          );
        }
        return Card(
          child: child,
          margin: margin ?? const EdgeInsets.all(0),
          color: color,
          elevation: elevation,
          shape: shape,
          clipBehavior: clipBehavior ?? Clip.none,
          surfaceTintColor: surfaceTintColor,
        );
      },
    );
  }
}

/// 自适应 Chip。
class AdaptiveChip extends StatelessWidget {
  const AdaptiveChip({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.selected = false,
    this.avatar,
    this.backgroundColor,
  });

  final Widget label;
  final Widget? icon;
  final VoidCallback? onTap;
  final bool selected;
  final Widget? avatar;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass && label is Text && (label as Text).data != null) {
          // GlassChip 已在 2.0.0 移除；官方替代为 GlassToggle.button。
          // value=是否选中，onChanged=null 表示禁用（合规的 disable 语义）。
          return glass.GlassToggle.button(
            label: (label as Text).data!,
            icon: icon ?? avatar,
            value: selected,
            onChanged: onTap == null ? null : (_) => onTap!(),
          );
        }
        return ActionChip(
          label: label,
          avatar: avatar,
          onPressed: onTap,
          backgroundColor: backgroundColor,
        );
      },
    );
  }
}

/// 自适应滑块。
class AdaptiveSlider extends StatelessWidget {
  const AdaptiveSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.label,
    this.activeColor,
    this.inactiveColor,
    this.onChangeStart,
    this.onChangeEnd,
    this.semanticFormatterCallback,
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final double min;
  final double max;
  final int? divisions;
  final String? label;
  final Color? activeColor;
  final Color? inactiveColor;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChangeEnd;
  final SemanticFormatterCallback? semanticFormatterCallback;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          return glass.GlassSlider(
            value: value,
            onChanged: onChanged ?? (_) {},
            min: min,
            max: max,
            divisions: divisions,
            label: label,
            activeColor: activeColor,
          );
        }
        return Slider(
          value: value,
          onChanged: onChanged,
          min: min,
          max: max,
          divisions: divisions,
          label: label,
          activeColor: activeColor,
          inactiveColor: inactiveColor,
          onChangeStart: onChangeStart,
          onChangeEnd: onChangeEnd,
          semanticFormatterCallback: semanticFormatterCallback,
        );
      },
    );
  }
}

/// 自适应进度指示器（线性）。
class AdaptiveLinearProgressIndicator extends StatelessWidget {
  const AdaptiveLinearProgressIndicator({
    super.key,
    required this.value,
    this.backgroundColor,
    this.color,
    this.minHeight,
  });

  final double? value;
  final Color? backgroundColor;
  final Color? color;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          return glass.GlassProgressIndicator.linear(
            value: value,
            height: minHeight ?? 4.0,
          );
        }
        return LinearProgressIndicator(
          value: value,
          backgroundColor: backgroundColor,
          color: color,
          minHeight: minHeight,
        );
      },
    );
  }
}

/// 自适应分隔线。
class AdaptiveDivider extends StatelessWidget {
  const AdaptiveDivider({
    super.key,
    this.height = 0,
    this.thickness = 0.0,
    this.indent = 0.0,
    this.endIndent = 0.0,
    this.color,
  });

  final double height;
  final double thickness;
  final double indent;
  final double endIndent;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          return glass.GlassDivider(
            thickness: thickness == 0 ? 0.5 : thickness,
            indent: indent,
            endIndent: endIndent,
            color: color,
          );
        }
        return Divider(
          height: height,
          thickness: thickness,
          indent: indent,
          endIndent: endIndent,
          color: color,
        );
      },
    );
  }
}
