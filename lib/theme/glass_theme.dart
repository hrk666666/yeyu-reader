import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassPageTransitionsBuilder;

/// 液态玻璃风格的唯一配色 / 字阶 / 度量源。
///
/// 这份文件是「玻璃版」的基准，不是 MD3 的变体。它照抄 iOS 27 的
/// **系统语义色**（system grouped background / label / separator /
/// systemBlue），而不是从品牌色 seed 生成的 tonal palette——
/// 后者的每一档都带品牌色倾向（粉、珊瑚），整页读起来是「有颜色的」；
/// 而 Apple 原生界面的底层是**中性灰 + 纯白卡 + 单色强调**，玻璃才显质感。
///
/// 与 [AppTheme.md3Scheme] 的关系：两者同签名、同 role，业务代码只认
/// `ColorScheme`，不认这套类名。切换风格 = 换一份 scheme，354 处取色点
/// 与 [HomePalette] 的全部 role 一次性跟着变，无需逐页改色值。
///
/// 参考：developer.apple.com/design/human-interface-guidelines/color
///      iOS 27 系统色（light / dark 两套语义值）
abstract final class GlassPalette {
  // ---- 强调色：iOS systemBlue ----
  static const Color blue = Color(0xFF007AFF);
  static const Color blueDark = Color(0xFF0A84FF);

  // ---- 语义色（浅色）----
  static const Color _lightCanvas = Color(
    0xFFF2F2F7,
  ); // systemGroupedBackground
  static const Color _lightCard = Color(
    0xFFFFFFFF,
  ); // secondaryGroupedBackground
  static const Color _lightFill = Color(0xFFE9E9EF); // tertiarySystemFill
  static const Color _lightSeparator = Color(0xFFC6C6C8);
  static const Color _lightHairline = Color(0xFFE5E5EA);
  static const Color _lightLabel = Color(0xFF000000);
  static const Color _lightSecondaryLabel = Color(0xFF8E8E93);

  // ---- 语义色（深色）----
  static const Color _darkCanvas = Color(0xFF000000);
  static const Color _darkCard = Color(0xFF1C1C1E);
  static const Color _darkFill = Color(0xFF2C2C2E);
  static const Color _darkSeparator = Color(0xFF38383A);
  static const Color _darkHairline = Color(0xFF2C2C2E);
  static const Color _darkLabel = Color(0xFFFFFFFF);
  static const Color _darkSecondaryLabel = Color(0xFF8E8E93);

  static const Color red = Color(0xFFFF3B30);
  static const Color redDark = Color(0xFFFF453A);

  /// 浅色系统 scheme。
  ///
  /// 关键映射（M3 role ← iOS 语义）：
  /// - `surface`                 ← systemGroupedBackground  页面底
  /// - `surfaceContainerLow`     ← secondaryGroupedBackground 内容卡
  /// - `surfaceContainer`        ← tertiarySystemFill        行内嵌套块
  /// - `surfaceContainerHighest` ← 搜索框 / 分段控件槽底
  /// - `outlineVariant`          ← separator（行间 0.5pt 发丝线）
  static const ColorScheme light = ColorScheme(
    brightness: Brightness.light,
    primary: blue,
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD6E9FF),
    onPrimaryContainer: Color(0xFF003A66),
    secondary: _lightSecondaryLabel,
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: _lightFill,
    onSecondaryContainer: _lightLabel,
    tertiary: blue,
    onTertiary: Color(0xFFFFFFFF),
    surface: _lightCanvas,
    onSurface: _lightLabel,
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: _lightCard,
    surfaceContainer: _lightFill,
    surfaceContainerHigh: _lightCard,
    surfaceContainerHighest: _lightFill,
    onSurfaceVariant: _lightSecondaryLabel,
    outline: _lightSeparator,
    outlineVariant: _lightHairline,
    error: Color(0xFFFF3B30),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFE5E3),
    onErrorContainer: Color(0xFF8A0000),
    surfaceTint: Color(0x00000000),
  );

  /// 深色系统 scheme。深色下分组背景是**纯黑**，卡片才抬到 #1C1C1E，
  /// 层次由「黑底 + 深灰卡 + 玻璃」产生，这与浅色的「灰底 + 白卡」同构。
  static const ColorScheme dark = ColorScheme(
    brightness: Brightness.dark,
    primary: blueDark,
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF004A8F),
    onPrimaryContainer: Color(0xFFD6E9FF),
    secondary: _darkSecondaryLabel,
    onSecondary: Color(0xFF000000),
    secondaryContainer: _darkFill,
    onSecondaryContainer: _darkLabel,
    tertiary: blueDark,
    onTertiary: Color(0xFF000000),
    surface: _darkCanvas,
    onSurface: _darkLabel,
    surfaceContainerLowest: Color(0xFF000000),
    surfaceContainerLow: _darkCard,
    surfaceContainer: _darkFill,
    surfaceContainerHigh: _darkCard,
    surfaceContainerHighest: _darkFill,
    onSurfaceVariant: _darkSecondaryLabel,
    outline: _darkSeparator,
    outlineVariant: _darkHairline,
    error: Color(0xFFFF453A),
    onError: Color(0xFF000000),
    errorContainer: Color(0xFF5C0000),
    onErrorContainer: Color(0xFFFFDAD6),
    surfaceTint: Color(0x00000000),
  );

  static ColorScheme of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// iOS 字阶（SF Pro 的 pt 值 + 字重 + 行高）。
