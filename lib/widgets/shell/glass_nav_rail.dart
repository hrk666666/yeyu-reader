import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../services/glass_breakpoints.dart';
import '../../pages/settings_page.dart';
import '../../services/ui_style.dart';
import 'shell_continue_accessory.dart';
import '../../theme/glass_theme.dart';
import '../../theme/page_route.dart';

/// 桌面 / iPad 宽屏的左侧导航栏（M3）。
///
/// 迁移前 5 个页面各写各的 `isWindowsDesktop` 分支，侧栏宽度出现 248 / 320 /
/// 360 / 390 四种；同一台机器上从书架切到设置，侧栏会横向跳一下。这里统一：
///
/// * 宽度只取 [GlassBreakpoints.sidebarWidth]（248），播放器信息面板是唯一
///   例外（[GlassBreakpoints.playerSidebarWidth]，理由写在播放器卡里）。
/// * 判定只走 [GlassBreakpoints.isWide]，不再看 `isWindowsDesktop`——iPad
///   横屏全屏、桌面窄窗口都能落到正确形态。
/// * 侧栏是**导航层**，允许玻璃；行内选中态是纯色 tinted 填充，不叠第二层
///   玻璃（HIG：玻璃里不要再嵌折射玻璃）。
class GlassNavRail extends StatelessWidget {
  const GlassNavRail({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.header = '页屿',
    this.width = GlassBreakpoints.sidebarWidth,
    this.footer,
    this.onSearch,
    this.sections = const {},
  });

  final List<GlassNavRailItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final String header;
  final double width;
  final Widget? footer;

  /// 侧栏顶部的搜索入口。参照图（`ipad_home.png` / `duo-open-discover.jpg`）
  /// 里搜索是侧栏的**第一项**，不是工具栏上的一个图标——宽屏没有「搜索
  /// 标签」，搜索就是导航的一站。
  final VoidCallback? onSearch;

