// 截图验收专用：依赖外部参数的页面用离线假数据构造，让它们在 Flutter
// 页面树里真实渲染（不是占位图）。只在 debug + YEYU_SCREENSHOT=1 下由
// screenshot_routes.dart 引用，发布版不参与编译产物行为。
import 'dart:async';
import 'dart:io' show Directory, File;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../models/author_profile.dart';
import '../models/book_comment.dart';
import '../models/channel_tab.dart';
import '../models/chapter_ideas.dart';
import '../models/chapter_media.dart';
import '../models/media_item.dart';
import '../models/playlet_comment.dart';
import '../models/series_detail.dart';
import '../services/chapter_cache_store.dart';
import '../services/drama_download_store.dart';
import '../services/drama_downloader.dart';
import '../services/library_store.dart';
import '../services/native_player.dart';
import '../services/episode_source_cache.dart';
import '../pages/audio_page.dart';
import '../pages/author_page.dart';
import '../pages/cached_dramas_page.dart';
import '../pages/drama_page.dart';
import '../pages/comic_reader_page.dart';
import '../pages/detail_page.dart';
import '../pages/listen_mode_page.dart';
import '../pages/player_page.dart';
import '../pages/reader_page.dart';
import '../pages/series_detail_page.dart';
import '../pages/shuqi_detail_page.dart';

// ---------- 最小内存实现：避免截图时读写真实 Hive / 联网 ----------

class _ShotReaderStore implements ReaderStore {
  Map<String, dynamic>? entry;
  final Map<String, Set<String>> _watched = {};

  @override
  Future<Map<String, dynamic>?> historyEntry(String id) async => entry;
  @override
  Future<void> addHistory(Map<String, dynamic> value) async =>
      entry = Map<String, dynamic>.from(value);
  @override
  Future<void> updateProgress(
    String id,
    int episode,
    double progress, {
    String? chapterId,
    double? position,
    double? maxScroll,
  }) async => entry = {
    ...?entry,
    'id': id,
    'episode': episode,
    'progress': progress,
    'chapterId': chapterId,
    'position': position,
    'maxScroll': maxScroll,
  };
  @override
  Future<void> accumulateReadTime(
    String bookId,
    String kind,
    double seconds, {
    DateTime? at,
  }) async {}
  @override
  Future<Set<String>> watchedEpisodeIds(String id) async =>
      _watched[id]?.toSet() ?? <String>{};
  @override
  Future<void> markEpisodeWatched(String id, Iterable<String> episodeIds) async =>
      (_watched[id] ??= <String>{}).addAll(episodeIds);
  @override
  Future<void> forgetWatchedEpisodes(String id) async => _watched.remove(id);
}

class _ShotChapterCache implements ChapterCache {
  @override
  final int chapterCapacity = 500;
  @override
  Future<String?> read({required String bookId, required String chapterId}) async => null;
  @override
  Future<void> write({
    required String bookId,
    required String chapterId,
    required String title,
    required String text,
    bool pinned = false,
  }) async {}
  @override
  Future<void> saveBook(CachedBook book) async {}
  @override
  Future<Set<String>> cachedChapterIds(String bookId) async => <String>{};
  @override
  Future<CachedBook?> savedCatalogue(String bookId) async => null;
  @override
  Future<CachedBook?> cachedBook(String bookId) async => null;
}

/// 假播放器：继承 NativePlayer，仅提供渲染所需的最小状态，不触碰原生通道。
class _ShotPlayer extends NativePlayer {
  final Duration _pos = const Duration(seconds: 20);
  final Duration _dur = const Duration(minutes: 12);
  final _posCtrl = StreamController<Duration>.broadcast(sync: true);
  final _durCtrl = StreamController<Duration>.broadcast(sync: true);
  final _playCtrl = StreamController<bool>.broadcast(sync: true);
  final _compCtrl = StreamController<bool>.broadcast(sync: true);
  final _bufCtrl = StreamController<bool>.broadcast(sync: true);
  final _sizeCtrl = StreamController<Size>.broadcast(sync: true);
  final _errCtrl = StreamController<Object>.broadcast(sync: true);
  final _texCtrl = StreamController<int>.broadcast(sync: true);
  final _firstCtrl = StreamController<bool>.broadcast(sync: true);

