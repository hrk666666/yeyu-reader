import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../pages/cached_book_reader.dart';
import '../../pages/detail_page.dart';
import '../../services/book_open_preferences.dart';
import '../../models/media_item.dart';
import '../../services/library_store.dart';
import '../../services/glass_breakpoints.dart';
import '../../services/glass_spec.dart';
import '../../services/ui_style.dart';
import '../../theme/glass_theme.dart';
import '../home/home_reading_row.dart';

/// tab 栏上方的「继续阅读」常驻条（R1 动作 B）。
///
/// 苹果 `tabViewBottomAccessory` 文档原文：
/// *「when the tab bar is normal size, the accessory appears **above it**;
/// when the tab bar is collapsed, the accessory displays inline.」*
/// Apple Music 用它放 MiniPlayer；页屿用它放「最近在读」——同一范式，
/// 一次解决「继续阅读藏在内容流第 N 行、不醒目」与「底栏贴底实体栏」两个问题。
///
/// 三种情况：
/// ```
/// 有阅读史        → accessory = 本组件（封面 + 书名 + 进度 + 继续）
/// 没有阅读史      → 返回零尺寸，不占高度（tab 栏回到贴底位置）
/// 听书中          → 既有悬浮听书胶囊接管该区域（本组件让位）
/// ```
///
/// 形态随 [GlassTabBarAccessoryPlacementScope] 自适应：
/// * `.expanded`（tab 栏展开）：完整一栏——封面、书名、进度条、染色主按钮。
/// * `.inline`（tab 栏随滚动收起）：压缩成「封面 + 书名 + 圆形继续钮」，
///   高度仍按 56 给，避免 bar 收起时这一栏跳动。
///
/// 染色克制：整条只有「继续」主按钮一处染色（`GlassSpec.emphasisBudget = 1`），
/// 封面、书名、进度轨道一律中性。
class ShellContinueAccessory extends StatefulWidget {
  const ShellContinueAccessory({super.key, this.onOpenOverride});

  /// 测试缝：不真正 push 详情页。
  final VoidCallback? onOpenOverride;

  @override
  State<ShellContinueAccessory> createState() => _ShellContinueAccessoryState();
}

class _ShellContinueAccessoryState extends State<ShellContinueAccessory> {
  @override
  Widget build(BuildContext context) {
    if (!isGlassUi) return const SizedBox.shrink();
    final store = LibraryStore.instance;
    if (!store.isInitialized) return const SizedBox.shrink();
    return ValueListenableBuilder(
      valueListenable: store.historyListenable,
      builder: (context, _, _) {
        final now = latestReadingNow();
        // 听书走既有的悬浮胶囊：两者同处 tab 栏上方，同时出现会叠成两条。
        if (now == null || now.item.kind == 'audio') {
          return const SizedBox.shrink();
        }
        final placement = GlassTabBarAccessoryPlacementScope.of(context);
        return _AccessoryBar(
          now: now,
          inline: placement == GlassTabBarAccessoryPlacement.inline,
          onOpen: widget.onOpenOverride ?? () => _resume(context, now.item),
        );
      },
    );
  }
}

/// 「继续」= 先按偏好直达阅读器，做不到再退到详情页。
///
/// 与首页卡片点按同一套语义（[openRecentBook] 内部读 BookOpenPreferences），
/// 所以从 accessory 进和从内容流进不会出现两种行为。
Future<void> _resume(BuildContext context, MediaItem item) async {
  if (await openRecentBook(context, item)) return;
  if (!context.mounted) return;
  await openBookDetail(context, item, entry: BookOpenEntry.shelf);
}

/// 底部留白要额外避让的高度：accessory（56）加它与胶囊之间的间隙（6）。
///
/// 标签栏是浮层，内容会从它下面滚过去；页面如果只按胶囊高度留白，最后一行
/// 就会被「继续阅读」条压住。所有 tab 页的底部留白都走这个函数。
///
/// 只在「玻璃风格 + 窄屏 + 确实有阅读史」时返回非零：MD3、宽屏侧栏、
/// 无阅读史三种情况都不需要多留。
double shellAccessoryClearance(BuildContext context) {
  if (!isGlassUi) return 0;
  if (GlassBreakpoints.isWide(context)) return 0;
  final store = LibraryStore.instance;
  if (!store.isInitialized) return 0;
  final now = latestReadingNow();
  if (now == null || now.item.kind == 'audio') return 0;
  return 62;
}

class _AccessoryBar extends StatelessWidget {
  const _AccessoryBar({
    required this.now,
    required this.inline,
    required this.onOpen,
  });

  final ReadingNow now;
  final bool inline;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spec = GlassSpec.of(context);
    final percent = (now.progress * 100).round();

    final cover = _AccessoryCover(cover: now.item.cover, width: 32, height: 42);

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          now.item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GlassType.subhead.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          inline ? '${now.verb} · $percent%' : now.detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GlassType.caption.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );

    // 细进度轨：2pt，与阅读页进度条同一口径。它是内容层信息，
    // 所以用纯色而不是玻璃（HIG：内容层不用折射玻璃）。
    final progress = ClipRRect(
      borderRadius: BorderRadius.circular(1),
      child: LinearProgressIndicator(
        value: now.progress.clamp(0.0, 1.0),
        minHeight: 2,
        backgroundColor: scheme.onSurface.withValues(alpha: 0.10),
        valueColor: AlwaysStoppedAnimation<Color>(
          scheme.onSurface.withValues(alpha: 0.45),
        ),
      ),
    );

    return Container(
      // 左右与标签栏胶囊同宽（21）。
      //
      // 底部 12pt 是**必须的**：库把 accessory 的底边固定贴在标签栏胶囊的
      // 顶边（预留高度只决定它有多高，不产生间距），所以想要视觉缝隙
      // 只能由这条自己留出来——之前误删成 0，两条玻璃就黏在了一起。
      margin: EdgeInsets.fromLTRB(
        spec.pagePadding + 5,
        0,
        spec.pagePadding + 5,
        GlassSpec.glassGap,
      ),
      height: spec.accessoryHeight,
      // 这一条是「导航层的附件」，不是内容卡：允许玻璃。
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(spec.cardRadius),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
          width: GlassMetrics.hairline,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(spec.cardRadius),
          onTap: onOpen,
          child: Padding(
            padding: EdgeInsets.fromLTRB(10, 0, inline ? 10 : 12, 0),
            child: Row(
              children: [
                cover,
                const SizedBox(width: 10),
                Expanded(
                  child: inline
                      ? title
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            title,
                            const SizedBox(height: 7),
                            progress,
                          ],
                        ),
                ),
                const SizedBox(width: 10),
                if (inline)
                  GlassIconButton(
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    style: GlassButtonStyle.prominent,
                    buttonSize: GlassButtonSize.small,
                    onPressed: onOpen,
                  )
                else
                  GlassButton.custom(
                    onTap: onOpen,
                    style: GlassButtonStyle.prominent,
                    size: GlassButtonSize.small,
                    child: Text(now.verb),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 小尺寸封面：网络图失败时退回一块主色底 + 首字，不留白洞。
class _AccessoryCover extends StatelessWidget {
  const _AccessoryCover({
    required this.cover,
    required this.width,
    required this.height,
  });

  final String cover;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Container(
      width: width,
      height: height,
      color: Color.alphaBlend(
        scheme.primary.withValues(alpha: 0.16),
        scheme.surfaceContainerHighest,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: cover.isEmpty
          ? fallback
          : Image.network(
              cover,
              width: width,
              height: height,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}
