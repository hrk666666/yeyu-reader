import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../services/ui_style.dart';
import '../shell_dock.dart';

/// 壳层底部导航的风格自适应版本。
///
/// MD3：现有 [ShellDock]（官方 NavigationBar），行为逐字不变。
/// Glass：`GlassTabBar.bottom` 悬浮玻璃胶囊，选中项有果冻弹簧动画。
///
/// 两边都使用同一套内部下标语义（0 首页 / 1 短剧 / 2 书架 /
/// 3 手环 / 4 我的），短剧隐藏时也走同样的下标映射，壳层其余
/// `_index == 1` 的判断完全不用改。
class AdaptiveNavBar extends StatelessWidget {
  const AdaptiveNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.overVideo,
    required this.staticMaterial,
    this.showDrama = true,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool showDrama;
  final bool overVideo;
  final bool staticMaterial;

  /// glass.tab 顺序与 ShellDock._items 一致；短剧在内部下标 1。
  static const _items = [
    (Icons.home_outlined, Icons.home, '首页'),
    (Icons.play_circle_outline, Icons.play_circle, '短剧'),
    (Icons.menu_book_outlined, Icons.menu_book, '书架'),
    (Icons.watch_outlined, Icons.watch, '手环'),
    (Icons.person_outline, Icons.person, '我的'),
  ];
  static const _dramaSlot = 1;

  int _dockIndex(int internal) {
    if (showDrama) return internal;
    if (internal <= 0) return 0;
    return internal - 1;
  }

  int _internalIndex(int dock) {
    if (showDrama) return dock;
    return dock >= 1 ? dock + 1 : 0;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, style, _) {
        if (style.isGlass) {
          final visible = [
            for (var i = 0; i < _items.length; i++)
              if (showDrama || i != _dramaSlot) _items[i],
          ];
          // 官方默认 iOS 27 选中态：原生镜头折射 pill + 果冻弹簧 + 原生 indicator 光学。
          // Linux/软件渲染下 label 曾被附加黄绿色下划线（TextDecoration），
          // 用官方 per-state label style 只覆盖 decoration，保留官方按 iconColor
          // 解析的选中/未选中文字色（不传 textStyle，避免丢掉 base 的 color）。
          const cleanLabel = TextStyle(
            decoration: TextDecoration.none,
            decorationColor: Colors.transparent,
          );
          return glass.GlassTabBar.bottom(
            tabs: [
              for (final item in visible)
                glass.GlassTab(
                  icon: Icon(item.$1),
                  activeIcon: Icon(item.$2),
                  label: item.$3,
                ),
            ],
            selectedIndex: _dockIndex(selectedIndex),
            onTabSelected: (dock) => onSelected(_internalIndex(dock)),
            selectedLabelStyle: cleanLabel,
            unselectedLabelStyle: cleanLabel,
            indicatorSettings: glass.LiquidGlassSettings.ios27Indicator,
          );
        }
        return ShellDock(
          selectedIndex: selectedIndex,
          onSelected: onSelected,
          showDrama: showDrama,
          overVideo: overVideo,
          staticMaterial: staticMaterial,
        );
      },
    );
  }
}
