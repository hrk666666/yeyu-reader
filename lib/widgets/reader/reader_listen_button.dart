import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as glass;

import '../../services/reader_preferences.dart';
import '../../services/ui_style.dart';
import 'reader_theme.dart';

/// The official f7s glyph; playback controls belong to the global capsule.
class ReaderListenButton extends StatelessWidget {
  const ReaderListenButton({
    super.key,
    required this.preset,
    required this.loading,
    required this.unavailable,
    required this.onTap,
  });

  final ReaderThemePreset preset;
  final bool loading;
  final bool unavailable;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final asset = switch (preset) {
      ReaderThemePreset.eyeCare => 'listen_eye_care',
      ReaderThemePreset.parchment => 'listen_parchment',
      ReaderThemePreset.dark => 'listen_dark',
      _ => 'listen_light',
    };
    final reducedMotion =
        preset.isEink ||
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    // 玻璃下圆钮换成玻璃材质（折射/高光/按压 jelly），图片资源仍作图标。
    if (isGlassUi) {
      return Semantics(
        button: true,
        enabled: !loading && onTap != null,
        label: loading
            ? '正在开始听书'
            : unavailable
            ? '听书，暂无可用资源'
            : '听当前书',
        child: Stack(
          alignment: Alignment.center,
          children: [
            glass.GlassIconButton(
              icon: Image.asset(
                'assets/images/reader/$asset.webp',
                width: kReaderActionSize - 10,
                height: kReaderActionSize - 10,
                fit: BoxFit.contain,
              ),
              iconSize: kReaderActionSize - 10,
              onPressed: loading ? null : onTap,
            ),
            if (loading)
              SizedBox.square(
                dimension: 18,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      );
    }
    return Semantics(
      button: true,
      enabled: !loading && onTap != null,
      label: loading
          ? '正在开始听书'
          : unavailable
          ? '听书，暂无可用资源'
          : '听当前书',
      child: Material(
        color: preset.isEink
            ? Colors.white
            : Theme.of(context).colorScheme.surfaceContainerHigh,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: loading ? null : onTap,
          child: SizedBox.square(
            dimension: kReaderActionSize,
            child: ExcludeSemantics(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (preset.isEink)
                    const Text(
                      '听',
                      // 42 圆里字框四角离圆心 = 字号×√2/2，要 ≤ 半径 21，
                      // 字号上限约 29。28 贴住上限留一点余量；32 会出圆被裁。
                      style: TextStyle(color: Colors.black, fontSize: 28),
                    )
                  else
                    Ink.image(
                      image: AssetImage('assets/images/reader/$asset.webp'),
                      width: kReaderActionSize,
                      height: kReaderActionSize,
                      fit: BoxFit.contain,
                    ),
                  if (loading)
                    SizedBox.square(
                      dimension: 18,
                      child: reducedMotion
                          ? Icon(
                              Icons.hourglass_empty,
                              color: Theme.of(context).colorScheme.onSurface,
                            )
                          : const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
