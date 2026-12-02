import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../logger.dart';

/// Mode de synthèse vocale.
enum TtsMode { speak, stream, queue }

/// Service vocal avancé (Phase 7) : reconnaissance continue avec détection de
/// fin de parole, synthèse en streaming, sélection de voix/locale, et
/// annulation propre.
class AdvancedSpeechService {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _isListening = false;
  bool _ready = false;
  String _locale = 'fr_FR';
  bool _continuous = false;
  final List<String> _queue = [];

  bool get isListening => _isListening;
  bool get isReady => _ready;
  String get locale => _locale;
  bool get continuous => _continuous;

  Future<void> init({String locale = 'fr_FR'}) async {
    _locale = locale;
    try {
      _ready = await _speech.initialize(
        onError: (e) => AppLogger.error('speech error: ${e.errorMsg}'),
        onStatus: (s) {
          if (s == 'done' && _continuous && _isListening) {
            // Relance automatique pour un mode continu.
            _restartListening();
          }
        },
      );
      await _tts.setLanguage(_locale);
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
    } catch (e) {
      AppLogger.error('speech init failed: $e');
      _ready = false;
    }
  }

  Future<void> setLocale(String locale) async {
    _locale = locale;
    if (_ready) {
      try {
        await _speech.stop();
        await _tts.setLanguage(locale);
      } catch (e) {
        AppLogger.error('setLocale failed: $e');
      }
    }
  }

  void setContinuous(bool v) => _continuous = v;

  Future<void> toggle({
    required void Function(String words, bool finalResult) onText,
    required VoidCallback onListeningChanged,
    required VoidCallback onUnavailable,
  }) async {
    if (!_ready) {
      onUnavailable();
      return;
    }
    if (_isListening) {
      await stopListening();
      onListeningChanged();
      return;
    }
    _isListening = true;
    onListeningChanged();
    await _speech.listen(
      onResult: (result) {
        final words = result.recognizedWords;
        if (words.isNotEmpty) onText(words, result.finalResult);
        if (result.finalResult && !_continuous) {
          _isListening = false;
          onListeningChanged();
        }
      },
      listenFor: const Duration(seconds: 60),
      pauseFor: const Duration(seconds: 4),
      partialResults: true,
      localeId: _locale,
    );
  }

  Future<void> _restartListening() async {
    try {
      await _speech.listen(
        onResult: (_) {},
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 4),
        partialResults: true,
        localeId: _locale,
      );
    } catch (e) {
      AppLogger.error('restart listening failed: $e');
    }
  }

  Future<void> stopListening() async {
    try {
      await _speech.stop();
    } catch (_) {}
    _isListening = false;
  }

  /// Synthèse en streaming : découpe le texte en phrases et parle au fil de
  /// l'eau pour réduire la latence perçue.
  Future<void> speakStream(String text) async {
    if (text.trim().isEmpty) return;
    final sentences = _splitSentences(text);
    for (final s in sentences) {
      if (s.trim().isEmpty) continue;
      try {
        await _tts.speak(s.trim());
        // Attente approximative de la fin de la phrase.
        await Future.delayed(Duration(milliseconds: (s.length * 45).clamp(300, 4000)));
      } catch (e) {
        AppLogger.error('tts speak failed: $e');
      }
    }
  }

  /// Synthèse simple.
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await _tts.speak(text);
    } catch (e) {
      AppLogger.error('tts failed: $e');
    }
  }

  /// Met en file d'attente une phrase à lire.
  void enqueue(String text) {
    if (text.trim().isEmpty) return;
    _queue.add(text);
  }

  /// Lit la file d'attente séquentiellement.
  Future<void> drainQueue() async {
    while (_queue.isNotEmpty) {
      final t = _queue.removeAt(0);
      await speak(t);
    }
  }

  void clearQueue() => _queue.clear();

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
    _queue.clear();
  }

  Future<void> dispose() async {
    try {
      await _speech.cancel();
      await _tts.stop();
    } catch (_) {}
    _queue.clear();
  }

  static List<String> _splitSentences(String text) {
    final out = <String>[];
    final re = RegExp(r'[^.!?…]+[.!?…]*');
    for (final m in re.allMatches(text)) {
      final s = m.group(0)!.trim();
      if (s.isNotEmpty) out.add(s);
    }
    if (out.isEmpty) out.add(text);
    return out;
  }
}