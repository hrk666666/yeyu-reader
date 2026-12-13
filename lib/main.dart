import 'services/audio_downloader.dart';
import 'services/band_book/band_auto_connect.dart';
import 'services/app_update_service.dart';
import 'widgets/settings/update_check_ui.dart';
import 'widgets/desktop_app_frame.dart';
import 'services/native_player.dart';
import 'services/desktop_platform.dart';
import 'services/glass_breakpoints.dart';
import 'services/platform_capabilities.dart';
import 'services/platform_channel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show
        GlassBarMinimizeBehavior,
        GlassNavigationShell,
        GlassSwipeCommitTransition,
        GlassTabBarMinimizeController,
        GlassThemeData,
        GlassVerticalBarBehavior,
        LiquidGlassWidgets,
        ProgressiveBlur;

import 'dart:async';

import 'config/feature_flags.dart';
import 'pages/category_page.dart';
import 'pages/home_page.dart';
import 'pages/search_page.dart';
import 'pages/audio_page.dart';
import 'pages/band_book_page.dart';
import 'pages/cached_books_page.dart';
import 'pages/drama_page.dart';
import 'pages/library_page.dart';
import 'pages/mine_page.dart';
import 'services/app_log.dart';
import 'services/app_theme.dart';
import 'services/ui_style.dart';
import 'services/audio_download_store.dart';
import 'services/audio_floating_routes.dart';
import 'services/drama_cache_preferences.dart';
import 'services/audio_preferences.dart';
import 'services/player_preferences.dart';
import 'services/player_layout_preferences.dart';
import 'services/backend_service.dart';
import 'services/digg_store.dart';
import 'services/drama_channel_preferences.dart';
import 'services/drama_download_store.dart';
import 'services/drama_downloader.dart';
import 'services/fair_memory.dart';
import 'services/connectivity_status.dart';
import 'services/home_feed_cache.dart';
import 'services/library_store.dart';
import 'services/rank_cache.dart';
import 'services/player_style_config.dart';
import 'services/short_series_font_scale.dart';
import 'services/playlet_share.dart';
import 'services/poster_cache.dart';
import 'services/shelf_group_store.dart';
import 'services/shelf_store.dart';
import 'services/shelf_view_store.dart';
import 'services/swipe_guide_store.dart';
import 'services/third_party_licenses.dart';
import 'widgets/lazy_indexed_stack.dart';
import 'widgets/shell_dock.dart';
import 'widgets/shell/glass_nav_rail.dart';
import 'widgets/adaptive/adaptive.dart';
import 'widgets/unsupported_feature_page.dart';
import 'widgets/home/home_design.dart';
import 'debug/screenshot_server.dart';
import 'debug/screenshot_routes.dart';
import 'theme/page_route.dart';

Future<void> main() async {
  // 绑定初始化与 runApp 必须处在同一个 Zone：此前 `ensureInitialized` 在
  // Zone 外、`runApp` 在 `runZonedGuarded` 里，Flutter 每次冷启动都会断言
  // 「Zone mismatch」并把它当成框架异常抛出来（真机 app.log 每次启动一条
  // `[E] framework: Zone mismatch`，2026-10-25），把真正的异常淹没在启动
  // 噪声里。因此整条启动流程收进同一个受保护的 Zone。
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    // 装配失败不许挡住界面：记一条错误后照常 runApp，各页面自行退化。
    try {
      await _prepareRuntime();
    } catch (error, stack) {
      AppLog.e('main', '启动装配失败，继续挂载界面', error: error, stack: stack);
    }
    // 第二套液态玻璃 UI 的 shader 预热。失败只退化：默认 MD3 界面完全
    // 不依赖它，运行期切到玻璃风格时各控件会按需加载 shader（可能首帧
    // 有一次轻微占位），但绝不让预热失败挡住启动。
    try {
      await LiquidGlassWidgets.initialize();
      // 渐进模糊（顶栏/底栏渐变雾化）在 Impeller 后端走官方 fragment
      // shader。预编译一次，避免切入玻璃风格时顶栏第一帧还没 shader、
      // 退化成均匀模糊造成的闪变。失败不影响启动（组件自身会兜底）。
      await ProgressiveBlur.preload();
    } catch (error, stack) {
      AppLog.w(
        'main',
        '液态玻璃 shader 预热失败，玻璃风格将按需加载',
        error: error,
        stack: stack,
      );
    }
    // wrap 常驻：它只是插入 adaptive quality / theme scope，对 MD3 控件
    // 零副作用；brightnessResolver 把 Material 的 ThemeMode 明暗桥接给玻璃
    // 控件，避免玻璃风格下跟随系统 / 深色模式取色错乱。
    runApp(
      LiquidGlassWidgets.wrap(
        child: const ProviderScope(child: FqApp()),
        brightnessResolver: Theme.maybeBrightnessOf,
        adaptiveQuality: true,
        // GlassSpec 的「材质全局唯一」：整棵树只有这一处选材质预设，
        // 页面不得自行改 GlassStyle，否则同一块玻璃在不同页光学不一致。
        theme: const GlassThemeData.ios27(),
        // Skill §2：尊重系统无障碍设置，Reduce Motion / Reduce Transparency
        // 时自动降级玻璃材质，避免前庭不适与可读性下降。
        respectSystemAccessibility: true,
      ),
    );
  }, (error, stack) => AppLog.e('zone', '未捕获异步异常', error: error, stack: stack));
}

