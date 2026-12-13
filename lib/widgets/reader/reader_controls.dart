// 阅读器底部控制栏。玻璃模式下进度胶囊与动作坞走 GlassContainer（真玻璃，
// 左右高光），章节行下垫顶部渐进模糊防正文叠字；墨水屏/M3 回退 Card.filled。
// DockLayout 仅保留几何常量；跨章 seek 的回调契约保持不变。
// 听书与视频胶囊在 reader_page_menu_players.dart，不属此坞。
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../services/reader_preferences.dart';
import '../../services/ui_style.dart';
import '../../theme/md3.dart';
import '../adaptive/adaptive_progressive_blur.dart';
import '../wenku/wenku_ui.dart';
import 'reader_theme.dart';

/// Reading menu. Listening starts from the separate round entry above this bar.
class ReaderControls extends StatelessWidget {
  final ReaderPreferences preferences;
  final int chapterIndex;
  final int chapterCount;
  final String chapterTitle;
  final double seekValue;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<double> onSeek;
  final ValueChanged<double> onSeekEnd;
  final VoidCallback onDirectory;
  final VoidCallback onNight;
  final VoidCallback onAppearance;

  const ReaderControls({
    super.key,
    required this.preferences,
    required this.chapterIndex,
    required this.chapterCount,
    required this.chapterTitle,
    required this.seekValue,
    required this.onPrevious,
    required this.onNext,
    required this.onSeek,
    required this.onSeekEnd,
    required this.onDirectory,
    required this.onNight,
    required this.onAppearance,
  });

  @override
  Widget build(BuildContext context) {
    final preset = preferences.themePreset;
    final max = (chapterCount - 1).toDouble();
    final upper = max < 0 ? 0.0 : max;
    final tint = preset.panelColor;
    final night = preset.isDark;
    Widget content(BuildContext context) => Theme(
      data: preset.theme(Theme.of(context)),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: _GlassBasePanel(
                child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _chapterLine(preset),
                  const SizedBox(height: 6),
                  // Upstream narrows the capsule and dock to their action
                  // count: `DockLayout.widthFor(5) - 32` and
                  // `DockLayout.widthFor(n)` (pages.dart). Centering keeps the
                  // glass compact on phones and tablets alike.
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: DockLayout.widthFor(5) - 32,
                      ),
                      child: _progressCapsule(context, preset, tint, upper),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: DockLayout.widthFor(3),
                      ),
                      child: _dock(context, preset, tint, night),
                    ),
                  ),
                ],
              ),
              ),
            ),
          ),
        ),
      ),
    );
    // 墨水屏：实时折射会在 EPD 上留下灰阶残影，坞与胶囊退回轻量底板。
    // Builder 让内容（包括玻璃滑条）真正位于这个 PerformanceScope 之下。
    return preset.isEink
        ? PerformanceScope(
            preferences: const PerformancePreferences(enabled: true),
            explicitReduceMotion: true,
            child: Builder(builder: content),
          )
        : Builder(builder: content);
  }

  /// Chapter title and ordinal stay visible above the capsule; upstream only
  /// shows them in the drag hint, but fqapp readers rely on the chapter name.
  Widget _chapterLine(ReaderThemePreset preset) {
    final row = Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            chapterTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: preset.textColor,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${chapterIndex + 1} / $chapterCount',
          style: TextStyle(color: preset.mutedTextColor, fontSize: 12),
        ),
      ],
    ),
    );
    return row;
  }

  /// Upstream `ReaderChapterProgress(compact: true)`: one glass capsule with
  /// chapter-step icon actions on both ends and the shared glass slider inside.
  Widget _progressCapsule(
    BuildContext context,
    ReaderThemePreset preset,
    Color tint,
    double upper,
  ) {
    final value = seekValue.clamp(0, upper).toDouble();
    final scheme = Theme.of(context).colorScheme;

    // 玻璃态：章节按钮用官方 GlassIconButton（自带左右边缘高光），
    // 进度条用 GlassSlider（拖动时拇指才升起玻璃层，静止零 shader）。
    // 这两个控件都放在胶囊自己的玻璃层里，所以外层胶囊用 solid 表面，
    // 避免「玻璃套玻璃」的双重折射（skill Rule 2）。
    Widget chapterButton({
      required Key key,
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
    }) {
      if (isGlassUi) {
        return glass.GlassIconButton(
          key: key,
          icon: Icon(icon),
          iconSize: 20,
          semanticLabel: tooltip,
          onPressed: onPressed,
        );
      }
      return IconButton(
        key: key,
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: onPressed,
      );
    }

    Widget seekSlider() {
      if (isGlassUi) {
        return glass.GlassSlider(
          key: const ValueKey('reader-chapter-seek'),
          value: value,
          min: 0,
          max: upper,
          divisions: chapterCount > 1 ? chapterCount - 1 : null,
          semanticFormatterCallback: (v) => '第 ${v.round() + 1} 章',
          onChanged: chapterCount > 1 ? onSeek : null,
          onChangeEnd: chapterCount > 1 ? onSeekEnd : null,
        );
      }
      return Slider(
        key: const ValueKey('reader-chapter-seek'),
        value: value,
        min: 0,
        max: upper,
        divisions: chapterCount > 1 ? chapterCount - 1 : null,
        semanticFormatterCallback: (v) => '第 ${v.round() + 1} 章',
        onChanged: chapterCount > 1 ? onSeek : null,
        onChangeEnd: chapterCount > 1 ? onSeekEnd : null,
      );
    }

    final capsuleBody = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            chapterButton(
              key: const ValueKey('reader-previous-chapter'),
              icon: CupertinoIcons.backward_end,
              tooltip: '上一章',
              onPressed: onPrevious,
            ),
            const SizedBox(width: 4),
            Expanded(child: seekSlider()),
            const SizedBox(width: 4),
            chapterButton(
              key: const ValueKey('reader-next-chapter'),
              icon: CupertinoIcons.forward_end,
              tooltip: '下一章',
              onPressed: onNext,
            ),
          ],
        ),
    );
    if (isGlassUi) {
      return glass.GlassContainer(
        key: const ValueKey('reader-progress-capsule'),
        padding: EdgeInsets.zero,
        margin: EdgeInsets.zero,
        shape: const glass.LiquidRoundedSuperellipse(borderRadius: 20),
        useOwnLayer: true,
        settings: const glass.LiquidGlassSettings(
          blur: 50,
          frost: 0.6,
          thickness: 12,
          saturation: 1.2,
        ),
        child: capsuleBody,
      );
    }
    return Card.filled(
      key: const ValueKey('reader-progress-capsule'),
      color: scheme.surfaceContainerHigh,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Md3Shape.extraLarge),
      ),
      clipBehavior: Clip.antiAlias,
      child: capsuleBody,
    );
  }

  /// Upstream `_readerBottomControls` dock: one live glass capsule, icon over
  /// label, shared `DockLayout` geometry.
  Widget _dock(
    BuildContext context,
    ReaderThemePreset preset,
    Color tint,
    bool night,
  ) {
    final dockBody = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DockLayout.horizontalInset,
      ),
      child: Row(
        children: [
          _DockAction(
            key: const ValueKey('reader-catalogue-entry'),
            icon: CupertinoIcons.list_bullet,
            label: '目录',
            onPressed: onDirectory,
          ),
          _DockAction(
            key: const ValueKey('reader-night-entry'),
            icon: night ? CupertinoIcons.sun_max : CupertinoIcons.moon,
            label: night ? '日间' : '夜间',
            onPressed: onNight,
          ),
          _DockAction(
            key: const ValueKey('reader-settings'),
            icon: CupertinoIcons.textformat,
            label: '设置',
            onPressed: onAppearance,
          ),
        ],
      ),
    );
    if (isGlassUi) {
      return glass.GlassContainer(
        key: const ValueKey('reader-liquid-dock'),
        padding: EdgeInsets.zero,
        margin: EdgeInsets.zero,
        shape: const glass.LiquidRoundedSuperellipse(borderRadius: 28),
        useOwnLayer: true,
        settings: const glass.LiquidGlassSettings(
          blur: 50,
          frost: 0.6,
          thickness: 12,
          saturation: 1.2,
        ),
        child: dockBody,
      );
    }
    return Card.filled(
      key: const ValueKey('reader-liquid-dock'),
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Md3Shape.full),
      ),
      clipBehavior: Clip.antiAlias,
      child: dockBody,
    );
  }
}

