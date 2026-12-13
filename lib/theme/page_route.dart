import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassPageRoute;

import '../services/ui_style.dart';
import 'md3.dart';

/// 全局统一的页面路由工厂。
///
/// 两种风格各走各的官方方案，业务层不再直接写 `MaterialPageRoute`：
///
/// - **Glass**：`liquid_glass_widgets` 的 [GlassPageRoute]。它继承
///   `CupertinoPageRoute`，自带 iOS 式边缘滑动返回手势；同时它的
///   `buildTransitions` 走官方 `GlassPageTransitionsBuilder`，转场期间
///   页面有连续超椭圆圆角裁切、下层轻微缩放后退。
/// - **MD3**：`MaterialPageRoute` / [Md3SharedAxisPageRoute]，行为与改造前
///   逐字一致。
///
/// 注意玻璃模式下**不再使用** [Md3SharedAxisPageRoute]：那个路由自己
/// override 了 `buildTransitions`（缩放 + 淡入），会盖掉主题里的
/// `GlassPageTransitionsBuilder`，玻璃页之间的转场就退回 MD3 观感了。
/// 玻璃统一走 [GlassPageRoute]。
Route<T> appPageRoute<T>({
  required WidgetBuilder builder,
  RouteSettings? settings,
  bool maintainState = true,
  bool fullscreenDialog = false,
  bool allowSnapshotting = true,
}) {
  if (isGlassUi) {
    return GlassPageRoute<T>(
      builder: builder,
      settings: settings,
      maintainState: maintainState,
      fullscreenDialog: fullscreenDialog,
      allowSnapshotting: allowSnapshotting,
    );
  }
  return MaterialPageRoute<T>(
    builder: builder,
    settings: settings,
    maintainState: maintainState,
    fullscreenDialog: fullscreenDialog,
    allowSnapshotting: allowSnapshotting,
  );
}

/// MD3 shared-axis（Z 轴）路由的玻璃版。
///
/// MD3 风格下等价于 [Md3SharedAxisPageRoute]；玻璃风格下换成
/// [GlassPageRoute]，理由同上——官方玻璃转场 + 手势返回。
///
/// 用在「页面间有层级关系」的跳转（首页 → 分类页、详情 → 详情等）。
Route<T> appSharedAxisRoute<T>({
  required WidgetBuilder builder,
  RouteSettings? settings,
  bool maintainState = true,
  bool fullscreenDialog = false,
  bool allowSnapshotting = true,
}) {
  if (isGlassUi) {
    return GlassPageRoute<T>(
      builder: builder,
      settings: settings,
      maintainState: maintainState,
      fullscreenDialog: fullscreenDialog,
      allowSnapshotting: allowSnapshotting,
    );
  }
  return Md3SharedAxisPageRoute<T>(
    builder: builder,
    settings: settings,
    maintainState: maintainState,
    fullscreenDialog: fullscreenDialog,
    allowSnapshotting: allowSnapshotting,
  );
}
