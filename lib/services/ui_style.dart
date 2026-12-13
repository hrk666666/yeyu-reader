import 'package:flutter/foundation.dart';

/// 第二套可切换 UI 风格。
///
/// 默认 [md3]：现有 Material 3 界面，行为与外观完全不变。
/// [glass]：用 `liquid_glass_widgets` 的控件重新呈现界面。切换只改变
/// 「控件长什么样」，不改变任何页面的业务逻辑、路由与数据。
///
/// 这是一个全局 `ValueNotifier`：根部 `LiquidGlassWidgets.wrap` 常驻，
/// 各页通过 `UiStyleBuilder` / `AdaptiveXxx` 控件订阅它，切风格即时生效，
/// 无需重启、无需重建 Navigator。
enum UiStyle {
  md3,
  glass;

  bool get isGlass => this == UiStyle.glass;

  String get label => switch (this) {
        md3 => 'MD3 标准',
        glass => '液态玻璃',
      };

  /// 一句话说明，给设置页的弹层用。
  String get description => switch (this) {
        md3 => 'Material 3 官方规范（默认）',
        glass => 'iOS 26 风格液态玻璃控件',
      };
}

/// 持久化键。与 theme_mode / eink_mode 一样存进 SharedPreferences。
const String uiStyleKey = 'ui_style';

/// 全局风格状态。默认 MD3——老用户升级后界面零变化。
final ValueNotifier<UiStyle> uiStyleNotifier = ValueNotifier(UiStyle.glass);

/// 从持久化字符串还原；未知值回退到 [UiStyle.md3]，保证升级安全。
UiStyle uiStyleFromName(String? name) {
  for (final style in UiStyle.values) {
    if (style.name == name) return style;
  }
  return UiStyle.glass;
}

/// 当前是否处于玻璃风格。供不方便订阅 notifier 的普通函数读取。
bool get isGlassUi => uiStyleNotifier.value.isGlass;
