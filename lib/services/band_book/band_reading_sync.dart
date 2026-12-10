import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../library_store.dart';
import '../shelf_store.dart';
import '../../models/media_item.dart';
import 'band_book_remote.dart';

/// 同步方向。与弦电子书手机端的三种模式同名同义：
/// - [auto]：进度取两端更靠后的一个，时长按天取较大值（等价于双向取并集）
/// - [bandToPhone]：手环单向写回手机
/// - [phoneToBand]：手机单向写入手环
enum BandSyncMode { auto, bandToPhone, phoneToBand }

/// 一本书同步完的结果，页面直接拿来拼文案。
@immutable
class BandSyncOutcome {
  const BandSyncOutcome({
    required this.title,
    this.ok = true,
    this.error,
    this.progressSource,
    this.chapterIndex,
    this.secondsMerged = 0,
    this.secondsPushed = 0,
    this.bookmarkCount = 0,
  });

  final String title;
  final bool ok;
  final String? error;

  /// 进度最终来自哪一端：`phone` / `band` / null（都没读过）。
  final String? progressSource;
  final int? chapterIndex;

  /// 从手环补进手机的秒数。
  final int secondsMerged;

  /// 从手机推到手环的秒数。
  final int secondsPushed;
  final int bookmarkCount;

  String get summary {
    if (!ok) return '$title：${error ?? '同步失败'}';
    final parts = <String>[];
    if (chapterIndex != null) {
      final from = progressSource == 'band' ? '手环' : '手机';
      parts.add('进度取$from第 ${chapterIndex! + 1} 章');
    }
    if (secondsMerged > 0) parts.add('补入 ${_minutes(secondsMerged)}');
    if (secondsPushed > 0) parts.add('推送 ${_minutes(secondsPushed)}');
    if (bookmarkCount > 0) parts.add('$bookmarkCount 个书签');
    return parts.isEmpty ? '$title：两端数据一致' : '$title：${parts.join('，')}';
  }

  static String _minutes(int seconds) =>
      seconds < 60 ? '$seconds 秒' : '${(seconds / 60).round()} 分钟';
}

/// 把「手环阅读数据」与「手机本地阅读数据」对齐。
///
/// 手环端没有时间戳（进度只有 `chapterIndex/offsetInChapter`），所以
/// [BandSyncMode.auto] 的进度判定只能按「读得更远」——这与弦电子书手机端
/// 的默认策略一致（它比对的是同一套字段）。
class BandReadingSync {
  BandReadingSync(this.remote);

  final BandReadingPort remote;

  LibraryStore get _store => LibraryStore.instance;

  /// 按 id 找本地历史条目；没有则返回 null（视为「手机没读过」）。
  ///
  /// 命中后返回的表里带 `id` 字段（= 历史 box 的键），回写时必须用这个键，
  /// 不能想当然用 bookId——本地导入书等场景两者可能不同。
  Map<String, dynamic>? _historyFor(String bookId) {
    for (final entry in _store.historySnapshot()) {
      if (entry['id'] == bookId || entry['contentId'] == bookId) return entry;
    }
    return null;
  }

