import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../services/ui_style.dart';
import '../../theme/glass_theme.dart';

/// 业务控件的风格自适应版本（第二批）。
///
/// 全部签名是原 Material 控件与官方 liquid_glass 控件的字段并集：
/// MD3 分支逐字透传，玻璃分支映射到官方 Glass* 控件。
/// 遵循官方 5 条黄金规则：
///  - Rule 1 玻璃只用于导航/控制层；列表/表单内的卡片、输入、按钮一律
///    `surfaceStyle: GlassSurfaceStyle.solid`（零 shader 开销的原生实心表面）。
///  - Rule 2 禁止折射玻璃嵌套折射玻璃：solid 表面内的 Switch/Slider 的玻璃
///    是瞬态的，安全；其余交互控件在 solid 卡片内自动继承 solid。
///  - Rule 3 只用公开导入。
///  - Rule 4 不用已删除的 GlassBottomBar。
///  - Rule 5 质量分级由 wrap 统一处理。

/// 自适应按钮。统一 Elevated / Filled / Outlined / Text 四种 Material 按钮。
///
/// [variant] 决定 MD3 分支返回哪种官方按钮；玻璃分支统一用
/// [glass.GlassButton.custom]（官方替换表：ElevatedButton/CupertinoButton →
/// GlassButton）。onPressed 映射到 GlassButton 的 onTap（规范：GlassButton
/// 用 onTap，不是 onPressed）。
enum AdaptiveButtonVariant { elevated, filled, outlined, text }

