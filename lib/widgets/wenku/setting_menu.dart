// Ported from Wenku8_Flutter (revision ebcd7f1):
//   lib/setting_menu.dart -> GlassSettingMenu
//
// The upstream `GlassMenuAnchor` / `showGlassMenu` / `GlassMenuItem` /
// `_GlassMenuPlacement` copies that this file used to vendor now live in the
// single shared `wenku_overlay.dart`; this file keeps only the settings row
// adapter and imports those classes from there.
//
// Mechanical substitutions for dependencies fqapp does not carry:
// - `NovelMotion` -> `WenkuMotion` (same contact/enter/exit durations).
// - `app_ui.dart` AppText/ArchivePart/ArchiveIcon/GlassForeground ->
//   the shared `wenku_ui.dart` exports.
// - The upstream persisted haptics service is absent; menu taps keep
//   HapticCue.selection through JellyTapSurface.
// - `MediaQuery.disableAnimationsOf(context)` supplies the reduce-motion flag,
//   exactly as the upstream call sites do.
// - fqapp-only `valueLabel`: the inline trigger may show a short label while
//   the menu still lists the full option labels.

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../services/ui_style.dart';
import '../apple/apple_ui.dart';
import 'src/app_text.dart';
import 'wenku_archive.dart';
import 'wenku_glass.dart';
import 'wenku_icons.dart';
import 'wenku_overlay.dart';

/// The whole settings row is tappable; its actual glass selector is the menu's
/// source. Labels and controls share the same responsive layout in the reader.
class GlassSettingMenu<T> extends StatefulWidget {
  const GlassSettingMenu({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    required this.reduceMotion,
    this.semanticLabel,
    this.valueLabel,
  });
  final IconData icon;
  final String label;
  final String? semanticLabel;

  /// Optional inline value text. Upstream derives the trigger from the
  /// selected option's label; fqapp keeps short labels for values whose full
  /// label would wrap the settings row.
  final String? valueLabel;
  final T value;
  final Map<T, String> options;
  final FutureOr<void> Function(T) onChanged;
  final bool reduceMotion;
  @override
  State<GlassSettingMenu<T>> createState() => _GlassSettingMenuState<T>();
}

class _GlassSettingMenuState<T> extends State<GlassSettingMenu<T>> {
  final _anchor = GlobalKey();
  bool _saving = false;
  Future<void> _open() async {
    if (_saving) return;
    final source = _anchor.currentContext;
    if (source == null) return;
    final selected = await showGlassMenu<T>(
      context: source,
      reduceMotion: widget.reduceMotion,
      // R9：必须截取触发行作为 morph 源，菜单才会从这一行「长出来」。
      // 之前传 false（注释说「行已有可见触发器」），底层
      // glass_overlay_motion.dart 的 GlassMenuStretchRender 就失去了起点，
      // 于是点主题/深浅色时选项是无源弹出——这正是用户实测反馈
      // 「点开深浅色，选项没有在原位置展开」的根因。
      captureSource: true,
      builder: (menu) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, entry) in widget.options.entries.indexed)
              GlassMenuItem(
                order: index,
                label: entry.value,
                selected: entry.key == widget.value,
                onPressed: () => Navigator.pop(menu, entry.key),
              ),
          ],
        ),
      ),
    );
    if (mounted && selected != null && selected != widget.value) {
      setState(() => _saving = true);
      try {
        await widget.onChanged(selected);
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (isGlassUi) {
      // 玻璃版：行内不再嵌一块玻璃选择器（HIG 禁止内容层用玻璃），
      // 改成原生形态——左侧彩色图标砖 + 标题，右侧当前值 + chevron，
      // 点行弹出玻璃菜单。
      return AppleRow(
        title: widget.label,
        leading: AppleIconBadge(
          icon: widget.icon,
          color: glassIconColor(widget.label),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppleValue(widget.valueLabel ?? widget.options[widget.value] ?? ''),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
            ),
          ],
        ),
        onTap: _saving ? null : _open,
      );
    }
    final label = ArchivePart(
      start: .18,
      end: .84,
      child: Row(
        children: [
          ArchiveIcon(widget.icon, size: 21),
          const SizedBox(width: 12),
          Expanded(
            child: AppText(
              widget.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              // 官方 M3 typescale（titleSmall），去掉自研字号/字重。
              style: theme.textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
    final selector = GlassMenuAnchor(
      child: Builder(
        key: _anchor,
        builder: (context) => LiquidGlass(
          radius: 20,
          elevated: false,
          semanticLabel: widget.semanticLabel ?? '选择${widget.label}',
          onTap: _saving ? null : _open,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: ArchivePart(
            start: .24,
            end: .88,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: AppText(
                    widget.valueLabel ?? widget.options[widget.value] ?? '',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    // 官方 M3 typescale（bodyMedium）。
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: 7),
                const ArchiveIcon(CupertinoIcons.chevron_down, size: 14),
              ],
            ),
          ),
        ),
      ),
    );
    return JellyTapSurface(
      onTap: _saving ? null : _open,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          return constraints.maxWidth < 160 * scale + 70
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    label,
                    const SizedBox(height: 12),
                    Align(alignment: Alignment.centerRight, child: selector),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: label),
                    const SizedBox(width: 12),
                    // Short values use only their natural width instead of
                    // reserving two thirds of the row and wrapping its label.
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * .55,
                      ),
                      child: selector,
                    ),
                  ],
                );
        },
      ),
    );
  }
}
