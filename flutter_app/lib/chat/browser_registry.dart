import 'package:webview_flutter_windows/webview_flutter_windows.dart';

/// Registre des contrôleurs WebView par session navigateur.
class BrowserRegistry {
  static final Map<String, WebviewController> _sessions = {};
  static final Map<String, String> _urls = {};

  static void register(String sessionId, WebviewController controller) {
    _sessions[sessionId] = controller;
  }

  static void unregister(String sessionId) {
    _sessions.remove(sessionId);
    _urls.remove(sessionId);
  }

  static WebviewController? get(String sessionId) => _sessions[sessionId];

  static String? getUrl(String sessionId) => _urls[sessionId];

  static void setUrl(String sessionId, String url) {
    _urls[sessionId] = url;
  }
}