class AdaptiveButton extends StatelessWidget {
  const AdaptiveButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.variant = AdaptiveButtonVariant.elevated,
    this.style,
    this.autofocus = false,
    this.semanticLabel,
  });

  const AdaptiveButton.text({
    super.key,
    required this.child,
    required this.onPressed,
    this.style,
    this.autofocus = false,
    this.semanticLabel,
  }) : variant = AdaptiveButtonVariant.text;

  const AdaptiveButton.filled({
    super.key,
    required this.child,
    required this.onPressed,
    this.style,
    this.autofocus = false,
    this.semanticLabel,
  }) : variant = AdaptiveButtonVariant.filled;

  const AdaptiveButton.outlined({
    super.key,
    required this.child,
    required this.onPressed,
    this.style,
    this.autofocus = false,
    this.semanticLabel,
  }) : variant = AdaptiveButtonVariant.outlined;

  const AdaptiveButton.elevated({
    super.key,
    required this.child,
    required this.onPressed,
    this.style,
    this.autofocus = false,
    this.semanticLabel,
  }) : variant = AdaptiveButtonVariant.elevated;

  /// 对齐 TextButton.icon / FilledButton.icon / OutlinedButton.icon。
  AdaptiveButton.icon({
    super.key,
    required Widget icon,
    required Widget label,
    required this.onPressed,
    this.variant = AdaptiveButtonVariant.text,
    this.style,
    this.autofocus = false,
    this.semanticLabel,
  })  : child = Row(
          mainAxisSize: MainAxisSize.min,
          children: [icon, const SizedBox(width: 8), label],
        );

  /// 对齐 FilledButton.tonal（Material 用 child，不是 label）。
  AdaptiveButton.tonal({
    super.key,
    required this.child,
    required this.onPressed,
    this.style,
    this.autofocus = false,
    this.semanticLabel,
  }) : variant = AdaptiveButtonVariant.filled;

  final Widget child;
  final VoidCallback? onPressed;
  final AdaptiveButtonVariant variant;
  final ButtonStyle? style;
  final bool autofocus;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, isy, _) {
        if (isy.isGlass) {
          // 不把裸 child 交给 GlassButton.custom：它给自定义 child 的
          // DefaultTextStyle 是调试用的占位样式（大号红字 + 波浪下划线），
          // 于是「选择」「全部」这类文字按钮在屏上是红字。这里按 iOS 的
          // 两种按钮形态自绘：文字按钮 = 蓝字无底，其余 = 灰底胶囊。
          final scheme = Theme.of(context).colorScheme;
          final isText = variant == AdaptiveButtonVariant.text;
          final fg = onPressed == null
              ? scheme.onSurfaceVariant.withValues(alpha: 0.4)
              : (isText || variant == AdaptiveButtonVariant.outlined
                    ? scheme.primary
                    : scheme.onSurface);
          return Semantics(
            button: true,
            label: semanticLabel,
            child: Material(
              color: isText ? Colors.transparent : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isText ? 8 : 16,
                    vertical: isText ? 6 : 10,
                  ),
                  child: DefaultTextStyle.merge(
                    style: GlassType.callout.copyWith(
                      fontWeight: FontWeight.w600,
                      color: fg,
                      decoration: TextDecoration.none,
                    ),
                    child: IconTheme.merge(
                      data: IconThemeData(size: 18, color: fg),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        switch (variant) {
          case AdaptiveButtonVariant.filled:
            return FilledButton(
              onPressed: onPressed,
              style: style,
              autofocus: autofocus,
              child: child,
            );
          case AdaptiveButtonVariant.outlined:
            return OutlinedButton(
              onPressed: onPressed,
              style: style,
              autofocus: autofocus,
              child: child,
            );
          case AdaptiveButtonVariant.text:
            return TextButton(
              onPressed: onPressed,
              style: style,
              autofocus: autofocus,
              child: child,
            );
          case AdaptiveButtonVariant.elevated:
            return ElevatedButton(
              onPressed: onPressed,
              style: style,
              autofocus: autofocus,
              child: child,
            );
        }
      },
    );
  }
}

/// 自适应列表行。MD3→ListTile；Glass→GlassListTile（无内部玻璃层，
/// 可安全放进 solid 分组卡片，符合 Rule 2）。
class AdaptiveListTile extends StatelessWidget {
  const AdaptiveListTile({
    super.key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.contentPadding,
    this.dense = false,
    this.selected = false,
    this.enabled = true,
    this.selectedTileColor,
    this.shape,
    this.minTileHeight,
    this.minLeadingWidth,
    this.horizontalTitleGap,
    this.titleAlignment,
    this.selectedColor,
    this.textColor,
    this.minVerticalPadding,
    this.visualDensity,
  });

  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry? contentPadding;
  final bool dense;
  final bool selected;
  final bool enabled;
  final Color? selectedTileColor;
  final ShapeBorder? shape;
  final double? minTileHeight;
  final double? minLeadingWidth;
  final double? horizontalTitleGap;
  final ListTileTitleAlignment? titleAlignment;
  final Color? selectedColor;
  final Color? textColor;
  final double? minVerticalPadding;
  final VisualDensity? visualDensity;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          return glass.GlassListTile(
            leading: leading,
            title: title ?? const SizedBox.shrink(),
            subtitle: subtitle,
            trailing: trailing,
            onTap: onTap,
            onLongPress: onLongPress,
            contentPadding: contentPadding ??
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          );
        }
        return ListTile(
          leading: leading,
          title: title,
          subtitle: subtitle,
          trailing: trailing,
          onTap: onTap,
          onLongPress: onLongPress,
          contentPadding: contentPadding,
          dense: dense,
          selected: selected,
          enabled: enabled,
          selectedTileColor: selectedTileColor,
          shape: shape,
          minTileHeight: minTileHeight,
          minLeadingWidth: minLeadingWidth,
          horizontalTitleGap: horizontalTitleGap,
          titleAlignment: titleAlignment,
          selectedColor: selectedColor,
          textColor: textColor,
          minVerticalPadding: minVerticalPadding,
          visualDensity: visualDensity,
        );
      },
    );
  }
}