  /// 同步一本书。[title] 是手环上的书名（= 传书时用的 filename），
  /// [bookId] 是手机端书目 id。[item] 用于把同步过的书补进手机书架
  /// （「同步的书双端都必须添加到书架」）。
  Future<BandSyncOutcome> syncBook({
    required String title,
    required String bookId,
    required int chapterCount,
    MediaItem? item,
    BandSyncMode progressMode = BandSyncMode.auto,
    BandSyncMode timeMode = BandSyncMode.auto,
    List<String>? chapterIds,
    List<int>? chapterLeadOffsets,
  }) async {
    if (chapterCount <= 0) {
      return BandSyncOutcome(title: title, ok: false, error: '目录为空');
    }

    final band = await remote.readingData(title);

    final history = _historyFor(bookId);
    final phoneChapter = (history?['episode'] as num?)?.toInt();
    final phoneOffset = (history?['textOffset'] as num?)?.toInt() ?? 0;
    final phoneDays = _store.readTimeSnapshot()[bookId] ?? const <String, double>{};

    // 两端什么都没有才是「没得同步」。旧实现在手环无记录时直接早退，
    // 手机→手环方向的推送永远走不到——「双端进度同步完全不可用」的根因。
    final bandEmpty =
        !band.hasProgress &&
        !band.hasTime &&
        band.dailySeconds.isEmpty &&
        band.bookmarks.isEmpty;
    final phoneEmpty = phoneChapter == null && phoneDays.isEmpty;
    if (bandEmpty && phoneEmpty) {
      return BandSyncOutcome(title: title);
    }

    var outcome = BandSyncOutcome(
      title: title,
      bookmarkCount: band.bookmarks.length,
    );

    // ---- 进度 ----
    final bandChapter = band.chapterIndex;
    // 手环只报章节序号；先翻译成手机目录里的章节 id（越界按章数截断）。
    final bandClamped = bandChapter?.clamp(0, chapterCount - 1);
    final targetChapterId =
        bandClamped != null &&
            chapterIds != null &&
            bandClamped < chapterIds.length
        ? chapterIds[bandClamped]
        : null;
    final phoneChapterId = history?['chapterId']?.toString();
    // 章内位置的两端口径：手环是「无标题正文」的 UTF-16LE 字节偏移，手机
    // `textOffset` 是 `[标题块, ...正文块]` 的 source 下标。先换单位再平移
    // 一个标题长度，两端数字才落在同一坐标系里（否则固定偏一个标题）。
    final bandLead = _leadFor(chapterLeadOffsets, bandClamped);
    final phoneLead = _leadFor(chapterLeadOffsets, phoneChapter);
    final bandTextOffset =
        bandLead + bandBytesToTextOffset(band.offsetInChapter);
    // 历史遗留脏数据：早前同步只改 episode、不动 chapterId，于是记录变成
    // 「章节号是第 6 章，章节 id 还是第 2 章」。这种记录不会再被 bandAhead
    // 触发回写（章节号已经相等），必须单独修 id，否则升级后照样打不开
    // 手环上读到的那一章。
    final staleChapterId =
        bandChapter != null &&
        bandClamped == phoneChapter &&
        targetChapterId != null &&
        phoneChapterId != null &&
        phoneChapterId != targetChapterId;
    String? source;
    var targetChapter = phoneChapter;
    var applyToPhone = false;
    var pushToBand = false;

    if (bandChapter != null || phoneChapter != null) {
      // 同章同位置也会因为单位/坐标不同被判成「有差异」，两端会互相推来
      // 推去——上面已经统一到手机 source 坐标，这里直接比。
      final bandAhead = _isAhead(
        bandChapter: bandChapter,
        bandOffset: bandTextOffset,
        phoneChapter: phoneChapter,
        phoneOffset: phoneOffset,
      );
      // 两端读过但位置不同才算「有差异」；完全一致时跳过回写。
      final differs =
          bandChapter != phoneChapter || bandTextOffset != phoneOffset;
      switch (progressMode) {
        case BandSyncMode.bandToPhone:
          applyToPhone = bandChapter != null && bandAhead;
        case BandSyncMode.phoneToBand:
          // 单向强推：只要手环与手机不一致就以手机为准。
          pushToBand = phoneChapter != null && differs;
        case BandSyncMode.auto:
          applyToPhone = bandChapter != null && bandAhead;
          // 手机读得更远时也要推回手环——同章但滚动更远同样算更远。
          pushToBand = phoneChapter != null && !bandAhead && differs;
      }
    }

    if (applyToPhone && bandClamped != null) {
      final fraction = ((bandClamped + 1) / chapterCount).clamp(0.0, 1.0);
      await _writePhoneProgress(
        history: history,
        bookId: bookId,
        title: title,
        episode: bandClamped,
        fraction: fraction,
        chapterCount: chapterCount,
        textOffset: bandTextOffset,
        // 手环只报章节序号，手机端要按自己的目录映射 itemId。缺映射时
        // 传 null：写入端会清掉旧 chapterId，让续读回落到 episode——
        // 保留旧值会让阅读器永远打开上次同步前读的那一章。
        chapterId: targetChapterId,
        item: item,
      );
      targetChapter = bandClamped;
      source = 'band';
    } else if (phoneChapter != null) {
      targetChapter = phoneChapter;
      source = 'phone';
      if (staleChapterId) {
        await _repairPhoneChapterId(
          history: history,
          bookId: bookId,
          chapterId: targetChapterId,
          // 旧记录里的 textOffset 属于旧章节，换章后必然错位：一并换成
          // 手环上报的那一章内的位置。
          textOffset: bandTextOffset,
        );
      }
    }

    // 手环侧待写快照：进度与时长是两次推送，必须在同一条累计快照上
    // 递进，否则后一次会把前一次的字段覆盖回旧值（进度被时长推送回退）。
    var remoteData = band;

    if (pushToBand) {
      remoteData = remoteData.copyWith(
        chapterIndex: phoneChapter,
        // 反向同样要换单位再换坐标系：手机 source 坐标减掉标题长度，才是
        // 手环章节文件里的字符位置；按字节 seek 时要再乘 2。
        offsetInChapter: textOffsetToBandBytes(
          math.max(0, phoneOffset - phoneLead),
        ),
        // 手机像素位置到手环没有意义：手环已按 offsetInChapter 定位到段落，
        // 再叠加一个「手机像素」的滚动量会直接滚过头。归零停在段首。
        scrollOffset: 0,
      );
      final ok = await remote.pushReadingData(title, remoteData);
      if (!ok) {
        return BandSyncOutcome(
          title: title,
          ok: false,
          error: '写入手环进度失败',
        );
      }
      // 同步的书双端都必须添加到书架：手机侧补架（手环侧由传输/同步
      // 命令在手环端写入 bookshelf.json，双端并集）。
      await _ensureShelf(item, bookId: bookId, title: title);
    }

    // ---- 阅读时长（按天取较大值）----
    var mergedSeconds = 0;
    var pushedSeconds = 0;

    if (band.hasTime || phoneDays.isNotEmpty) {
      final bandDays = band.dailySeconds;
      final allDays = <String>{...bandDays.keys, ...phoneDays.keys};

      if (timeMode != BandSyncMode.phoneToBand) {
        // 手环 → 手机：只补「手环比手机多」的差额，逐日累加保证幂等。
        for (final day in allDays) {
          final bandSeconds = bandDays[day] ?? 0;
          final phoneSeconds = (phoneDays[day] ?? 0).round();
          final delta = bandSeconds - phoneSeconds;
          if (delta <= 0) continue;
          await _store.accumulateReadTime(
            bookId,
            'book',
            delta.toDouble(),
            at: _parseDay(day),
          );
          mergedSeconds += delta;
        }
      }

      if (timeMode != BandSyncMode.bandToPhone) {
        final merged = Map<String, int>.from(bandDays);
        var changed = false;
        for (final entry in phoneDays.entries) {
          final phoneSeconds = entry.value.round();
          if (phoneSeconds > (merged[entry.key] ?? 0)) {
            merged[entry.key] = phoneSeconds;
            changed = true;
          }
        }
        if (changed) {
          final total = merged.values.fold<int>(0, (sum, value) => sum + value);
          remoteData = remoteData.copyWith(
            totalSeconds: total,
            dailySeconds: merged,
            sessionCount: math.max(remoteData.sessionCount, merged.length),
          );
          final ok = await remote.pushReadingData(title, remoteData);
          if (ok) {
            pushedSeconds = total - band.totalSeconds;
            if (pushedSeconds < 0) pushedSeconds = 0;
          }
        }
      }
    }

    outcome = BandSyncOutcome(
      title: title,
      progressSource: source,
      chapterIndex: targetChapter,
      secondsMerged: mergedSeconds,
      secondsPushed: pushedSeconds,
      bookmarkCount: band.bookmarks.length,
    );
    return outcome;
  }

