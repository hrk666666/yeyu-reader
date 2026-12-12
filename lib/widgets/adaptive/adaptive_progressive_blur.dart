import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

/// 模糊最强的一侧。
enum GlassBlurEdge {
  /// 靠顶部最糊，向下渐清晰（顶栏 / 头部）。
  top,

  /// 靠底部最糊，向上渐清晰（底栏 / 工具栏）。
  bottom,
}

/// 渐进式（渐变）背景模糊。
///
/// iOS 26/27 的顶栏与底栏不是「整块均匀模糊 + 硬边收口」，而是模糊强度沿
/// 边缘向外平滑衰减：靠栏一侧最糊，往内容方向逐渐变清晰，内容像「溶进」
/// 玻璃里而不是被一条线切断。这是 Signal、Apple Music 头部的典型手法。
///
/// ## 为什么不是简单的 BackdropFilter + ShaderMask
///
/// 直觉做法是先均匀模糊再拿渐变挖洞。问题是 `BackdropFilter` 捕获的
/// backdrop 不在祖先 `ShaderMask` 的图层内，遮罩挖不动它（官方组件文档
/// 明确记录了这一点）。所以本组件走两条**真正改变模糊强度**的路径：
///
/// * **Impeller 后端**（真机 Android / iOS）：直接用官方
///   [glass.ProgressiveBlur]。它在一次 backdrop 采样里用 fragment shader
///   按梯度改变高斯采样方差，是无带状伪影、单 pass 的最优解。
/// * **Skia 后端**（桌面 / Web / 截图验收环境）：官方组件在
///   `isShaderFilterSupported == false` 时会退化成均匀模糊，渐变消失。
///   这里改用多层条带兜底——把区域裁成若干水平带，每带用不同 sigma 的
///   [BackdropFilter]，sigma 按 [falloff] 曲线从强到弱单调衰减，层间
///   1px 交叠消缝，视觉上收敛到同一条渐变。
///
/// 两条路径的观感一致，切换后端不会出现「真机有渐变、桌面没有」的验收
/// 盲区。
class AdaptiveProgressiveBlur extends StatelessWidget {
  const AdaptiveProgressiveBlur({
    super.key,
    this.maxSigma = 22,
    this.falloff = 2.0,
    this.strongEdge = GlassBlurEdge.top,
    this.tint,
    this.bandCount = 10,
  });

  /// 最强一侧的模糊 sigma（逻辑像素）。0 表示完全不模糊。
  final double maxSigma;

  /// 衰减曲线指数。>1 让模糊在靠栏一侧保持强、接近另一端时才快速收敛，
  /// 观感更接近 iOS 的 header（默认 2.0，与官方 scroll edge 一致）。
  final double falloff;

  /// 模糊最强的一侧。
  final GlassBlurEdge strongEdge;

  /// 可选的同向渐变底色。半透明玻璃需要一点底色才不会「只是糊」；
  /// 同时能抹平 Skia 条带的层边界。
  final Color? tint;

  /// Skia 兜底路径的条带数。越大越平滑，代价是多次 backdrop 采样。
  final int bandCount;

  @override
  Widget build(BuildContext context) {
    if (maxSigma <= 0) return const SizedBox.shrink();

    // Impeller：官方单 pass shader，性能与画质都最好。
    if (ui.ImageFilter.isShaderFilterSupported) {
      return IgnorePointer(
        child: glass.ProgressiveBlur(
          maxSigma: maxSigma,
          falloff: falloff,
          direction: strongEdge == GlassBlurEdge.top
              ? glass.ProgressiveBlurDirection.topToBottom
              : glass.ProgressiveBlurDirection.bottomToTop,
        ),
      );
    }

    return IgnorePointer(
      child: _LayeredBackdropBlur(
        maxSigma: maxSigma,
        falloff: falloff,
        strongEdge: strongEdge,
        tint: tint,
        bandCount: bandCount,
      ),
    );
  }
}

/// Skia 后端的多层条带渐进模糊。
///
/// 每一带只在自己的高度内做 backdrop 模糊，sigma 沿 [strongEdge] 反方向
/// 单调递减；相邻带交叠 1px，避免抗锯齿在边界留下缝隙。
class _LayeredBackdropBlur extends StatelessWidget {
  const _LayeredBackdropBlur({
    required this.maxSigma,
    required this.falloff,
    required this.strongEdge,
    required this.tint,
    required this.bandCount,
  });

