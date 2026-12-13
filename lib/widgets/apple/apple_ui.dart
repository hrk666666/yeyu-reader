import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../services/ui_style.dart';
import '../adaptive/glass_pinned_bar.dart';
import '../wenku/wenku_glass.dart';
import '../../theme/glass_theme.dart';

// 让调用页只 import apple_ui 就能拿到 GlassType / GlassMetrics / GlassPalette。
export '../../theme/glass_theme.dart';

/// 玻璃版（iOS 27 语义）组件库。
///
/// **这是「玻璃版」的页面语言，不是 MD3 的换肤。** 页面在玻璃分支里
/// 不再复用 MD3 的 Card / ListTile / Chip / SearchBar 拼装，而是用这里的
/// 分组卡 + 行 + 节标题 + 大标题重新组织信息层次——就像原生 iOS 的设置、
/// 音乐、图书界面那样。
///
/// 三条硬规则（来自 Apple HIG 与官方 liquid_glass_widgets 规范）：
/// 1. 内容层一律实心（白卡 / 深灰卡），**不做玻璃**；
/// 2. 玻璃只出现在导航层与控制层（顶栏按钮、底栏、悬浮胶囊、分段控件的
///    选中滑块）；
/// 3. 玻璃必须浮在有层次的背景上——底色是干净的系统分组灰，卡片是纯白，
///    玻璃夹在两者之间才有折射对象。
///
/// 所有颜色 / 字号 / 圆角都从 [GlassPalette] / [GlassType] / [GlassMetrics]
/// 取，页面里不再写死色值，因此明暗主题自动正确。

// ---------------------------------------------------------------------------
// 底色
// ---------------------------------------------------------------------------

/// 页面底：一层干净的系统分组灰。
///
/// 只在顶部叠一个 4% 的白色到透明的渐变，模拟原生界面里状态栏下方
/// 那一点环境光；没有纹理、没有品牌色。玻璃栏与白卡都靠它衬托。
class AppleCanvas extends StatelessWidget {
  const AppleCanvas({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        gradient: isDark
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(const Color(0x0DFFFFFF), scheme.surface),
                  scheme.surface,
                ],
                stops: const [0, 0.28],
              ),
      ),
      // Material 不只是为了 InkWell：它同时下发 DefaultTextStyle。
      // 缺了它，凡是没有显式 style 的 Text 会退回 Flutter 的
      // `_errorTextStyle`——48pt 红色、黄色双下划线的调试样式。
      // 之前「最近搜索」「53 条评论」「正在加载插图」就是被这条缺省样式
      // 抓走的，表现为「字特大 + 荧光笔」。
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );
  }
}


// ---------------------------------------------------------------------------
// 标题
// ---------------------------------------------------------------------------

/// iOS 大标题（34pt 粗体），可选副标题。
///
/// 与 MD3 的 22pt 标题栏是两种排版观感：大标题占两行高度、左对齐、
/// 上方留 8，下方留 14，滚动时缩进到顶栏（由调用页自行处理折叠）。
class AppleLargeTitle extends StatelessWidget {
  const AppleLargeTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(
      GlassMetrics.pagePadding,
      8,
      GlassMetrics.pagePadding,
      14,
    ),
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: GlassType.largeTitle.copyWith(color: scheme.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: GlassType.footnote.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 分组标题：13pt 次级灰、左缩进 32（与卡内文字对齐）。
class AppleSectionHeader extends StatelessWidget {
  const AppleSectionHeader(this.label, {super.key, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GlassMetrics.headerIndent,
        GlassMetrics.headerTop,
        GlassMetrics.pagePadding,
        GlassMetrics.headerBottom,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label.toUpperCase(),
              style: GlassType.sectionHeader.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 分组卡
// ---------------------------------------------------------------------------

/// 一张分组卡：纯白实心、26 连续圆角、内部行之间 0.5pt 发丝线。
///
/// 这是 iOS 分组列表的基本单元，取代 MD3 里「一张卡 = 一个业务块」的
/// 堆叠方式：相关设置项收进同一张卡，卡与卡之间用 [AppleSectionHeader]
/// 分隔，页面的信息密度与层次都比 MD3 高。
class AppleGroup extends StatelessWidget {
  const AppleGroup({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
    this.dividerIndent = GlassMetrics.rowTextIndent,
  });

  /// 行。为空时不绘制。
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  /// 发丝线左缩进：与行内文字左缘对齐（图标槽之后）。
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    // 玻璃下分组卡交给官方 GlassGroupedSection。**列表卡用 solid 表面**：
    // 官方 skill 明确「卡片、开关、徽章等滚动列表内的元素用
    // GlassSurfaceStyle.solid」，设置页每一行都是列表项，不该是折射玻璃
    // （否则 11 处分组全部变成玻璃块，行内控件还会玻璃套玻璃）。
    // 行间自动注入 GlassDivider（发丝线带缩进），行圆角/裁切由
    // InheritedGlassSectionRow 处理。MD3 保持实色卡 + 手绘发丝线。
    if (isGlassUi) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GlassMetrics.pagePadding,
        ),
        child: glass.GlassGroupedSection(
          margin: EdgeInsets.zero,
          dividerIndent: dividerIndent,
          surfaceStyle: glass.GlassSurfaceStyle.solid,
          children: children,
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          Padding(
            padding: EdgeInsets.only(left: dividerIndent),
            child: Container(
              height: GlassMetrics.hairline,
              color: scheme.outlineVariant,
            ),
          ),
        );
      }
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GlassMetrics.pagePadding),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(GlassMetrics.cardRadius),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: padding,
            child: Column(children: rows),
          ),
        ),
      ),
    );
  }
}