  @override bool get isCreated => true;
  @override int? get textureId => 1;
  @override Duration get position => _pos;
  @override Duration get duration => _dur;
  @override bool get playing => false;
  @override bool get playWhenReady => false;
  @override bool get completed => false;
  @override bool get buffering => false;
  @override bool get firstFrameRendered => true;
  @override int get videoWidth => 1080;
  @override int get videoHeight => 1920;
  @override Stream<Duration> get positionStream => _posCtrl.stream;
  @override Stream<Duration> get durationStream => _durCtrl.stream;
  @override Stream<bool> get playingStream => _playCtrl.stream;
  @override Stream<bool> get playWhenReadyStream => _playCtrl.stream;
  @override Stream<bool> get completedStream => _compCtrl.stream;
  @override Stream<bool> get bufferingStream => _bufCtrl.stream;
  @override Stream<bool> get firstFrameStream => _firstCtrl.stream;
  @override Stream<Size> get videoSizeStream => _sizeCtrl.stream;
  @override Stream<Object> get errorStream => _errCtrl.stream;
  @override Stream<int> get textureIdStream => _texCtrl.stream;
  @override Future<int> create(String url, String keyHex, {int? startMs}) async => 1;
  @override Future<void> play() async {}
  @override Future<void> pause() async {}
  @override Future<void> seek(Duration position) async {}
  @override Future<void> setVolume(double v) async {}
  @override Future<void> setRate(double r) async {}
  @override Future<void> dispose() async {}
}

// ---------- 数据工厂 ----------

final shotChapters = [
  Chapter(itemId: 'ch-1', title: '第一章 风起青萍', volumeName: '第一卷'),
  Chapter(itemId: 'ch-2', title: '第二章 长街夜雨', volumeName: '第一卷'),
  Chapter(itemId: 'ch-3', title: '第三章 故人归来', volumeName: '第一卷'),
  Chapter(itemId: 'ch-4', title: '第四章 山雨欲来', volumeName: '第二卷'),
  Chapter(itemId: 'ch-5', title: '尾声', volumeName: '第二卷'),
];

final shotEpisodes = [
  for (var i = 1; i <= 12; i++)
    Chapter(itemId: 'ep-$i', title: '第$i集', volumeName: ''),
];

String _novelBody(Chapter c) {
  const paras = [
    '夜幕降临，长街两侧的灯笼次第亮起，暖黄的光晕在青石板上晕开。他缓步走在人群里，耳边是商贩的吆喝与孩童的嬉闹，仿佛置身于一幅缓缓铺展的市井长卷。',
    '风从街角掠过，带来远处桂花的香气。他停下脚步，抬头望向那座熟悉的茶楼，窗棂里透出的灯火仍是记忆里的模样。',
    '「好久不见。」一个声音自身后传来。他转过身，看见那人站在灯影尽头，眉眼间依旧带着少年时的意气。',
    '有些相遇是命中注定，有些别离却毫无征兆。他忽然明白，这一路的颠沛流离，原来都是为了此刻的重逢。',
    '远处更鼓敲响三下，长街渐渐安静下来。两人并肩而行，身影被灯火拉得很长，一直延伸到街的尽头。',
  ];
  return '${c.title}\n\n${paras.join('\n\n')}';
}