/// 自适应文本输入框。MD3→TextField；Glass→GlassTextField（solid 实心输入井，
/// 符合 Rule 1 列表内输入用 solid）。
class AdaptiveTextField extends StatelessWidget {
  const AdaptiveTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.decoration,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.style,
    this.autocorrect = true,
    this.maxLines = 1,
    this.obscureText = false,
    this.enableSuggestions = true,
    this.inputFormatters,
    this.autofocus = false,
    this.onTap,
    this.onTapAlwaysCalled = false,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final InputDecoration? decoration;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextStyle? style;
  final bool autocorrect;
  final int maxLines;
  final bool obscureText;
  final bool enableSuggestions;
  final List<TextInputFormatter>? inputFormatters;
  final bool autofocus;
  final GestureTapCallback? onTap;
  final bool onTapAlwaysCalled;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, uiStyle, _) {
        if (uiStyle.isGlass) {
          final deco = decoration;
          return glass.GlassTextField(
            controller: controller,
            focusNode: focusNode,
            placeholder: deco?.hintText,
            prefixIcon: deco?.prefixIcon,
            suffixIcon: deco?.suffixIcon,
            obscureText: obscureText,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            maxLines: maxLines,
            maxLength: maxLength,
            enabled: enabled,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            inputFormatters: inputFormatters,
            autocorrect: autocorrect,
            enableSuggestions: enableSuggestions,
            autofocus: autofocus,
            textStyle: style,
            surfaceStyle: glass.GlassSurfaceStyle.solid,
          );
        }
        return TextField(
          controller: controller,
          focusNode: focusNode,
          decoration: decoration,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          enabled: enabled,
          maxLength: maxLength,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          style: style,
          autocorrect: autocorrect,
          maxLines: maxLines,
          obscureText: obscureText,
          enableSuggestions: enableSuggestions,
          inputFormatters: inputFormatters,
          autofocus: autofocus,
          onTap: onTap,
          onTapAlwaysCalled: onTapAlwaysCalled,
        );
      },
    );
  }
}

/// 自适应筛选胶囊。MD3→FilterChip；Glass→GlassToggle.button（官方替换表
/// FilterChip/ToggleButton → GlassToggle.button，label 是 String）。
class AdaptiveFilterChip extends StatelessWidget {
  const AdaptiveFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.showCheckmark = true,
    this.avatar,
    this.backgroundColor,
    this.selectedColor,
    this.side,
    this.labelStyle,
    this.visualDensity,
    this.materialTapTargetSize,
  });

  final Widget label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final bool showCheckmark;
  final Widget? avatar;
  final Color? backgroundColor;
  final Color? selectedColor;
  final BorderSide? side;
  final TextStyle? labelStyle;
  final VisualDensity? visualDensity;
  final MaterialTapTargetSize? materialTapTargetSize;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        final String? text = label is Text ? (label as Text).data : null;
        if (style.isGlass) {
          return glass.GlassToggle.button(
            value: selected,
            onChanged: onSelected,
            label: text,
            icon: avatar,
            child: text == null ? label : null,
            activeColor: selectedColor,
            semanticLabel: text,
            surfaceStyle: glass.GlassSurfaceStyle.solid,
          );
        }
        return FilterChip(
          label: label,
          selected: selected,
          onSelected: onSelected,
          showCheckmark: showCheckmark,
          avatar: avatar,
          backgroundColor: backgroundColor,
          selectedColor: selectedColor,
          side: side,
          labelStyle: labelStyle,
          visualDensity: visualDensity,
          materialTapTargetSize: materialTapTargetSize,
        );
      },
    );
  }
}

/// 自适应角标。MD3→Badge；Glass→GlassBadge（solid，列表内零 shader）。
class AdaptiveBadge extends StatelessWidget {
  const AdaptiveBadge({
    super.key,
    this.label,
    this.child,
    this.backgroundColor,
    this.textColor,
    this.isLabelVisible = true,
  });

