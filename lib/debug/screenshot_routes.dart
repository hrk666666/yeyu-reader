import 'package:flutter/material.dart';

import '../pages/about_page.dart';
import '../pages/api_service_page.dart';
import '../pages/band_rpk_tool_page.dart';
import '../pages/band_seed_page.dart';
import '../pages/cached_books_page.dart';
import '../pages/log_viewer_page.dart';
import '../pages/settings_page.dart';
import '../pages/system_tts_settings_page.dart';
import '../pages/text_replacement_page.dart';
import '../pages/kosync_settings_page.dart';
import '../pages/library_backup_page.dart';
import '../pages/reading_statistics_page.dart';
import '../pages/fanqie_history_import_page.dart';
import '../pages/category_page.dart';
import '../pages/rank_page.dart';
import '../pages/search_page.dart';
import 'screenshot_fixtures.dart' as fx;

/// 截图验收专用的页面路由表。
///
/// 收录所有能独立打开的页面：一部分无参直接构造，一部分（阅读器/详情/
/// 漫画/听书/播放器/作者/系列等）用 screenshot_fixtures.dart 里的离线
/// 假数据构造，保证在 Flutter 页面树里真实渲染。名称与 URL `?name=` 一致。
Widget? screenshotPageFor(String name) {
  switch (name) {
    // --- 无参设置/工具页 ---
    case 'settings':
      return const SettingsPage();
    case 'about':
      return const AboutPage();
    case 'api_service':
      return const ApiServicePage();
    case 'reading_stats':
      return const ReadingStatisticsPage();
    case 'kosync':
      return const KosyncSettingsPage();
    case 'tts':
      return const SystemTtsSettingsPage();
    case 'text_replacement':
      return const TextReplacementPage();
    case 'library_backup':
      return const LibraryBackupPage();
    case 'log_viewer':
      return const LogViewerPage();
    case 'history_import':
      return const FanqieHistoryImportPage();
    case 'cached_books':
      return const CachedBooksPage();
    case 'band_seed':
      return const BandSeedPage();
    case 'band_rpk_tool':
      return const BandRpkToolPage();
    case 'rank':
      return const RankPage();
    case 'category':
      return const CategoryPage();
    case 'search':
      return const SearchPage();

    // --- 依赖参数、用假数据渲染的核心页面 ---
    case 'reader':
      return fx.shotReader();          // 小说阅读器（正文页）
    case 'comic':
      return fx.shotComic();           // 漫画阅读器
    case 'detail':
      return fx.shotDetail(kind: 'book');   // 小说详情
    case 'detail_video':
      return fx.shotDetail(kind: 'video');  // 短剧详情
    case 'audio':
      return fx.shotAudio();           // 听书播放页
    case 'player':
      return fx.shotPlayer();          // 短剧播放页
    case 'series_detail':
      return fx.shotSeriesDetail();    // 短剧系列详情
    case 'author':
      return fx.shotAuthor();          // 作者主页
    case 'listen_mode':
      return fx.shotListenMode();      // 听书模式
    case 'shuqi_detail':
      return fx.shotShuqiDetail();     // 书旗详情
    case 'cached_dramas':
      return fx.shotCachedDramas();    // 缓存短剧
    case 'drama':
      return fx.shotDrama();           // 短剧分区（tab 关闭时仍需覆盖该页）
    default:
      return null;
  }
}