MediaItem shotMedia({
  required String id,
  required String title,
  required String kind,
  String author = '佚名',
}) => MediaItem(
  id: id,
  title: title,
  cover: '',
  author: author,
  badge: '',
  ep: kind == 'video' || kind == 'manju' ? '全12集' : '',
  kind: kind,
  wordNumber: 1280000,
  readCount: '286万人在读',
  creationStatus: 1,
  intro: '这是一段用于截图验收的作品简介，展示详情页信息层的排版效果。',
  followerCount: 12400,
  categories: const ['都市', '热血', '悬疑'],
);

Future<Map<String, dynamic>> _shotDetail(String id, {String tab = '小说'}) async => {
  'book_id': id,
  'title': '夜色行者',
  'author': '墨青山',
  'abstract': '这是一部用于截图验收的作品。',
  'category': '都市脑洞',
  'word_number': '1280000',
  'creation_status': '1',
  'score': '8.9',
  'cover': '',
};

Future<List<List<Chapter>>> _shotDirectory(String id, {String tab = '小说'}) async => [shotChapters];

SeriesDetail _shotSeries([String? id]) => SeriesDetail(
  seriesId: id ?? 'series-1',
  title: '抽象三国第一季',
  intro: '这是一段剧集简介，用于验证详情页基本信息区块的展开收起排版效果。',
  cover: '',
  cast: const [
    CastMember(id: 'c1', actor: '张三', role: '刘备'),
    CastMember(id: 'c2', actor: '李四', role: '张飞'),
    CastMember(id: 'c3', actor: '王五', role: '诸葛亮'),
  ],
  episodeCount: 12,
  episodeLabel: '全12集',
  playCount: 87000,
  followerCount: 1200,
  categories: const ['历史', '搞笑', '剧情'],
);

PlayletCommentPage _shotComments() => PlayletCommentPage(
  comments: [
    PlayletComment(id: 'm1', text: '这剧真好看，一口气刷完', userName: '观众甲', diggCount: 22000),
    PlayletComment(id: 'm2', text: '武将技不太对劲，期待后续', userName: '观众乙', diggCount: 5575),
    PlayletComment(id: 'm3', text: '台词很有意思，值得二刷', userName: '观众丙', diggCount: 3102),
  ],
  totalCount: 952,
);

AuthorProfile _shotAuthor() => AuthorProfile(
  id: 'a-1',
  name: '墨青山',
  description: '阅文集团签约作家，擅长都市与悬疑题材，代表作《夜色行者》《长街夜雨》。',
  level: '白金作家',
  followerCount: 286000,
  workCount: 8,
  works: [
    AuthorWork(id: 'w1', title: '夜色行者', abstract: '都市悬疑力作', category: '都市', creationStatus: 1, wordNumber: 1280000, readCount: '286万'),
    AuthorWork(id: 'w2', title: '长街夜雨', abstract: '江湖恩怨录', category: '武侠', creationStatus: 0, wordNumber: 960000, readCount: '132万'),
    AuthorWork(id: 'w3', title: '山中岁月', abstract: '治愈系日常', category: '现实', creationStatus: 1, wordNumber: 540000, readCount: '78万'),
  ],
);

// ---------- 页面工厂（供 screenshot_routes.dart 调用） ----------

/// 截图用的离线段评数据：让阅读器的段评气泡与「本章评论」入口真的出现，
/// 否则评论面板根本没机会被渲染出来，玻璃效果无从验收。
ChapterIdeas _shotIdeas() => const ChapterIdeas(
  itemVersion: 'shot-v1',
  paragraphs: [
    ParagraphIdeas(
      paraIndex: 0,
      count: 24,
      commentIds: ['c1', 'c2', 'c3'],
      userCount: 12,
    ),
    ParagraphIdeas(
      paraIndex: 1,
      count: 8,
      commentIds: ['c4'],
      userCount: 3,
    ),
    ParagraphIdeas(
      paraIndex: 3,
      count: 3,
      commentIds: ['c5'],
    ),
  ],
);