/// 底部玻璃底：官方 GlassContainer 玻璃面板托住整组控件（章节行/胶囊/坞），
/// 后垫底部渐进模糊让正文自然淡出，无硬分割、无透字。
class _GlassBasePanel extends StatelessWidget {
  const _GlassBasePanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isGlassUi) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 渐进模糊垫层：底部最强向上渐隐，正文滚入控制区自然模糊
        Positioned.fill(
          child: IgnorePointer(
            child: AdaptiveProgressiveBlur(
              strongEdge: GlassBlurEdge.bottom,
              maxSigma: 32,
              falloff: 2.0,
            ),
          ),
        ),
        // 官方玻璃底：整块 GlassContainer 托住所有控件，自带左右高光
        // useOwnLayer + 加大 blur/frost 压住正文透字，保持玻璃折射
        glass.GlassContainer(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          margin: EdgeInsets.zero,
          shape: const glass.LiquidRoundedSuperellipse(borderRadius: 32),
          useOwnLayer: true,
          settings: const glass.LiquidGlassSettings(
            blur: 60,
            frost: 0.75,
            frostOpacity: 1.0,
            thickness: 16,
            saturation: 1.2,
          ),
          child: child,
        ),
      ],
    );
  }
}

/// One dock item; geometry from upstream `_readerAction` / `DockLayout`.
class _DockAction extends StatelessWidget {
  const _DockAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final disabledColor = Theme.of(context)
        .colorScheme
        .onSurface
        .withValues(alpha: Md3State.disabledContent);
    return Expanded(
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: label,
        child: InkWell(
          onTap: onPressed,
          borderRadius: Md3Shape.smallRadius,
          child: SizedBox(
            height: DockLayout.heightOf(context),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: DockLayout.iconSize,
                    color: onPressed == null ? disabledColor : null,
                  ),
                  const SizedBox(height: DockLayout.labelGap),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: DockLayout.labelFontSize,
                          color: onPressed == null ? disabledColor : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 阅读页顶栏的缓存入口：分成阅读菜单后，缓存不再占底部一行。
class ReaderCacheButton extends StatelessWidget {
  const ReaderCacheButton({
    super.key,
    required this.preset,
    required this.onTap,
  });

  final ReaderThemePreset preset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GlassIconButton(
    key: const ValueKey('reader-cache'),
    icon: CupertinoIcons.tray_arrow_down,
    label: '缓存',
    onPressed: onTap,
  );
}
