// 玻璃规范迁移的渲染验收工具（临时脚本，跑完即删）。
//
// 用法：
//   flutter test test/_glass_shots_test.dart --update-goldens
// 输出：/tmp/shots/*.png —— 用真实 Flutter 渲染管线跑真实页面，
// 让每一步迁移都能肉眼对照参照图，而不是只看 grep 门禁。
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fqapp/models/homepage_page.dart';
import 'package:fqapp/models/media_item.dart';
import 'package:fqapp/pages/about_page.dart';
import 'package:fqapp/pages/mine_page.dart';
import 'package:fqapp/pages/cached_books_page.dart';
import 'package:fqapp/pages/reading_statistics_page.dart';
import 'package:fqapp/pages/band_rpk_tool_page.dart';
import 'package:fqapp/pages/search_page.dart';
import 'package:fqapp/pages/settings_page.dart';
import 'package:fqapp/pages/home_page.dart';
import 'package:fqapp/pages/home_provider.dart';
import 'package:fqapp/pages/library_page.dart';
import 'package:fqapp/services/app_theme.dart';
import 'package:fqapp/services/library_store.dart';
import 'package:fqapp/services/shelf_group_store.dart';
import 'package:fqapp/services/shelf_store.dart';
import 'package:fqapp/services/ui_style.dart';
import 'package:fqapp/widgets/adaptive/adaptive_nav_bar.dart';
import 'package:fqapp/widgets/shell/glass_nav_rail.dart';
import 'package:fqapp/widgets/home/home_reading_row.dart';

import 'package:fqapp/pages/detail_page.dart';
import 'package:fqapp/services/connectivity_status.dart';
import 'package:fqapp/pages/audio_page.dart';
import 'package:fqapp/models/chapter_media.dart';
import 'package:fqapp/pages/player_page.dart';
import 'package:fqapp/models/series_detail.dart';
import 'support/controlled_player.dart';
import 'support/fakes.dart';

Future<void> _load(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    loader.addFont(
      Future.value(
        ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer),
      ),
    );
  }
  await loader.load();
}

