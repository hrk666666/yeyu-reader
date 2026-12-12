import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../services/ui_style.dart';

/// 裸元素（自绘 Container / DecoratedBox / 渐变卡片）的玻璃化包装器。
///
/// 这是适配层对「没有使用任何官方控件的自绘表面」的补完：把原本用
/// `Container(decoration: BoxDecoration(color:..., borderRadius:...))`
/// 手绘的卡片、标签、胶囊、面板，在玻璃风格下改用官方玻璃 API 呈现。
///
/// 严格遵循官方 Skill 规范：
/// - Rule 1（玻璃是托盘不是包装）：[kind] 区分场景——悬浮/导航层用真实
///   折射玻璃；列表内卡片/标签用 [SurfaceKind.solid] 零 shader 表面。
/// - Rule 2（禁止折射玻璃嵌套）：solid 分支用 `GlassContainer.card` 的
///   `solid` 表面，本身不含玻璃层，可安全放进任何玻璃容器。
/// - Rule 3（单一公开 import / 不直接用 LiquidGlass）：只用公开的
///   [glass.GlassContainer] 与 [glass.GlassContainer.card]，绝不实例化内部
///   LiquidGlass。
///
/// MD3 分支逐字还原原始 BoxDecoration，业务外观零变化。
enum SurfaceKind {
  /// 悬浮在内容之上的卡片/面板/胶囊：真实折射玻璃。
  floating,

  /// 列表内的卡片、标签、chip：扁平不透明 solid 表面（零 shader）。
  solid,

  /// 纯色标记点/角标（无圆角需求）：solid 表面，保留原始颜色语义。
  solidTint,
}

class AdaptiveSurface extends StatelessWidget {
  const AdaptiveSurface({
    super.key,
    required this.child,
    this.kind = SurfaceKind.solid,
    this.color,
    this.borderRadius = 12,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.border,
  });

  final Widget child;
  final SurfaceKind kind;
  final Color? color;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          final shape = glass.LiquidRoundedSuperellipse(
            borderRadius: borderRadius,
          );
          switch (kind) {
            case SurfaceKind.floating:
              return glass.GlassContainer(
                child: child,
                width: width,
                height: height,
                padding: padding,
                margin: margin,
                shape: shape,
                color: color,
              );
            case SurfaceKind.solid:
            case SurfaceKind.solidTint:
              return glass.GlassContainer.card(
                child: child,
                width: width,
                height: height,
                padding: padding,
                margin: margin,
                shape: shape,
                color: color,
                surfaceStyle: glass.GlassSurfaceStyle.solid,
              );
          }
        }
        // MD3：逐字还原原始自绘表面。
        return Container(
          child: child,
          width: width,
          height: height,
          padding: padding,
          margin: margin,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(borderRadius),
            border: border,
          ),
        );
      },
    );
  }
}

/// 渐变表面的玻璃化：保留底层渐变作为背景（品牌/氛围），在其上叠加玻璃
/// 折射层。用于首页 hero、详情页顶部等自绘渐变卡片——规范允许背景保留
/// 壁纸/渐变，玻璃只作为前景托盘，因此这里用 [glass.GlassContainer] 承载
/// child，渐变通过 [background] 参数垫在玻璃下方，不会被折射成糊状。
class AdaptiveGradientSurface extends StatelessWidget {
  const AdaptiveGradientSurface({
    super.key,
    required this.child,
    required this.background,
    this.borderRadius = 16,
    this.padding,
    this.margin,
    this.width,
    this.height,
  });

  final Widget child;
  /// MD3 下的原始渐变 decoration（玻璃风格下垫在玻璃层下方）。
  final Decoration background;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          return Container(
            width: width,
            height: height,
            margin: margin,
            decoration: background,
            child: glass.GlassContainer(
              child: child,
              padding: padding,
              shape: glass.LiquidRoundedSuperellipse(
                borderRadius: borderRadius,
              ),
              color: const Color(0x14FFFFFF),
            ),
          );
        }
        return Container(
          child: child,
          width: width,
          height: height,
          padding: padding,
          margin: margin,
          decoration: background,
        );
      },
    );
  }
}
