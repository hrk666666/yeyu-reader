// Upstream source: Wenku8_Flutter rev ebcd7f1
//   lib/reading_statistics_page.dart (ArchiveFeaturePage shell, ArchiveSection
//     section rhythm, featurePadding, _muted, _section spacing)
// Mechanical substitutions:
// - `ReadingStatisticsData` (range picker, bookmarks, collection, touch
//   modules) is not ported wholesale. The page renders the upstream overview
//   sections fqapp's stores can fill: 阅读总览 (累计/活跃/本周/今日, plus the
//   「当前文库」 block fed by ShelfStore and the reading-history ranking),
//   阅读节律, 阅读日历, 读得最多. No upstream-only statistic (bookmarks,
//   light notes, online-book counts) is invented.
// - 「当前文库」 reads `ShelfStore.records()` and `ReadingStats.rank` (books
//   with history or recorded time); the page layer only, no service changes.
// - The category `GlassDock` is not mounted: fqapp opens statistics as a
//   standalone route above the app shell, and every remaining section fits a
//   single scroll. Upstream's module configuration sheet has no fqapp
//   counterpart and is therefore absent rather than faked.
// - `appText`/`NovelMotion` substitutions match the rest of the shared layer;
//   charts come from `lib/widgets/wenku/reading_charts.dart`.
// - The existing store reload / visibility gating (TickerMode, debounce,
//   history + read-time listeners) is unchanged.
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/media_item.dart';
import '../models/reading_stats.dart';
import '../services/book_open_preferences.dart';
import '../services/library_store.dart';
import '../services/media_history_store.dart';
import '../services/shelf_store.dart';
import '../services/ui_style.dart';
import '../widgets/apple/apple_page.dart';
import '../widgets/apple/apple_ui.dart';
import '../widgets/mine/mine_heatmap.dart';
import '../widgets/mine/mine_summary.dart';
import '../widgets/mine/mine_top_books.dart';
import '../widgets/wenku/reading_charts.dart';
import '../widgets/wenku/wenku_ui.dart';
import 'detail_page.dart';

/// 统计：沿用 Wenku8 Flutter 的档案页骨架与图表语汇，数据来自 fqapp 本机
/// 阅读历史与阅读时长。
class ReadingStatisticsPage extends StatefulWidget {
  const ReadingStatisticsPage({super.key});

  @override
  State<ReadingStatisticsPage> createState() => _ReadingStatisticsPageState();
}

class _ReadingStatisticsPageState extends State<ReadingStatisticsPage> {
  static const _rhythmDays = 30;

  ReadingStats _stats = ReadingStats.empty;
  int _shelfBooks = 0;
  bool _loading = true;
  late final Listenable _historyChanges;
  late final Listenable _readTimeChanges;
  late final Listenable _shelfChanges;
  Timer? _reloadTimer;
  bool _visible = false;
  bool _storeDirty = true;
  int _rhythmSelected = _rhythmDays - 1;

  @override
  void initState() {
    super.initState();
    _historyChanges = LibraryStore.instance.historyListenable
      ..addListener(_scheduleStoreReload);
    _readTimeChanges = LibraryStore.instance.readTimeListenable
      ..addListener(_scheduleStoreReload);
    _shelfChanges = ShelfStore.instance.listenable
      ..addListener(_scheduleStoreReload);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasVisible = _visible;
    _visible = TickerMode.valuesOf(context).enabled;
    if (!_visible) {
      _reloadTimer?.cancel();
      _reloadTimer = null;
    } else if (!wasVisible || _storeDirty) {
      _reloadFromStore();
    }
  }

  @override
  void dispose() {
    _reloadTimer?.cancel();
    _historyChanges.removeListener(_scheduleStoreReload);
    _readTimeChanges.removeListener(_scheduleStoreReload);
    _shelfChanges.removeListener(_scheduleStoreReload);
    super.dispose();
  }

  void _scheduleStoreReload() {
    _storeDirty = true;
    _reloadTimer?.cancel();
    _reloadTimer = null;
    if (!_visible) return;
    _reloadTimer = Timer(const Duration(milliseconds: 250), _reloadFromStore);
  }