  /// 批量同步。[onProgress] 每完成一本回调一次（当前序号从 0 起）。
  Future<List<BandSyncOutcome>> syncAll(
    List<BandSyncTarget> targets, {
    BandSyncMode progressMode = BandSyncMode.auto,
    BandSyncMode timeMode = BandSyncMode.auto,
    void Function(int done, int total, BandSyncOutcome outcome)? onProgress,
    bool Function()? cancelled,
  }) async {
    final results = <BandSyncOutcome>[];
    for (var i = 0; i < targets.length; i++) {
      if (cancelled?.call() ?? false) break;
      final target = targets[i];
      final outcome = await syncBook(
        title: target.title,
        bookId: target.bookId,
        chapterCount: target.chapterCount,
        item: target.item,
        chapterIds: target.chapterIds,
        chapterLeadOffsets: target.chapterLeadOffsets,
        progressMode: progressMode,
        timeMode: timeMode,
      );
      results.add(outcome);
      onProgress?.call(i + 1, targets.length, outcome);
    }
    return results;
  }

  /// 把手环进度落进手机历史。
  ///
  /// 关键修复：`LibraryStore.updateProgress` 在记录不存在时会静默丢弃写入，
  /// 而「手机从没读过这本书」恰恰是手环进度最常见的归宿——进度就这样
  /// 消失了。这里改为「合并整条快照 + addHistory upsert」：
  /// - 记录存在：保留原字段（封面 / 来源标记），按手环进度更新；
  /// - 记录不存在：直接创建一条完整历史，书架立刻可见。
  /// 顺带把 `offsetInChapter` 换算成 `textOffset`，续读位置不再丢。
  ///
  /// [chapterId] 是目标章节在**手机目录**里的 itemId。手环端只有章节序号，
  /// 这一步是唯一能把序号翻译成手机上「哪一章」的地方。
  Future<void> _writePhoneProgress({
    required Map<String, dynamic>? history,
    required String bookId,
    required String title,
    required int episode,
    required double fraction,
    required int chapterCount,
    required int textOffset,
    required String? chapterId,
    MediaItem? item,
  }) async {
    // 回写必须用历史 box 的真实键（_historyFor 命中时可能与 bookId 不同）。
    final id = history?['id']?.toString() ?? bookId;
    final merged = <String, dynamic>{
      ...?history,
      'id': id,
      'kind': history?['kind'] ?? 'book',
      'title': title,
      'bookId': bookId,
      'episode': episode,
      'progress': fraction,
      'chapterCount': chapterCount,
      'textOffset': textOffset,
      // source offset 口径：阅读器 restore 只认这一版，别再用 position 兜底。
      'positionVersion': 2,
      'time': DateTime.now().millisecondsSinceEpoch,
    }..removeWhere((key, _) => key == 'position' || key == 'maxScroll');
    // 进度换章后旧 chapterId 必须跟着换或直接清掉：续读解析（
    // resumeEpisodeIndex）优先按 chapterId 匹配目录，留着旧 id 就会
    // 「同步报告第 6 章，阅读器仍打开第 2 章」。
    if (chapterId != null && chapterId.isNotEmpty) {
      merged['chapterId'] = chapterId;
    } else {
      merged.remove('chapterId');
    }
    await _store.addHistory(merged);
    // 同步的书双端都必须添加到书架：手环进度落进手机时同步补架。
    await _ensureShelf(item, bookId: bookId, title: title);
  }

