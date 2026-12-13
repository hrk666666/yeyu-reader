import 'package:flutter/material.dart';

import '../../services/ui_style.dart';
import '../../theme/md3.dart';
import '../apple/apple_ui.dart';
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
      //
      // 两个入口用 `GlassBarItem.icon` 声明为**数据**：只有这样
      // GlassNavigationShell 才能把它们和标签栏一起搬进 Duo 右侧竖栏。
      // 之前它们是 AppleGlassIconButton（自定义 widget），壳不 hoist
      // 任意 widget，所以竖条里只剩标签栏、按钮仍留在内容区右上角。
      final scheme = Theme.of(context).colorScheme;
      return glass.GlassAppBar.pinned(
        title: Text(
          brand,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GlassType.title2.copyWith(color: scheme.onSurface),
        ),
        // 首页是 tab 主页、没有返回键：标题左对齐（与二级页一致），
        // 右侧留给动作按钮。
        centerTitle: false,
        routeTitle: brand,
        surfaceStyle: glass.GlassAppBarSurfaceStyle.transparent,
        actions: [
          if (onCategory != null)
            glass.GlassBarItem.icon(
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              onTap: onCategory!,
              label: '分类',
            ),
          glass.GlassBarItem.icon(
            icon: const Icon(Icons.search, size: 18),
            onTap: onSearch,
            label: '搜索',
          ),
        ],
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
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(color: palette.ink),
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
