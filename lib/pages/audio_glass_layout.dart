part of '../pages/audio_page.dart';

/// 玻璃版听书页版式。
///
/// 这是**重写**，不是给 MD3 版式换色：MD3 版用的是「封面取色 → 整页染色」
/// 的做法（画布、卡片、进度轨都从封面主色推导），在浅色封面上会得到一片
/// 粉／棕底，这与 iOS 26「中性底 + 白卡 + 玻璃控制层」的结构相反。玻璃版
/// 直接换成 iOS 播放器的结构：
///
/// ```
/// ┌ 玻璃工具条：收起 / 朗读模式分段 / 更多
/// ├ 大封面（自身投影，不染色）
/// ├ 集标题 22pt + 书名 13pt
/// ├ 进度条 + 两端时间
/// ├ 倍速 / ±15s / 播放 / 定时
/// ├ 图标行：书架、下载、章评、更多
/// ├ 分组卡：边听边读、音色
/// └ 相关作品
/// ```
///
/// 所有颜色走 [GlassPalette] 的语义值，所以浅色/深色/OLED 自动成立。
extension _AudioGlassLayout on _AudioPageState {
  /// 玻璃版的中性音频主题：与 `AudioPageTheme` 同签名，但取系统语义色，
  /// 让残留在各组件里的 `AudioPageThemeScope.of(context)` 也一并中性化。
  AudioPageTheme _glassAudioTheme(ColorScheme scheme) => AudioPageTheme(
    canvas: scheme.surface,
    card: scheme.surfaceContainerLow,
    ink: scheme.onSurface,
    muted: scheme.onSurfaceVariant,
    line: scheme.outlineVariant,
    accent: scheme.primary,
  );

