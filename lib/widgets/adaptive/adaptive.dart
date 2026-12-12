/// 风格自适应控件统一入口。
///
/// 业务页通过这里导入 [AdaptiveAppBar] / [AdaptiveSwitch] 等控件，
/// 它们内部订阅全局 [uiStyleNotifier]，在 MD3 与液态玻璃之间切换，
/// 页面本身无需关心当前风格。
library;

export 'adaptive_app_bar.dart' show AdaptiveAppBar;
export 'adaptive_nav_bar.dart' show AdaptiveNavBar;
export 'adaptive_scaffold.dart' show AdaptiveScaffold;
export 'adaptive_surface.dart' show AdaptiveSurface, AdaptiveGradientSurface, SurfaceKind;
export 'adaptive_container.dart' show AdaptiveContainer, AdaptiveDecoratedBox;
export 'adaptive_widgets.dart'
    show
        AdaptiveButton,
        AdaptiveButtonVariant,
        AdaptiveListTile,
        AdaptiveTextField,
        AdaptiveSearchBar,
        AdaptiveFilterChip,
        AdaptiveBadge,
        AdaptiveExpansionTile;
export 'adaptive_controls.dart'
    show
        AdaptiveSwitch,
        AdaptiveIconButton,
        AdaptiveCard,
        AdaptiveChip,
        AdaptiveSlider,
        AdaptiveLinearProgressIndicator,
        AdaptiveDivider;
