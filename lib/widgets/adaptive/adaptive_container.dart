import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../services/ui_style.dart';

/// 自绘 [Container] 的玻璃化包装器，参数与官方 Container **完全一致**。
///
/// 业务文件只需把 `Container(` 改成 `AdaptiveContainer(`，所有参数原样保留：
/// - MD3：逐字构造官方 Container，外观零变化。
/// - Glass：若 [decoration] 是带颜色/圆角的 [BoxDecoration]，改用官方
///   `GlassContainer.card`（solid 表面，遵守 Skill Rule 1 内容层用 solid、
///   Rule 3 只用公开 API）；渐变/图片等背景保留在底层，玻璃卡片叠其上。
///
/// 这样"没有使用任何官方控件的自绘色块"也纳入了官方玻璃体系。
class AdaptiveContainer extends StatelessWidget {
  const AdaptiveContainer({
    super.key,
    this.alignment,
    this.padding,
    this.color,
    this.decoration,
    this.foregroundDecoration,
    this.width,
    this.height,
    this.constraints,
    this.margin,
    this.transform,
    this.transformAlignment,
    this.child,
    this.clipBehavior = Clip.none,
  }) : assert(color == null || decoration == null,
            'Cannot provide both a color and a decoration');

  final AlignmentGeometry? alignment;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Decoration? decoration;
  final Decoration? foregroundDecoration;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry? margin;
  final Matrix4? transform;
  final AlignmentGeometry? transformAlignment;
  final Widget? child;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (!style.isGlass) {
          return Container(
            alignment: alignment,
            padding: padding,
            color: color,
            decoration: decoration,
            foregroundDecoration: foregroundDecoration,
            width: width,
            height: height,
            constraints: constraints,
            margin: margin,
            transform: transform,
            transformAlignment: transformAlignment,
            child: child,
            clipBehavior: clipBehavior,
          );
        }

        // Glass：把 BoxDecoration 的纯色+圆角转成官方玻璃卡片表面。
        final BoxDecoration? box =
            decoration is BoxDecoration ? decoration as BoxDecoration : null;
        final Color? surfaceColor = box?.color ?? color;
        final BorderRadiusGeometry? radius = box?.borderRadius;
        final bool hasRefractiveSurface =
            surfaceColor != null || radius != null || box?.border != null;

        Widget? inner = child;
        Decoration? remainingDeco = decoration;
        if (hasRefractiveSurface && box != null) {
          final double r = _resolveRadius(radius);
          inner = glass.GlassContainer.card(
            width: width,
            height: height,
            padding: padding ?? EdgeInsets.zero,
            shape: glass.LiquidRoundedSuperellipse(borderRadius: r < 1 ? 1 : r),
            color: surfaceColor,
            surfaceStyle: glass.GlassSurfaceStyle.solid,
            child: child ?? const SizedBox.shrink(),
          );
          // 去掉已被玻璃卡片接管的字段，保留渐变/阴影/图片等背景。
          final BoxDecoration stripped = box.copyWith(
            color: null,
            borderRadius: null,
            border: null,
          );
          if (stripped.color == null &&
              stripped.image == null &&
              stripped.gradient == null &&
              stripped.boxShadow == null &&
              stripped.backgroundBlendMode == null &&
              stripped.shape == BoxShape.rectangle &&
              stripped.border == null) {
            remainingDeco = null;
          } else {
            remainingDeco = stripped;
          }
        } else if (hasRefractiveSurface && color != null) {
          inner = glass.GlassContainer.card(
            width: width,
            height: height,
            padding: padding ?? EdgeInsets.zero,
            color: color,
            surfaceStyle: glass.GlassSurfaceStyle.solid,
            child: child ?? const SizedBox.shrink(),
          );
        }

        // Container 断言：clipBehavior != Clip.none 时 decoration 不能为 null。
        // 玻璃卡片已接管圆角裁剪，但调用方（如封面）仍传 antiAlias，剥离后
        // remainingDeco 变 null，必须补一个空 BoxDecoration 让裁剪合法。
        final Decoration? effectiveDeco = remainingDeco ??
            (clipBehavior != Clip.none ? const BoxDecoration() : null);
        return Container(
          alignment: alignment,
          padding: hasRefractiveSurface ? null : padding,
          decoration: effectiveDeco,
          foregroundDecoration: foregroundDecoration,
          constraints: constraints,
          margin: margin,
          transform: transform,
          transformAlignment: transformAlignment,
          child: inner,
          clipBehavior: clipBehavior,
        );
      },
    );
  }

  static double _resolveRadius(BorderRadiusGeometry? radius) {
    if (radius == null) return 12;
    final r = radius.resolve(TextDirection.ltr);
    final tl = r.topLeft.x;
    final tr = r.topRight.x;
    final bl = r.bottomLeft.x;
    final br = r.bottomRight.x;
    return [tl, tr, bl, br].reduce((a, b) => a > b ? a : b);
  }
}

/// 自绘 [DecoratedBox] 的玻璃化包装器，参数对齐官方 DecoratedBox。
class AdaptiveDecoratedBox extends StatelessWidget {
  const AdaptiveDecoratedBox({
    super.key,
    required this.decoration,
    this.position = DecorationPosition.background,
    this.child,
  });

  final Decoration decoration;
  final DecorationPosition position;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (!style.isGlass || decoration is! BoxDecoration) {
          return DecoratedBox(
            decoration: decoration,
            position: position,
            child: child,
          );
        }
        final box = decoration as BoxDecoration;
        final double r = AdaptiveContainer._resolveRadius(box.borderRadius);
        final bool hasSurface =
            box.color != null || box.borderRadius != null || box.border != null;
        if (!hasSurface) {
          return DecoratedBox(
            decoration: decoration,
            position: position,
            child: child,
          );
        }
        return glass.GlassContainer.card(
          width: null,
          padding: EdgeInsets.zero,
          shape: glass.LiquidRoundedSuperellipse(
            borderRadius: r < 1 ? 1 : r,
          ),
          color: box.color,
          surfaceStyle: glass.GlassSurfaceStyle.solid,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