  void _reloadFromStore() {
    if (!mounted || !_visible) return;
    _reloadTimer?.cancel();
    _reloadTimer = null;
    _storeDirty = false;
    final store = LibraryStore.instance;
    final stats = ReadingStats.from(
      history: store.historySnapshot(),
      readTime: store.readTimeSnapshot(),
      readTimeKinds: store.readTimeKindSnapshot(),
    );
    setState(() {
      _stats = stats;
      _shelfBooks = ShelfStore.instance.records().length;
      _loading = false;
    });
  }

  void _openEntry(Map<String, dynamic> entry) {
    openBookDetail(
      context,
      MediaItem(
        id: historyContentId(entry),
        title: '${entry['title'] ?? ''}',
        cover: '${entry['cover'] ?? ''}',
        author: '${entry['author'] ?? ''}',
        badge: '',
        ep: '',
        kind: '${entry['kind'] ?? 'book'}',
        seriesId: entry['seriesId']?.toString(),
        episodeId: entry['episodeId']?.toString(),
      ),
      entry: BookOpenEntry.shelf,
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    if (isGlassUi) return _glassPage(context, today);
    return ArchiveFeaturePage(
      title: '统计',
      code: 'PERSONAL / READING RECORDS',
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              key: const ValueKey('reading-statistics-list'),
              padding: featurePadding(context),
              children: [
                MineSummary(stats: _stats, today: today),
                const SizedBox(height: 30),
                MineLibraryOverview(
                  today: today,
                  shelfBooks: _shelfBooks,
                  readingBooks: _stats.rank.length,
                ),
                const SizedBox(height: 34),
                _rhythm(context, today),
                const SizedBox(height: 34),
                MineHeatmap(stats: _stats, today: today),
                const SizedBox(height: 34),
                MineTopBooks(rank: _stats.rank, onOpen: _openEntry),
              ],
            ),
    );
  }

  // ---------------------------------------------------------------------------
  // 玻璃版
  // ---------------------------------------------------------------------------

