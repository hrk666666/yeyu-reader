import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/adaptive/glass_bar_actions.dart';
import '../models/media_item.dart';
import '../models/playlet_comment.dart';
import '../models/series_detail.dart' show SeriesDetail, SeriesRelateBook;
import '../models/related_series.dart';
import '../widgets/player/related_series_sheet.dart';
import '../services/api_client.dart';
import '../services/backend_transport.dart';
import '../services/library_store.dart';
import '../services/player_history.dart';
import '../services/shelf_store.dart';
import '../services/watched_episodes.dart' show WatchedEpisodes, watchedIndexes;
import '../widgets/home/home_design.dart';
import '../widgets/player/playlet_comment_panel.dart';
import '../widgets/player/story_player_panel.dart' show SeriesStatus;
import '../widgets/series_detail/series_detail_book.dart';
import '../widgets/series_detail/series_detail_episodes.dart';
import '../widgets/series_detail/series_detail_hero.dart';
import '../widgets/series_detail/series_detail_info.dart';
import '../widgets/series_detail/series_detail_reviews.dart';
import '../widgets/series_detail/series_detail_theme.dart';
import '../widgets/series_detail/series_detail_top_bar.dart';
import 'detail_page.dart' show openBookDetail;
import 'player_page.dart' show PlayerPage;
import 'package:fqapp/widgets/adaptive/adaptive.dart';
import 'package:fqapp/theme/md3.dart';
import '../services/ui_style.dart';
import '../widgets/apple/apple_page.dart';
import '../widgets/apple/apple_ui.dart';
import '../theme/page_route.dart';

/// 短剧详情：版式照 PR #200（`feat/series-detail-redesign`，提交 `2c3a3e3`）
/// 定稿的设计稿右机——设计稿本身不在仓库里，版式规则以下面这段为准。
///
/// 自上而下：顶栏（只有返回）→ 头部 → 播放 / 收藏 → 选集 → 简介 →
/// 剧评 → 原著小说。页面跟随应用主题（浅色 / 深色 / 墨水屏 / OLED）；
/// 剧集主色只留作顶栏后面的一条淡色带。详情接口返回空不算失败，
/// 目录失败只在选集区块内联重试。
/// Note: 入口数据复用与占位裁撤见
/// .agents/notes/implemented/bug-fix/2026-09-30-series-detail-usability.md
class SeriesDetailPage extends StatefulWidget {
  const SeriesDetailPage({
    super.key,
    required this.seriesId,
    this.kind = 'video',
    this.title = '',
    this.cover = '',
    this.episodes = const [],
    this.startIndex,
    this.initialDetail,
    this.hasPlaybackProgress = false,
    this.historyStore,
    this.onPlaySelection,
    this.watchedIds = const <String>{},
    this.seriesLoader,
    this.commentLoader,
    this.directoryLoader,
    this.onPlayEpisode,
    this.onOpenRelatedSeries,
  });

  final String seriesId;
  final String kind;
  final ValueChanged<RelatedSeries>? onOpenRelatedSeries;

  /// 详情接口回来前的兜底标题/封面（宿主播放页已拉过一次 seriesDetail）。
  final String title;
  final String cover;

  /// 剧集目录：宿主已有，避免二次拉目录。
  final List<Chapter> episodes;

  /// 宿主当前集优先；null 时从本地历史恢复。
  final int? startIndex;
  final SeriesDetail? initialDetail;
  final bool hasPlaybackProgress;
  final ReaderStore? historyStore;

  /// 携带已加载目录，feed 开播放器时无需再次请求。
  final void Function(int index, List<Chapter> episodes, SeriesDetail detail)?
  onPlaySelection;

  /// 已看集 id（映射成下标给选集格子灰字）。
  final Set<String> watchedIds;

  /// 测试注入缝；默认走 `ApiClient.seriesDetail`。
  final Future<SeriesDetail> Function(String seriesId)? seriesLoader;

  /// 测试注入缝；默认走 `ApiClient.playletComments`。
  final Future<PlayletCommentPage> Function(String seriesId)? commentLoader;

  /// 目录加载器（测试缝）。宿主（播放页）已拉过目录时直接传 [episodes]；
  /// 从 feed 等没有目录的入口进来时，页面自己拉（官方详情页也持有目录），
  /// 缺省走 `ApiClient.directoryChapters(id, tab: '短剧')`。
  final Future<List<List<Chapter>>> Function(String seriesId)? directoryLoader;