/// `runApp` 之前的运行时装配：桌面窗口回调、应用内日志、分享与 Rust 日志的桥。
/// 这些都不决定界面能不能起来，所以失败只记日志（见 [main]）。
Future<void> _prepareRuntime() async {
  registerPortedUiLicenses();
  if (isWindowsDesktop) await DesktopPlatform.instance.initialize();
  // 应用内日志：接管 debugPrint 与 FlutterError.onError，未处理异步异常由
  // [main] 的 runZonedGuarded 捕获；文件持久化异步开启，失败只退回内存模式。
  AppLog.instance.install();
  unawaited(AppLog.instance.startPersistence());
  // 短剧分享的「系统分享」走 Android 的 Intent.ACTION_SEND
  //（官方同一条路径）。桥不可用时 PlayletShare 自动降级为复制链接，
  // 不会把失败说成成功。
  // 插件回 false 表示没能调起选择器（没有可分享的应用），必须原样返回：
  // 「调不起来」与「已分享」是两件事。
  SharePlusLite.handler = ({required title, required text}) async {
    final launched = await const AppMethodChannel(
      'fqapp/share',
    ).invokeMethod<bool>('shareText', {'title': title, 'text': text});
    return launched ?? false;
  };
  // Rust 核心日志的读取入口：日志页「Rust」视图读 runtime_dir/rust.log。
  // 核心只在 Android 落盘（桌面/测试构建不装 logger），读不到时页面给空态。
  RustLogSource.reader = BackendService.instance.readRustLog;
  if (isWindowsDesktop) {
    DesktopPlatform.instance.beforeClose = () async {
      DramaDownloader.instance.pauseAll();
      AudioDownloader.instance.pauseAll();
      await FairMemoryService.instance.flushForExit();
      try {
        await NativePlayer.pauseOthers();
      } catch (error, stack) {
        // 退出路径继续往下走，但失败要留痕：否则「关闭后还有声音」无从查起。
        AppLog.w('exit', '退出前暂停播放器失败', error: error, stack: stack);
      }
      try {
        await BackendService.instance.stop();
      } catch (error, stack) {
        AppLog.w('exit', '退出前停止后端失败', error: error, stack: stack);
      }
      await Hive.close();
    };
  }
}

