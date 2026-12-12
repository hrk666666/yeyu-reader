import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../services/ui_style.dart';

/// 截图控制端与 `FqApp` 之间的页面路由请求通道。
///
/// 控制端在 `RootShell` 里、Navigator 在 `FqApp` 里，二者不共享 context/key，
/// 故用一个全局 notifier 传递：控制端写入页面名，`FqApp` 监听并 push/pop。
/// 只在 debug + `YEYU_SCREENSHOT=1` 下使用，发布版无副作用。
///
/// 带自增 id，避免连续相同指令（如连续 back）因 ValueNotifier 值未变化而
/// 不触发监听；同时供 `/current` 回执确认指令已被消费。
class _RouteReq {
  const _RouteReq(this.id, this.name);
  final int id;
  final String name;
}

final ValueNotifier<_RouteReq?> screenshotRouteRequest = ValueNotifier<_RouteReq?>(null);
int _routeReqId = 0;

/// 写入一条路由请求，返回其 id。
int requestScreenshotRoute(String name) {
  final id = ++_routeReqId;
  screenshotRouteRequest.value = _RouteReq(id, name);
  return id;
}

/// 最近一条已被 `FqApp` 消费的路由请求 id（0 表示尚未消费任何请求）。
int lastConsumedRouteId = 0;

/// 仅用于自动化截图验收的本地控制端。
///
/// 只在 `YEYU_SCREENSHOT=1` 且 debug 构建时启动，监听 127.0.0.1:18080，
/// 提供三个命令：
///   GET /style?value=glass|md3   —— 切换全局 UI 风格
///   GET /tab?index=0..4          —— 切换壳层页签
///   GET /ping                    —— 存活探测
/// 发布版（release）不引用本文件，不产生任何运行时影响。
class ScreenshotServer {
  ScreenshotServer({
    required this.onTab,
    required this.onStyle,
    required this.onRoute,
  });

  final void Function(int index) onTab;
  final void Function(UiStyle style) onStyle;
  /// 打开/关闭一个二级页面用于截图。name 为页面标识，'back' 表示返回上一级。
  /// 返回请求 id，供控制端等待回执。
  final int Function(String name) onRoute;

  HttpServer? _server;

  Future<void> start() async {
    if (!kDebugMode) return;
    if (Platform.environment['YEYU_SCREENSHOT'] != '1') return;
    try {
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 18080);
      debugPrint('[screenshot] control server on 127.0.0.1:18080');
      unawaited(_server!.forEach(_handle));
    } catch (e) {
      debugPrint('[screenshot] start failed: $e');
    }
  }

  Future<void> _handle(HttpRequest req) async {
    final q = req.uri.queryParameters;
    var result = 'ok';
    switch (req.uri.path) {
      case '/ping':
        result = 'pong';
        break;
      case '/style':
        final v = q['value'];
        final style = UiStyle.values
            .where((s) => s.name == v)
            .cast<UiStyle?>()
            .firstOrNull;
        if (style != null) {
          onStyle(style);
          result = 'style=${style.name}';
        } else {
          result = 'bad style: $v';
        }
        break;
      case '/tab':
        final idx = int.tryParse(q['index'] ?? '');
        if (idx != null && idx >= 0 && idx <= 4) {
          onTab(idx);
          result = 'tab=$idx';
        } else {
          result = 'bad tab: ${q['index']}';
        }
        break;
      case '/route':
        final name = q['name'];
        if (name != null && name.isNotEmpty) {
          final id = onRoute(name);
          // 等待 FqApp 的 listener 消费（轮询最多 ~1.5s）
          for (var t = 0; t < 30 && lastConsumedRouteId < id; t++) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
          result = 'route=$name id=$id consumed=${lastConsumedRouteId >= id}';
        } else {
          result = 'bad route name';
        }
        break;
      case '/current':
        result = 'consumed=$lastConsumedRouteId';
        break;
      default:
        result = 'unknown: ${req.uri.path}';
    }
    req.response.headers.contentType = ContentType.text;
    req.response.write(jsonEncode({'result': result}));
    await req.response.close();
  }

  Future<void> dispose() async {
    await _server?.close(force: true);
  }
}