  /// 只把记录的 `chapterId`（以及可选的章内位置）换成手环上报的那一章，
  /// 其他字段一律不动。
  ///
  /// 专门修「episode 已经是手环那一章、chapterId 还停在老章节」的历史记录。
  /// 不动 `time`：这只是修补，不该把书架的「最近阅读」排序顶到最前。
  Future<void> _repairPhoneChapterId({
    required Map<String, dynamic>? history,
    required String bookId,
    required String chapterId,
    int? textOffset,
  }) async {
    if (history == null) return;
    final id = history['id']?.toString() ?? bookId;
    await _store.addHistory({
      ...history,
      'id': id,
      'chapterId': chapterId,
      if (textOffset != null) ...{
        'textOffset': textOffset,
        'positionVersion': 2,
      },
    });
  }

  /// 第 [chapter] 章正文在阅读器 source 坐标里的起点。
  ///
  /// 缺目录（或越界）时退化成 0：位置会整体偏一个标题长度，但不会越界，
  /// 比拿错章节的 lead 安全。
  static int _leadFor(List<int>? leads, int? chapter) {
    if (leads == null || chapter == null) return 0;
    if (chapter < 0 || chapter >= leads.length) return 0;
    final lead = leads[chapter];
    return lead > 0 ? lead : 0;
  }