Future<void> _initializeLocalData() async {
  await Hive.initFlutter();
  // 以下初始化互相独立（各开各的 box / 各读各的配置），串行等只会把
  // 磁盘 I/O 叠加到冷启动里；并行发起，失败语义与串行时一致：必需项
  // （书架/历史）失败仍使启动失败，可选项各自吞错退化。
  Future<void> optional(Future<void> Function() run) async {
    try {
      await run();
    } catch (error, stack) {
      // 可选项失败时启动照常继续，但必须留下可检索的记录，否则一个永远
      // 打不开的可选 box 会以「某功能默默不生效」的形式表现出来。
      AppLog.w('startup', '可选本地数据初始化失败，已跳过', error: error, stack: stack);
    }
  }

  await Future.wait<void>([
    LibraryStore.instance.init(),
    // The 加入书架 collection is optional data: a failure here must not block
    // startup, which is why it shares the retryable bootstrap with the history.
    ShelfStore.instance.init(),
    // 书架分组与视图偏好都在书架数据之后装配：页面首帧就能读到版式，
    // 分组只在就绪后参与筛选（未就绪时读 API 安全降级）。两者都是可选数据，
    // 打不开时页面退化为「全部 / 默认版式」而不是拖住启动。
    optional(ShelfGroupStore.instance.init),
    optional(ShelfViewStore.instance.load),
    // 短剧 feed 的 点赞 也是可选本地数据，与书架同一处理：开箱失败不能让
    // 启动失败，否则一个纯装饰性的集合会拖住短剧页之外的所有功能。
    optional(() async {
      await DiggStore.instance.init();
      // DiggStore 自己把「不可用」当成「没有点赞」处理（见 _openBox）。
    }),
    // 「上滑查看更多视频」的一次性标记同样是可选数据：读不到就当没弹过，
    // 弹一次的语义退化成「本次启动弹一次」也不能拖住启动。
    optional(() async {
      await SwipeGuideStore.instance.init();
      // SwipeGuideStore 自己把「不可用」当成「未显示」处理。
    }),
    // 首页 feed 的冷启动缓存也是可选数据：打不开就当没有缓存，
    // 首页退化为先加载再显示，其余行为不变。
    optional(() async {
      HomeFeedCache.hiveReady = true;
      await HomeFeedCache.instance.warmUp();
      // HomeFeedCache 自己把「不可用」当成「没有缓存」处理。
    }),
    // 榜单缓存同理：开箱失败只是退化为每次现拉。
    optional(() async {
      RankCache.hiveReady = true;
      await RankCache.instance.warmUp();
      // RankCache 自己把「不可用」当成「没有缓存」处理。
    }),
    // 官方播放页开关（PlayerBottomStyleConfig / 清屏反转 / 横屏锁）随同一份
    // 运行时配置读取；读不到就用默认值，不能拖住启动。
    PlayerStyleConfig.load(),
    // 官方播放页字号档（jk3/b 的 SP）同理：读失败回标准档，不拖启动。
    ShortSeriesFontScale.load(),
    // 解码器偏好必须先进内存：`NativePlayer.create` 在起播路径上直接读它，
    // 不能在那里再 await 读盘（见 DecoderPreferenceCache 的说明）。
    optional(DecoderPreferenceCache.load),
    // 离线缓存的记录箱启动即打开：播放器的离线命中只在 box 就绪时才查
    // （避免运行中途首次 openBox 失败产生游离异步错误）。可选数据，失败
    // 只退化为「本会话不查离线」。
    optional(HiveDramaDownloadStore.instance.warmUp),
    // 听书音频离线记录箱：与短剧箱分开，同样只在就绪时才查离线命中。
    optional(HiveAudioDownloadStore.instance.warmUp),
  ]);
  // 听书后台播放开关：异步读取 SharedPreferences，失败退化为默认开启。
  unawaited(AudioPreferences.instance.load());
  // 短剧「边看边往后缓存」的开关与集数：同一条装配链里读，避免播放页
  // 起来时还没加载完、拿默认值把用户关掉的开关又打开。
  unawaited(DramaCachePreferences.instance.load());
  // 短剧切后台悬浮窗开关（#24）：异步读取，失败退化为默认关闭。
  unawaited(PlayerPreferences.loadFloatingWindow());
  // 离线缓存的网络门（官方 onNetChangeCheck）：断网/只剩计费链路时
  // 自动暂停下载队列，半成品保留。监听失败只退化为「无自动暂停」。
  try {
    Connectivity().onConnectivityChanged.listen((results) {
      final view = foldConnectivity(results);
      DramaDownloader.instance.updateConnectivity(
        online: view.online,
        metered: view.metered,
      );
      AudioDownloader.instance.updateConnectivity(
        online: view.online,
        metered: view.metered,
      );
    });
  } catch (_) {
    // 监听连通性只为自动暂停下载；拿不到不构成启动失败，但值得留一条记录，
    // 否则「断网没自动暂停」会被当成下载器自己的 bug。
    AppLog.w('startup', '连通性监听注册失败，自动暂停下载不可用');
  }
  // 海报缓存的字节预算清扫：超额时删最旧的图。失败不影响任何页面。
  unawaited(PosterCache.instance.enforceBudget());
  // 小米澎湃 OS 公平运行内存：注册 TRIM/KILL 通道回调。必须在启动时构造，
  // 否则广播到达时 Dart 侧还没有处理函数，原生侧只能按“未处理”回。
  FairMemoryService.instance.init();
  final sp = await SharedPreferences.getInstance();
  // Note: Optional preference schemas cannot block local data startup; see
  // .agents/notes/implemented/bug-fix/2026-09-17-persistent-data-and-web-cancellation.md.
  final savedTheme = sp.get(themeModeKey);
  themeModeNotifier.value = themeModeFromName(
    savedTheme is String ? savedTheme : null,
  );
  // 第二套 UI 风格：默认玻璃（液态玻璃为标准形态）。
  final savedUiStyle = sp.get(uiStyleKey);
  uiStyleNotifier.value = uiStyleFromName(
    savedUiStyle is String ? savedUiStyle : null,
  );
  // 墨水屏模式与深色模式同为可选偏好：读不到退化为关闭，不拖住启动。
  einkModeNotifier.value = sp.getBool(einkModeKey) ?? false;
  // OLED 纯黑与墨水屏互斥；两个旧值同时为 true 时墨水屏优先。
  oledModeNotifier.value = sp.getBool(oledModeKey) ?? false;
  // 播放页布局（短剧上下分屏/左右分栏）同样是可选偏好：读不到退化为
  // 沉浸式，不阻塞启动。
  PlayerLayoutPreferences.mode.value = PlayerLayoutPreferences.decode(
    sp.getString(PlayerLayoutPreferences.key),
  );
  // 短剧分区上次停在哪个频道（官方 SP `last_tab_type`）：同样只读一次，
  // 页面在 initState 同步取用，首帧不会先闪「推荐」。
  DramaChannelPreferences.load(sp);
}

