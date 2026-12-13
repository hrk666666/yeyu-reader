import 'package:flutter/material.dart';

import '../../services/ui_style.dart';
import '../../theme/md3.dart';
import '../apple/apple_ui.dart';
import '../adaptive/glass_pinned_bar.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;
import 'home_archive.dart';
import 'home_design.dart';

/// 书城顶栏：店名、档案编号、右端两个轻量入口（搜索 / 分类）。
///
/// 2026-11 首页重做后不再有搜索胶囊和热搜轮换：顶栏只留身份和两个动作，
/// 热搜词仍在搜索页里。高度固定，不随内容滚动。
class HomeMasthead extends StatelessWidget {
  /// 应用名（`android:label` 同值）。
  static const String brand = '页屿';

  /// 店名下面的档案编号，纯装饰性的识别行。
  static const String brandCode = 'YEYU READER / STORY ARCHIVE';

  static const double actionSize = 36;

  final VoidCallback onSearch;

  /// 分类入口。null 时不占位。
  final VoidCallback? onCategory;

  const HomeMasthead({super.key, required this.onSearch, this.onCategory});

  @override
  Widget build(BuildContext context) {
    final palette = HomePalette.of(context);
    if (isGlassUi) {
      // 玻璃版：标题与两个入口按钮**同一行**（iOS inline 标题）。
      // 不再有档案编号行——`YEYU READER / STORY ARCHIVE` 是 MD3 的装饰。
      final scheme = Theme.of(context).colorScheme;
      final search = AppleGlassIconButton(
        icon: Icons.search,
        onPressed: onSearch,
        tooltip: '搜索',
      );
      final category = onCategory == null
          ? null
          : AppleGlassIconButton(
              icon: Icons.grid_view_rounded,
              onPressed: onCategory!,
              tooltip: '分类',
            );
      // 官方 pinned 栏：入口按钮交给导航壳托管，push 详情页时留在原地
      // 不动（iOS 26：栏按钮属于导航栈）。
      return GlassPinnedBar(
        routeTitle: brand,
        actions: [if (category != null) category, search],
        background: glass.GlassBarItemBackground.own,
        builder: (context, chrome) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  brand,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassType.title2.copyWith(color: scheme.onSurface),
                ),
              ),
              // 官方渲染层：premium 质量 + 同层相邻玻璃融合。
              AppleGlassButtonGroup(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final a in chrome.actions)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: a,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  brand,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                const HomeCode(brandCode, size: 8),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _HeaderAction(
            key: const Key('home_search_button'),
            icon: Icons.search,
            label: '搜索',
            palette: palette,
            onTap: onSearch,
          ),
          if (onCategory != null) ...[
            const SizedBox(width: 8),
            _HeaderAction(
              key: const Key('home_category_button'),
              icon: Icons.grid_view,
              label: '分类',
              palette: palette,
              onTap: onCategory!,
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    super.key,
    required this.icon,
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final HomePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: HomePressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Md3Shape.full),
        semanticLabel: label,
        child: SizedBox.square(
          dimension: HomeMasthead.actionSize,
          child: Icon(icon, size: 19, color: palette.ink),
        ),
      ),
    );
  }
}