  /// iOS 版式：每个统计块是一张白卡，块内用「大数字 + 说明」的层级。
  ///
  /// MD3 版是档案纸上的「荧光笔标注」：标签带黄底、数字用强调色。那套语汇
  /// 在 iOS 里没有对应物——系统「屏幕使用时间」就是白卡 + 大号数字 + 灰说明。
  Widget _glassPage(BuildContext context, DateTime today) {
    if (_loading) {
      return const ApplePage(
        title: '统计',
        showBack: true,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final stats = _stats;
    final activeDays = stats.dayMinutes.values.where((v) => v > 0).length;
    return ApplePage(
      title: '统计',
      showBack: true,
      body: ListView(
        padding: EdgeInsets.only(
          // 显式 padding 会顶掉 MediaQuery 的 contentInset，所以顶部内缩
          // 必须自己给——否则整页从导航栏底下开始，返回键直接压在卡片上。
          top: ApplePage.chromeTopOf(context) + 4,
          bottom: MediaQuery.paddingOf(context).bottom + 28,
        ),
        children: [
          AppleCard(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '本机累计阅读时长',
                  style: GlassType.footnote.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  formatReadingDuration(stats.totalMinutes),
                  // 不加 tabularFigures：中文系统字体没有等宽数字表，指定后
                  // Skia 会退到「合成加粗 + 逐字定位」，屏上是双影。
                  style: GlassType.largeTitle.copyWith(
                    fontSize: 40,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppleCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _glassMetricRow(scheme, [
                  ('活跃天数', '$activeDays', '天'),
                  ('连续阅读', '${stats.streakDays(today)}', '天'),
                ]),
                Container(
                  height: GlassMetrics.hairline,
                  margin: const EdgeInsets.only(left: 18),
                  color: scheme.outlineVariant,
                ),
                _glassMetricRow(scheme, [
                  (
                    '今日阅读',
                    formatReadingDuration(
                      stats.minutesOn(today),
                    ).replaceAll(' ', ''),
                    '',
                  ),
                  (
                    '本周阅读',
                    formatReadingDuration(
                      stats.weekMinutes(today),
                    ).replaceAll(' ', ''),
                    '',
                  ),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const AppleSectionHeader('当前文库'),
          AppleCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _glassMetricRow(scheme, [
                  ('藏书', '$_shelfBooks', '本'),
                  ('有阅读记录', '${stats.rank.length}', '本'),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const AppleSectionHeader('阅读节律'),
          _glassRhythm(today),
          const SizedBox(height: 22),
          const AppleSectionHeader('阅读日历'),
          AppleCard(
            child: MineHeatmap(stats: stats, today: today),
          ),
          const SizedBox(height: 22),
          const AppleSectionHeader('读得最多'),
          MineTopBooks(rank: stats.rank, onOpen: _openEntry),
        ],
      ),
    );
  }

  Widget _glassMetricRow(
    ColorScheme scheme,
    List<(String, String, String)> cells,
  ) {
    return Row(
      children: [
        for (final (label, value, unit) in cells)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GlassType.caption.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        value,
                        style: GlassType.title2.copyWith(
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (unit.isNotEmpty) ...[
                        const SizedBox(width: 2),
                        Text(
                          unit,
                          style: GlassType.footnote.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _glassRhythm(DateTime today) {
    final scheme = Theme.of(context).colorScheme;
    final dates = [
      for (var back = _rhythmDays - 1; back >= 0; back--)
        DateTime(today.year, today.month, today.day - back),
    ];
    final minutes = [for (final day in dates) _stats.minutesOn(day)];
    final averages = <double?>[
      for (var i = 0; i < minutes.length; i++)
        i < 6 ? null : _averageOf(minutes.sublist(i - 6, i + 1)),
    ];
    final selected = _rhythmSelected.clamp(0, dates.length - 1);
    return AppleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 图表内部固定 204 高（含 X 轴标签），外面再压高度会把轴标签
          // 顶到下一行。
          SizedBox(
            height: 204,
            child: ReadingRhythmChart(
              dates: dates,
              minutes: minutes,
              averageMinutes: averages,
              selectedIndex: selected,
              onSelected: (index) => setState(() => _rhythmSelected = index),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${dates[selected].year}年${dates[selected].month}月'
                  '${dates[selected].day}日',
                  style: GlassType.footnote.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                formatReadingDuration(minutes[selected]),
                style: GlassType.subhead.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _rhythm(BuildContext context, DateTime today) {
    final scheme = Theme.of(context).colorScheme;
    final dates = [
      for (var back = _rhythmDays - 1; back >= 0; back--)
        DateTime(today.year, today.month, today.day - back),
    ];
    // The rhythm treats a day with no measured minutes as zero so the 7-day
    // average is defined at every point; the calendar is where fqapp encodes
    // "recorded zero" versus "no record" separately (a day-map key).
    final minutes = [for (final day in dates) _stats.minutesOn(day)];
    final averages = <double?>[
      for (var i = 0; i < minutes.length; i++)
        i < 6 ? null : _averageOf(minutes.sublist(i - 6, i + 1)),
    ];
    final selected = _rhythmSelected.clamp(0, dates.length - 1);
    final selectedMinutes = minutes[selected];
    final muted =
        Theme.of(context).textTheme.bodySmall?.copyWith(
          height: 1.4,
          color: scheme.onSurfaceVariant,
        ) ??
        const TextStyle(height: 1.4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ArchiveSection(title: '阅读节律', code: 'READING / RHYTHM'),
        const SizedBox(height: 22),
        ReadingRhythmChart(
          dates: dates,
          minutes: minutes,
          averageMinutes: averages,
          selectedIndex: selected,
          onSelected: (index) => setState(() => _rhythmSelected = index),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: AppText(
                '${dates[selected].year}年${dates[selected].month}月'
                '${dates[selected].day}日',
                style: muted,
              ),
            ),
            if (selectedMinutes > 0)
              Flexible(
                child: AppText(
                  formatReadingDuration(selectedMinutes),
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
          ],
        ),
      ],
    );
  }

  static double _averageOf(List<double> values) =>
      values.fold<double>(0, (sum, value) => sum + value) / values.length;
}