/// 白卡容器：分组卡的外观，内容自定义（身份卡、封面卡、统计块）。
///
/// 与 [AppleGroup] 同一套几何（26 圆角、白底、左右 16 页边距），
/// 区别只是内部不再自动插行分隔线。
class AppleCard extends StatelessWidget {
  const AppleCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GlassMetrics.pagePadding),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(GlassMetrics.cardRadius),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// 卡内的一行。
///
/// [leading] 是 29pt 图标槽（可用 [AppleIconBadge] 上色），[title] 17pt，
/// [subtitle] 13pt 次级灰，[trailing] 靠右（文本 / 开关 / chevron）。
/// 行高按有无副标题自动取 44 / 60。
class AppleRow extends StatelessWidget {
  const AppleRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.showChevron = false,
    this.titleColor,
    this.dense = false,
    this.padding,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final Color? titleColor;
  final bool dense;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasSub = subtitle != null && subtitle!.isNotEmpty;
    final content = Padding(
      padding:
          padding ??
          EdgeInsets.symmetric(
            horizontal: GlassMetrics.pagePadding,
            vertical: dense ? 9 : (hasSub ? 9 : 11),
          ),
      child: Row(
        children: [
          if (leading != null) ...[
            SizedBox(width: GlassMetrics.iconSlot, child: leading),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: GlassType.body.copyWith(
                    color: titleColor ?? scheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (hasSub) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle!,
                    style: GlassType.footnote.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          if (showChevron) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      highlightColor: scheme.onSurface.withValues(alpha: 0.04),
      splashColor: Colors.transparent,
      child: content,
    );
  }
}

/// 行首的圆角方形图标底（Apple「设置」式彩色小方块）。
class AppleIconBadge extends StatelessWidget {
  const AppleIconBadge({
    super.key,
    required this.icon,
    this.color,
    this.size = 29,
  });

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = color ?? scheme.onSurfaceVariant;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: Icon(icon, size: size * 0.58, color: Colors.white),
    );
  }
}

/// 行尾的值文本（次级灰）。
class AppleValue extends StatelessWidget {
  const AppleValue(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text,
      style: GlassType.body.copyWith(color: color ?? scheme.onSurfaceVariant),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// iOS 系统色（设置图标的语义配色）。
///
/// Apple 的设置页用彩色图标砖给每个功能一个稳定的「颜色身份」，同一个
/// 功能在任何层级都是同一个颜色。这里按行标题做关键词映射，避免调用方
/// 逐处指定颜色（也就不会同一功能在不同页面颜色不一致）。
Color glassIconColor(String title) {
  const blue = Color(0xFF007AFF);
  const green = Color(0xFF34C759);
  const orange = Color(0xFFFF9500);
  const red = Color(0xFFFF3B30);
  const purple = Color(0xFFAF52DE);
  const teal = Color(0xFF32ADE6);
  const yellow = Color(0xFFFFCC00);
  const gray = Color(0xFF8E8E93);
  const pink = Color(0xFFFF2D55);
  const indigo = Color(0xFF5856D6);

  if (title.contains('外观') || title.contains('主题') || title.contains('UI')) {
    return blue;
  }
  if (title.contains('阅读') || title.contains('正文') || title.contains('字体')) {
    return orange;
  }
  if (title.contains('听') || title.contains('朗读') || title.contains('语')) {
    return purple;
  }
  if (title.contains('短剧') || title.contains('视频') || title.contains('播放')) {
    return red;
  }
  if (title.contains('同步') || title.contains('服务') || title.contains('接口')) {
    return teal;
  }
  if (title.contains('更新') || title.contains('公告') || title.contains('镜像')) {
    return green;
  }
  if (title.contains('清空') || title.contains('删除')) return red;
  if (title.contains('备份') || title.contains('导入')) return green;
  if (title.contains('缓存') || title.contains('数据')) return yellow;
  if (title.contains('关于') || title.contains('版本')) return gray;
  if (title.contains('日志')) return indigo;
  if (title.contains('手环')) return pink;
  if (title.contains('漫画')) return orange;
  return indigo;
}

// ---------------------------------------------------------------------------
// 控件
// ---------------------------------------------------------------------------

/// iOS 搜索框：灰槽底（圆角 12），左放大镜，右侧清空。
class AppleSearchField extends StatelessWidget {
  const AppleSearchField({
    super.key,
    required this.controller,
    this.hint = '搜索',
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.autofocus = false,
    this.trailing,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final bool autofocus;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(GlassMetrics.innerRadius),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          Icon(Icons.search_rounded, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: autofocus,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              style: GlassType.body.copyWith(color: scheme.onSurface),
              cursorColor: scheme.primary,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: hint,
                hintStyle: GlassType.body.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            GestureDetector(
              onTap: onClear,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.cancel_rounded,
                  size: 17,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// iOS 分段控件：灰槽 + 白色滑块（滑块是实心，非玻璃——它属于内容层控件，
/// 与 Apple 参考图一致；真正需要玻璃时用 [AppleGlassSegmented]）。
class AppleSegmented extends StatelessWidget {
  const AppleSegmented({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // iOS 26 的分段控件：外层玻璃胶囊 + 内部一枚会「流动」的玻璃指示器
    // （选中项切换时带 jelly / 形变），比自绘的实心滑块更接近系统行为。
    return glass.GlassSegmentedControl(
      segments: [
        for (final label in labels) glass.GlassSegment(label: label),
      ],
      selectedIndex: selectedIndex,
      onSegmentSelected: onSelected,
      height: 36,
      padding: const EdgeInsets.all(2),
      selectedTextStyle: GlassType.footnote.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      unselectedTextStyle: GlassType.footnote.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: scheme.onSurface,
      ),
    );
  }
}

/// iOS 风格按钮。[filled] 为真时是蓝底白字，否则是灰底深字。
class AppleButton extends StatelessWidget {
  const AppleButton({
    super.key,
    required this.label,
    this.onPressed,
    this.filled = true,
    this.icon,
    this.expand = false,
    this.small = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final IconData? icon;
  final bool expand;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 玻璃态：走官方玻璃按钮（透光 + 左右高光），保留原有的蓝色语义
    // （filled = 染色玻璃、前景由官方按染色亮度自动选黑/白）。
    if (isGlassUi) {
      // 官方玻璃按钮：透光 + 左右高光 + 按压 jelly。
      // filled = 染色玻璃、前景由官方按染色亮度自动选黑/白。
      return glass.GlassButton.custom(
        onTap: onPressed ?? () {},
        enabled: onPressed != null,
        height: small ? 30 : 40,
        shape: glass.LiquidRoundedSuperellipse(
          borderRadius: small ? 10 : 14,
        ),
        style: filled
            ? glass.GlassButtonStyle.prominent
            : glass.GlassButtonStyle.filled,
        tintColor: filled ? scheme.primary : null,
        useOwnLayer: true,
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: small ? 15 : 17,
                color: filled ? scheme.onPrimary : scheme.primary,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: GlassType.callout.copyWith(
                fontWeight: FontWeight.w600,
                color: filled ? scheme.onPrimary : scheme.primary,
              ),
            ),
          ],
        ),
      );
    }
    final fg = filled ? scheme.onPrimary : scheme.primary;
    final bg = filled ? scheme.primary : scheme.surfaceContainerHigh;
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: small ? 15 : 17, color: fg),
          const SizedBox(width: 5),
        ],
        Text(
          label,
          style: GlassType.callout.copyWith(
            fontWeight: FontWeight.w600,
            color: fg,
          ),
        ),
      ],
    );
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(small ? 10 : 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: small ? 12 : 20,
            vertical: small ? 6 : 12,
          ),
          child: child,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 导航层（唯一允许出现玻璃的地方）
// ---------------------------------------------------------------------------

/// 顶部玻璃栏。
///
/// 完全透明，只放圆形玻璃按钮 + 居中标题；栏下内容由页面滚动，
/// 状态栏区域由 [AppleProgressiveBlur] 渐隐。这是 iOS 26/27 的
/// 「roll-under」做法：没有常驻厚模糊、没有 1px 硬边。
class AppleGlassBar extends StatelessWidget implements PreferredSizeWidget {
  const AppleGlassBar({
    super.key,
    this.title,
    this.leading,
    this.actions = const [],
    this.showTitle = true,
    this.titleOpacity = 1,
    this.backgroundColor = Colors.transparent,
    this.routeTitle,
  });

  final String? title;
  final Widget? leading;
  final List<Widget> actions;
  final bool showTitle;

  /// 工具条标题的不透明度：大标题滚出视口后由 0 渐显到 1。
  final double titleOpacity;

  /// 工具条底色。默认全透明——模糊只由 [ApplePage] 的渐进带负责。
  final Color backgroundColor;

  /// 纯文本标题，给官方导航壳的「长按返回钮 → 路由历史菜单」用。
  final String? routeTitle;

  @override
  Size get preferredSize =>
      const Size.fromHeight(GlassMetrics.toolbarHeight + 4);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 官方 pinned 栏：把玻璃按钮注册给导航壳（装在 Navigator 之外），
    // 于是 push/pop 时按钮留在原地不动，只有页面内容在滑 —— iOS 26 的
    // 「栏按钮属于导航栈」模型。壳不存在时官方自动退回路由内渲染。
    return GlassPinnedBar(
      routeTitle: routeTitle ?? title,
      // 自定义 leading 会替换官方的自动返回钮（UIKit 语义）；没给时
      // 由官方提供那个圆形玻璃返回钮。
      leading: leading,
      actions: actions,
      // 玻璃按钮自带形状：用 own，壳把胶囊交还给按钮自己画。
      // 普通内容（Material 按钮、文字）用 none，壳不画底衬。
      backgroundFor: (child) => child is AppleGlassIconButton
          ? glass.GlassBarItemBackground.own
          : glass.GlassBarItemBackground.none,
      builder: (context, chrome) => _buildBar(
        context,
        scheme: scheme,
        // 官方把按钮画好放进 chrome；交接完成前是真按钮，之后是等大
        // 占位，布局不会跳。
        leading: chrome.leading,
        actions: chrome.actions,
      ),
    );
  }

  Widget _buildBar(
    BuildContext context, {
    required ColorScheme scheme,
    required Widget? leading,
    required List<Widget> actions,
  }) {
    final hasLeading = leading != null;
    final titleText = AnimatedOpacity(
      opacity: showTitle && title != null ? titleOpacity.clamp(0.0, 1.0) : 0,
      duration: const Duration(milliseconds: 140),
      child: Text(
        title ?? '',
        textAlign: hasLeading ? TextAlign.center : TextAlign.start,
        style: GlassType.headline.copyWith(color: scheme.onSurface),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    return ColoredBox(
      color: backgroundColor,
      child: SizedBox(
        height: preferredSize.height,
        child: hasLeading
            // 有返回键：标题**绝对居中**，不被两侧按钮宽度带偏。
            ? Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 60),
                      child: Center(child: titleText),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        SizedBox(width: 44, child: Center(child: leading)),
                        const Spacer(),
                        // 官方渲染层：premium 质量 + 同层相邻玻璃融合。
                        AppleGlassButtonGroup(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final a in actions)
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
                ],
              )
            // 无返回键（tab 根页）：标题左对齐，与内容左缘对齐。
            : Padding(
                padding: const EdgeInsets.only(left: 16, right: 12),
                child: Row(
                  children: [
                    Expanded(child: Align(
                      alignment: Alignment.centerLeft,
                      child: titleText,
                    )),
                    AppleGlassButtonGroup(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final a in actions)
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
      ),
    );
  }
}

/// 顶栏用的圆形玻璃按钮。
class AppleGlassIconButton extends StatelessWidget {
  const AppleGlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.color,
    this.tintColor,
    this.iconSize = 18,
    this.size,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;

  /// 玻璃染色（SwiftUI `.tint(...)`）。给玻璃面加一层色相，用来区分
  /// 主次动作；不传则保持中性玻璃。
  final Color? tintColor;

  final double iconSize;

  /// 玻璃圆的绘制直径（不含命中区）。不传时官方默认 44。
  final double? size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final btn = glass.GlassIconButton(
      icon: Icon(icon, size: iconSize),
      onPressed: onPressed,
      iconSize: iconSize,
      iconColor: color ?? scheme.onSurface,
      tintColor: tintColor,
      size: size,
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// 顶栏玻璃按钮组的官方渲染层。
///
/// 官方 `AdaptiveLiquidGlassLayer` 在 premium 质量下会：
/// 1. 建立 `LiquidGlassBlendGroup`——**同层相邻的玻璃形状会互相融合**
///    （iOS 26 的招牌行为：两个靠得近的玻璃圆钮会像水银一样连成一片）；
/// 2. 用完整的 LiquidGlass shader 管线渲染（色散、折射、高光），
///    而非 standard 的单 pass 轻量 shader。
///
/// premium 需要 Impeller（`ui.ImageFilter.isShaderFilterSupported`）。
/// 非 Impeller 后端（Linux 桌面 Skia）会自动退回轻量路径，不影响功能。
///
/// 官方提醒：导航栏里挤在一起的按钮在 blend group 内拖动会互相牵动，
/// 建议把 `GlassButton.stretch` 降到 0.15。圆形图标按钮
/// （`GlassIconButton`）不暴露该参数，拖动耦合由层自身限制。
class AppleGlassButtonGroup extends StatelessWidget {
  const AppleGlassButtonGroup({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return glass.AdaptiveLiquidGlassLayer(
      quality: glass.GlassQuality.premium,
      child: child,
    );
  }
}

/// 返回按钮：圆形玻璃 + chevron。
class AppleGlassBackButton extends StatelessWidget {
  const AppleGlassBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return AppleGlassIconButton(
      icon: Icons.chevron_left_rounded,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      tooltip: '返回',
    );
  }
}

// ---------------------------------------------------------------------------
// 空态
// ---------------------------------------------------------------------------

/// 空态：居中图标 + 标题 + 说明 + 一到两个按钮。
class AppleEmptyState extends StatelessWidget {
  const AppleEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String? message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 46,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GlassType.title3.copyWith(color: scheme.onSurface),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: GlassType.footnote.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    actions[i],
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 可横滑的胶囊筛选行（iOS 的 chip 行）。
///
/// 与 [AppleSegmented] 的分工：分段控件是**等宽、固定项数**的二选一
/// （例如「智能朗读 / 真人讲书」）；这一行是**不定项数、可滚动**的筛选
/// 标签（榜名、频道、分类）。样式与系统一致：选中是白胶囊 + 发丝描边 +
/// 轻投影，未选是 55% 的灰胶囊。
class ApplePillTabs extends StatelessWidget {
  const ApplePillTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.keyPrefix,
    this.keyBuilder,
    this.height = 38,
    this.padding = EdgeInsets.zero,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// 每项的 key 前缀，便于测试定位（`$keyPrefix$index`）。
  final String? keyPrefix;

  /// 自定义每项的 key；给出时优先于 [keyPrefix]，用于保留既有的
  /// `key_<业务 id>` 命名（测试与埋点按 id 定位）。
  final Key Function(int index)? keyBuilder;

  final double height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: labels.length,
        separatorBuilder: (context, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final selected = index == selectedIndex;
          return GestureDetector(
            key: keyBuilder != null
                ? keyBuilder!(index)
                : (keyPrefix == null
                      ? null
                      : ValueKey('$keyPrefix$index')),
            onTap: () => onSelected(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected
                    ? scheme.surfaceContainerLow
                    : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(height / 2),
                border: selected
                    ? Border.all(color: Colors.white.withValues(alpha: 0.9))
                    : null,
                boxShadow: selected
                    ? const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                labels[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GlassType.subhead.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