/// 某一段的离线评论。
BookCommentPage _shotParaComments(ParagraphIdeas paragraph) => BookCommentPage(
  totalCount: paragraph.count,
  scoreCount: paragraph.count,
  scoreContext: '${paragraph.count}人点评',
  comments: [
    BookComment(
      id: 'c1',
      text: '这一段夜色写得太有画面了，长街两侧的灯笼一亮，整章的氛围就立住了。',
      score: 9,
      diggCount: 128,
      replyCount: 6,
      readSeconds: 7200,
      createdAt: DateTime.now().subtract(const Duration(hours: 3)),
      userName: '夜读成瘾',
      userAvatar: '',
    ),
    BookComment(
      id: 'c2',
      text: '同意，风起青萍那一段的伏笔后面还有回收，值得二刷。',
      score: 8,
      diggCount: 42,
      replyCount: 1,
      readSeconds: 3600,
      createdAt: DateTime.now().subtract(const Duration(days: 1, hours: 5)),
      userName: '长街听雨人',
      userAvatar: '',
    ),
    BookComment(
      id: 'c3',
      text: '节奏稍慢，但氛围是真的好。',
      score: 7,
      diggCount: 9,
      replyCount: 0,
      readSeconds: 1800,
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
      userName: '山间岁月',
      userAvatar: '',
    ),
  ],
);

Widget shotReader() => ReaderPage(
  bookId: 'demo-book',
  title: '夜色行者',
  chapters: shotChapters,
  startIndex: 0,
  chapterLoader: (c) async => _novelBody(c),
  readerStore: _ShotReaderStore(),
  chapterCache: _ShotChapterCache(),
  localOnly: true,
  ideasLoader: (itemId) async => _shotIdeas(),
  commentResolver: (itemId, paragraph, cursor) async => _shotParaComments(paragraph),
);

Widget shotComic() => ComicReaderPage(
  bookId: 'demo-comic',
  title: '星海漫游',
  chapters: shotChapters,
  startIndex: 0,
  readerStore: _ShotReaderStore(),
  chapterLoader: (c) async => [
    const ComicImage(url: 'file:///tmp/fqapp-shot-assets/comic_page1.png'),
    const ComicImage(url: 'file:///tmp/fqapp-shot-assets/comic_page2.png'),
  ],
  imageProviderFactory: (image) => FileImage(
    File(image.url.replaceFirst('file://', '')),
  ),
);

Widget shotDetail({String kind = 'book'}) => DetailPage(
  item: shotMedia(
    id: kind == 'video' ? 'series-1' : 'demo-book',
    title: kind == 'video' ? '抽象三国第一季' : '夜色行者',
    kind: kind,
  ),
  detailLoader: _shotDetail,
  directoryLoader: _shotDirectory,
  readerStore: _ShotReaderStore(),
  chapterCache: _ShotChapterCache(),
  connectivity: () async => (online: true, metered: false),
);

Widget shotAudio() => AudioPage(
  bookId: 'demo-audio',
  title: '夜色行者（有声书）',
  cover: '',
  chapters: shotChapters,
  startIndex: 0,
  historyStore: _ShotReaderStore(),
  playerFactory: () => _ShotPlayer(),
  sourceLoader: (id, {toneId}) async => AudioSource(
    itemId: id,
    url: 'http://127.0.0.1:9/_shot/a.mp3',
    toneId: toneId ?? '0',
  ),
  voicesLoader: () async => const [
    AudioVoice(id: '0', label: '默认音色'),
    AudioVoice(id: '1', label: '磁性男声'),
  ],
  extrasLoader: (id) async => const AudioExtras(),
  autoplay: false,
);

Widget shotPlayer() => PlayerPage(
  bookId: 'series-1',
  title: '抽象三国第一季',
  cover: '',
  eps: shotEpisodes,
  startIndex: 0,
  historyStore: _ShotReaderStore(),
  playerFactory: () => _ShotPlayer(),
  contentLoader: (_) async => {'video_url': 'http://127.0.0.1:9/_shot/v.mp4'},
  seriesLoader: (id) async => _shotSeries(id),
  shortSeries: true,
);

