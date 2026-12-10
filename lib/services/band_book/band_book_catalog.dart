import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../models/book_detail.dart';
import '../../models/media_item.dart';
import '../api_client.dart';
import '../chapter_cache_store.dart';
import '../chapter_text_formatter.dart';
import '../imported_book_store.dart';
import '../poster_cache.dart';

/// 一本可以推到手环上的书。
///
/// 离线缓存书与本地导入书在传书页上是同一张卡片，差异只留在
/// [sourceLabel] 与 [loadChapter] 里，传输协议不必知道书从哪来。
class BandBookEntry {
  const BandBookEntry({
    required this.id,
    required this.title,
    required this.author,
    required this.sourceLabel,
    required this.chapters,
    required this.bytes,
    required this.loadChapter,
    this.summary = '',
    this.category = '小说',
    this.wordNumber = 0,
    this.cover = '',
    this.loadCover,
  });

  final String id;
  final String title;
  final String author;
  final String sourceLabel;
  final List<Chapter> chapters;

  /// 已知的正文体量（UTF-8 字节）；0 表示未知。
  final int bytes;

  /// 书籍简介、分类与上游字数：传书时写进手环 `book_info.json`。
  final String summary;
  final String category;
  final int wordNumber;

  /// 封面来源：http(s) 走 [PosterCache]，本地路径直接读文件。
  final String cover;
  final Future<Uint8List?> Function()? loadCover;

  /// 取第 [index] 章纯文本（不含标题行）。
  final Future<String> Function(int index) loadChapter;

  List<String> get chapterTitles => [for (final c in chapters) c.title];

  /// 目录里每章的 itemId。同步回写手机进度时要靠它把「手环第 N 章」
  /// 翻译成手机目录里的具体章节。
  List<String> get chapterIds => [for (final c in chapters) c.itemId];

  /// 每章正文在阅读器 source 坐标里的起点。
  ///
  /// 传书时写进手环的章节文件是 [loadChapter] 的结果——**不含标题行**；
  /// 而手机 `textOffset`（`positionVersion: 2`）是 `[标题块, ...正文块]`
  /// 的 source 下标。两者差一个「标题 + 分隔符」，同步时必须平移到同一
  /// 坐标系，否则章内位置会整体偏一个标题的长度。
  List<int> get chapterLeadOffsets => [
    for (final c in chapters) c.title.isEmpty ? 0 : c.title.length + 1,
  ];

  /// 手环端书架显示的字数：优先用上游 `word_number`，缺失时按 UTF-8 估算。
  int get wordCount => wordNumber > 0 ? wordNumber : bytes ~/ 3;

  /// 同步/传书成功后补进手机书架用（「同步的书双端都必须添加到书架」）。
  MediaItem toMediaItem() => MediaItem(
    id: id,
    title: title,
    cover: cover,
    author: author,
    badge: sourceLabel,
    ep: chapters.length.toString(),
    kind: 'book',
    intro: summary,
    wordNumber: wordCount,
  );
}

/// 扫描本机可传的书：先离线缓存（番茄书架），再本地导入（TXT/EPUB）。
class BandBookCatalog {
  BandBookCatalog({
    ChapterCacheStore? cacheStore,
    ImportedBookStore? importedStore,
    ApiClient? api,
  }) : _cache = cacheStore ?? ChapterCacheStore.instance,
       _imported = importedStore ?? ImportedBookStore.instance,
       _api = api ?? ApiClient.instance;

  final ChapterCacheStore _cache;
  final ImportedBookStore _imported;
  final ApiClient _api;

  Future<List<BandBookEntry>> load() async {
    final entries = <BandBookEntry>[];

    try {
      for (final cacheSummary in await _cache.books()) {
        final book = cacheSummary.book;
        if (book.chapters.isEmpty) continue;
        final meta = await _remoteMeta(book.id);
        final coverSource = meta.cover.isEmpty ? book.cover : meta.cover;
        entries.add(
          BandBookEntry(
            id: book.id,
            title: book.title,
            author: meta.author,
            sourceLabel: '离线缓存',
            chapters: book.chapters,
            bytes: cacheSummary.stats.byteCount,
            loadChapter: (index) => _chapterText(book.id, book.chapters[index]),
            summary: meta.summary,
            category: meta.category,
            wordNumber: meta.wordNumber,
            cover: coverSource,
            loadCover: coverSource.isEmpty ? null : () => loadBandCoverBytes(coverSource),
          ),
        );
      }
    } catch (_) {
      // 缓存库打不开不该连带本地书也看不见，继续往下扫。
    }

    try {
      for (final book in await _imported.books()) {
        if (book.chapters.isEmpty) continue;
        final bytes = await _importedBytes(book.directory);
        final coverSource = book.coverPath ?? '';
        entries.add(
          BandBookEntry(
            id: book.id,
            title: book.title,
            author: book.author,
            sourceLabel: '本地导入',
            chapters: book.chapters,
            bytes: bytes,
            loadChapter: (index) async {
              final chapter = book.chapters[index];
              return _plainText(await _imported.chapterText(book.id, chapter.itemId), chapter.title);
            },
            cover: coverSource,
            loadCover: coverSource.isEmpty ? null : () => loadBandCoverBytes(coverSource),
          ),
        );
      }
    } catch (_) {
      // 同上：一侧失败不阻塞另一侧。
    }

    entries.sort((a, b) => a.title.compareTo(b.title));
    return entries;
  }

