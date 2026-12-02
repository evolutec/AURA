import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../logger.dart';

class SpeechService {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _isListening = false;
  bool _ready = false;
  bool _busy = false;
  bool _stopping = false;
  bool _disposed = false;
  Completer<bool>? _starting;
  VoidCallback? _onListeningChanged;
  VoidCallback? _onUnavailable;

  bool get isListening => _isListening;
  bool get isReady => _ready;

  Future<void> init() async {
    try {
      _ready = await _speech.initialize(
        onError: (e) {
          AppLogger.error('speech error: ${e.errorMsg}');
          if (_starting != null && !_starting!.isCompleted) {
            _starting!.complete(false);
          } else if (!_disposed) {
            _onUnavailable?.call();
          }
          _setListening(false);
        },
        onStatus: (status) {
          if (status == 'listening') {
            if (_starting != null && !_starting!.isCompleted) {
              _starting!.complete(true);
            }
            _setListening(true);
          } else if (status == 'notListening' || status == 'done') {
            _setListening(false);
          }
        },
      );
      if (!_ready) AppLogger.error('speech recognition unavailable');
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
    if (_busy || _disposed) return;
    _busy = true;
    _onListeningChanged = onListeningChanged;
    _onUnavailable = onUnavailable;
    try {
      if (_isListening) {
        await _speech.stop();
        _setListening(false);
        return;
      }
      if (!_ready) await init();
      if (_disposed) return;
      if (!_ready) {
        onUnavailable();
        return;
      }
      _starting = Completer<bool>();
      await _speech.listen(
        onResult: (result) {
          if (_disposed) return;
          final words = result.recognizedWords;
          if (words.isNotEmpty) onText(words);
          if (result.finalResult && _isListening) {
            unawaited(stop());
          }
        },
        listenOptions: SpeechListenOptions(
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
        ),
      );
      final started = await _starting!.future.timeout(
        const Duration(seconds: 2),
        onTimeout: () => false,
      );
      if (!started && !_disposed) {
        AppLogger.error('speech recognition did not start');
        await _speech.cancel();
        onUnavailable();
      }
    } catch (e) {
      AppLogger.error('speech listening failed: $e');
      _setListening(false);
      if (!_disposed) onUnavailable();
    } finally {
      _starting = null;
      _busy = false;
    }
  }

  void _setListening(bool value) {
    if (_disposed || _isListening == value) return;
    _isListening = value;
    _onListeningChanged?.call();
  }

  Future<void> stop() async {
    if (_stopping || _disposed) return;
    _stopping = true;
    try {
      await _speech.stop();
    } catch (e) {
      AppLogger.error('speech stop failed: $e');
      if (!_disposed) _onUnavailable?.call();
    } finally {
      _setListening(false);
      _stopping = false;
    }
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
    _disposed = true;
    try {
      await _speech.cancel();
      await _tts.stop();
    } catch (e) {
      AppLogger.error('speech disposal failed: $e');
    }
  }
}