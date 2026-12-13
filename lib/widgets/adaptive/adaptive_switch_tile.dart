import 'package:flutter/material.dart';

import '../../services/ui_style.dart';
import '../apple/apple_ui.dart';
import 'adaptive_controls.dart';

/// 带开关的设置行。
///
/// 玻璃风格下渲染为 iOS 分组行 + `GlassSwitch`（开关本体是玻璃材质，
/// 拖动时有一层折射与高光）；MD3 下仍是官方 `SwitchListTile`，两者共用
/// 同一份业务状态与回调。
class AdaptiveSwitchTile extends StatelessWidget {
  const AdaptiveSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.secondary,
    this.semanticLabel,
  });

  final String title;
  final String? subtitle;
  final IconData? secondary;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    if (!isGlassUi) {
      return SwitchListTile(
        value: value,
        onChanged: onChanged,
        secondary: secondary == null ? null : Icon(secondary),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
      );
    }
    return AppleRow(
      title: title,
      subtitle: subtitle,
      leading: secondary == null
          ? null
          : Icon(secondary, size: 20),
      trailing: AdaptiveSwitch(
        value: value,
        onChanged: onChanged,
        semanticLabel: semanticLabel ?? title,
      ),
    );
  }
}
