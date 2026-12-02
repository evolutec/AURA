import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Proxy CDP local authentifié.
///
/// S'intercale entre Playwright et le port de débogage distant de la WebView :
///   Playwright --(jeton X-Aura-Token)--> [port] (proxy) --> [backendPort] (WebView)
///
/// - exige un jeton éphémère (en-tête `X-Aura-Token`, `Authorization: Bearer`,
///   ou `?token=`) sur chaque requête ;
/// - réécrit le corps JSON (`/json/version`, `/json/list`, ...) pour remplacer
///   le port réel par celui du proxy, afin que la connexion WebSocket repasse
///   aussi par le proxy ;
/// - relaie l'upgrade WebSocket et les messages (texte) dans les deux sens.
///
/// Le jeton est régénéré à chaque démarrage ; [stop] ferme le proxy.
class CdpProxy {
  CdpProxy(this.backendPort, {String? token})
      : token = token ?? _randomToken(32);

  final int backendPort;
  final String token;

  HttpServer? _server;
  final List<WebSocket> _backendSockets = <WebSocket>[];

  int get port => _server?.port ?? 0;
  bool get isRunning => _server != null;

  /// URL de base à fournir à Playwright (jeton via en-tête).
  String get endpoint => 'http://127.0.0.1:$port';

  static String _randomToken(int bytes) {
    final r = Random.secure();
    return List.generate(
        bytes, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> start() async {
    if (_server != null) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    server.listen(_handle, onError: (_) {});
  }

  bool _tokenValid(HttpRequest req) {
    final q = req.uri.queryParameters['token'];
    if (q != null && q == token) return true;
    final h = req.headers.value('x-aura-token');
    if (h != null && h == token) return true;
    final auth = req.headers.value('authorization');
    if (auth != null && auth.contains(token)) return true;
    return false;
  }

  Future<void> _handle(HttpRequest req) async {
    try {
      if (!_tokenValid(req)) {
        req.response.statusCode = HttpStatus.forbidden;
        req.response.write('Forbidden');
        await req.response.close();
        return;
      }
      final upgrade = req.headers.value('upgrade')?.toLowerCase();
      if (upgrade == 'websocket') {
        await _wsProxy(req);
        return;
      }
      // Requête HTTP simple : on relaie au backend et on réécrit le JSON.
      final body = await _httpGet(req.uri);
      final rewritten = _rewriteJson(body);
      req.response.headers.contentType = ContentType.json;
      req.response.headers.set('Cache-Control', 'no-store');
      req.response.write(rewritten);
      await req.response.close();
    } catch (_) {
      try {
        req.response.statusCode = HttpStatus.badGateway;
        await req.response.close();
      } catch (_) {}
    }
  }

  Future<String> _httpGet(Uri uri) async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(
        Uri.parse('http://127.0.0.1:$backendPort${uri.path}'),
      );
      final res = await req.close().timeout(const Duration(seconds: 10));
      return await res.transform(utf8.decoder).join();
    } catch (e) {
      return jsonEncode({'error': e.toString()});
    } finally {
      client.close();
    }
  }

  String _rewriteJson(String body) {
    if (port == 0) return body;
    var out = body.replaceAll(
      '127.0.0.1:$backendPort',
      '127.0.0.1:$port',
    );
    // Ajoute le jeton aux URL WebSocket renvoyées (au cas où l'en-tête ne
    // serait pas propagé par le client).
    out = out.replaceAllMapped(
      RegExp(r'(webSocketDebuggerUrl"\s*:\s*")([^"]+)(")'),
      (m) {
        final url = m.group(2)!;
        final sep = url.contains('?') ? '&' : '?';
        return '${m.group(1)}$url${sep}token=$token${m.group(3)}';
      },
    );
    return out;
  }

  Future<void> _wsProxy(HttpRequest req) async {
    final path = req.uri.path;
    WebSocket? backend;
    WebSocket? client;
    try {
      final b = await WebSocket.connect('ws://127.0.0.1:$backendPort$path');
      backend = b;
      _backendSockets.add(b);
      final c = await WebSocketTransformer.upgrade(req);
      client = c;
      c.listen(
        (m) => b.add(m),
        onError: (_) => b.close(),
        onDone: () => b.close(),
        cancelOnError: true,
      );
      b.listen(
        (m) => c.add(m),
        onError: (_) => c.close(),
        onDone: () => c.close(),
        cancelOnError: true,
      );
    } catch (_) {
      try {
        backend?.close();
      } catch (_) {}
      try {
        client?.close();
      } catch (_) {}
    }
  }

  Future<void> stop() async {
    for (final s in _backendSockets) {
      try {
        s.close();
      } catch (_) {}
    }
    _backendSockets.clear();
    final s = _server;
    _server = null;
    try {
      await s?.close(force: true);
    } catch (_) {}
  }
}