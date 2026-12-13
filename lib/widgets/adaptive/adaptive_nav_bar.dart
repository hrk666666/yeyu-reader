import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../services/glass_breakpoints.dart';
import '../../services/glass_spec.dart';
import '../../services/ui_style.dart';
import '../shell/glass_nav_rail.dart';
import '../shell/shell_continue_accessory.dart';
import '../shell_dock.dart';

/// 壳层底部导航的风格 + 端形态自适应版本（R1 / R10）。
///
/// 三档形态，全部由 [GlassBreakpoints] 决定，页面不需要知道自己在哪端：
///
/// | 端 | 判定 | 形态 |
/// |---|---|---|
/// | iPhone 紧凑 | `< 600` | `GlassTabBar.minimizable`：滚动收起成当前项胶囊 |
/// | iPhone Duo | 壳内部自动 | 同上（壳把标签栏搬进 48pt 竖条） |
/// | Duo 展开 / iPad / 桌面 | 宽且不矮 | 不在底栏：改由 [GlassNavRail] 侧栏承载（见 `main.dart`），搜索是侧栏第一项 |
/// | iPhone 横屏 | 宽但矮 | 仍走 `minimizable`（它是手机，不是平板） |
///
/// 三档都挂同一块 **tab 栏上方 accessory**（[ShellContinueAccessory]），
/// 这就是苹果 `tabViewBottomAccessory` 的语义：正常态显示在标签栏**上方**，
/// 标签栏收起时变 inline 紧凑条。
///
/// MD3 风格完全不进这里：仍走 [ShellDock]，行为逐字不变。
class AdaptiveNavBar extends StatelessWidget {
  const AdaptiveNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.overVideo,
    required this.staticMaterial,
    this.showDrama = true,
    this.minimizeController,
    this.onSearch,
    this.onCategory,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool showDrama;
  final bool overVideo;
  final bool staticMaterial;

  /// 滚动收起控制器。由壳注入（壳同时把 body 的 [ScrollNotification]
  /// 转发给 `handleNotification`），页面不用各自接。
  final glass.GlassTabBarMinimizeController? minimizeController;

  /// 搜索入口。宽屏走侧栏；竖栏姿态挂到标签栏 trailing 槽位。
  final VoidCallback? onSearch;

  /// 分类入口。竖栏姿态挂到标签栏 extra 槽位（底部组）。
  final VoidCallback? onCategory;

  /// glass.tab 顺序与 ShellDock._items 一致；短剧在内部下标 1。
  static const _items = [
    (Icons.home_outlined, Icons.home, '首页'),
    (Icons.play_circle_outline, Icons.play_circle, '短剧'),
    (Icons.menu_book_outlined, Icons.menu_book, '书架'),
    (Icons.watch_outlined, Icons.watch, '手环'),
    (Icons.person_outline, Icons.person, '我的'),
  ];
  static const _dramaSlot = 1;

  /// 侧栏用的同一份数据（图标 + 文案），保证底栏与侧栏语义一致。
  static List<GlassNavRailItem> railItems({bool showDrama = true}) => [
    for (var i = 0; i < _items.length; i++)
      if (showDrama || i != _dramaSlot)
        GlassNavRailItem(
          icon: _items[i].$1,
          activeIcon: _items[i].$2,
          label: _items[i].$3,
        ),
  ];

  int _dockIndex(int internal) {
    if (showDrama) return internal;
    if (internal <= 0) return 0;
    return internal - 1;
  }

  int _internalIndex(int dock) {
    if (showDrama) return dock;
    return dock >= 1 ? dock + 1 : 0;
  }

  List<glass.GlassTab> _tabs() {
    final visible = [
      for (var i = 0; i < _items.length; i++)
        if (showDrama || i != _dramaSlot) _items[i],
    ];
    return [
      for (final item in visible)
        glass.GlassTab(
          icon: Icon(item.$1),
          activeIcon: Icon(item.$2),
          label: item.$3,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (!style.isGlass) {
          return ShellDock(
            selectedIndex: selectedIndex,
            onSelected: onSelected,
            showDrama: showDrama,
            overVideo: overVideo,
            staticMaterial: staticMaterial,
          );
        }
        // 桌面画布：底栏让位给侧栏，这里不占高度（main.dart 用 Row 摆侧栏）。
        if (GlassBreakpoints.usesSideRail(context)) {
          return const SizedBox.shrink();
        }

        // 尺度参数只允许有一个来源：accessory 高度等一律取自 GlassSpec，
        // 调档位时不用逐页翻。
        final spec = GlassSpec.of(context);

        // 官方默认 iOS 27 选中态：原生镜头折射 pill + 果冻弹簧 + 原生 indicator 光学。
        // Linux/软件渲染下 label 曾被附加黄绿色下划线（TextDecoration），
        // 用官方 per-state label style 只覆盖 decoration，保留官方按 iconColor
        // 解析的选中/未选中文字色（不传 textStyle，避免丢掉 base 的 color）。
        const cleanLabel = TextStyle(
          decoration: TextDecoration.none,
          decorationColor: Colors.transparent,
        );

        // 竖栏里只放标签。工具入口（分类 / 搜索）由页面自己在右下角
        // 独立成组、贴在标签栏上方——库的竖栏不支持第二个组，
        // `extraButton` / `trailingButton` 在竖栏分支里会被直接丢弃。
        return glass.GlassTabBar.minimizable(
          tabs: _tabs(),
          selectedIndex: _dockIndex(selectedIndex),
          onTabSelected: (dock) => onSelected(_internalIndex(dock)),
          minimizeController: minimizeController,
          // R1：最近阅读常驻标签栏上方（苹果 tabViewBottomAccessory 范式）。
          bottomAccessory: const ShellContinueAccessory(),
          // 预留高度 = 条本身 + 条与胶囊之间的间距（12）+ 库自己的 6。
          // 库的规则：accessory 底边固定贴在胶囊顶边，预留高度只决定它有多高，
          // 所以「缝隙」由条自己的底部 margin 产生，这里给足空间。
          bottomAccessoryHeight: spec.accessoryHeight + 18,
          selectedLabelStyle: cleanLabel,
          unselectedLabelStyle: cleanLabel,
          indicatorSettings: glass.LiquidGlassSettings.ios27Indicator,
        );
      },
    );
  }
}
