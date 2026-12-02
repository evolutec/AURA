import 'dart:io';

/// Capacités effectives par plateforme (matrice réelle, Phase 7).
///
/// Source de vérité pour l'UI et le runtime : chaque fonctionnalité est
/// déclarée selon la plateforme courante, évitant les appels non supportés.
class PlatformCapabilities {
  final String os;
  final bool ffiCore;
  final bool webview;
  final bool playwright;
  final bool sandboxWorker;
  final bool speechToText;
  final bool textToSpeech;
  final bool deviceControl;
  final bool multiWindow;
  final bool filePicker;
  final bool localLlm;
  final String notes;

  const PlatformCapabilities({
    required this.os,
    this.ffiCore = true,
    this.webview = true,
    this.playwright = true,
    this.sandboxWorker = true,
    this.speechToText = true,
    this.textToSpeech = true,
    this.deviceControl = false,
    this.multiWindow = true,
    this.filePicker = true,
    this.localLlm = true,
    this.notes = '',
  });

  static PlatformCapabilities current() {
    if (Platform.isWindows) {
      return const PlatformCapabilities(
        os: 'windows',
        deviceControl: true,
        multiWindow: true,
        localLlm: true,
        notes: 'Plateforme de référence (WebView2, sandbox worker, ADB).',
      );
    }
    if (Platform.isLinux) {
      return const PlatformCapabilities(
        os: 'linux',
        deviceControl: false,
        multiWindow: true,
        localLlm: true,
        notes: 'WebView via webkit, sandbox worker, pas d\'ADB par défaut.',
      );
    }
    if (Platform.isMacOS) {
      return const PlatformCapabilities(
        os: 'macos',
        deviceControl: false,
        multiWindow: true,
        localLlm: true,
        notes: 'WebView WKWebView, sandbox worker, TTS natif.',
      );
    }
    if (Platform.isAndroid) {
      return const PlatformCapabilities(
        os: 'android',
        ffiCore: true,
        webview: true,
        playwright: false,
        sandboxWorker: false,
        speechToText: true,
        textToSpeech: true,
        deviceControl: true,
        multiWindow: false,
        filePicker: true,
        localLlm: false,
        notes: 'Pas de sandbox worker ni Playwright ; contrôle d\'appareil natif.',
      );
    }
    if (Platform.isIOS) {
      return const PlatformCapabilities(
        os: 'ios',
        ffiCore: true,
        webview: true,
        playwright: false,
        sandboxWorker: false,
        speechToText: true,
        textToSpeech: true,
        deviceControl: false,
        multiWindow: false,
        filePicker: true,
        localLlm: false,
        notes: 'Pas de sandbox worker ni Playwright ; pas de LLM local.',
      );
    }
    return const PlatformCapabilities(
      os: 'unknown',
      ffiCore: false,
      webview: false,
      playwright: false,
      sandboxWorker: false,
      speechToText: false,
      textToSpeech: false,
      deviceControl: false,
      multiWindow: false,
      filePicker: false,
      localLlm: false,
      notes: 'Plateforme non supportée.',
    );
  }

  Map<String, dynamic> toJson() => {
        'os': os,
        'ffiCore': ffiCore,
        'webview': webview,
        'playwright': playwright,
        'sandboxWorker': sandboxWorker,
        'speechToText': speechToText,
        'textToSpeech': textToSpeech,
        'deviceControl': deviceControl,
        'multiWindow': multiWindow,
        'filePicker': filePicker,
        'localLlm': localLlm,
        'notes': notes,
      };
}