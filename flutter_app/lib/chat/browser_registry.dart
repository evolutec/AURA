import 'dart:async';
import 'dart:io';

import 'package:webview_flutter_windows/webview_flutter_windows.dart';

import 'cdp_proxy.dart';

/// Registre des contrôleurs WebView par session navigateur.
class BrowserRegistry {
  static final Map<String, WebviewController> _sessions = {};
  static final Map<String, String> _urls = {};
  static final Map<String, Completer<WebviewController>> _waiting = {};
  static final Map<String, Object> _errors = {};
  static Future<int>? _debugPort;
  static DateTime? _debugPortAt;

  /// Durée de vie maximale du port CDP Playwright (recyclé après expiration).
  static const Duration debugPortTtl = Duration(hours: 1);

  static Future<int> initializeEnvironment() {
    final at = _debugPortAt;
    if (_debugPort != null &&
        at != null &&
        DateTime.now().difference(at) > debugPortTtl) {
      // Port expiré : on force un nouveau port au prochain appel.
      _debugPort = null;
      _debugPortAt = null;
    }
    return _debugPort ??= _configure();
  }

  static Future<int> _configure() async {
    try {
      final port = await _initializeEnvironment();
      _debugPortAt = DateTime.now();
      return port;
    } catch (_) {
      _debugPort = null;
      _debugPortAt = null;
      rethrow;
    }
  }

  static CdpProxy? _proxy;

  /// Proxy CDP authentifié (jeton) exposant le port de débogage de la WebView.
  static CdpProxy? get proxy => _proxy;

  /// Initialise l'environnement WebView puis démarre (ou réutilise) le proxy
  /// CDP authentifié. Retourne le proxy à fournir à Playwright.
  static Future<CdpProxy> initializeProxiedEnvironment() async {
    final backendPort = await initializeEnvironment();
    final existing = _proxy;
    if (existing != null &&
        existing.isRunning &&
        existing.backendPort == backendPort) {
      return existing;
    }
    await _proxy?.stop();
    final p = CdpProxy(backendPort);
    await p.start();
    _proxy = p;
    return p;
  }

  static Future<int> _initializeEnvironment() async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    await WebviewController.initializeEnvironment(
      additionalArguments: '--remote-debugging-port=$port',
    );
    return port;
  }

  static void register(String sessionId, WebviewController controller) {
    _errors.remove(sessionId);
    _sessions[sessionId] = controller;
    final waiter = _waiting.remove(sessionId);
    if (waiter != null && !waiter.isCompleted) waiter.complete(controller);
  }

  static void begin(String sessionId) => _errors.remove(sessionId);

  static void fail(String sessionId, Object error) {
    _errors[sessionId] = error;
    final waiter = _waiting.remove(sessionId);
    if (waiter != null && !waiter.isCompleted) waiter.completeError(error);
  }

  static void unregister(String sessionId, WebviewController controller) {
    if (_sessions[sessionId] != controller) return;
    _sessions.remove(sessionId);
    _urls.remove(sessionId);
  }

  static WebviewController? get(String sessionId) => _sessions[sessionId];

  static Future<WebviewController> waitFor(String sessionId) async {
    if (sessionId.isEmpty) throw StateError('Session navigateur manquante');
    final controller = _sessions[sessionId];
    if (controller != null) return controller;
    final error = _errors[sessionId];
    if (error != null) throw StateError('Initialisation WebView2: $error');
    final waiter = _waiting.putIfAbsent(
      sessionId,
      () => Completer<WebviewController>(),
    );
    try {
      return await waiter.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () => throw TimeoutException(
          'Le navigateur du dock ne s’est pas initialisé',
        ),
      );
    } finally {
      if (identical(_waiting[sessionId], waiter)) _waiting.remove(sessionId);
    }
  }

  static String? getUrl(String sessionId) => _urls[sessionId];

  static void setUrl(String sessionId, String url) {
    _urls[sessionId] = url;
  }
}