class FqApp extends StatefulWidget {
  const FqApp({super.key});

  @override
  State<FqApp> createState() => _FqAppState();
}

class _FqAppState extends State<FqApp> {
  // Official tabbar + 18dp applies on every page. Our floating dock is 64
  // high with an 8px gap; the desktop shell has no bottom bar.
  final _audioRoutes = AudioFloatingRoutes(
    defaultBottomInset: isWindowsDesktop ? 0 : 72,
  );
  // Desktop fullscreen reparents the content; keep the playback owner alive.
  final _audioScopeKey = GlobalKey();
  final _navigatorKey = isWindowsDesktop
      ? DesktopPlatform.navigatorKey
      : GlobalKey<NavigatorState>();

  void _onScreenshotRoute() {
    final req = screenshotRouteRequest.value;
    if (req == null) return;
    final nav = _navigatorKey.currentState;
    if (nav == null) return;
    if (req.name == 'back') {
      // 截图验收用：不只是弹一层，而是一路回到根路由。
      // 逐层 pop 在嵌套 Navigator / 连续截图时会漏，导致上一页的栈
      // 还压在下面，后面每张图截到的都不是目标页面。
      if (nav.canPop()) nav.popUntil((route) => route.isFirst);
    } else {
      final page = screenshotPageFor(req.name);
      if (page != null) {
        nav.push(appPageRoute<void>(builder: (_) => page));
      }
    }
    // 标记已消费（含 id），控制端据此确认指令已执行完毕。
    lastConsumedRouteId = req.id;
  }

  @override
  void initState() {
    super.initState();
    // 截图验收：监听控制端的路由请求（仅 debug + YEYU_SCREENSHOT=1 下
    // 控制端才会启动并写入，发布版该 notifier 始终为 null，零副作用）。
    screenshotRouteRequest.addListener(_onScreenshotRoute);
  }