  /// 从第几项开始插入分组标题（下标 → 标题），对应参照图里的
  /// 「发现 / 音乐库」这种二级分组。
  final Map<int, String> sections;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: GlassBackdropGroup(
        child: GlassContainer(
          // 侧栏贴着窗口左缘，不留圆角：苹果桌面侧栏就是一条通栏面。
          shape: const LiquidRoundedSuperellipse(borderRadius: 0),
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                  child: Text(
                    header,
                    style: GlassType.headline.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (onSearch != null) ...[
                  _RailSearchRow(onTap: onSearch!),
                  const SizedBox(height: 6),
                ],
                Expanded(
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    // 首项前可能有一个分组标题，所以按「分组标题数」补行。
                    itemCount: items.length + sections.length,
                    itemBuilder: (context, row) {
                      var i = row;
                      for (final start in sections.keys.toList()..sort()) {
                        if (row == start) {
                          return _RailSectionLabel(sections[start]!);
                        }
                        if (row > start) i -= 1;
                      }
                      if (i < 0 || i >= items.length) {
                        return const SizedBox.shrink();
                      }
                      return _RailRow(
                        item: items[i],
                        selected: i == selectedIndex,
                        onTap: () => onSelected(i),
                      );
                    },
                  ),
                ),
                ?footer,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 侧栏一项。图标 + 标题 + 可选计数徽标。
class GlassNavRailItem {
  const GlassNavRailItem({
    required this.icon,
    required this.label,
    this.activeIcon,
    this.badge,
  });

  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final String? badge;
}

class _RailRow extends StatelessWidget {
  const _RailRow({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final GlassNavRailItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onSurface : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              // 选中态是系统原生的「浅色胶囊填充」，不是染色玻璃：
              // 侧栏里如果再来一块染色玻璃，一屏就有两个强调点。
              color: selected
                  ? scheme.onSurface.withValues(alpha: 0.09)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  selected ? (item.activeIcon ?? item.icon) : item.icon,
                  size: 18,
                  color: fg,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GlassType.body.copyWith(
                      color: fg,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (item.badge != null)
                  Text(
                    item.badge!,
                    style: GlassType.caption.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 宽屏壳：把贴底标签栏换成左侧栏，其余形态原样返回（M3）。
///
/// 只在「玻璃风格 + 宽屏」时生效；MD3 与 iPhone 完全不受影响，
/// 所以调用方只要把原本的栈塞进来即可，不用自己判断端。
class GlassShellWideLayout extends StatelessWidget {
  const GlassShellWideLayout({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.showDrama,
    required this.child,
    this.onSearch,
  });

  /// 内部下标（含短剧槽位）。
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool showDrama;
  final Widget child;

  /// 侧栏顶部的搜索入口（宽屏没有「搜索标签」，搜索是导航的一站）。
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    if (!isGlassUi || !GlassBreakpoints.usesSideRail(context)) return child;
    final items = AdaptiveNavRailItems.of(showDrama: showDrama);
    return Row(
      children: [
        GlassNavRail(
          items: items.items,
          selectedIndex: items.dockIndex(selectedIndex),
          onSelected: (dock) => onSelected(items.internalIndex(dock)),
          onSearch: onSearch,
          // 参照图把「发现 / 我的」这类分组放在列表中间；页屿的 5 个 tab
          // 语义上是同一层，只有短剧与内容库分属两类，所以只切一刀。
          sections: const {2: '内容'},
          // 参照图底部是「登录与设置」；页屿没有账号体系，只保留设置。
          footer: const _RailSettingsEntry(),
        ),
        Expanded(
          child: Stack(
            children: [
              // 内容区与侧栏之间留一道呼吸缝：参照图（ipad_home.png /
              // duo-open-discover.jpg）里内容并不贴着分割线开始。
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: child,
                ),
              ),
              // 参照图（ipad_home.png）底部有一条横跨内容区的播放/最近条。
              // 宽屏没有标签栏，accessory 就贴在内容区底部。
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(top: false, child: ShellContinueAccessory()),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 底栏与侧栏共用的同一份导航数据。
///
/// 两处各写一份的后果是「底栏改了 5 项、侧栏还是 4 项」这种错位；这里统一，
/// 并给出两侧下标的换算（短剧关闭时下标要错开一位）。
class AdaptiveNavRailItems {
  const AdaptiveNavRailItems._(this.items, this.showDrama);

  final List<GlassNavRailItem> items;
  final bool showDrama;

  static const _raw = [
    (Icons.home_outlined, Icons.home, '首页'),
    (Icons.play_circle_outline, Icons.play_circle, '短剧'),
    (Icons.menu_book_outlined, Icons.menu_book, '书架'),
    (Icons.watch_outlined, Icons.watch, '手环'),
    (Icons.person_outline, Icons.person, '我的'),
  ];

  /// 短剧槽位（内部下标恒为 1）。
  static const dramaSlot = 1;

  factory AdaptiveNavRailItems.of({bool showDrama = true}) =>
      AdaptiveNavRailItems._([
        for (var i = 0; i < _raw.length; i++)
          if (showDrama || i != dramaSlot)
            GlassNavRailItem(
              icon: _raw[i].$1,
              activeIcon: _raw[i].$2,
              label: _raw[i].$3,
            ),
      ], showDrama);

  int dockIndex(int internal) {
    if (showDrama) return internal;
    if (internal <= 0) return 0;
    return internal - 1;
  }

  int internalIndex(int dock) {
    if (showDrama) return dock;
    return dock >= 1 ? dock + 1 : 0;
  }
}

/// 桌面 / iPad 双栏骨架（M3）。
///
/// 迁移前阅读器、漫画、听书、详情、设置各自 `Stack`/`Row` 拼双栏，滚动边缘
/// 与背景延伸各写一遍。这里统一成一处：
///
/// * 侧栏固定宽度，内容区独立滚动；
/// * 内容**铺到侧栏下方**再被侧栏盖住一半（WWDC25「背景扩展效果让内容在
///   边栏后方扩展，文本和控件在上层」），所以内容区的底色要通栏；
/// * 只有玻璃风格走侧栏，MD3 风格保持原样（返回原 [child]）。
class GlassDesktopTwoPane extends StatelessWidget {
  const GlassDesktopTwoPane({
    super.key,
    required this.sidebar,
    required this.content,
    this.sidebarWidth = GlassBreakpoints.sidebarWidth,
    this.background,
  });

  final Widget sidebar;
  final Widget content;
  final double sidebarWidth;
  final Widget? background;

  @override
  Widget build(BuildContext context) {
    if (!isGlassUi) return content;
    return Stack(
      children: [
        if (background != null) Positioned.fill(child: background!),
        Row(
          children: [
            SizedBox(width: sidebarWidth, child: sidebar),
            Expanded(
              child: ClipRect(
                // 内容在侧栏后方扩展：左侧留出侧栏宽度可见，实际内容
                // 仍从 0 开始绘制，避免「侧栏一动内容跟着抖」。
                child: content,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 侧栏顶部搜索入口：与 `_RailRow` 同高，但图标是放大镜、文字是「搜索」。
class _RailSearchRow extends StatelessWidget {
  const _RailSearchRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(Icons.search, size: 18, color: scheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Text(
                  '搜索',
                  style: GlassType.body.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 侧栏分组标题（iOS 侧栏的小号灰色分节）。
class _RailSectionLabel extends StatelessWidget {
  const _RailSectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
      child: Text(
        label,
        style: GlassType.caption.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 侧栏底部的设置入口（对照参照图的「登录与设置」）。
class _RailSettingsEntry extends StatelessWidget {
  const _RailSettingsEntry();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => Navigator.of(
          context,
          rootNavigator: true,
        ).push(appPageRoute<void>(builder: (_) => const SettingsPage())),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Icon(
                Icons.settings_outlined,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Text(
                '设置',
                style: GlassType.body.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