  /// 点选集格或播放钮的目标行为。默认推整页播放器；宿主播放页打开
  /// 详情时传入「关闭详情 + 切集」，不叠第二个播放器。
  final ValueChanged<int>? onPlayEpisode;

  @override
  State<SeriesDetailPage> createState() => _SeriesDetailPageState();
}

class _SeriesDetailPageState extends State<SeriesDetailPage> {
  /// 选集一段 50 集（1–50 / 51–80 …）。
  static const _pageSize = 50;

  SeriesDetail _detail = SeriesDetail.empty;
  bool _detailDone = false;
  bool _detailFailed = false;
  bool _episodesFailed = false;
  bool _commentsLoading = true;
  bool _commentsFailed = false;
  bool _historyDone = false;
  bool _hasProgress = false;
  bool _shelfBusy = false;
  int _currentIndex = 0;
  Map<String, dynamic>? _savedHistory;
  Set<String> _watchedIds = {};
  Set<int> _watched = {};
  final BackendRequest _requests = BackendRequest();

  /// feed 等入口没带目录时自拉的剧集（宿主传了 [SeriesDetailPage.episodes]
  /// 就以宿主为准，不重复请求）。
  List<Chapter> _loadedEpisodes = const [];
  bool _episodesDone = false;
  PlayletCommentPage? _comments;

  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.startIndex ?? 0;
    _hasProgress = widget.hasPlaybackProgress || _currentIndex > 0;
    _watchedIds = {...widget.watchedIds};
    _syncEpisodes();
    final initial = widget.initialDetail;
    if (initial != null && !initial.isEmpty) {
      _detail = initial;
      _detailDone = true;
    }
    unawaited(_loadHistory());
    if (!_detailDone) unawaited(_loadDetail());
    unawaited(_loadEpisodes());
    unawaited(_loadComments());
  }

  @override
  void dispose() {
    _requests.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<T> _request<T>(Future<T> Function() body) =>
      ApiClient.instance.withCancellation(_requests, body);

  Future<void> _loadHistory() async {
    try {
      final store = widget.historyStore ?? LibraryStore.instance;
      final values = await Future.wait<Object?>([
        PlayerHistory(store).load(widget.seriesId),
        WatchedEpisodes(store).ids(widget.seriesId),
      ]);
      if (!mounted) return;
      _savedHistory = values[0] as Map<String, dynamic>?;
      _watchedIds.addAll(values[1] as Set<String>);
    } catch (_) {
      // 本地历史不可用不阻断目录和播放。
    }
    if (!mounted) return;
    setState(() {
      _historyDone = true;
      _syncEpisodes();
    });
  }

  void _syncEpisodes() {
    if (_episodes.isNotEmpty) {
      if (widget.startIndex == null) {
        final savedIndex = resumeEpisodeIndex(_savedHistory, _episodes);
        _currentIndex = savedIndex ?? 0;
        _hasProgress = savedIndex != null;
      }
      _currentIndex = _currentIndex.clamp(0, _episodes.length - 1);
    }
    _watched = watchedIndexes(_watchedIds, _episodes);
  }

  Future<void> _loadDetail() async {
    setState(() {
      _detailDone = false;
      _detailFailed = false;
    });
    try {
      final detail = await _request(
        () =>
            widget.seriesLoader?.call(widget.seriesId) ??
            ApiClient.instance.seriesDetail(widget.seriesId, strict: true),
      );
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _detailDone = true;
        // 空回包不是失败：目录能给的照常渲染，简介 / 演员自然为空。
        _detailFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _detailDone = true;
        _detailFailed = true;
      });
    }
  }

  Future<void> _loadComments() async {
    setState(() {
      _commentsLoading = true;
      _commentsFailed = false;
    });
    try {
      final page = await _request(
        () =>
            widget.commentLoader?.call(widget.seriesId) ??
            ApiClient.instance.playletComments(widget.seriesId, count: 10),
      );
      if (!mounted) return;
      setState(() {
        _comments = page;
        _commentsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _commentsLoading = false;
        _commentsFailed = true;
      });
    }
  }

  Future<void> _loadEpisodes() async {
    if (widget.episodes.isNotEmpty || widget.seriesId.isEmpty) {
      _episodesDone = true;
      return;
    }
    setState(() {
      _episodesDone = false;
      _episodesFailed = false;
    });
    try {
      final volumes = await _request(
        () =>
            widget.directoryLoader?.call(widget.seriesId) ??
            ApiClient.instance.directoryChapters(
              widget.seriesId,
              tab: widget.kind == 'manju' ? '漫剧' : '短剧',
            ),
      );
      if (!mounted) return;
      setState(() {
        _loadedEpisodes = volumes
            .expand((volume) => volume)
            .toList(growable: false);
        _episodesDone = true;
        _syncEpisodes();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _episodesDone = true;
        _episodesFailed = true;
      });
    }
  }

  /// 生效剧集：宿主带的优先，否则用自拉的。
  List<Chapter> get _episodes =>
      widget.episodes.isNotEmpty ? widget.episodes : _loadedEpisodes;

  String get _titleText =>
      _detail.title.isNotEmpty ? _detail.title : widget.title;

  String get _coverText =>
      _detail.cover.isNotEmpty ? _detail.cover : widget.cover;

  /// 选集区头部右侧的状态文案（官方实机：`已完结 共105集 ›`）。
  String? get _episodeStatusText {
    final count = _detail.episodeCount > 0
        ? _detail.episodeCount
        : _episodes.length;
    return switch (_detail.status) {
      SeriesStatus.finished => count > 0 ? '已完结 共$count集' : '已完结',
      SeriesStatus.updating => count > 0 ? '更新至$count集' : '更新中',
      SeriesStatus.updateToday => '今日更新',
      SeriesStatus.updateStop => '断更',
      _ => null,
    };
  }

  /// 播放钮文案。目录失败不再是「重试加载」——重试在选集区块里；
  /// 这里只是不可播。
  String get _playLabel {
    if (!_episodesDone || !_historyDone) return '加载中…';
    if (_episodes.isEmpty) return _episodesFailed ? '暂不可播放' : '暂无剧集';
    if (_episodes[_currentIndex].disabled) return '暂不可播放';
    return _hasProgress ? '继续播放 · 第${_currentIndex + 1}集' : '立即播放';
  }

  bool get _playable =>
      _episodesDone &&
      _historyDone &&
      _episodes.isNotEmpty &&
      !_episodes[_currentIndex].disabled;

  /// 剧集主色混合到画布后的实色带顶，null 表示不出色带（灰色系 / 墨水屏）。
  Color? _bandTop(HomePalette palette) {
    final tint = seriesBandTint(_detail.seriesColorHex, palette);
    return tint == null ? null : Color.alphaBlend(tint, palette.canvas);
  }

  /// 实机状态行 = `episodeLabel · 播放量`，没有追更段（官方 `bp` 布局
  /// 只有集数与播放量）。
  String _statusLine() {
    final parts = <String>[];
    if (_detail.episodeLabel.isNotEmpty) parts.add(_detail.episodeLabel);
    if (_detail.playCount > 0) parts.add('${_detail.playLabel}次播放');
    return parts.join(' · ');
  }

  void _play(int index) {
    if (_episodes.isEmpty) return;
    final target = index.clamp(0, _episodes.length - 1);
    if (_episodes[target].disabled) {
      adaptiveShowSnackBar(context, const SnackBar(content: Text('该剧集暂不可播放')));
      return;
    }
    if (widget.onPlaySelection != null) {
      widget.onPlaySelection!(target, _episodes, _detail);
      return;
    }
    if (widget.onPlayEpisode != null) {
      widget.onPlayEpisode!(target);
      return;
    }
    unawaited(
      Navigator.push(
        context,
        appPageRoute<void>(
          builder: (_) => PlayerPage(
            bookId: widget.seriesId,
            kind: widget.kind,
            title: _titleText.isEmpty ? '第${target + 1}集' : _titleText,
            cover: _coverText,
            eps: _episodes,
            startIndex: target,
            shortSeries: true,
            initialSeriesDetail: _detail,
            historyStore: widget.historyStore,
          ),
        ),
      ),
    );
  }

  void _openOriginalBook(SeriesRelateBook book) {
    unawaited(
      openBookDetail(
        context,
        MediaItem(
          id: book.id,
          title: book.title,
          cover: book.cover,
          author: '',
          badge: '原著小说',
          ep: '',
          kind: 'book',
        ),
      ),
    );
  }

  void _openAllComments() {
    unawaited(
      PlayletCommentPanel.show(
        context,
        seriesId: widget.seriesId,
        total: _comments?.totalCount ?? _detail.commentCount,
      ),
    );
  }

  Future<void> _openRelatedSeries() async {
    final entry = await RelatedSeriesSheet.show(context, widget.seriesId);
    if (!mounted || entry == null) return;
    final open = widget.onOpenRelatedSeries;
    if (open != null) {
      open(entry);
      return;
    }
    unawaited(
      Navigator.of(context).push<void>(
        appPageRoute<void>(
          builder: (_) => SeriesDetailPage(
            seriesId: entry.id,
            kind: entry.kind,
            title: entry.title,
            cover: entry.cover,
            historyStore: widget.historyStore,
            seriesLoader: widget.seriesLoader,
            directoryLoader: widget.directoryLoader,
            commentLoader: widget.commentLoader,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = HomePalette.of(context);
    if (isGlassUi) return _glassPage(context);
    return AdaptiveScaffold(
      key: const ValueKey('series-detail-page'),
      backgroundColor: palette.canvas,
      body: Stack(
        children: [
          Positioned.fill(child: _backdrop(palette)),
          SafeArea(
            child: Column(
              children: [
                SeriesDetailTopBar(
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: CustomScrollView(
                    key: const ValueKey('series-detail-content'),
                    controller: _scroll,
                    slivers: [
                      SliverToBoxAdapter(child: _hero()),
                      SliverToBoxAdapter(child: _episodeSection()),
                      SliverToBoxAdapter(child: _introSection()),
                      SliverToBoxAdapter(child: _reviewsSection()),
                      if (_detail.originalBook != null)
                        SliverToBoxAdapter(
                          child: SeriesDetailBookSection(
                            book: _detail.originalBook!,
                            onOpen: () =>
                                _openOriginalBook(_detail.originalBook!),
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 顶部淡色带：只铺在状态栏 + 顶栏后面（高度 = 安全区顶 + 顶栏），在
  /// 顶栏下缘淡出到画布。墨水屏 / 灰色系时整页就是画布色。
  Widget _backdrop(HomePalette palette) {
    final top = _bandTop(palette);
    final height = MediaQuery.paddingOf(context).top + seriesDetailTopBarHeight;
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: palette.canvas)),
        if (top != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height,
            child: AdaptiveDecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [top, palette.canvas],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _hero() => ValueListenableBuilder<int>(
    valueListenable: ShelfStore.instance.listenable,
    builder: (context, _, _) => SeriesDetailHero(
      title: _titleText,
      coverUrl: ApiClient.instance.absoluteUrl(_coverText),
      statusLine: _statusLine(),
      categories: _detail.categories,
      playLabel: _playLabel,
      playEnabled: _playable,
      onPlay: () => _play(_currentIndex),
      saved: ShelfStore.instance.contains('video', widget.seriesId),
      shelfEnabled: widget.seriesId.isNotEmpty,
      shelfBusy: _shelfBusy,
      onToggleShelf: _toggleShelf,
    ),
  );

  Widget _episodeSection() => SeriesDetailEpisodes(
    episodes: _episodes,
    currentIndex: _currentIndex,
    watched: _watched,
    initialRange: _currentIndex ~/ _pageSize,
    pageSize: _pageSize,
    statusText: _episodes.isEmpty ? null : _episodeStatusText,
    hasRelatedSeries: _detail.hasRelatedSeries,
    onOpenRelatedSeries: _openRelatedSeries,
    loading: !_episodesDone,
    failed: _episodesFailed,
    onRetry: () => unawaited(_loadEpisodes()),
    onSelect: _play,
  );

  Widget _introSection() => SeriesDetailIntroSection(
    loading: !_detailDone,
    failed: _detailFailed,
    intro: _detail.intro,
    cast: _detail.cast,
    onRetry: () => unawaited(_loadDetail()),
  );

  Widget _reviewsSection() => SeriesDetailReviews(
    comments: _comments?.comments ?? const <PlayletComment>[],
    total: _comments?.totalCount ?? _detail.commentCount,
    loading: _commentsLoading,
    failed: _commentsFailed,
    onRetry: () => unawaited(_loadComments()),
    onShowAll: _openAllComments,
  );

  // ---------------------------------------------------------------------------
  // 玻璃版
  // ---------------------------------------------------------------------------

  /// iOS 结构重写：大标题 + 白卡信息块，而不是「色带 + 悬浮播放条 + 格子墙」。
  ///
  /// MD3 版的 hero 把封面、标题、状态、分类、播放条、收藏压成一个很高的
  /// 头图，再靠一条灰色渐变条做「播放按钮」；玻璃版把它们拆成结构化白卡：
  /// 封面 + 状态 + 分类 + 两颗按钮，选集与剧评都收进分组卡。这样页面上只
  /// 有「灰底 / 白卡 / 玻璃按钮」三层，与原生分组列表同构。
  Widget _glassPage(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final book = _detail.originalBook;
    return ApplePage(
      title: _titleText.isEmpty ? '短剧' : _titleText,
      subtitle: _statusLine().isEmpty ? null : _statusLine(),
      showBack: true,
      barActions: [
        GlassBarAction(
          icon: ShelfStore.instance.contains('video', widget.seriesId)
              ? Icons.bookmark_rounded
              : Icons.bookmark_border_rounded,
          onTap: _toggleShelf,
          label: '收藏',
          enabled: widget.seriesId.isNotEmpty,
          tintColor: ShelfStore.instance.contains('video', widget.seriesId)
              ? scheme.primary
              : null,
        ),
      ],
      // 卡片之间统一留 12：白卡本身没有外边距，直接排会在圆角处相切成
      // 「连体卡」，iOS 的分组卡永远是被灰底隔开的。
      slivers: [
        _glassHeroCard(scheme),
        const SizedBox(height: 12),
        _glassEpisodeCard(scheme),
        const SizedBox(height: 12),
        _glassIntroCard(scheme),
        const SizedBox(height: 20),
        _glassReviewCard(scheme),
        if (book != null) const SizedBox(height: 6),
        if (book != null)
          AppleGroup(
            children: [
              AppleRow(
                title: book.title,
                subtitle: '原著小说',
                leading: AppleIconBadge(
                  icon: Icons.menu_book_rounded,
                  color: glassIconColor('阅读'),
                ),
                showChevron: true,
                onTap: () => _openOriginalBook(book),
              ),
            ],
          ),
      ],
    );
  }

  Widget _glassHeroCard(ColorScheme scheme) {
    return ValueListenableBuilder<int>(
      valueListenable: ShelfStore.instance.listenable,
      builder: (context, _, _) {
        final saved = ShelfStore.instance.contains('video', widget.seriesId);
        return AppleCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 84,
                  height: 112,
                  child: ColoredBox(
                    color: scheme.surfaceContainerHighest,
                    child: _coverText.isEmpty
                        ? Icon(
                            Icons.movie_outlined,
                            size: 24,
                            color: scheme.onSurfaceVariant,
                          )
                        : Image.network(
                            ApiClient.instance.absoluteUrl(_coverText),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.movie_outlined,
                              size: 24,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 状态行已经作为大标题的副标题显示，卡内不再重复一次。
                    if (_detail.categories.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final c in _detail.categories.take(4))
                            _glassTag(scheme, c),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: _playable
                                ? () => _play(_currentIndex)
                                : null,
                            child: Container(
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _playable
                                    ? scheme.primary
                                    : scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.play_arrow_rounded,
                                    size: 20,
                                    color: _playable
                                        ? scheme.onPrimary
                                        : scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _playLabel,
                                    style: GlassType.callout.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: _playable
                                          ? scheme.onPrimary
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: widget.seriesId.isEmpty || _shelfBusy
                              ? null
                              : _toggleShelf,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              saved
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              size: 19,
                              color: saved
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _glassTag(ColorScheme scheme, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: GlassType.caption.copyWith(
          fontSize: 11.5,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _glassEpisodeCard(ColorScheme scheme) {
    final episodes = _episodes;
    final status = _episodes.isEmpty ? null : _episodeStatusText;
    return AppleCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '选集',
                style: GlassType.headline.copyWith(color: scheme.onSurface),
              ),
              const SizedBox(width: 8),
              if (status != null)
                Expanded(
                  child: Text(
                    status,
                    style: GlassType.footnote.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                const Spacer(),
              if (_detail.hasRelatedSeries)
                GestureDetector(
                  onTap: _openRelatedSeries,
                  child: Text(
                    '相关剧集',
                    style: GlassType.footnote.copyWith(color: scheme.primary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (!_episodesDone)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (episodes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _episodesFailed ? '剧集加载失败' : '暂无剧集',
                      style: GlassType.subhead.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (_episodesFailed)
                    AppleButton(
                      label: '重试',
                      small: true,
                      filled: false,
                      onPressed: () => unawaited(_loadEpisodes()),
                    ),
                ],
              ),
            )
          else
            // 按可用宽度算列数再均分：写死 46 宽时 9 个格子会超出卡内
            // 宽度几像素，最后一个被圆角裁掉半截。
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 8.0;
                final cols = ((constraints.maxWidth + gap) / (46 + gap))
                    .floor()
                    .clamp(4, 8);
                final cellWidth =
                    (constraints.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var i = 0; i < episodes.length; i++)
                      SizedBox(
                        width: cellWidth,
                        child: _glassEpisodeCell(scheme, i, episodes[i]),
                      ),
                  ],
                );
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _glassEpisodeCell(ColorScheme scheme, int index, Chapter episode) {
    final selected = index == _currentIndex;
    final watched = _watched.contains(index);
    final disabled = episode.disabled;
    final fg = selected
        ? scheme.onPrimary
        : disabled
        ? scheme.onSurfaceVariant.withValues(alpha: 0.4)
        : scheme.onSurface;
    return GestureDetector(
      onTap: () => _play(index),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary
              : (watched ? scheme.surfaceContainerHighest : scheme.surface),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? Colors.transparent : scheme.outlineVariant,
            width: 0.5,
          ),
        ),
        child: Text(
          '${index + 1}',
          style: GlassType.subhead.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: fg,
          ),
        ),
      ),
    );
  }

  Widget _glassIntroCard(ColorScheme scheme) {
    if (!_detailDone) {
      return const AppleCard(
        child: SizedBox(
          height: 64,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    final intro = _detail.intro.trim();
    return AppleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '简介',
            style: GlassType.headline.copyWith(color: scheme.onSurface),
          ),
          const SizedBox(height: 8),
          Text(
            intro.isEmpty ? (_detailFailed ? '简介加载失败' : '暂无简介') : intro,
            style: GlassType.subhead.copyWith(
              color: intro.isEmpty ? scheme.onSurfaceVariant : scheme.onSurface,
              height: 1.55,
            ),
          ),
          if (_detail.cast.isNotEmpty) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _detail.cast.length,
                separatorBuilder: (_, _) => const SizedBox(width: 16),
                itemBuilder: (context, i) {
                  final member = _detail.cast[i];
                  return SizedBox(
                    width: 56,
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: scheme.surfaceContainerHighest,
                          child: Text(
                            member.initial,
                            style: GlassType.subhead.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          member.actor,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GlassType.caption.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _glassReviewCard(ColorScheme scheme) {
    final comments = _comments?.comments ?? const <PlayletComment>[];
    final total = _comments?.totalCount ?? _detail.commentCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppleSectionHeader(
          '剧评',
          trailing: GestureDetector(
            onTap: _openAllComments,
            child: Text(
              total > 0 ? '全部 $total' : '全部',
              style: GlassType.footnote.copyWith(color: scheme.primary),
            ),
          ),
        ),
        if (_commentsLoading)
          const AppleCard(
            child: SizedBox(
              height: 56,
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (comments.isEmpty)
          AppleCard(
            child: Text(
              _commentsFailed ? '剧评加载失败' : '还没有剧评',
              style: GlassType.subhead.copyWith(color: scheme.onSurfaceVariant),
            ),
          )
        else
          AppleGroup(
            dividerIndent: GlassMetrics.pagePadding,
            children: [
              for (final c in comments.take(3))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: scheme.surfaceContainerHighest,
                        child: Text(
                          c.userName.isEmpty ? '读' : c.userName.substring(0, 1),
                          style: GlassType.caption.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.userName.isEmpty ? '匿名观众' : c.userName,
                              style: GlassType.footnote.copyWith(
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              c.text,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: GlassType.subhead.copyWith(
                                color: scheme.onSurface,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  // ---- 收藏 ----

  Future<void> _toggleShelf() async {
    if (_shelfBusy) return;
    final shelf = ShelfStore.instance;
    if (!shelf.isReady) {
      adaptiveShowSnackBar(
        context,
        const SnackBar(content: Text('本地收藏暂不可用，请稍后重试')),
      );
      return;
    }
    setState(() => _shelfBusy = true);
    try {
      final added = await shelf.toggle(
        MediaItem(
          id: widget.seriesId,
          seriesId: widget.seriesId,
          title: _titleText,
          cover: _coverText,
          author: '',
          badge: '短剧',
          ep: _detail.episodeLabel,
          kind: 'video',
        ),
      );
      if (!mounted) return;
      adaptiveShowSnackBar(
        context,
        SnackBar(content: Text(added ? '已收藏到本机书架' : '已取消收藏')),
      );
    } catch (_) {
      if (!mounted) return;
      adaptiveShowSnackBar(context, const SnackBar(content: Text('收藏失败，请重试')));
    } finally {
      if (mounted) setState(() => _shelfBusy = false);
    }
  }
}
