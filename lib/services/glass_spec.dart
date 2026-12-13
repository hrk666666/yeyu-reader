import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../theme/glass_theme.dart';
import 'glass_breakpoints.dart';

/// 全项目唯一参数配置点（R6）。
///
/// 迁移前圆角/间距/tint/材质三档散落在各个 Adaptive 组件里
/// （`GlassMetrics` 与 `Md3Dimens` 各写一套），想「调一个参数适配多设备」
/// 不可能——因为没有一个地方能一次改完。这里把**所有**玻璃观感参数收拢成
/// 一个不可变对象，页面只允许读 [GlassSpec.of]，不允许再写
/// `GlassThemeData` / `GlassQuality` / 圆角字面量（门禁 4）。
///
/// 三条硬规则：
/// 1. **材质全局唯一**：[material] 固定 `ios27`，不允许某页自己换 `classic`。
/// 2. **内容层固定 solid**：[cardSurface] 只能是 `GlassSurfaceStyle.solid`；
///    正文/书卡/列表项一律纯色，这是 HIG 的 "Don't use Liquid Glass in the
///    content layer"。
/// 3. **染色克制**：[emphasisBudget] = 1，一屏只允许 1 个染色重点，
///    超出即视为不合格（评审时数染色元素）。
///
/// 注意：参数层只解决间距/圆角/列数这类「同一结构内的尺度」问题。
/// Duo 竖条、iPad 分栏、桌面双栏是**结构差异**，走
/// `GlassBreakpoints` 与 `布局重构卡 M1–M3`，不能指望改这里自动生效。
@immutable
class GlassSpec {
  const GlassSpec({
    required this.material,
    required this.quality,
    required this.chromeRadius,
    required this.cardRadius,
    required this.innerRadius,
    required this.pagePadding,
    required this.groupGap,
    required this.rowHeight,
    required this.sidebarWidth,
    required this.accessoryHeight,
    required this.contentMaxWidth,
    required this.gridColumns,
    required this.tint,
    required this.accentTint,
    required this.reduceMotion,
  });

  /// 材质预设：全局唯一，iOS 27 光学。
  final GlassThemeData material;

  /// 按设备能力降级：premium / standard / minimal。
  final GlassQuality quality;

  /// 顶栏/底栏圆角（胶囊以高度取半，这里是浮层用的值）。
  final double chromeRadius;

  /// 内容卡圆角（iOS 26 分组列表 26pt 连续圆角）。
  final double cardRadius;

  /// 行内小控件圆角。
  final double innerRadius;

  /// 页面左右边距。
  final double pagePadding;

  /// 分组之间的垂直间距。
  final double groupGap;

  /// 标准行高。
  final double rowHeight;

  /// 桌面/iPad 侧栏宽度。
  final double sidebarWidth;

  /// tab 栏上方 accessory（继续阅读 / MiniPlayer）高度。
  final double accessoryHeight;

  /// 单栏内容最大宽度：手机上 840，平板上夹到 700 的可读列，桌面铺满。
  final double contentMaxWidth;

  /// 网格列数（首页/书架）。按宽度取档，不写死在页面里。
  final int gridColumns;

  /// 全 App 主色（跟随 Material 主题）。
  final Color? tint;

  /// 强调色：只给「每页唯一主操作」用。
  final Color? accentTint;

  /// Reduce Motion / Reduce Transparency 时降级，避免前庭不适。
  final bool reduceMotion;

  /// 内容层卡片固定 solid —— 不是可选项。
  GlassSurfaceStyle get cardSurface => GlassSurfaceStyle.solid;

  /// 一屏染色预算。
  int get emphasisBudget => 1;

  /// 玻璃与相邻元素之间的最小呼吸缝（玻璃 ↔ 文字 / 分段控件 / 卡片）。
  ///
  /// 玻璃有外扩的高光与折射边缘，**几何上留 4pt 看起来就像贴住了**。
  /// 苹果的栏与内容之间习惯留 8–12pt，这里统一取 12，窄屏（Duo 外屏）
  /// 也不打折——宁可少放一行内容，也不要让玻璃压着别的元素。
  static const double glassGap = 12;

  /// 底栏留白：玻璃底栏胶囊高度 + 安全区 + 一点呼吸。
  double get bottomClearance => GlassMetrics.tabBarHeight + 42;

  /// 按当前窗口派生一份 spec。这是「同一套代码适配四端」的唯一入口。
  factory GlassSpec.of(BuildContext context) {
    final width = GlassBreakpoints.widthOf(context);
    final scheme = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final (columns, maxWidth) = switch (width) {
      < GlassBreakpoints.compactMax => (3, 840.0),
      < 760 => (4, 760.0),
      < GlassBreakpoints.regularMax => (5, 720.0),
      _ => (6, double.infinity),
    };

    return GlassSpec(
      material: const GlassThemeData.ios27(),
      quality: reduceMotion ? GlassQuality.minimal : GlassQuality.premium,
      chromeRadius: 22,
      cardRadius: GlassMetrics.cardRadius,
      innerRadius: GlassMetrics.innerRadius,
      pagePadding: GlassMetrics.pagePadding,
      groupGap: GlassMetrics.groupGap,
      rowHeight: GlassMetrics.rowHeight,
      sidebarWidth: GlassBreakpoints.sidebarWidth,
      accessoryHeight: 56,
      contentMaxWidth: maxWidth,
      gridColumns: columns,
      tint: scheme.primary,
      accentTint: scheme.primary,
      reduceMotion: reduceMotion,
    );
  }
}