  final Widget? label;
  final Widget? child;
  final Color? backgroundColor;
  final Color? textColor;
  final bool isLabelVisible;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          int? count;
          if (label is Text) {
            count = int.tryParse((label as Text).data ?? '');
          }
          // 非数字的 label（版本号、状态词）不是角标计数：交给 GlassBadge
          // 会被当成 count 丢掉（`showZero: false`），屏上只剩一个空位。
          // 这类直接做成灰色小标签。
          if (child == null && label != null && count == null) {
            final scheme = Theme.of(context).colorScheme;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
              decoration: BoxDecoration(
                color: backgroundColor ?? scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(6),
              ),
              child: DefaultTextStyle.merge(
                style: GlassType.caption.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: textColor ?? scheme.onSurfaceVariant,
                  decoration: TextDecoration.none,
                ),
                child: label!,
              ),
            );
          }
          return glass.GlassBadge(
            count: count ?? 0,
            child: child ?? const SizedBox.shrink(),
            backgroundColor: backgroundColor,
            textColor: textColor,
            showZero: false,
            surfaceStyle: glass.GlassSurfaceStyle.solid,
          );
        }
        return Badge(
          label: label,
          backgroundColor: backgroundColor,
          textColor: textColor,
          isLabelVisible: isLabelVisible,
          child: child,
        );
      },
    );
  }
}

/// 自适应折叠分组。MD3→ExpansionTile；Glass→GlassDisclosureGroup（solid）。
class AdaptiveExpansionTile extends StatelessWidget {
  const AdaptiveExpansionTile({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.leading,
    this.tilePadding,
    this.childrenPadding,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
  });

  final Widget title;
  final List<Widget> children;
  final Widget? subtitle;
  final Widget? leading;
  final EdgeInsetsGeometry? tilePadding;
  final EdgeInsetsGeometry? childrenPadding;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          return glass.GlassDisclosureGroup.standalone(
            title: title,
            subtitle: subtitle,
            leading: leading,
            children: children,
            contentPadding: tilePadding as EdgeInsets? ??
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            childrenPadding: childrenPadding,
            initiallyExpanded: initiallyExpanded,
            onExpansionChanged: onExpansionChanged,
            surfaceStyle: glass.GlassSurfaceStyle.solid,
          );
        }
        return ExpansionTile(
          title: title,
          subtitle: subtitle,
          leading: leading,
          children: children,
          tilePadding: tilePadding,
          childrenPadding: childrenPadding,
          initiallyExpanded: initiallyExpanded,
          onExpansionChanged: onExpansionChanged,
        );
      },
    );
  }
}

/// 风格自适应搜索框。
///
/// MD3 分支：官方 Material 3 [SearchBar]，params 逐字透传。
/// 玻璃分支：官方 `glass.GlassSearchBar`（Rule 1 映射表指定控件）。搜索框属于
/// 页面顶部控制层、不在滚动列表内，故不传 surfaceStyle，用默认玻璃折射。
/// GlassSearchBar 内置 clear（输入非空自动出现）与 cancel 按钮，玻璃分支用
/// 官方 cancel 替代业务层自定义的「收起搜索」trailing 图标。
class AdaptiveSearchBar extends StatelessWidget {
  const AdaptiveSearchBar({
    super.key,
    this.controller,
    this.focusNode,
    required this.hintText,
    this.leading,
    this.trailing,
    this.onChanged,
    this.onSubmitted,
    this.onCancel,
    this.autofocus = false,
    this.textInputAction,
    this.constraints,
    this.height,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hintText;
  final Widget? leading;
  final List<Widget>? trailing;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onCancel;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final BoxConstraints? constraints;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, uiStyle, _) {
        if (uiStyle.isGlass) {
          return SizedBox(
            height: height,
            child: glass.GlassSearchBar(
              key: key,
              controller: controller,
              focusNode: focusNode,
              placeholder: hintText,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              // 玻璃分支不自动聚焦：autofocus 会在 Linux 软件渲染下产生非规范的
              // 亮蓝 focus 光圈，且真机 iOS 搜索页由用户点击后才聚焦更自然。
              autofocus: false,
              // GlassSearchBar 不暴露 textInputAction；玻璃分支走默认回车提交。
              showsCancelButton: onCancel != null,
              onCancel: onCancel,
            ),
          );
        }
        return SearchBar(
          key: key,
          controller: controller,
          focusNode: focusNode,
          hintText: hintText,
          leading: leading,
          trailing: trailing,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          autoFocus: autofocus, // MD3 SearchBar 拼写为 autoFocus
          textInputAction: textInputAction,
          constraints: constraints,
        );
      },
    );
  }
}