  @override
  void dispose() {
    screenshotRouteRequest.removeListener(_onScreenshotRoute);
    BackendService.instance.cancelStartupTimeout();
    _audioRoutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 风格切换必须重建 MaterialApp：玻璃版是独立的 ThemeData（中性色板 +
    // iOS 字阶），只换控件不换主题会留下品牌粉的 tonal 底。
    return ValueListenableBuilder<UiStyle>(
      valueListenable: uiStyleNotifier,
      builder: (context, uiStyle, _) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: themeModeNotifier,
          builder: (context, mode, _) {
            return ValueListenableBuilder<bool>(
              valueListenable: einkModeNotifier,
              builder: (context, eink, _) {
                return ValueListenableBuilder<bool>(
                  valueListenable: oledModeNotifier,
                  builder: (context, oled, _) {
                    // 墨水屏强制浅色纯黑白：深色反白在墨水屏上残影最重。
                    final effectiveMode = eink ? ThemeMode.light : mode;
                    return MaterialApp(
                      navigatorKey: _navigatorKey,
                      navigatorObservers: [_audioRoutes],
                      builder: (context, child) {
                        final palette = HomePalette.of(context);
                        final playback = AudioPlaybackScope(
                          key: _audioScopeKey,
                          navigatorKey: _navigatorKey,
                          recentListen: loadRecentListen,
                          child: child ?? const SizedBox.shrink(),
                        );
                        // 官方导航壳：把顶栏玻璃按钮提到 Navigator **之上**托管，
                        // 于是路由内容左右滑动时按钮留在原地不动 —— iOS 26 的
                        // 「栏按钮属于导航栈，不属于某个页面」模型。
                        // 壳必须包住 Navigator，所以放在包含 Navigator 的整棵
                        // 子树外层；壳自己把托管的 chrome 画在 Navigator 之上。
                        // MD3 风格下没有 pinned 栏注册，壳保持关闭即可。
                        final appTree = AudioFloatingRouteScope(
                          routes: _audioRoutes,
                          child: isWindowsDesktop
                              ? DesktopAppFrame(child: playback)
                              : playback,
                        );
                        final shell = GlassNavigationShell(
                          enabled: isGlassUi,
                          // M4：返回手势提交时用交叉淡入，而不是让上一页整块
                          // 滑走——玻璃栏按钮在滑动中要留在原位做 gel morph，
                          // 硬切的位移会让按钮跟着页面一起飘。
                          swipeCommitTransition:
                              GlassSwipeCommitTransition.crossFade,
                          // M1（P0）：iPhone Duo 折叠屏竖条。壳会自动把
                          // GlassAppBar.pinned / GlassTabBar / GlassToolbar /
                          // GlassLargeTitle 搬进 48pt 竖条——前提是页面把顶栏
                          // 按钮声明成 GlassBarItem 数据（各页已改）。
                          verticalBarBehavior:
                              GlassVerticalBarBehavior.automatic,
                          child: appTree,
                        );
                        // Routes without an AppBar need a live fallback above the
                        // Navigator; the covered root route cannot paint its style.
                        // Reader/video annotations still override this default.
                        return AnnotatedRegion<SystemUiOverlayStyle>(
                          value:
                              (palette.dark
                                      ? SystemUiOverlayStyle.light
                                      : SystemUiOverlayStyle.dark)
                                  .copyWith(
                                    statusBarColor: palette.canvas,
                                    systemNavigationBarColor: palette.canvas,
                                    systemNavigationBarDividerColor:
                                        palette.canvas,
                                    systemNavigationBarIconBrightness:
                                        palette.dark
                                        ? Brightness.light
                                        : Brightness.dark,
                                  ),
                          child: shell,
                        );
                      },
                      title: '页屿',
                      debugShowCheckedModeBanner: false,
                      // OLED 纯黑只在深色下生效（浅色时 createTheme 直接忽略）。
                      theme: _theme(Brightness.light, eink: eink, oled: oled),
                      darkTheme: _theme(
                        Brightness.dark,
                        eink: eink,
                        oled: oled,
                      ),
                      themeMode: effectiveMode,
                      // 全 App 文案是中文，系统文本菜单（复制/粘贴/全选）与 Material
                      // 内置文案也必须跟着中文：缺 delegates 时一律回退英文（#79）。
                      locale: const Locale('zh', 'CN'),
                      supportedLocales: const [
                        Locale('zh', 'CN'),
                        Locale('en'),
                      ],
                      localizationsDelegates:
                          GlobalMaterialLocalizations.delegates,
                      home: AppBootstrap(
                        backendStarter: BackendService.instance.start,
                        child: const RootShell(),
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  ThemeData _theme(
    Brightness brightness, {
    bool eink = false,
    bool oled = false,
  }) => AppTheme.createTheme(brightness, einkMode: eink, oledMode: oled);
}

/// Opens local data before any page can access LibraryStore's boxes. Failed
/// initialization is retryable without clearing or replacing the user's data.
/// See .agents/notes/implemented/bug-fix/2026-09-17-reviewed-runtime-boundaries.md.
///
/// When [backendStarter] is provided, the backend starts concurrently with
/// local-data init instead of waiting for it (the two chains are independent:
/// the backend only needs the asset bundle + app dir, never Hive/SharedPrefs
/// stores). The backend future is deliberately NOT awaited here: RootShell
/// awaits the same shared future (BackendService.start is idempotent) and
/// owns backend-error UI. When null (widget tests), no backend starts here.
class AppBootstrap extends StatefulWidget {
  final Widget child;
  final Future<void> Function()? initializer;
  final Future<void> Function()? backendStarter;

  const AppBootstrap({
    super.key,
    required this.child,
    this.initializer,
    this.backendStarter,
  });

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  bool _initializing = false;
  bool _ready = false;
  bool _failed = false;
  Future<void>? _backendFuture;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    if (_initializing || _ready) return;
    setState(() {
      _initializing = true;
      _failed = false;
    });
    // Start the backend before awaiting local data (see class doc): the
    // two chains run concurrently; a retry must not start it twice.
    _backendFuture ??= widget.backendStarter?.call();
    // Attach a no-op error handler so a backend failure is never reported
    // as an unhandled async error if RootShell never mounts to await the
    // same future (e.g. local-data init keeps failing). RootShell awaiting
    // the original future still observes the error.
    unawaited(_backendFuture?.then<void>((_) {}, onError: (_) {}));
    try {
      await (widget.initializer ?? _initializeLocalData)();
      if (mounted) setState(() => _ready = true);
    } catch (error, stack) {
      debugPrint('[bootstrap] init failed: $error\n$stack');
      // 这里不写日志：启动失败发生在持久化开启之前，而 AppLog 的写入会排到
      // 那条尚未完成的 I/O 之后（test/app_bootstrap_test.dart 的失败路径用例
      // 因此会挂到超时）。失败本身已经由界面的重试入口与 runZonedGuarded 呈现。
      if (mounted) setState(() => _failed = true);
    } finally {
      _initializing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.child;
    return AdaptiveScaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_failed)
                  Icon(
                    Icons.error_outline_rounded,
                    color: Theme.of(context).colorScheme.error,
                  )
                else
                  const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(_failed ? '无法读取本地数据' : '正在读取本地数据…'),
                if (_failed) ...[
                  const SizedBox(height: 8),
                  const Text('请检查设备可用空间后重试。', textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  AdaptiveButton.outlined(
                    onPressed: _initialize,
                    child: const Text('重试'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RootShell extends StatefulWidget {
  final Future<void> Function()? backendStarter;

  const RootShell({super.key, this.backendStarter});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;
  bool _backendReady = false;

  /// 首页 feed 的滚动控制器，由壳层持有以便底部栏触发回顶部。
  final ScrollController _homeScroll = ScrollController();

  /// 底栏滚动收起控制器（R1：`tabViewBottomAccessory` + `onScrollDown`）。
  ///
  /// 由壳持有而不是各页持有：标签栏只有一个，而滚动体有五个。壳把 body
  /// 冒泡上来的 [ScrollNotification] 直接喂给 `handleNotification`，
  /// 于是任何页（首页、书架、我的…）滚动都能收起它，页面零改动。
  final GlassTabBarMinimizeController _tabMinimize =
      GlassTabBarMinimizeController(
        behavior: GlassBarMinimizeBehavior.onScrollDown,
      );

  /// 启动更新检查调度器（可取消的延时定时器，dispose 时取消）。
  final AppUpdateScheduler _updateScheduler = AppUpdateScheduler();

  /// 自动化截图验收用的本地控制端（仅 debug + YEYU_SCREENSHOT=1 时启动）。
  late final ScreenshotServer _screenshotServer;

  /// 上一次「重复点击底部首页 tab」的时间，用于 800ms 防抖。
  ///
  /// 官方对重复点击用 `throttleFirst(800L, MILLISECONDS)`
  /// （BookshelfVideoMultiTabFragment.java:101）。
  DateTime? _lastHomeTabRepeatAt;

  /// 底部 tab 被选中。重复点当前 tab 时回到首页顶部。
  ///
  /// 官方把它放在底部栏而不是页内：`onBottomTabRepeatClick()` 转发到当前
  /// fragment，最终是 `scrollToPosition(0)`（BookshelfVideoTabFragment.java:247）。
  /// 首页头部是普通 sliver（不是折叠 AppBar），把 offset 归零即等价，吸顶的
  /// 分类栏会自己重新吸住。
  void _selectTab(int index) {
    // 短剧入口关闭时，任何指向 1 号的跳转都退到书架，不让壳层停在隐藏页上。
    if (!kDramaEnabled && index == 1) index = 2;
    if (index != _index) {
      setState(() => _index = index);
      return;
    }
    if (index != 0) return; // 只有首页有 feed 需要回顶
    final now = DateTime.now();
    final last = _lastHomeTabRepeatAt;
    if (last != null && now.difference(last).inMilliseconds < 800) return;
    _lastHomeTabRepeatAt = now;
    if (!_homeScroll.hasClients) return;
    // M3 NavigationBar 重复选中当前目的地时回到列表顶部，用官方
    // standard decelerate 曲线 + medium2 时长，不再瞬间跳变。
    unawaited(
      _homeScroll.animateTo(
        _homeScroll.position.minScrollExtent,
        duration: Durations.medium2,
        curve: Easing.standardDecelerate,
      ),
    );
  }

  String? _backendError;

  @override
  void initState() {
    super.initState();
    // 截图控制端：回调都做 mounted 保护；切风格直接写全局 notifier，
    // 与设置页手动切换走完全相同的路径，保证截图即真实用户所见。
    _screenshotServer = ScreenshotServer(
      onTab: (index) {
        if (mounted) _selectTab(index);
      },
      onStyle: (style) => uiStyleNotifier.value = style,
      onRoute: (name) => requestScreenshotRoute(name),
    );
    unawaited(_screenshotServer.start());
    // 短剧频道在推荐（视频流）与浅色页之间切换时，悬浮 dock 和系统导航栏
    // 要跟着换肤，所以停在壳层的 build 里监听。
    dramaLightPageNotifier.addListener(_onDramaChromeChanged);
    _startBackend();
    // 启动后静默尝试连接手环并做一轮同步（设置里可关），失败不打扰用户。
    BandAutoConnect.instance.schedule();
    // 启动后静默检查更新与公告（update.json 单文件，默认可关）。
    _updateScheduler.schedule((result) {
      if (!mounted) return;
      // ignore: discarded_futures
      showUpdateFlow(context, result, autoPrompt: true);
    });
  }

  void _onDramaChromeChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _startBackend() async {
    setState(() {
      _backendError = null;
    });
    try {
      await (widget.backendStarter ?? BackendService.instance.start)();
      if (mounted) {
        setState(() => _backendReady = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _backendError = '$e';
        });
      }
    }
  }

  @override
  void dispose() {
    BandAutoConnect.instance.cancel();
    _updateScheduler.cancel();
    dramaLightPageNotifier.removeListener(_onDramaChromeChanged);
    unawaited(_screenshotServer.dispose());
    _homeScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_backendReady) {
      return AdaptiveScaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_backendError == null)
                    const CircularProgressIndicator()
                  else
                    Icon(
                      Icons.error_outline_rounded,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  const SizedBox(height: 16),
                  Text(_backendError == null ? '正在启动本地服务...' : '启动失败'),
                  AdaptiveButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      appPageRoute(builder: (_) => const CachedBooksPage()),
                    ),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('离线阅读'),
                  ),
                  if (_backendError != null) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _backendError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, color: Colors.red),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AdaptiveButton.outlined(
                      onPressed: _startBackend,
                      child: const Text('重试'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (isWindowsDesktop) {
      return ValueListenableBuilder<int>(
        valueListenable: desktopTab,
        builder: (context, index, _) {
          AudioFloatingRouteScope.configure(context, hidden: index == 1);
          return LazyIndexedStack(
            index: index,
            children: [
              const HomePage(),
              const DramaPage(),
              LibraryPage(
                onBrowse: () => desktopTab.value = 0,
                onFindDrama: () => desktopTab.value = 1,
              ),
              // 手环传书排在书架之后：与底部 dock / 桌面侧栏同序，
              // 短剧仍是下标 1，AudioFloatingRouteScope 的 hidden 条件不用改。
              const BandBookPage(),
              const MinePage(),
            ],
          );
        },
      );
    }
    AudioFloatingRouteScope.configure(context, hidden: _index == 1);
    final palette = HomePalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDramaTab = _index == 1;
    // 短剧的推荐频道压在全屏视频流上，dock 用深色玻璃；看剧/漫剧/最近/收藏
    // 是浅色页，dock 跟主题走，否则浅色外观下页面是奶白、dock 还是黑的。
    final dramaOnVideo = isDramaTab && !dramaLightPageNotifier.value;
    // 系统导航栏（Android 底部系统自绘的那条）按当前画布取色。Flutter 的
    // light / dark 两套预设都把它写成纯黑底 + 白图标，浅色页面下会在最底部
    // 留一条突兀的黑带；短剧只有视频流（推荐）背后是视频，仍用黑。
    final lightSystemIcons = dramaOnVideo || isDark;
    // M3：宽屏（iPad 横屏 / 桌面宽窗）把导航收进左侧栏，底栏不再占位。
    final wide = isGlassUi && GlassBreakpoints.usesSideRail(context);
    return AdaptiveScaffold(
      // 官方 M3 NavigationBar 是贴底的实体表面（surfaceContainer + level2
      // elevation），内容不应延伸到它下面；原先 extendBody 是自研悬浮
      // GlassDock 需要的，胶囊浮在视频流上，标准 MD3 不再这么做。
      extendBody: false,
      // 状态栏图标亮度挂在壳层、按选中 tab 切换：短剧页是黑底视频流（官方
      // SeriesMallFragment 的透明顶栏直接压在 feed 上），深色图标在黑底上
      // 整条状态栏都看不见，必须浅色；其余各页浅色底用深色。样式放壳层而不是
      // 各页内部，是因为 IndexedStack 里未选中的页不参与绘制，页内
      // AnnotatedRegion 切走后会残留上一个页的样式。
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value:
            (lightSystemIcons
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark)
                .copyWith(
                  // 状态栏显式铺成画布色：透明状态栏在 Android 10+ 会被系统
                  // 叠一层对比度黑纱，奶白画布会被压成灰带。短剧视频流仍透明。
                  statusBarColor: dramaOnVideo
                      ? Colors.transparent
                      : palette.canvas,
                  systemNavigationBarColor: dramaOnVideo
                      ? Colors.black
                      : palette.canvas,
                  systemNavigationBarDividerColor: dramaOnVideo
                      ? Colors.black
                      : palette.canvas,
                  systemNavigationBarIconBrightness: lightSystemIcons
                      ? Brightness.light
                      : Brightness.dark,
                ),
        child: NotificationListener<ScrollNotification>(
          // R1：滚动手势直接喂给底栏的收起控制器——正常态收起成当前项
          // 胶囊、回顶再展开，对应 `tabBarMinimizeBehavior(.onScrollDown)`。
          // 放在壳层是因为滚动体有五个而标签栏只有一个。
          onNotification: (notification) {
            _tabMinimize.handleNotification(notification);
            return false;
          },
          child: GlassShellWideLayout(
            selectedIndex: _index,
            onSelected: _selectTab,
            showDrama: kDramaEnabled,
            onSearch: () => Navigator.push(
              context,
              SearchRoute(builder: (_) => const SearchPage()),
            ),
            child: LazyIndexedStack(
              index: _index,
              children: [
                HomePage(scrollController: _homeScroll),
                // iOS 首版没有原生播放器实现：把短剧页换成「暂不支持」占位，
                // 避免进入播放页时触发缺失的 fqapp/native_player 通道。
                if (supportsVideoPlayback)
                  const DramaPage()
                else
                  const UnsupportedFeaturePage(
                    icon: Icons.movie_outlined,
                    title: '短剧暂不支持',
                    description: '当前平台没有内置视频播放器。搜书、书架和阅读可以正常使用。',
                  ),
                // 空书架上的「去书城找书」切回首页 tab；收藏空态的「找短剧」
                // 切到短剧 tab。
                LibraryPage(
                  onBrowse: () => setState(() => _index = 0),
                  onFindDrama: kDramaEnabled
                      ? () => setState(() => _index = 1)
                      : null,
                ),
                // 手环传书插在书架与我的之间：与 ShellDock 的 _items 同序
                // （0 首页 / 1 短剧 / 2 书架 / 3 手环 / 4 我的），短剧保持下标 1，
                // 状态栏亮度、悬浮听书条隐藏等 _index == 1 的判断都不用动。
                const BandBookPage(),
                const MinePage(),
              ],
            ),
          ),
        ),
      ),
      // 上游 Wenku8 GlassDock：胶囊、拖动预览和液态玻璃选中区；短剧视频流
      // 与 OLED 纯黑下改用同色静态底板，不对每帧变化的画面做实时折射。
      //
      // 桌面画布不再用贴底标签栏：M3 要求导航收敛成左侧栏（248），
      // 这里传 null，侧栏由上面的 body Row 承载。
      bottomNavigationBar: wide
          ? null
          : AdaptiveNavBar(
              selectedIndex: _index,
              onSelected: _selectTab,
              showDrama: kDramaEnabled,
              overVideo: dramaOnVideo,
              staticMaterial: shellDockStaticMaterial(overVideo: dramaOnVideo),
              minimizeController: _tabMinimize,
              onSearch: () => Navigator.push(
                context,
                SearchRoute(builder: (_) => const SearchPage()),
              ),
              onCategory: () => Navigator.push(
                context,
                appSharedAxisRoute(builder: (_) => const CategoryPage()),
              ),
            ),
    );
  }
}
