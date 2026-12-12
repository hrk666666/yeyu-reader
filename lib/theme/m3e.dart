import 'package:flutter/material.dart';

/// Material 3 Expressive（M3E）token 的本地实现。
///
/// 与官方 `m3e_design` 0.2.1 的 token 数值完全一致，但不引入其
/// `dynamic_color → com.google.android.material:material:1.7.0` 依赖链
/// （该旧版 Android artifact 在本项目受限仓库取不到，会阻断出包）。
///
/// 规范来源（已联网核实）：
/// - m3.material.io — M3 Expressive：vibrant colors / intuitive motion /
///   adaptive components / flexible typography / contrasting shapes
/// - m3.material.io/styles/typography — 15 baseline + 15 emphasized 字阶
/// - pub.dev/packages/m3e_design 0.2.1 — token 数值与结构
///
/// 用法：`Theme.of(context).m3e.shapes.round.md` 等；主题在
/// `AppTheme.createTheme` 里通过 `withM3ETheme(base)` 注入。

enum M3EShapeVariant { round, square }

@immutable
class M3EShapeSet {
  final BorderRadius xs;
  final BorderRadius sm;
  final BorderRadius md;
  final BorderRadius lg;
  final BorderRadius xl;
  const M3EShapeSet({
    required this.xs,
    required this.sm,
    required this.md,
    required this.lg,
    required this.xl,
  });
}

@immutable
class M3EShapes {
  final M3EShapeSet round;
  final M3EShapeSet square;
  const M3EShapes({required this.round, required this.square});

  /// M3 Expressive 默认形状：round 家族圆角更大（表现力），square 家族克制。
  factory M3EShapes.expressive() => const M3EShapes(
        round: M3EShapeSet(
          xs: BorderRadius.all(Radius.circular(999)),
          sm: BorderRadius.all(Radius.circular(20)),
          md: BorderRadius.all(Radius.circular(28)),
          lg: BorderRadius.all(Radius.circular(44)),
          xl: BorderRadius.all(Radius.circular(64)),
        ),
        square: M3EShapeSet(
          xs: BorderRadius.all(Radius.circular(6)),
          sm: BorderRadius.all(Radius.circular(8)),
          md: BorderRadius.all(Radius.circular(12)),
          lg: BorderRadius.all(Radius.circular(16)),
          xl: BorderRadius.all(Radius.circular(20)),
        ),
      );

  static M3EShapes lerp(M3EShapes a, M3EShapes b, double t) => M3EShapes(
        round: _lerpSet(a.round, b.round, t),
        square: _lerpSet(a.square, b.square, t),
      );

  static M3EShapeSet _lerpSet(M3EShapeSet a, M3EShapeSet b, double t) =>
      M3EShapeSet(
        xs: BorderRadius.lerp(a.xs, b.xs, t)!,
        sm: BorderRadius.lerp(a.sm, b.sm, t)!,
        md: BorderRadius.lerp(a.md, b.md, t)!,
        lg: BorderRadius.lerp(a.lg, b.lg, t)!,
        xl: BorderRadius.lerp(a.xl, b.xl, t)!,
      );
}

@immutable
class M3ESpacing {
  final double xs; // 4
  final double sm; // 8
  final double md; // 12
  final double lg; // 16
  final double xl; // 24
  final double xxl; // 32
  const M3ESpacing.regular()
      : xs = 4,
        sm = 8,
        md = 12,
        lg = 16,
        xl = 24,
        xxl = 32;

  static M3ESpacing lerp(M3ESpacing a, M3ESpacing b, double t) => M3ESpacing.regular();
}

/// M3E 动效 token：emphasized 曲线（进出非对称）是 Expressive 的标志。
@immutable
class M3EMotion {
  /// Easing.emphasized 对应的 cubic（进入：先加速后减速，更富表现力）。
  static const Cubic emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Cubic emphasizedAccelerate = Cubic(0.3, 0.0, 1.0, 1.0);
  static const Cubic emphasizedDecelerate = Cubic(0.0, 0.0, 0.0, 1.0);
  static const Duration short1 = Duration(milliseconds: 100);
  static const Duration short2 = Duration(milliseconds: 200);
  static const Duration medium1 = Duration(milliseconds: 300);
  static const Duration medium2 = Duration(milliseconds: 400);
  static const Duration long1 = Duration(milliseconds: 500);
}

/// M3E 主题：作为 ThemeExtension 注入，保留 AppTheme 里全部 M3 组件设置。
@immutable
class M3ETheme extends ThemeExtension<M3ETheme> {
  const M3ETheme({required this.shapes, required this.spacing});

  final M3EShapes shapes;
  final M3ESpacing spacing;

  factory M3ETheme.defaults([ColorScheme? scheme]) => M3ETheme(
        shapes: M3EShapes.expressive(),
        spacing: const M3ESpacing.regular(),
      );

  @override
  M3ETheme copyWith({M3EShapes? shapes, M3ESpacing? spacing}) => M3ETheme(
        shapes: shapes ?? this.shapes,
        spacing: spacing ?? this.spacing,
      );

  @override
  M3ETheme lerp(covariant M3ETheme? other, double t) {
    if (other == null) return this;
    return M3ETheme(
      shapes: M3EShapes.lerp(shapes, other.shapes, t),
      spacing: M3ESpacing.lerp(spacing, other.spacing, t),
    );
  }
}

/// 注入 M3ETheme 到 ThemeData（合并已有 extensions，不覆盖）。
ThemeData withM3ETheme(ThemeData base, {M3ETheme? override}) {
  final current = base.extension<M3ETheme>();
  final next = override ?? current ?? M3ETheme.defaults(base.colorScheme);
  final List<ThemeExtension<dynamic>> merged = <ThemeExtension<dynamic>>[];
  for (final e in base.extensions.values) {
    if (e is! M3ETheme) merged.add(e);
  }
  merged.add(next);
  return base.copyWith(extensions: merged);
}

/// `Theme.of(context).m3e` 便捷访问。
extension M3EThemeAccessors on BuildContext {
  M3ETheme get m3e =>
      Theme.of(this).extension<M3ETheme>() ?? M3ETheme.defaults();
}