  Widget _glassListening({
    required Chapter chapter,
    required bool realAudio,
    required BookDetail? detail,
    required String introSummary,
    required RelatedWork? related,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final pad = MediaQuery.paddingOf(context);
    const barHeight = GlassMetrics.toolbarHeight;
    final theme = _glassAudioTheme(scheme);
    final bookTitle = detail?.title.isNotEmpty == true
        ? detail!.title
        : c._title;

    return AudioPageThemeScope(
      theme: theme,
      oled: false,
      eink: false,
      child: AppleCanvas(
        // Slider 等 Material 控件需要 Material 祖先；玻璃页自己组骨架，
        // 不经过 AdaptiveScaffold 的那层透明 Material。
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
          children: [
            Positioned.fill(
              child: CustomScrollView(
                key: const Key('audio_glass_scroll'),
                controller: _glassScroll,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.only(
                      top: pad.top + barHeight + 6,
                      left: GlassMetrics.pagePadding,
                      right: GlassMetrics.pagePadding,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _glassAudioArtwork(),
                        const SizedBox(height: 18),
                        _glassAudioTitles(chapter, bookTitle),
                        const SizedBox(height: 18),
                        _glassAudioSeek(),
                        const SizedBox(height: 6),
                        _glassAudioTransport(chapter),
                        const SizedBox(height: 14),
                        _glassAudioActionRow(),
                        const SizedBox(height: 10),
                        const AppleSectionHeader('本集'),
                        _glassAudioGroupCard(realAudio, related),
                        if (c._extras.related.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: AudioRelatedRow(
                              works: c._extras.related,
                              onTap: _openRelated,
                            ),
                          ),
                        ],
                        SizedBox(height: pad.bottom + 40),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            // 顶部渐进模糊：封面滚到工具条下方时溶进玻璃，而不是被切一刀。
            Positioned.fill(
              child: ScrollEdgeBlur(
                controller: _glassScroll,
                height: pad.top + barHeight + 30,
                maxSigma: 20,
                falloff: 2.2,
              ),
            ),
            Positioned(
              top: pad.top,
              left: 0,
              right: 0,
              height: barHeight,
              child: _glassAudioBar(realAudio, scheme),
            ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _glassAudioBar(bool realAudio, ColorScheme scheme) {
    // 手写工具条：中间是模式分段控件，两侧各一枚玻璃圆钮。AppleGlassBar
    // 的标题位只收字符串，塞不下分段控件。
    //
    // 官方 pinned 栏：两侧的玻璃圆钮交给导航壳托管，push/pop 时留在原地
    // 不动；中间的分段控件是普通内容，仍随页面滑动（与 iOS 一致）。
    final collapse = AppleGlassIconButton(
      icon: Icons.keyboard_arrow_down_rounded,
      onPressed: () => Navigator.maybePop(context),
      tooltip: '收起',
    );
    final more = AppleGlassIconButton(
      icon: Icons.more_horiz_rounded,
      onPressed: _showMore,
      tooltip: '更多',
    );
    return GlassPinnedBar(
      routeTitle: '听书',
      leading: collapse,
      actions: [more],
      // 圆形玻璃按钮自带形状：壳把胶囊交还给按钮自己画。
      background: glass.GlassBarItemBackground.own,
      builder: (context, chrome) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Center(child: chrome.leading ?? const SizedBox.shrink()),
            ),
            Expanded(
              child: Center(
                child: SizedBox(
                  width: 208,
                  child: AppleSegmented(
                    labels: const ['智能朗读', '真人讲书'],
                    selectedIndex: realAudio ? 1 : 0,
                    onSelected: (i) {
                      if (c._switchingVersion) return;
                      if (i == 1 && c._narratorTones.isNotEmpty) {
                        _onToneSelected(c._narratorTones.first);
                      } else if (i == 0 && c._ttsTones.isNotEmpty) {
                        _onToneSelected(c._ttsTones.first);
                      }
                    },
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 44,
              child: Center(
                child: chrome.actions.isEmpty
                    ? const SizedBox.shrink()
                    : chrome.actions.first,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 封面
  // -------------------------------------------------------------------------

  Widget _glassAudioArtwork() {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        width: 188,
        height: 188,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 26,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: ColoredBox(
            color: scheme.surfaceContainerHighest,
            child: AudioCoverImage(url: c._cover),
          ),
        ),
      ),
    );
  }

  Widget _glassAudioTitles(Chapter chapter, String bookTitle) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          chapter.title,
          key: const Key('audio_glass_chapter_title'),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GlassType.title2.copyWith(color: scheme.onSurface),
        ),
        if (bookTitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            bookTitle,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GlassType.footnote.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
        ..._glassAudioStatus(),
      ],
    );
  }

  /// 加载 / 错误 / 播完三种状态：只占一行，不推动下面的控制区。
  List<Widget> _glassAudioStatus() {
    final scheme = Theme.of(context).colorScheme;
    final style = GlassType.caption.copyWith(color: scheme.onSurfaceVariant);
    if (c._switchingVersion) {
      return [const SizedBox(height: 8), Text('正在切换声音…', style: style)];
    }
    if (c._error case final message?) {
      return [
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: style),
        const SizedBox(height: 8),
        AppleButton(
          label: '重试',
          small: true,
          onPressed: () => c._openChapter(c._index, restoreHistory: true),
        ),
      ];
    }
    if (c._loading || (c._player?.buffering ?? false)) {
      return [
        const SizedBox(height: 10),
        SizedBox.square(
          dimension: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: scheme.primary,
          ),
        ),
      ];
    }
    if (c._completed) {
      return [
        const SizedBox(height: 8),
        Text(
          c.atLastChapter ? '已播完最新章节，去听听其它内容吧' : '本章已播完',
          style: style,
        ),
      ];
    }
    return const [];
  }

  // -------------------------------------------------------------------------
  // 进度与控制
  // -------------------------------------------------------------------------

  static String _clock(Duration d) {
    final total = d.isNegative ? Duration.zero : d;
    final h = total.inHours;
    final m = total.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = total.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Widget _glassAudioSeek() {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<Duration>(
      valueListenable: c._position,
      builder: (context, position, _) => ValueListenableBuilder<double?>(
        valueListenable: c._seekPreview,
        builder: (context, preview, _) {
          final duration = c._duration;
          final total = duration.inMilliseconds.toDouble();
          final shown = preview ?? position.inMilliseconds.toDouble();
          final value = total <= 0 ? 0.0 : shown.clamp(0.0, total);
          return Column(
            children: [
              // 自绘进度条：Material 的 Slider 有 48dp 的内建内边距与圆角
              // 药丸轨道，在小圆点起手位置会画出一坨黑块；iOS 播放器要的是
              // 「2pt 细轨 + 实心小圆点」，直接画更可控。
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final ratio = total <= 0 ? 0.0 : (value / total);
                  final x = (width * ratio).clamp(0.0, width);
                  void seekTo(double dx) {
                    if (!c._ready || total <= 0) return;
                    final v = (dx / width).clamp(0.0, 1.0) * total;
                    c._seekPreview.value = v;
                  }

                  return GestureDetector(
                    key: const Key('audio_glass_seek'),
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => seekTo(d.localPosition.dx),
                    onHorizontalDragStart: (d) => seekTo(d.localPosition.dx),
                    onHorizontalDragUpdate: (d) => seekTo(d.localPosition.dx),
                    onHorizontalDragEnd: (_) {
                      final v = c._seekPreview.value;
                      if (v != null) {
                        c._seekTo(Duration(milliseconds: v.round()));
                      }
                    },
                    child: SizedBox(
                      height: 30,
                      child: Center(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: scheme.outlineVariant,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            FractionallySizedBox(
                              widthFactor: ratio,
                              child: Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: scheme.onSurface,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            // 实心小圆钮。带 2px 描边的「白心黑环」在 DPR=2 的
                            // 屏上只剩 6px 白心，看起来是一根黑竖条。
                            Positioned(
                              left: x - 6,
                              top: -4,
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _clock(Duration(milliseconds: value.round())),
                      style: GlassType.caption.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      _clock(duration),
                      style: GlassType.caption.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _glassAudioTransport(Chapter chapter) {
    final scheme = Theme.of(context).colorScheme;
    final playing = c._wantPlay && !c._completed;
    final loading = c._loading || (c._player?.buffering ?? false);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _glassCircle(
          icon: LucideIcons.gauge,
          semantic: '倍速',
          label: '${_AudioPageState._rateLabel(c._rate)}x',
          onTap: c._ready
              ? (AudioPreferences.instance.rateLocked
                    ? _showRateLockedHint
                    : _showRates)
              : null,
          onLongPress: c._ready ? _toggleRateLock : null,
        ),
        _glassSkip(
          icon: LucideIcons.rotate_ccw,
          label: '15',
          onTap: c._ready
              ? () => c._seekTo(
                  c._position.value - const Duration(seconds: 15),
                )
              : null,
        ),
        // 播放键：白色实心圆 + 投影（iOS 播放器的做法；玻璃留给导航层）。
        Semantics(
          button: true,
          child: GestureDetector(
            key: const Key('audio_glass_play'),
            onTap: c._ready ? c._togglePlayback : null,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surfaceContainerLow,
                border: Border.all(color: scheme.outlineVariant, width: 0.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.10),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: loading && !playing
                  ? Center(
                      child: SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.primary,
                        ),
                      ),
                    )
                  : Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 36,
                      color: scheme.onSurface,
                    ),
            ),
          ),
        ),
        _glassSkip(
          icon: LucideIcons.rotate_cw,
          label: '15',
          onTap: c._ready
              ? () => c._seekTo(
                  c._position.value + const Duration(seconds: 15),
                )
              : null,
        ),
        _glassCircle(
          icon: LucideIcons.alarm_clock,
          semantic: '定时',
          onTap: _showSleepTimer,
          active: c._sleepRemaining != null,
        ),
      ],
    );
  }

  Widget _glassCircle({
    required IconData icon,
    required String semantic,
    String? label,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
    bool active = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = active ? scheme.primary : scheme.onSurface;
    return Semantics(
      button: true,
      label: semantic,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 21, color: color),
              if (label != null) ...[
                const SizedBox(height: 2),
                Text(
                  label,
                  style: GlassType.caption.copyWith(
                    fontSize: 10,
                    height: 1,
                    color: color,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// ±15s：图标里嵌一个 15 的数字，保持单色。
  Widget _glassSkip({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: '快进快退 $label 秒',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 30, color: scheme.onSurface),
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Text(
                  label,
                  style: GlassType.caption.copyWith(
                    fontSize: 9.5,
                    height: 1,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 图标行 + 分组卡
  // -------------------------------------------------------------------------

  Widget _glassAudioActionRow() {
    final scheme = Theme.of(context).colorScheme;
    final items = <({IconData icon, String label, VoidCallback? onTap, bool active})>[
      (
        icon: c._inShelf ? LucideIcons.book_open_check : LucideIcons.book_plus,
        label: c._inShelf ? '已在书架' : '加入书架',
        onTap: _toggleShelf,
        active: c._inShelf,
      ),
      (
        icon: LucideIcons.download,
        label: '下载',
        onTap: _showDownload,
        active: false,
      ),
      (
        icon: LucideIcons.message_circle,
        label: '书评',
        onTap: _showBookReviews,
        active: false,
      ),
      (
        icon: LucideIcons.ellipsis,
        label: '更多',
        onTap: _showMore,
        active: false,
      ),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final item in items)
          GestureDetector(
            onTap: item.onTap,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: 72,
              child: Column(
                children: [
                  Icon(
                    item.icon,
                    size: 22,
                    color: item.active ? scheme.primary : scheme.onSurface,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GlassType.caption.copyWith(
                      fontSize: 11,
                      color: item.active
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _glassAudioGroupCard(bool realAudio, RelatedWork? related) {
    return AppleGroup(
      dividerIndent: GlassMetrics.pagePadding,
      children: [
        AppleRow(
          title: '边听边读',
          subtitle: _glassReadAlongLabel(realAudio),
          leading: AppleIconBadge(
            icon: Icons.menu_book_rounded,
            color: glassIconColor('阅读'),
          ),
          showChevron: true,
          onTap: () => _glassOpenReadAlong(realAudio),
        ),
        AppleRow(
          title: realAudio ? '真人讲书' : '智能朗读',
          subtitle: c._switchingVersion
              ? '正在切换…'
              : (realAudio ? _narratorLabel : _currentToneLabel),
          leading: AppleIconBadge(
            icon: Icons.graphic_eq_rounded,
            color: glassIconColor('朗读'),
          ),
          // 副标题已经写着当前音色，右侧再放一个「声音」纯属重复；
          // iOS 的行只在右侧放「值」，不放动词。
          showChevron: true,
          onTap: c._switchingVersion ? null : _showVoices,
        ),
        if (related != null)
          AppleRow(
            title: '相关作品',
            subtitle: related.title,
            leading: AppleIconBadge(
              icon: Icons.auto_stories_rounded,
              color: glassIconColor('书'),
            ),
            showChevron: true,
            onTap: () => _openRelated(related),
          ),
      ],
    );
  }

  String _glassReadAlongLabel(bool realAudio) {
    if (realAudio) {
      final novel = c._extras.tones.relatedNovel;
      final ok = novel != null && novel.id.isNotEmpty;
      return ok ? '打开原著对应章节' : '暂无原著章节映射';
    }
    return c._readAlong.value.track.isEmpty ? '本章暂无同步字幕' : '查看本章字幕';
  }

  void _glassOpenReadAlong(bool realAudio) {
    if (c._switchingVersion) return;
    if (realAudio) {
      final snapshot = c._readAlong.value;
      final novel = c._extras.tones.relatedNovel;
      if (novel == null || novel.id.isEmpty) return;
      if (snapshot.novelItemId.isEmpty) return;
      unawaited(_openReadAlongCard(snapshot));
      return;
    }
    unawaited(_showReadAlong());
  }
}