  final double maxSigma;
  final double falloff;
  final GlassBlurEdge strongEdge;
  final Color? tint;
  final int bandCount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        if (!h.isFinite || h <= 0) return const SizedBox.shrink();

        final bands = math.max(2, bandCount);
        final bandH = h / bands;
        final fromTop = strongEdge == GlassBlurEdge.top;

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            for (var i = 0; i < bands; i++)
              Positioned(
                left: 0,
                right: 0,
                top: fromTop ? i * bandH : null,
                bottom: fromTop ? null : i * bandH,
                // +1 让相邻带交叠一像素，消除浮点取整造成的细缝。
                height: bandH + 1,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(
                      sigmaX: _sigmaAt(i, bands),
                      sigmaY: _sigmaAt(i, bands),
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            if (tint != null)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: fromTop ? Alignment.topCenter : Alignment.bottomCenter,
                      end: fromTop ? Alignment.bottomCenter : Alignment.topCenter,
                      colors: [
                        tint!.withValues(alpha: tint!.a * 0.55),
                        tint!.withValues(alpha: 0.0),
                      ],
                      stops: const [0.0, 1.0],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// 第 [i] 带的 sigma：i=0 最靠 [strongEdge]，最强；越远越弱。
  double _sigmaAt(int i, int bands) {
    final t = i / (bands - 1); // 0 → 1
    return maxSigma * math.pow(1.0 - t, falloff).toDouble();
  }
}

/// 随滚动进度淡入的顶/底边缘模糊。
///
/// 静态的 [AdaptiveProgressiveBlur] 在「内容还没滚动」时也会糊住第一屏：
/// iOS 的 scroll-edge 模糊是**滚动之后**才出现的（`scrollEdgeEffect` 的
/// 默认行为），静止在顶部时标题必须是清晰的。这里用滚动偏移做一条 0→1
/// 的淡入曲线：偏移为 0 时完全不绘制（省一次 backdrop 采样），越过
/// [fadeDistance] 后完全显现。
class ScrollEdgeBlur extends StatelessWidget {
  const ScrollEdgeBlur({
    super.key,
    this.controller,
    this.offsetListenable,
    this.height = 44,
    this.maxSigma = 18,
    this.falloff = 2.2,
    this.strongEdge = GlassBlurEdge.top,
    this.fadeDistance = 56,
    this.alignment,
  });

  /// 滚动控制器；与 [offsetListenable] 二选一。
  final ScrollController? controller;

  /// 直接给一个偏移量来源。用于 body 模式的页面骨架——滚动体自己持有
  /// controller，骨架拿不到，只能由 NotificationListener 往上喂偏移。
  final ValueListenable<double>? offsetListenable;
  final double height;
  final double maxSigma;
  final double falloff;
  final GlassBlurEdge strongEdge;

  /// 从完全透明到完全显现所需的滚动距离（逻辑像素）。
  final double fadeDistance;

  /// 模糊带的定位方式；默认贴顶（[GlassBlurEdge.bottom] 时贴底）。
  final Alignment? alignment;

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    final source = offsetListenable ?? ctrl;
    assert(source != null, 'ScrollEdgeBlur 需要 controller 或 offsetListenable');
    return AnimatedBuilder(
      animation: source!,
      builder: (context, child) {
        final offset = offsetListenable?.value ?? (ctrl != null && ctrl.hasClients
            ? ctrl.offset
            : 0.0);
        final t = (offset / fadeDistance).clamp(0.0, 1.0);
        if (t <= 0.01) return const SizedBox.shrink();
        return Opacity(
          opacity: t,
          // 同一条带在整段淡入过程中保持不变，避免重复构建 BlurFilter。
          child: child,
        );
      },
      child: Align(
        alignment:
            alignment ??
            (strongEdge == GlassBlurEdge.top
                ? Alignment.topCenter
                : Alignment.bottomCenter),
        child: SizedBox(
          height: height,
          child: AdaptiveProgressiveBlur(
            maxSigma: maxSigma,
            falloff: falloff,
            strongEdge: strongEdge,
          ),
        ),
      ),
    );
  }
}