///
/// 中文场景下 SF Pro 落到系统无衬线体（苹方 / 思源黑），字号与字重不变。
/// 与 MD3 的差异主要在大标题（34 vs 22）与 body（17 vs 14）：
/// iOS 正文更松、更大，这也是「Apple 感」最容易被察觉的地方。
abstract final class GlassType {
  static const TextStyle largeTitle = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.37,
    height: 1.18,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
  static const TextStyle title1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.36,
    height: 1.2,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
  static const TextStyle title2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.26,
    height: 1.24,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
  static const TextStyle title3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.45,
    height: 1.25,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
  static const TextStyle headline = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.41,
    height: 1.3,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
  static const TextStyle body = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.41,
    height: 1.35,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
  static const TextStyle callout = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.32,
    height: 1.3,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
  static const TextStyle subhead = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.24,
    height: 1.3,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
  static const TextStyle footnote = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.08,
    height: 1.3,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.3,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );

  /// 分组标题：13pt 全大写 + 字距，颜色是 secondaryLabel。
  /// 这是 iOS 设置类界面的标志性排版，Apple 参考图里 `SEGMENTED CONTROL`
  /// `SWITCHES (UISWITCH)` 就是它。
  static const TextStyle sectionHeader = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.08,
    height: 1.3,
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
  );
}

/// iOS 布局度量。
abstract final class GlassMetrics {
  /// 分组卡圆角：iOS 26 起分组列表用 26pt 连续圆角。
  static const double cardRadius = 26;

  /// 行内小控件圆角（分段控件、搜索框、缩略图）。
  static const double innerRadius = 12;

  /// 页面左右边距：分组列表 16pt。
  static const double pagePadding = 16;

  /// 分组之间的垂直间距。
  static const double groupGap = 22;

  /// 分组标题到卡片的上间距 / 左右缩进。
  static const double headerTop = 22;
  static const double headerBottom = 7;
  static const double headerIndent = 32;

  /// 标准行高（有副标题的行更高）。
  static const double rowHeight = 44;
  static const double rowHeightTwoLine = 60;

  /// 行内左图标槽宽。
  static const double iconSlot = 29;

  /// 图标与文字之间的间距。
  static const double iconGap = 12;

  /// 行内文字左缘 = 卡内边距 + 图标槽 + 间距。分隔线与它对齐。
  static const double rowTextIndent = pagePadding + iconSlot + iconGap;

  /// 顶栏工具条高度（不含状态栏）。
  static const double toolbarHeight = 44;

  /// 玻璃胶囊按钮直径（顶栏圆形按钮）。
  static const double glassButtonSize = 36;

  /// 底部标签栏玻璃胶囊高度。
  static const double tabBarHeight = 56;

  /// 发丝线宽度。
  static const double hairline = 0.5;
}