  /// 详情页「一键传书」：不依赖本地已缓存，直接把当前目录包成一个可传条目。
  ///
  /// 正文优先取缓存，缺失再走网络——与书架的传书行为一致，所以详情页
  /// 里对没下载过的书也能边下边传。
  BandBookEntry entryFor({
    required String id,
    required String title,
    String author = '',
    required List<Chapter> chapters,
    int bytes = 0,
    String sourceLabel = '在线阅读',
    String summary = '',
    String category = '小说',
    int wordNumber = 0,
    String cover = '',
  }) {
    return BandBookEntry(
      id: id,
      title: title,
      author: author,
      sourceLabel: sourceLabel,
      chapters: chapters,
      bytes: bytes,
      loadChapter: (index) => _chapterText(id, chapters[index]),
      summary: summary,
      category: category,
      wordNumber: wordNumber,
      cover: cover,
      loadCover: cover.isEmpty ? null : () => loadBandCoverBytes(cover),
    );
  }

  Future<String> _chapterText(String bookId, Chapter chapter) async {
    try {
      final cached = await _cache.read(bookId: bookId, chapterId: chapter.itemId);
      if (cached != null && cached.isNotEmpty) {
        final text = _plainText(cached, chapter.title);
        if (text.isNotEmpty) return text;
      }
    } catch (_) {
      // 缓存损坏就回落网络，官方阅读器也是同一条兜底。
    }
    final content = await _api.chapterContent(chapter.itemId);
    return _plainTextContent(content, chapter.title);
  }
}

({String author, String summary, String category, int wordNumber, String cover}) _emptyMeta() =>
    (author: '', summary: '', category: '小说', wordNumber: 0, cover: '');

Future<({String author, String summary, String category, int wordNumber, String cover})>
    _remoteMeta(String id) async {
  try {
    final detail = await _detailFor(id);
    return (
      author: detail.author.name,
      summary: detail.abstract,
      category: detail.category,
      wordNumber: detail.wordNumber,
      cover: detail.cover,
    );
  } catch (_) {
    return _emptyMeta();
  }
}

Future<BookDetail> _detailFor(String id) => ApiClient.instance.bookDetail(id);

/// 本地导入书的章节正文都在各自目录里，按文件大小估算总字节数，
/// 避免为了一个字数把整本书重新解码一遍。
Future<int> _importedBytes(String directory) async {
  var total = 0;
  try {
    await for (final entity in Directory(directory).list()) {
      if (entity is! File) continue;
      final name = entity.path.split(Platform.pathSeparator).last;
      if (name == 'manifest.json' || name.startsWith('cover.')) continue;
      total += (await entity.stat()).size;
    }
  } catch (_) {}
  return total;
}

/// 把手机端封面源转成手环端可直接落地的小尺寸 JPEG。
///
/// 封面来源可能是网络 URL（PosterCache）或本地导入书里的文件路径；
/// 统一裁成 3:4 再压到 240×320，避免超过快应用单条消息预算。
Future<Uint8List?> loadBandCoverBytes(String source) async {
  if (source.trim().isEmpty) return null;
  try {
    File? file;
    final lower = source.toLowerCase();
    if (lower.startsWith('file://')) {
      final path = Uri.tryParse(source)?.toFilePath();
      if (path != null && path.isNotEmpty) file = File(path);
    } else if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      file = File(source);
    }
    file ??= await PosterCache.instance.getSingleFile(source);
    if (!await file.exists()) return null;

    final decoded = img.decodeImage(await file.readAsBytes());
    if (decoded == null) return null;

    const targetWidth = 240;
    const targetHeight = 320;
    const targetRatio = targetWidth / targetHeight;
    final sourceRatio = decoded.width / decoded.height;
    final cropWidth = sourceRatio > targetRatio
        ? (decoded.height * targetRatio).round()
        : decoded.width;
    final cropHeight = sourceRatio > targetRatio
        ? decoded.height
        : (decoded.width / targetRatio).round();
    final cropped = img.copyCrop(
      decoded,
      x: ((decoded.width - cropWidth) / 2).round(),
      y: ((decoded.height - cropHeight) / 2).round(),
      width: cropWidth,
      height: cropHeight,
    );
    final resized = img.copyResize(
      cropped,
      width: targetWidth,
      height: targetHeight,
      interpolation: img.Interpolation.average,
    );
    return img.encodeJpg(resized, quality: 82);
  } catch (_) {
    return null;
  }
}

/// 缓存文本自带插图标记，传书只取段落文字——手环端没有图片查看器的排版能力。
String _plainText(String cached, String title) {
  try {
    return _plainTextContent(ChapterContent.fromCacheText(cached), title);
  } on FormatException {
    return cached;
  }
}

String _plainTextContent(ChapterContent content, String title) => content
    .withoutLeadingTitle(title)
    .blocks
    .whereType<ChapterParagraph>()
    .map((paragraph) => paragraph.text)
    .join('\n');
