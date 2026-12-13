import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../../theme/md3.dart';
import 'glass_morph.dart';

/// 液态玻璃表面。
///
/// 直接使用官方 `glass.GlassContainer`（玻璃表面 + BackdropFilter 折射 +
/// 边缘高光）。官方组件在无 shader 过滤的环境（桌面、截图验收机）会把
/// 折射层降级为平涂，这是官方实现自身的降级策略，不是本项目的取舍。
///
/// 保留全部构造参数（radius / thickness / blur / refractiveIndex / tint /
/// emission / activation / independent / physicalOptics / morph）以兼容调用方：
/// - [thickness] / [blur] / [refractiveIndex] / [tint] 映射到官方
///   `LiquidGlassSettings`；
/// - [morph] 只影响圆角解析（面板从触发源长出时的形状过渡）。
class EasyGlassSurface extends StatelessWidget {
  const EasyGlassSurface({
    super.key,
    required this.child,
    required this.radius,
    required this.thickness,
    required this.blur,
    required this.refractiveIndex,
    required this.tint,
    required this.emission,
    required this.activation,
    this.independent = false,
    this.physicalOptics = false,
    this.morph,
  });

  final Widget child;
  final double radius;
  final double thickness;
  final double blur;
  final double refractiveIndex;
  final Color tint;
  final double emission;
  final double activation;
  final bool independent;
  final bool physicalOptics;

  /// Resolves the material from the originating control to the overlay. Only
  /// the lens is rebuilt per frame; the assembled content keeps its identity.
  final WenkuGlassMorph? morph;

  @override
  Widget build(BuildContext context) {
    final morph = this.morph;
    final resolvedRadius = morph == null
        ? radius
        : morph.resolve(morph.radius, radius);
    // 官方玻璃设置：厚度 / 模糊 / 折射率 / 饱和度都交给官方材质，
    // tint 作为玻璃染色（SwiftUI `.tint(...)` 的对应物）。
    final settings = glass.LiquidGlassSettings(
      thickness: thickness,
      blur: blur <= 0 ? 5 : blur,
      frost: 0.35,
      refractiveIndex: refractiveIndex,
      saturation: 1.2,
      glassColor: tint,
    );
    return glass.GlassContainer(
      margin: EdgeInsets.zero,
      padding: EdgeInsets.zero,
      shape: glass.LiquidRoundedSuperellipse(
        borderRadius: resolvedRadius,
      ),
      settings: settings,
      useOwnLayer: true,
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// 官方 MD3 用 `surfaceContainer` 分层，不绘制滚动边缘 backdrop blur。
/// 保留构造签名（blur / plateau / fromBottom）以兼容调用方，仅透传 child。
class EasyScrollEdge extends StatelessWidget {
  const EasyScrollEdge({
    super.key,
    required this.child,
    required this.blur,
    required this.plateau,
    required this.fromBottom,
  });

  final Widget child;
  final double blur;
  final double plateau;
  final bool fromBottom;

  @override
  Widget build(BuildContext context) => child;
}