Widget shotAuthor() => AuthorPage(
  authorId: 'a-1',
  fallbackName: '墨青山',
  loader: (_) async => _shotAuthor(),
);

Widget shotSeriesDetail() => SeriesDetailPage(
  seriesId: 'series-1',
  title: '抽象三国第一季',
  cover: '',
  episodes: shotEpisodes,
  startIndex: 0,
  watchedIds: const {'ep-1', 'ep-2'},
  historyStore: _ShotReaderStore(),
  seriesLoader: (id) async => _shotSeries(id),
  commentLoader: (id) async => _shotComments(),
);

Widget shotListenMode() => ListenModePage(
  seriesTitle: '抽象三国第一季',
  coverUrl: '',
  episodes: shotEpisodes,
  initialIndex: 0,
  resolveSource: (ep) async => EpisodeSource(
    'http://127.0.0.1:9/_shot/v.mp4',
  ),
  playerFactory: () => _ShotPlayer(),
);

Widget shotShuqiDetail() => ShuqiDetailPage(
  bookId: 'shuqi-1',
  initialTitle: '夜色行者',
  bookLoader: (id) async => {
    'data': {
      'bookId': 'shuqi-1',
      'name': '夜色行者',
      'author': '墨青山',
      'coverUrl': '',
      'intro': '这是一部用于截图验收的作品。故事讲述一位普通少年在机缘巧合之下踏入修行之路，历经磨难，最终守护自己所珍视的一切。',
      'kind': '都市脑洞',
      'wordCount': '1280000',
      'lastChapter': '第五章 月下独酌',
      'status': '连载中',
      'chapterTotalNum': 512,
    },
  },
  tocLoader: (id) async => {
    'data': {
      'path': '夜色行者',
      'total': shotChapters.length,
      'chapters': [
        for (final c in shotChapters)
          {'chapterId': c.itemId, 'title': c.title, 'isVip': false},
      ],
    },
  },
);

Widget shotDrama() => DramaPage(
  channelLoader: () async => const ChannelTable(
    tabs: [
      ChannelTab(type: 1, title: '推荐'),
      ChannelTab(type: 2, title: '短剧'),
      ChannelTab(type: 3, title: '漫剧'),
    ],
    defaultIndex: 0,
  ),
  contentLoader: (itemId, tab) async => {
    'cover': '',
    'title': '抽象三国第一季',
    'author': '墨青山',
    'ep': '第1集',
    'kind': 'video',
  },
  directoryLoader: (id, tab) async => [shotEpisodes],
  playerFactory: () => _ShotPlayer(),
  historyStore: _ShotReaderStore(),
);

Widget shotCachedDramas() => CachedDramasPage(
  store: _shotDramaStoreInstance,
  downloader: DramaDownloader(store: _shotDramaStoreInstance),
);

final _shotDramaStoreInstance = _ShotDramaStore();

class _ShotDramaStore implements DramaDownloadStore {
  final ValueNotifier<int> _changes = ValueNotifier<int>(0);
  @override
  ValueListenable<int> get changes => _changes;
  @override
  bool get isReady => true;
  @override
  Future<void> ensureCatalogue(CachedDrama drama) async {}
  @override
  Future<void> saveEpisode(CachedEpisode episode) async {}
  @override
  Future<bool> isDownloaded(String itemId) async => false;
  @override
  Future<CachedEpisode?> episode(String itemId) async => null;
  @override
  Future<bool> hasCatalogue(String seriesId) async => false;
  @override
  Future<List<CachedDramaSummary>> dramas() async => const [];
  @override
  Future<int> totalBytes() async => 0;
  @override
  Future<void> removeEpisode(String itemId) async {}
  @override
  Future<void> removeDrama(String seriesId) async {}
  @override
  Future<Directory> directory() async => Directory.systemTemp;
}
