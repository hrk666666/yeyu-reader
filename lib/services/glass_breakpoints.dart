import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassVerticalBar;

import 'desktop_platform.dart';

/// 全项目唯一的断点定义（R6/R10）。
///
/// 迁移前断点散落六套：`375`（阅读同步胶囊）、`520`（书架几何）、
/// `620`（dock/控件）、`700`（详情页硬编码）、`248`（桌面侧栏）、
/// `390`（播放器侧栏）。同一个「宽屏」概念在不同页给出不同答案，
/// 导致 iPad 上有的页分栏、有的页还是单栏。
///
/// 这里只保留苹果结构组件自己的三档（WWDC25《了解全新设计系统》：
/// iPhone 狭窄的垂直布局 / iPad 可扩展的中间层 / Mac 宽阔的画布）：
///
/// ```
/// compact   < 600     iPhone 竖屏
/// regular   600–1024  iPhone Duo 展开态、iPad 竖屏/分屏
/// wide      ≥ 1024    桌面窗口、iPad 横屏全屏
/// ```
///
/// **硬规则**：任何页面不得再写裸 `MediaQuery.sizeOf(context).width >= 700`
/// 之类的字面量断点，一律走这里。门禁：
/// `grep -rnE 'sizeOf\(context\)\.width *[><]=? *[0-9]{3}' lib`
abstract final class GlassBreakpoints {
  /// iPhone 竖屏上限。
  static const double compactMax = 600;

  /// iPad 分栏上限；之上是桌面画布。
  static const double regularMax = 1024;

  /// 桌面侧栏宽度（设置、章节列表、阅读器目录共用一套）。
  /// 内容区「放宽」阈值：超过它内容不再夹在可读列里（首页 / 短剧 feed 用）。
  static const double contentWide = 840;

  /// 详情页宽屏双栏阈值（比通用宽屏早一点：右栏信息量小）。
  static const double detailTwoPane = 700;

  /// 顶部工具条在「窄屏」下换行的阈值（书架：360dp 放不下胶囊+筛选+视图）。
  static const double narrowChrome = 420;

  /// 播放器 / 听书侧信息面板的阈值。
  static const double playerSidePanel = 1000;

  static const double sidebarWidth = 248;

  /// 播放器侧栏（视频信息面板）——比通用侧栏宽，因为要放剧集列表与简介。
  static const double playerSidebarWidth = 390;

  static double widthOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width;

  /// iPhone 紧凑单栏。
  static bool isCompact(BuildContext context) => widthOf(context) < compactMax;

  /// iPad 中间层：够宽到分栏，但还不是桌面画布。
  static bool isRegular(BuildContext context) {
    final w = widthOf(context);
    return w >= compactMax && w < regularMax;
  }

  /// 桌面画布。Windows 桌面按平台能力直接算宽屏——窗口可能被拖窄，
  /// 但窗口管理器、文件系统、键盘快捷键这些桌面语义不随宽度变化。
  static bool isWide(BuildContext context) =>
      widthOf(context) >= regularMax || isWindowsDesktop;

  /// 导航走**左侧栏**（iPad 横屏 / 桌面窗口）而不是底部标签栏。
  ///
  /// 这里刻意不使用「宽就分栏」的简单规则，因为苹果对 iPhone Duo 的
  /// 官方口径不是侧栏（Tech Talk《Raise the bar with iPhone Duo》）：
  ///
  /// > 外屏与内屏**横屏**时，导航栏、工具栏、标签栏合并到侧边一条**竖向栏**，
  /// > 相当于把横向栏旋转 90°，由系统容器自动迁移；
  /// > **内屏竖屏则回到熟悉的 iPhone 横向栏**。
  ///
  /// 也就是说 884×1104 的 Duo 展开竖屏应当保持**底部标签栏**，
  /// 竖条形态交给 `GlassNavigationShell(verticalBarBehavior: automatic)`
  /// 按系统预留的 strip 自动处理，不能在这里用宽度硬判成 248 侧栏。
  ///
  /// 因此只有两种情形走侧栏：桌面窗口、以及 ≥1024 的宽屏（iPad 横屏）。
  /// 一旦系统给出了竖条（[hasVerticalStrip]），一律让位给库的竖条。
  static bool usesSideRail(BuildContext context) {
    if (hasVerticalStrip(context)) return false;
    return isWindowsDesktop || widthOf(context) >= regularMax;
  }

  /// 竖条与内容之间的呼吸缝。
  ///
  /// 官方只是把 strip 让给系统栏，并不会替 App 留间距；如果内容按 strip
  /// 边缘紧贴排布，玻璃按钮、分段控件、书卡会**压着竖条或贴着它**，
  /// 视觉上像被栏切掉一块。这条 12pt 的缝由骨架统一加到内容右侧。
  static const double stripGutter = 16;

  /// 当前需要给内容让出的宽度（没有竖条时为 0）。
  static double contentRightGutter(BuildContext context) =>
      hasVerticalStrip(context) ? stripGutter : 0;

  /// 系统为 Duo 竖向栏预留的宽度；没有竖条时为 0。
  ///
  /// 库只把这条宽度放进 `MediaQuery.padding`（语义安全区），**显式写死
  /// padding 的页面不会读它**，于是正文会直接铺到竖条底下、被栏压住。
  /// 所以骨架还要在**布局层**再让一次：这里给出要做布局避让的宽度。
  static double verticalStripInset(BuildContext context) {
    if (!hasVerticalStrip(context)) return 0;
    final padding = MediaQuery.viewPaddingOf(context);
    return padding.left > 0 ? padding.left : padding.right;
  }

  /// 竖条在左侧还是右侧（RTL 时与文字方向无关，始终贴硬件的同一边）。
  static bool verticalStripOnLeft(BuildContext context) {
    if (!hasVerticalStrip(context)) return false;
    return MediaQuery.viewPaddingOf(context).left > 0;
  }

  /// 系统是否已经为本 App 预留了 Duo 的竖向栏 strip。
  ///
  /// 库的判定与这里一致（`GlassVerticalBar.resolve`）：iOS 上某一侧的
  /// `viewPadding` 大于 0（另一侧为 0）即代表系统把那条 strip 让给了栏。
  /// 页面据此避免和竖条抢位置。
  static bool hasVerticalStrip(BuildContext context) {
    // 优先问库：`GlassVerticalBar` 是导航壳在真正进入竖栏姿态时下发的
    // InheritedWidget，权威且不受壳改写 MediaQuery 的影响。
    //
    // 之前用 `viewPadding` 单侧判断，在真实壳里会失效——壳把 strip 从
    // viewPadding 移进 padding，页面再读 viewPadding 就永远是 0，
    // 于是「竖栏姿态下隐藏标题」这类判断全都走了反分支。
    if (GlassVerticalBar.maybeOf(context) != null) return true;
    // 兜底（未装壳的测试/预览）：Duo 只按单侧 lateral inset 上报，
    // 普通 iPhone 横屏两侧都会给 inset，两者可区分。
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;
    final padding = MediaQuery.viewPaddingOf(context);
    return padding.left > 0 != (padding.right > 0);
  }

  /// 平板密度：把手机的单栏内容夹在一个居中的可读列里，而不是铺满 1024。
  static double contentMaxWidth(BuildContext context) {
    if (isWide(context)) return double.infinity;
    if (isRegular(context)) return 700;
    return 840;
  }
}