  /// 同步过的书必须出现在手机书架上（幂等：已在架则不动）。
  Future<void> _ensureShelf(MediaItem? item, {required String bookId, required String title}) async {
    final target = item ??
        MediaItem(
          id: bookId,
          title: title,
          cover: '',
          author: '',
          badge: '',
          ep: '',
          kind: 'book',
        );
    if (ShelfStore.instance.containsItem(target)) return;
    await ShelfStore.instance.add(target);
  }

  /// 手环端的 `offsetInChapter` 是**字节**偏移：手环把章节正文按 UTF-16LE
  /// 落盘，`readFileText` 也是按字节 seek，1 个 code unit = 2 字节。
  /// 手机端 `textOffset` 是 Dart 字符串的 code unit 下标。
  ///
  /// 两边不换算会出现两种症状：手环报 40% 位置，手机按 80% 恢复（多半被
  /// clamp 到章末）；同章同位置也会因为数字不等被判成「有差异」，两端
  /// 每次同步互相推。
  static int bandBytesToTextOffset(int bytes) => bytes <= 0 ? 0 : bytes ~/ 2;

  static int textOffsetToBandBytes(int offset) => offset <= 0 ? 0 : offset * 2;

  static bool _isAhead({
    required int? bandChapter,
    required int bandOffset,
    required int? phoneChapter,
    required int phoneOffset,
  }) {
    if (bandChapter == null) return false;
    if (phoneChapter == null) return true;
    if (bandChapter != phoneChapter) return bandChapter > phoneChapter;
    return bandOffset > phoneOffset;
  }

  static DateTime _parseDay(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return DateTime.now();
    final year = int.tryParse(parts[0]) ?? 1970;
    final month = int.tryParse(parts[1]) ?? 1;
    final day = int.tryParse(parts[2]) ?? 1;
    return DateTime(year, month, day, 12);
  }
}

/// 一本书在同步批次里的定位信息。
@immutable
class BandSyncTarget {
  const BandSyncTarget({
    required this.title,
    required this.bookId,
    required this.chapterCount,
    this.chapterIds = const [],
    this.chapterLeadOffsets = const [],
    this.item,
  });

  /// 手环上的书名。
  final String title;

  /// 手机端书目 id（阅读进度 / 时长按这个键存）。
  final String bookId;
  final int chapterCount;

  /// 手机目录里每章的 itemId，按章程序号索引。手环只报序号，落库时要靠它
  /// 写回 `chapterId`，否则续读会一直按旧 id 打开上一章。
  final List<String> chapterIds;

  /// 每章正文在阅读器 source 坐标里的起点（标题长度 + 1），按章程序号
  /// 索引。手环章节文件不含标题行，章内位置换算要靠它平移。
  final List<int> chapterLeadOffsets;

  /// 对应的书架条目；同步过的书补进手机书架时用。
  final MediaItem? item;
}
