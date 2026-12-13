import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassBarItem, GlassBarItemBackground;

import '../apple/apple_ui.dart' show AppleGlassIconButton;
import '../home/home_back_button.dart' show HomeBackButton;
import '../wenku/wenku_glass.dart' show GlassIconButton;
import 'adaptive_controls.dart' show AdaptiveIconButton;

/// 玻璃导航栏按钮的**数据**描述。
///
/// 官方导航壳（`GlassNavigationShell`）只托管**数据项**
/// （`GlassBarItem.icon` / `.text`）——任意 widget 不会被搬进
/// iPhone Duo 的右侧竖栏。因此栏按钮必须以数据形式声明，
/// 这也是全项目顶栏统一走官方 `GlassAppBar.pinned` 的前提。
///
/// 用法：
/// ```dart
/// GlassAppBar.pinned(
///   actions: [
///     GlassBarAction(
///       icon: Icons.search,
///       label: '搜索',
///       onTap: _openSearch,
///     ).toItem(),
///   ],
/// )
/// ```
class GlassBarAction {
  const GlassBarAction({
    required this.icon,
    required this.onTap,
    this.label,
    this.enabled = true,
    this.tintColor,
    this.key,
    this.iconSize = 20,
    this.iconColor,
    this.busy = false,
  });

  /// 图标。[busy] 为 true 时图标位置改成进度圈。
  final IconData icon;

  /// 图标颜色（��如「删除」这类破坏性动作）。
  final Color? iconColor;

  /// 忙碌态：图标位置显示进度圈，按钮同时禁用。
  final bool busy;

  /// 点击回调。禁用时官方会自动忽略点击并降低不透明度。
  final VoidCallback onTap;

  /// 无障碍标签（同时用于长按返回钮的菜单文案）。
  final String? label;

  /// 是否可用。
  final bool enabled;

  /// 染色（例如「完成」这类确认动作）。
  final Color? tintColor;

  /// 挂到图标上的 key。测试用 `find.byKey` 定位按钮就靠它。
  final Key? key;

  /// 图标尺寸。
  final double iconSize;

  /// 转成官方数据项。
  GlassBarItem toItem() => GlassBarItem.icon(
    icon: busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(icon, size: iconSize, color: iconColor, key: key),
    onTap: onTap,
    label: label,
    enabled: enabled && !busy,
    tintColor: tintColor,
  );
}

/// 把页面传进来的按钮 widget 转成壳能托管的数据项。
///
/// 全项目顶栏统一走官方 `GlassAppBar.pinned`，但历史代码里按钮多以
/// widget 形态传参（`AppleGlassIconButton` / `AdaptiveIconButton` /
/// `IconButton`）。这里做一次**无损**转换：
///
/// - 认得出来的按钮 → `GlassBarItem.icon`（能进 Duo 竖栏，官方画胶囊）；
/// - 认不出来的（头像、进度、彩色徽标等自带形状的内容）→ `GlassBarItem.custom`，
///   留在内容区。这是库的边界，不是配置问题。
///
/// 认得出来的三种都保留了 **key / 提示 / 禁用态 / 图标**，所以
/// `find.byKey(...)` 的既有测试不受影响。
GlassBarItem glassBarItemOf(Widget child) {
  if (child is AppleGlassIconButton) {
    return GlassBarItem.icon(
      icon: Icon(child.icon, size: child.iconSize, key: child.key),
      onTap: child.onPressed ?? () {},
      label: child.tooltip,
      enabled: child.onPressed != null,
    );
  }
  if (child is GlassIconButton) {
    final icon = child.icon;
    if (icon == null) {
      return GlassBarItem.custom(
        child: child,
        background: GlassBarItemBackground.none,
      );
    }
    return GlassBarItem.icon(
      icon: Icon(icon, size: 20, key: child.key),
      onTap: child.onPressed ?? () {},
      label: child.label,
      enabled: child.onPressed != null,
    );
  }
  if (child is HomeBackButton) {
    return GlassBarItem.icon(
      icon: Icon(Icons.chevron_left, size: child.iconSize, key: child.key),
      onTap: child.onPressed ?? () {},
      label: child.tooltip,
    );
  }
  if (child is AdaptiveIconButton) {
    final icon = child.icon;
    return GlassBarItem.icon(
      icon: icon is Icon
          ? Icon(icon.icon, size: icon.size ?? child.iconSize, key: child.key)
          : icon,
      onTap: child.onPressed ?? () {},
      label: child.tooltip ?? child.semanticLabel,
      enabled: child.onPressed != null,
    );
  }
  if (child is IconButton) {
    final icon = child.icon;
    return GlassBarItem.icon(
      icon: icon is Icon
          ? Icon(icon.icon, size: icon.size, key: child.key)
          : icon,
      onTap: child.onPressed ?? () {},
      label: child.tooltip,
      enabled: child.onPressed != null,
    );
  }
  return GlassBarItem.custom(
    child: child,
    // 自带形状的内容：壳不画胶囊，避免多出一层底衬。
    background: GlassBarItemBackground.none,
  );
}

/// 批量转换栏按钮。
List<GlassBarItem> glassBarItemsOf(Iterable<Widget> children) => [
  for (final child in children) glassBarItemOf(child),
];
