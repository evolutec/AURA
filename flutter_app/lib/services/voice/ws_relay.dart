import 'dart:async';
import 'dart:io';

import 'event_bus.dart';

class WebSocketRelay {
  WebSocketRelay(this.bus);

  final EventBus bus;
  HttpServer? _server;
  final List<WebSocket> _sockets = <WebSocket>[];
  StreamSubscription<String>? _frameSub;
  int _port = 0;

  int get port => _port;
  bool get isRunning => _server != null;

  Future<int> start({int port = 0}) async {
    if (_server != null) return _port;
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _port = _server!.port;
    _server!.listen((HttpRequest req) {
      WebSocketTransformer.upgrade(req).then((WebSocket ws) {
        _sockets.add(ws);
        ws.listen(
          (data) {
            final text = data?.toString() ?? '';
            if (text.isNotEmpty) bus.emitFromJson(text);
          },
          onDone: () => _sockets.remove(ws),
          onError: (_) => _sockets.remove(ws),
          cancelOnError: true,
        );
      }).catchError((Object e) {
        req.response.statusCode = 426;
        req.response.write('Upgrade Required');
        req.response.close();
      });
    });
    _frameSub = bus.frames.listen(_broadcast);
    return _port;
  }

  void _broadcast(String frame) {
    for (final ws in _sockets.toList()) {
      try {
        ws.add(frame);
      } catch (_) {
        _sockets.remove(ws);
      }
    }
  }

  Future<void> stop() async {
    await _frameSub?.cancel();
    _frameSub = null;
    for (final ws in _sockets.toList()) {
      try {
        await ws.close();
      } catch (_) {}
    }
    _sockets.clear();
    await _server?.close(force: true);
    _server = null;
    _port = 0;
  }
}