Future<void> _loadFonts() async {
  const sans = [
    '/tmp/shotfonts/NotoSansSC-Regular.otf',
    '/tmp/shotfonts/NotoSansSC-Bold.otf',
  ];
  await _load('Roboto', sans);
  await _load('Home Serif', [
    '/workspace/yeyu-reader/assets/fonts/NotoSerifSC-Regular.otf',
    '/workspace/yeyu-reader/assets/fonts/NotoSerifSC-Bold.otf',
  ]);
  await _load('Home Mono', [
    '/workspace/yeyu-reader/assets/fonts/RobotoMono-Medium.ttf',
  ]);
  await _load('monospace', [
    '/workspace/yeyu-reader/assets/fonts/RobotoMono-Medium.ttf',
  ]);
  await _load('serif', [
    '/workspace/yeyu-reader/assets/fonts/NotoSerifSC-Regular.otf',
  ]);
  await _load('sans-serif', sans);
  await _load('MaterialIcons', [
    '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
  const lucide =
      '/root/.pub-cache/hosted/pub.dev/flutter_lucide-1.59.0/lib/fonts/lucide.ttf';
  await _load('lucide', [lucide]);
  await _load('packages/flutter_lucide/lucide', [lucide]);
  const cupertino =
      '/root/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf';
  await _load('CupertinoIcons', [cupertino]);
  await _load('packages/cupertino_icons/CupertinoIcons', [cupertino]);
}

/// 截图专用主题：把字体族钉到加载过的 CJK 字体上。
///
/// 无 family 的裸 `TextStyle`（GlassType 里全是）在测试环境会退回引擎
/// 默认字体——那是 Ahem 那种方块字体，于是截图里中文全是「口口」。
/// `Text` 会把自己的 style merge 到 DefaultTextStyle 上，所以只要
/// textTheme 带 family，裸 style 就能继承到真字形。
ThemeData _shotTheme(Brightness brightness) {
  final base = AppTheme.createTheme(brightness);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
    // 玻璃分段控件/栏标题走 Cupertino 的字体族（.SF Pro Text），测试环境
    // 没有这套系统字体，标签会画成方块。这里把它也钉到加载过的 CJK 字体。
    cupertinoOverrideTheme: const CupertinoThemeData(
      textTheme: CupertinoTextThemeData(
        textStyle: TextStyle(fontFamily: 'Roboto'),
        navTitleTextStyle: TextStyle(fontFamily: 'Roboto'),
        navLargeTitleTextStyle: TextStyle(fontFamily: 'Roboto'),
        pickerTextStyle: TextStyle(fontFamily: 'Roboto'),
      ),
    ),
  );
}

MediaItem _book(String id, String title, String author) => MediaItem(
  id: id,
  title: title,
  cover: '',
  author: author,
  badge: '',
  ep: '全 12 章',
  kind: 'book',
);

/// 真实主壳（玻璃版）：GlassScaffold + 官方 pinned 壳 + 底栏。
Widget _shell({required int index, required Widget body}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: _shotTheme(Brightness.light),
  darkTheme: _shotTheme(Brightness.dark),
  // 壳必须在 MaterialApp 之内（builder），与 main.dart 的用法一致：
  // 它靠 MaterialApp 提供的 Directionality 与 Overlay 工作。
  builder: (context, child) => GlassNavigationShell(
    verticalBarBehavior: GlassVerticalBarBehavior.automatic,
    child: child ?? const SizedBox.shrink(),
  ),
  // 与 main.dart 的玻璃分支同一条路径：GlassScaffold + 官方底栏，
  // 这样竖条/edge fade/body inset 都由官方骨架协调，而不是测试里另搭一套。
  home: GlassScaffold(
    body: body,
    bottomBar: AdaptiveNavBar(
      selectedIndex: index,
      onSelected: (_) {},
      overVideo: false,
      staticMaterial: false,
      // 竖栏姿态下这两个入口会挂到标签栏的 trailing / extra 槽位，
      // 用来验证「按钮从右下往上排」而不是贴在屏幕顶部。
      onSearch: () {},
      onCategory: () {},
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => '/tmp/golden-cache',
        );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    uiStyleNotifier.value = UiStyle.glass;
    tmp = await Directory.systemTemp.createTemp('fqapp-glassshot-');
    Hive.init(tmp.path);
    await LibraryStore.instance.init();
    await ShelfStore.instance.init();
    await ShelfGroupStore.instance.init();
  });

  tearDown(() async {
    await ShelfGroupStore.instance.whenIdle();
    await Hive.close().timeout(const Duration(seconds: 5), onTimeout: () => []);
    try {
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  testWidgets('home glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    // 真机安全区：刘海 59pt + Home Indicator 34pt。默认 0 会让版式看起来
    // 比实际更贴边，没法判断顶栏/底栏留白是否正确。
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();

    await tester.runAsync(() async {
      await LibraryStore.instance.addHistory({
        'id': 'b1',
        'kind': 'book',
        'title': '山茶文具店',
        'cover': '',
        'episode': 3,
        'chapterCount': 12,
        'progress': 0.42,
        'time': DateTime.now().millisecondsSinceEpoch,
      });
    });
    debugPrint(
      'PROBE snapshot=${LibraryStore.instance.historySnapshot().length} '
      'now=${latestReadingNow()?.item.title}',
    );

    final items = [
      _book('1', '山茶文具店', '小川糸'),
      _book('2', '长安的荔枝', '马伯庸'),
      _book('3', '人间草木', '汪曾祺'),
      _book('4', '夜间图书馆', '卡洛斯·鲁依斯'),
      _book('5', '雪国', '川端康成'),
      _book('6', '云边有个小卖部', '张嘉佳'),
    ];

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: ProviderScope(
          overrides: [
            homeProvider.overrideWith(
              () => HomeNotifier(
                homepageLoader:
                    ({
                      int tabType = 2,
                      int offset = 0,
                      String? sessionId,
                    }) async => HomepagePage(
                      items: items,
                      nextOffset: null,
                      sessionId: null,
                    ),
                searchLoader: (query, {int page = 1}) async => const [],
              ),
            ),
          ],
          child: _shell(index: 0, body: const HomePage()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-home.png'),
    );
  });

  testWidgets('about glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    // 真机安全区：刘海 59pt + Home Indicator 34pt。默认 0 会让版式看起来
    // 比实际更贴边，没法判断顶栏/底栏留白是否正确。
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          home: const AboutPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-about.png'),
    );
  });

  testWidgets('about glass scrolled', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          home: const AboutPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    // 滚动 320dp：内容必须钻到工具条下方并被渐进模糊吃掉，
    // 而不是在栏下沿被硬切（那就是「没沉浸」）。
    await tester.drag(find.byType(AboutPage), const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-about-scrolled.png'),
    );
  });

  testWidgets('settings glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    // 真机安全区：刘海 59pt + Home Indicator 34pt。默认 0 会让版式看起来
    // 比实际更贴边，没法判断顶栏/底栏留白是否正确。
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          home: const SettingsPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-settings.png'),
    );
  });

  testWidgets('settings glass scrolled', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          home: const SettingsPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.drag(find.byType(SettingsPage), const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-settings-scrolled.png'),
    );
  });

  testWidgets('duo outer strip', (tester) async {
    // Duo 外屏：系统在右侧预留一条 62pt 的 strip。按苹果口径，标签栏
    // 应当自己竖起来进这条 strip（不是变成 iPad 那种 248 侧栏）。
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    // Duo 外屏（闭合）：官方 HIG 给的是 466×678 pt。
    // 右侧 62pt 是系统为竖向栏预留的 strip，相机与它垂直对齐。
    tester.view.physicalSize = const Size(1398, 2034);
    tester.view.devicePixelRatio = 3.0;
    // 外屏顶部有状态栏/灵动岛（与侧边相机垂直对齐），top 不能给 0：
    // 给 0 会被库判成「无状态栏的相机占位」，导航项反而落到屏幕中段。
    tester.view.padding = const FakeViewPadding(
      top: 141,
      right: 186,
      bottom: 60,
    );
    tester.view.viewPadding = const FakeViewPadding(
      top: 141,
      right: 186,
      bottom: 60,
    );
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.runAsync(() async {
      await LibraryStore.instance.addHistory({
        'id': 'b1',
        'kind': 'book',
        'title': '山茶文具店',
        'cover': '',
        'episode': 3,
        'chapterCount': 12,
        'progress': 0.42,
        'time': DateTime.now().millisecondsSinceEpoch,
      });
    });
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: ProviderScope(
          overrides: [
            homeProvider.overrideWith(
              () => HomeNotifier(
                homepageLoader:
                    ({
                      int tabType = 2,
                      int offset = 0,
                      String? sessionId,
                    }) async => HomepagePage(
                      items: [
                        _book('1', '山茶文具店', '小川糸'),
                        _book('2', '长安的荔枝', '马伯庸'),
                        _book('3', '人间草木', '汪曾祺'),
                      ],
                      nextOffset: null,
                      sessionId: null,
                    ),
                searchLoader: (query, {int page = 1}) async => const [],
              ),
            ),
          ],
          child: _shell(index: 0, body: const HomePage()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-duo-strip.png'),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('duo outer pinned bar', (tester) async {
    // Duo 外屏 + 二级页：官方要求导航按钮排到竖栏**顶部**、
    // 标签栏底部对齐，而不是各占一头各飘各的。
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(1398, 2034);
    tester.view.devicePixelRatio = 3.0;
    // 外屏顶部有状态栏/灵动岛（与侧边相机垂直对齐），top 不能给 0：
    // 给 0 会被库判成「无状态栏的相机占位」，导航项反而落到屏幕中段。
    tester.view.padding = const FakeViewPadding(
      top: 141,
      right: 186,
      bottom: 60,
    );
    tester.view.viewPadding = const FakeViewPadding(
      top: 141,
      right: 186,
      bottom: 60,
    );
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          builder: (context, child) => GlassNavigationShell(
            verticalBarBehavior: GlassVerticalBarBehavior.automatic,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const AboutPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-duo-pinned.png'),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('duo inner portrait', (tester) async {
    // Duo 内屏竖屏 626×890：官方口径唯一的「水平栏」姿态。
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(1878, 2670);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 150, bottom: 90);
    tester.view.viewPadding = const FakeViewPadding(top: 150, bottom: 90);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.runAsync(() async {
      await LibraryStore.instance.addHistory({
        'id': 'b1',
        'kind': 'book',
        'title': '山茶文具店',
        'cover': '',
        'episode': 3,
        'chapterCount': 12,
        'progress': 0.42,
        'time': DateTime.now().millisecondsSinceEpoch,
      });
    });
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: ProviderScope(
          overrides: [
            homeProvider.overrideWith(
              () => HomeNotifier(
                homepageLoader:
                    ({
                      int tabType = 2,
                      int offset = 0,
                      String? sessionId,
                    }) async => HomepagePage(
                      items: [
                        _book('1', '山茶文具店', '小川糸'),
                        _book('2', '长安的荔枝', '马伯庸'),
                        _book('3', '人间草木', '汪曾祺'),
                        _book('4', '夜间图书馆', '卡洛斯·鲁依斯'),
                      ],
                      nextOffset: null,
                      sessionId: null,
                    ),
                searchLoader: (query, {int page = 1}) async => const [],
              ),
            ),
          ],
          child: _shell(index: 0, body: const HomePage()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-duo-inner-portrait.png'),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('duo inner landscape', (tester) async {
    // Duo 内屏横屏 890×626：控制回到右侧竖栏。
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(2670, 1878);
    tester.view.devicePixelRatio = 3.0;
    // 外屏顶部有状态栏/灵动岛（与侧边相机垂直对齐），top 不能给 0：
    // 给 0 会被库判成「无状态栏的相机占位」，导航项反而落到屏幕中段。
    tester.view.padding = const FakeViewPadding(
      top: 141,
      right: 186,
      bottom: 60,
    );
    tester.view.viewPadding = const FakeViewPadding(
      top: 141,
      right: 186,
      bottom: 60,
    );
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.runAsync(() async {
      await LibraryStore.instance.addHistory({
        'id': 'b1',
        'kind': 'book',
        'title': '山茶文具店',
        'cover': '',
        'episode': 3,
        'chapterCount': 12,
        'progress': 0.42,
        'time': DateTime.now().millisecondsSinceEpoch,
      });
    });
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: ProviderScope(
          overrides: [
            homeProvider.overrideWith(
              () => HomeNotifier(
                homepageLoader:
                    ({
                      int tabType = 2,
                      int offset = 0,
                      String? sessionId,
                    }) async => HomepagePage(
                      items: [
                        _book('1', '山茶文具店', '小川糸'),
                        _book('2', '长安的荔枝', '马伯庸'),
                        _book('3', '人间草木', '汪曾祺'),
                        _book('4', '夜间图书馆', '卡洛斯·鲁依斯'),
                        _book('5', '雪国', '川端康成'),
                        _book('6', '云边有个小卖部', '张嘉佳'),
                      ],
                      nextOffset: null,
                      sessionId: null,
                    ),
                searchLoader: (query, {int page = 1}) async => const [],
              ),
            ),
          ],
          child: _shell(index: 0, body: const HomePage()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-duo-inner-landscape.png'),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('home glass duo', (tester) async {
    // 竖条只在 iOS 平台判定里生效；测试结束前必须复位，否则
    // flutter_test 的 foundation 不变量检查会直接报错。
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(1768, 2208);
    tester.view.devicePixelRatio = 2.0;
    tester.view.padding = const FakeViewPadding(top: 48, bottom: 40);
    tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 40);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.runAsync(() async {
      await LibraryStore.instance.addHistory({
        'id': 'b1',
        'kind': 'book',
        'title': '山茶文具店',
        'cover': '',
        'episode': 3,
        'chapterCount': 12,
        'progress': 0.42,
        'time': DateTime.now().millisecondsSinceEpoch,
      });
    });
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: ProviderScope(
          overrides: [
            homeProvider.overrideWith(
              () => HomeNotifier(
                homepageLoader:
                    ({
                      int tabType = 2,
                      int offset = 0,
                      String? sessionId,
                    }) async => HomepagePage(
                      items: [
                        _book('1', '山茶文具店', '小川糸'),
                        _book('2', '长安的荔枝', '马伯庸'),
                        _book('3', '人间草木', '汪曾祺'),
                        _book('4', '夜间图书馆', '卡洛斯·鲁依斯'),
                        _book('5', '雪国', '川端康成'),
                        _book('6', '云边有个小卖部', '张嘉佳'),
                      ],
                      nextOffset: null,
                      sessionId: null,
                    ),
                searchLoader: (query, {int page = 1}) async => const [],
              ),
            ),
          ],
          child: _shell(index: 0, body: const HomePage()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-home-duo.png'),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('home glass ipad rails', (tester) async {
    // 竖条只在 iOS 平台判定里生效；测试结束前必须复位，否则
    // flutter_test 的 foundation 不变量检查会直接报错。
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    // iPad 横屏：1194×834 才落到「宽 ≥1024」的侧栏档；
    // 竖屏 834×1194 按官方口径回到横向底栏（与 Duo 展开竖屏一致）。
    tester.view.physicalSize = const Size(2388, 1668);
    tester.view.devicePixelRatio = 2.0;
    tester.view.padding = const FakeViewPadding(top: 48, bottom: 40);
    tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 40);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.runAsync(() async {
      await LibraryStore.instance.addHistory({
        'id': 'b1',
        'kind': 'book',
        'title': '山茶文具店',
        'cover': '',
        'episode': 3,
        'chapterCount': 12,
        'progress': 0.42,
        'time': DateTime.now().millisecondsSinceEpoch,
      });
    });
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: ProviderScope(
          overrides: [
            homeProvider.overrideWith(
              () => HomeNotifier(
                homepageLoader:
                    ({
                      int tabType = 2,
                      int offset = 0,
                      String? sessionId,
                    }) async => HomepagePage(
                      items: [
                        _book('1', '山茶文具店', '小川糸'),
                        _book('2', '长安的荔枝', '马伯庸'),
                        _book('3', '人间草木', '汪曾祺'),
                        _book('4', '夜间图书馆', '卡洛斯·鲁依斯'),
                      ],
                      nextOffset: null,
                      sessionId: null,
                    ),
                searchLoader: (query, {int page = 1}) async => const [],
              ),
            ),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _shotTheme(Brightness.light),
            home: Scaffold(
              body: GlassShellWideLayout(
                selectedIndex: 2,
                onSelected: (_) {},
                showDrama: true,
                onSearch: () {},
                child: LibraryPage(cacheStore: MemoryChapterCache()),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-library-ipad-rails.png'),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('home glass ipad', (tester) async {
    tester.view.physicalSize = const Size(1640, 2360);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.runAsync(() async {
      await LibraryStore.instance.addHistory({
        'id': 'b1',
        'kind': 'book',
        'title': '山茶文具店',
        'cover': '',
        'episode': 3,
        'chapterCount': 12,
        'progress': 0.42,
        'time': DateTime.now().millisecondsSinceEpoch,
      });
    });
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: ProviderScope(
          overrides: [
            homeProvider.overrideWith(
              () => HomeNotifier(
                homepageLoader:
                    ({
                      int tabType = 2,
                      int offset = 0,
                      String? sessionId,
                    }) async => HomepagePage(
                      items: [
                        _book('1', '山茶文具店', '小川糸'),
                        _book('2', '长安的荔枝', '马伯庸'),
                        _book('3', '人间草木', '汪曾祺'),
                        _book('4', '夜间图书馆', '卡洛斯·鲁依斯'),
                        _book('5', '雪国', '川端康成'),
                        _book('6', '云边有个小卖部', '张嘉佳'),
                      ],
                      nextOffset: null,
                      sessionId: null,
                    ),
                searchLoader: (query, {int page = 1}) async => const [],
              ),
            ),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _shotTheme(Brightness.light),
            home: Scaffold(
              body: const SafeArea(child: HomePage()),
              bottomNavigationBar: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AdaptiveNavBar(
                  selectedIndex: 0,
                  onSelected: (_) {},
                  overVideo: false,
                  staticMaterial: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-home-ipad.png'),
    );
  });

  testWidgets('search glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          home: const SearchPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-search.png'),
    );
  });

  testWidgets('band tools glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          home: const BandRpkToolPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-band-rpk.png'),
    );
  });

  testWidgets('more pages glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();

    Future<void> shoot(WidgetTester tester, Widget page, String file) async {
      await tester.pumpWidget(
        LiquidGlassWidgets.wrap(
          brightnessResolver: Theme.maybeBrightnessOf,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _shotTheme(Brightness.light),
            home: page,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 1));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('/tmp/shots/$file'),
      );
    }

    await shoot(tester, const MinePage(), 'glass-mine.png');
    await shoot(tester, const CachedBooksPage(), 'glass-cached-books.png');
    await shoot(tester, const ReadingStatisticsPage(), 'glass-statistics.png');
  });

  testWidgets('player glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();

    final player = ControlledNativePlayer()
      ..width = 1080
      ..height = 1920
      ..totalDuration = const Duration(minutes: 24);
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          home: PlayerPage(
            shortSeries: true,
            bookId: 'shot-book',
            title: '风起长安',
            eps: [
              for (var index = 1; index <= 24; index++)
                Chapter(itemId: '$index', title: '第 $index 集', volumeName: ''),
            ],
            startIndex: 0,
            historyStore: ControlledReaderStore(),
            contentLoader: (chapter) async => {
              'video_url': 'https://example.invalid/${chapter.itemId}.mp4',
            },
            playerFactory: () => player,
            seriesLoader: (_) async => SeriesDetail.empty,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-player.png'),
    );
    // 播放器 dispose 时会调平台通道（keepScreenOn），测试里必须 mock 掉，
    // 否则留下 pending timer 让整个用例失败。
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('fqapp/native_player'),
          (call) async => null,
        );
  });

  testWidgets('detail glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          home: DetailPage(
            item: MediaItem(
              id: 'd1',
              title: '长安的荔枝',
              cover: '',
              author: '马伯庸',
              badge: '',
              ep: '全 12 章',
              kind: 'book',
            ),
            detailLoader: (bookId, {tab = '推荐'}) async => {
              'intro': '一座小城，两样东西，一座城和一个人。',
            },
            directoryLoader: (bookId, {tab = '推荐'}) async => const [],
            seriesLoader: (_) async => SeriesDetail.empty,
            connectivity: () async => (online: true, metered: false),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-detail.png'),
    );
  });

  testWidgets('duo outer detail', (tester) async {
    // Duo 外屏 466×678 + 图书详情页：二级页在竖栏姿态下的实拍。
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(1398, 2034);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(
      top: 141,
      right: 186,
      bottom: 60,
    );
    tester.view.viewPadding = const FakeViewPadding(
      top: 141,
      right: 186,
      bottom: 60,
    );
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          builder: (context, child) => GlassNavigationShell(
            verticalBarBehavior: GlassVerticalBarBehavior.automatic,
            child: child ?? const SizedBox.shrink(),
          ),
          home: DetailPage(
            item: MediaItem(
              id: 'd1',
              title: '长安的荔枝',
              cover: '',
              author: '马伯庸',
              badge: '',
              ep: '全 12 章',
              kind: 'book',
            ),
            detailLoader: (bookId, {tab = '推荐'}) async => {
              'intro': '一座小城，两样东西，一座城和一个人。',
            },
            directoryLoader: (bookId, {tab = '推荐'}) async => const [],
            seriesLoader: (_) async => SeriesDetail.empty,
            connectivity: () async => (online: true, metered: false),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-duo-detail.png'),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('duo inner portrait detail', (tester) async {
    // Duo 内屏竖屏 626×890 + 图书详情页：普通手机形态的对照。
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(1878, 2670);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 150, bottom: 90);
    tester.view.viewPadding = const FakeViewPadding(top: 150, bottom: 90);
    addTearDown(tester.view.reset);
    await _loadFonts();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          builder: (context, child) => GlassNavigationShell(
            verticalBarBehavior: GlassVerticalBarBehavior.automatic,
            child: child ?? const SizedBox.shrink(),
          ),
          home: DetailPage(
            item: MediaItem(
              id: 'd1',
              title: '长安的荔枝',
              cover: '',
              author: '马伯庸',
              badge: '',
              ep: '全 12 章',
              kind: 'book',
            ),
            detailLoader: (bookId, {tab = '推荐'}) async => {
              'intro': '一座小城，两样东西，一座城和一个人。',
            },
            directoryLoader: (bookId, {tab = '推荐'}) async => const [],
            seriesLoader: (_) async => SeriesDetail.empty,
            connectivity: () async => (online: true, metered: false),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-duo-inner-detail.png'),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('audio glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();
    final player = ControlledNativePlayer()
      ..width = 1080
      ..height = 1920;
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _shotTheme(Brightness.light),
          home: AudioPage(
            bookId: 'book',
            title: '长安的荔枝',
            cover: '',
            chapters: [
              for (var i = 1; i <= 3; i++)
                Chapter(itemId: 'book-\$i', title: '第 \$i 章', volumeName: ''),
            ],
            startIndex: 0,
            historyStore: ControlledReaderStore(),
            sourceLoader: (id, {toneId}) async => AudioSource(
              itemId: id,
              url: 'https://example.invalid/audio.mp3',
              toneId: toneId ?? '0',
            ),
            voicesLoader: () async => const [],
            playerFactory: () => player,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-audio.png'),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('fqapp/native_player'),
          (call) async => null,
        );
  });

  testWidgets('library glass', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    // 真机安全区：刘海 59pt + Home Indicator 34pt。默认 0 会让版式看起来
    // 比实际更贴边，没法判断顶栏/底栏留白是否正确。
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _loadFonts();

    await tester.runAsync(() async {
      final books = [
        _book('b1', '山茶文具店', '小川糸'),
        _book('b2', '长安的荔枝', '马伯庸'),
        _book('b3', '人间草木', '汪曾祺'),
        _book('b4', '夜间图书馆', '卡洛斯·鲁依斯'),
      ];
      for (final b in books) {
        await ShelfStore.instance.add(b);
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await LibraryStore.instance.addHistory({
        'id': 'b1',
        'kind': 'book',
        'title': '山茶文具店',
        'episode': 3,
        'chapterCount': 12,
        'progress': 0.42,
        'time': DateTime.now().millisecondsSinceEpoch,
      });
    });

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: _shell(
          index: 2,
          body: LibraryPage(cacheStore: MemoryChapterCache()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('/tmp/shots/glass-library.png'),
    );
  });
}
