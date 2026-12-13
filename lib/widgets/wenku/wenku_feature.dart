import '../../widgets/adaptive/glass_bar_actions.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../services/ui_style.dart';
import '../../theme/md3.dart';
import '../apple/apple_page.dart';
import '../apple/apple_ui.dart';
import 'src/app_text.dart';
import 'wenku_archive.dart';
import 'wenku_glass.dart';
import 'wenku_icons.dart';

class ArchiveFeaturePage extends StatelessWidget {
  const ArchiveFeaturePage({
    super.key,
    required this.title,
    required this.code,
    required this.child,
    this.actions = const [],
    this.barActions = const [],
    this.canPop = true,
  });

  final String title;
  final String code;
  final Widget child;
  final List<Widget> actions;

  /// 栏按钮的**数据**声明（官方数据项）。
  ///
  /// 优先于 [actions]：官方导航壳只托管数据项，任意 widget 进不了
  /// iPhone Duo 的右侧竖栏。新代码一律用这个。
  final List<GlassBarAction> barActions;

  final bool canPop;

  @override
  Widget build(BuildContext context) {
    if (isGlassUi) {
      // 玻璃版：统一换成 iOS 页面骨架（大标题 + 玻璃工具条 + 灰度底），
      // 不再有档案编号、面包屑与 56pt 固定工具条占位。
      return ApplePage(
        title: title,
        body: child,
        actions: actions,
        barActions: barActions,
        showBack: canPop,
      );
    }
    return WenkuPage(
      header: ArchiveHeaderBar(
        leading: GlassIconButton(
          icon: CupertinoIcons.back,
          label: '返回',
          onPressed: canPop ? () => Navigator.pop(context) : null,
        ),
        title: ArchiveRouteTitle(title: title, code: code),
        actions: actions,
      ),
      child: child,
    );
  }
}

EdgeInsets featurePadding(BuildContext context) => EdgeInsets.fromLTRB(
  md3ContentMargin(context), // 官方 M3 自适应内容边距（compact 16 / medium+ 24）
  // 玻璃版：这段是**滚动内容自己的内边距**（传给 ListView.padding），
  // 所以首屏从栏下开始、滚动时内容又能穿过栏下方被渐进模糊吃掉——
  // 全站沉浸式的统一来源。之前这里写 0（指望骨架在外面垫），一旦骨架
  // 改成 contentInset 语义，内容就会顶到状态栏底下。
  isGlassUi
      ? MediaQuery.paddingOf(context).top + GlassMetrics.toolbarHeight
      : MediaQuery.paddingOf(context).top + FrostedHeader.toolbarHeight + 20,
  md3ContentMargin(context),
  MediaQuery.paddingOf(context).bottom + 32,
);

class FeatureEntry extends StatelessWidget {
  const FeatureEntry({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (isGlassUi) {
      // 玻璃版：白卡里的一行 iOS 导航行（彩色图标砖 + 17pt 标题 +
      // 13pt 副标题 + chevron），不再是「档案纸图标 + 灰字」。
      return AppleGroup(
        children: [
          AppleRow(
            title: title,
            subtitle: subtitle,
            leading: AppleIconBadge(icon: icon, color: glassIconColor(title)),
            showChevron: true,
            onTap: onTap,
          ),
        ],
      );
    }
    return ContentPanel(
      onTap: onTap,
      child: ArchivePart(
        start: .18,
        end: .84,
        travel: const Offset(0, 6),
        child: Row(
          children: [
            ArchiveIcon(icon, size: 21),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    title,
                    // 官方 M3 typescale（titleMedium），去掉自研字号/字重。
                    style: theme.textTheme.titleMedium,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 5),
                    AppText(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const ArchiveIcon(CupertinoIcons.chevron_right, size: 14),
          ],
        ),
      ),
    );
  }
}

class FeatureError extends StatelessWidget {
  const FeatureError(this.text, {super.key});

  final String? text;

  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Semantics(
            liveRegion: true,
            child: AppText(
              text!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        );
}
