import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import '../../logger.dart';
import 'tts_engine.dart';
import 'tts_player.dart';

typedef _PlaySoundWNative = Int32 Function(Pointer<Utf16>, IntPtr, Uint32);
typedef _PlaySoundWDart = int Function(Pointer<Utf16>, int, int);

/// Lecteur WAV Windows sans plugin (winmm `PlaySoundW`).
///
/// Remplace `audioplayers` sur Windows : la version 6.x du plugin provoque un
/// crash natif (violation d'accès dans `audioplayers_windows_plugin.dll`) dès le
/// premier `play()`. `PlaySoundW` est natif Windows, sans dépendance, et lit un
/// fichier WAV PCM. La lecture est asynchrone ; on estime la durée depuis
/// l'en-tête WAV pour chaîner les blocs, et `stop()` interrompt immédiatement.
class WinmmWavPlayer implements TtsPlayer {
  WinmmWavPlayer() {
    final lib = DynamicLibrary.open('winmm.dll');
    _playSound =
        lib.lookupFunction<_PlaySoundWNative, _PlaySoundWDart>('PlaySoundW');
  }

  late final _PlaySoundWDart _playSound;

  static const int _sndAsync = 0x00000001;
  static const int _sndNodefault = 0x00000002;
  static const int _sndPurge = 0x00000040;
  static const int _sndFilename = 0x00020000;

  String? _lastPath;
  Completer<void>? _active;
  bool _disposed = false;

  void _silence() => _playSound(nullptr.cast<Utf16>(), 0, 0);

  void _playPath(String path, int flags) {
    final ptr = path.toNativeUtf16();
    try {
      _playSound(ptr, 0, flags);
    } finally {
      malloc.free(ptr);
    }
  }

  @override
  Future<void> play(TtsChunk chunk) async {
    if (_disposed) return;
    final dir = Directory.systemTemp.path;
    final sep = Platform.pathSeparator;
    final t = DateTime.now().microsecondsSinceEpoch;
    final path = '$dir${sep}aura_win$t.wav';
    _lastPath = path;
    await File(path).writeAsBytes(chunk.bytes);

    final duration = _wavDuration(chunk.bytes, chunk.sampleRate);

    _silence();
    _playPath(path, _sndFilename | _sndAsync | _sndNodefault);

    final completer = Completer<void>();
    _active = completer;
    Timer(duration, () {
      if (!completer.isCompleted) completer.complete();
    });
    await completer.future;
    if (identical(_active, completer)) _active = null;
    await _cleanup();
  }

  @override
  Future<void> stop() async {
    // N'appeler le natif que si une lecture est en cours (évite un crash winmm
    // à l'arrêt quand rien n'a été joué).
    if (_active != null || _lastPath != null) {
      _playSound(nullptr.cast<Utf16>(), 0, _sndPurge);
    }
    final c = _active;
    _active = null;
    if (c != null && !c.isCompleted) c.complete();
    await _cleanup();
  }

  Future<void> _cleanup() async {
    final p = _lastPath;
    _lastPath = null;
    if (p != null) {
      await File(p).delete().catchError((_) => File(p));
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await stop();
  }

  static Duration _wavDuration(List<int> bytes, int fallbackRate) {
    try {
      var pos = 12;
      var byteRate = fallbackRate * 2;
      var dataLen = 0;
      while (pos + 8 <= bytes.length) {
        final id = String.fromCharCodes(bytes.sublist(pos, pos + 4));
        final size = bytes[pos + 4] |
            (bytes[pos + 5] << 8) |
            (bytes[pos + 6] << 16) |
            (bytes[pos + 7] << 24);
        final body = pos + 8;
        if (id == 'fmt ') {
          if (body + 16 <= bytes.length) {
            byteRate = bytes[body + 8] |
                (bytes[body + 9] << 8) |
                (bytes[body + 10] << 16) |
                (bytes[body + 11] << 24);
          }
        } else if (id == 'data') {
          dataLen = size;
          break;
        }
        pos = body + size + (size & 1);
      }
      if (byteRate <= 0) byteRate = fallbackRate * 2;
      final ms = (dataLen * 1000) ~/ byteRate;
      return Duration(milliseconds: ms + 40);
    } catch (e) {
      AppLogger.warn('[TTS] wav duration parse failed: $e');
      return const Duration(seconds: 1);
    }
  }
}