import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../logger.dart';

class SpeechService {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _isListening = false;
  bool _ready = false;

  bool get isListening => _isListening;
  bool get isReady => _ready;

  Future<void> init() async {
    try {
      _ready = await _speech.initialize(
        onError: (e) => AppLogger.error('speech error: ${e.errorMsg}'),
      );
    } catch (e) {
      AppLogger.error('speech init failed: $e');
      _ready = false;
    }
  }

  Future<void> toggle({
    required void Function(String words) onText,
    required VoidCallback onListeningChanged,
    required VoidCallback onUnavailable,
  }) async {
    if (!_ready) {
      onUnavailable();
      return;
    }
    if (_isListening) {
      await _speech.stop();
      _isListening = false;
      onListeningChanged();
      return;
    }
    _isListening = true;
    onListeningChanged();
    await _speech.listen(
      onResult: (result) {
        final words = result.recognizedWords;
        if (words.isNotEmpty) onText(words);
        if (result.finalResult) {
          _isListening = false;
          onListeningChanged();
        }
      },
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      partialResults: true,
    );
  }

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await _tts.speak(text);
    } catch (e) {
      AppLogger.error('tts failed: $e');
    }
  }

  Future<void> dispose() async {
    try {
      await _speech.cancel();
      await _tts.stop();
    } catch (_) {}
  }
}