/// 把玻璃色板与 iOS 组件主题套到基础 [ThemeData] 上。
///
/// 只覆盖与「玻璃版观感」直接相关的组件：AppBar（透明，靠玻璃按钮）、
/// Card（白卡无阴影）、Dialog / Sheet（白面 26 圆角）、ListTile（17pt 行）、
/// Divider（0.5 发丝线）、SearchBar（灰槽底）、SegmentedButton。
/// 其余沿用 Flutter 默认，避免与 SDK 版本漂移。
ThemeData buildGlassTheme(Brightness brightness, {bool oledMode = false}) {
  final scheme = GlassPalette.of(brightness);
  final isDark = brightness == Brightness.dark;
  final useOled = oledMode && isDark;

  final canvas = useOled ? Colors.black : scheme.surface;
  final card = useOled ? const Color(0xFF121215) : scheme.surfaceContainerLow;

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    canvasColor: canvas,
    splashFactory: InkSparkle.splashFactory,
    // 页面转场：Material 的 fade-through 在玻璃版下会露出下层背景，
    // 看起来像「两个页面叠在一起」。换成官方的玻璃转场——下层轻微缩放
    // 后退、上层带连续圆角推入，转场期间上下层之间由模糊过渡而不是硬切。
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: GlassPageTransitionsBuilder(),
        TargetPlatform.iOS: GlassPageTransitionsBuilder(),
        TargetPlatform.linux: GlassPageTransitionsBuilder(),
        TargetPlatform.macOS: GlassPageTransitionsBuilder(),
        TargetPlatform.windows: GlassPageTransitionsBuilder(),
        TargetPlatform.fuchsia: GlassPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: GlassType.headline.copyWith(color: scheme.onSurface),
      iconTheme: IconThemeData(size: 20, color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      color: card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GlassMetrics.cardRadius),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minVerticalPadding: 10,
      iconColor: scheme.onSurfaceVariant,
      titleTextStyle: GlassType.body.copyWith(color: scheme.onSurface),
      subtitleTextStyle: GlassType.footnote.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: GlassMetrics.hairline,
      space: GlassMetrics.hairline,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: GlassType.headline.copyWith(color: scheme.onSurface),
      contentTextStyle: GlassType.subhead.copyWith(color: scheme.onSurface),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      modalBackgroundColor: card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      dragHandleSize: const Size(36, 5),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark
          ? const Color(0xFF2C2C2E)
          : const Color(0xFF1C1C1E),
      contentTextStyle: GlassType.subhead.copyWith(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? card
              : Colors.transparent;
        }),
        foregroundColor: WidgetStatePropertyAll(scheme.onSurface),
        side: WidgetStatePropertyAll(
          BorderSide(color: scheme.outlineVariant, width: 0.5),
        ),
        textStyle: WidgetStatePropertyAll(GlassType.subhead),
      ),
    ),
    // 玻璃版本的正文色是纯黑 / 纯白（对 #F2F2F7 灰底），比 MD3 的
    // 品牌深灰更锐利，保证小字号在灰底上的可读性。
    textTheme: _stripDecoration(
      Typography.material2021().black.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
    ),
  );
  return base;
}


/// 把整套字阶的 `decoration` 显式钉成 none。
///
/// Linux/Impeller 软件渲染下，凡是没有显式声明 decoration 的文本都会在
/// 字底画出一条黄绿色细线（`TextDecoration` 的默认解析在该后端不可靠）。
/// Material 用 `textTheme.bodyMedium` 作为 `DefaultTextStyle` 下发给所有
/// Text，因此在这里统一钉死即可连带覆盖各页面自定义的内联样式。
TextTheme _stripDecoration(TextTheme t) {
  // `background` 一起清掉：同一后端还会把「未声明的背景画笔」解析成
  // 一块纯黄（#FBFB43）的矩形垫在文字后面，作者简介、详情 ID 行都会中招。
  const none = TextStyle(
    decoration: TextDecoration.none,
    decorationColor: Color(0x00000000),
    decorationStyle: TextDecorationStyle.solid,
    decorationThickness: 0,
    background: null,
  );
  TextStyle? f(TextStyle? s) => s?.merge(none);
  return TextTheme(
    displayLarge: f(t.displayLarge),
    displayMedium: f(t.displayMedium),
    displaySmall: f(t.displaySmall),
    headlineLarge: f(t.headlineLarge),
    headlineMedium: f(t.headlineMedium),
    headlineSmall: f(t.headlineSmall),
    titleLarge: f(t.titleLarge),
    titleMedium: f(t.titleMedium),
    titleSmall: f(t.titleSmall),
    bodyLarge: f(t.bodyLarge),
    bodyMedium: f(t.bodyMedium),
    bodySmall: f(t.bodySmall),
    labelLarge: f(t.labelLarge),
    labelMedium: f(t.labelMedium),
    labelSmall: f(t.labelSmall),
  );
}
