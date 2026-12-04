import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';

import '../../logger.dart';
import 'tts_engine.dart';
import 'winmm_wav_player.dart';

abstract class TtsPlayer {
  Future<void> play(TtsChunk chunk);

  Future<void> stop();
}

/// Lecteur de blocs WAV.
///
/// Sur Windows, utilise [WinmmWavPlayer] (winmm `PlaySoundW`) : `audioplayers`
/// 6.x provoque un crash natif (violation d'accès) au premier `play()`.
/// Sur les autres plateformes, utilise `audioplayers` (fichier temporaire) en
/// attendant la fin réelle de la lecture (`onPlayerComplete`) avant de rendre la
/// main, sinon le bloc suivant supprime le fichier et coupe le discours.
class WavAudioPlayer implements TtsPlayer {
  WavAudioPlayer({this.volume = 1.0}) {
    if (Platform.isWindows) {
      _win = WinmmWavPlayer();
    } else {
      _player = AudioPlayer();
      _completeSub = _player!.onPlayerComplete.listen((_) => _finishActive());
    }
  }

  final double volume;
  WinmmWavPlayer? _win;
  AudioPlayer? _player;
  String? _lastPath;
  Completer<void>? _active;
  StreamSubscription<void>? _completeSub;

  void _finishActive() {
    final c = _active;
    _active = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  @override
  Future<void> play(TtsChunk chunk) async {
    final win = _win;
    if (win != null) return win.play(chunk);
    final player = _player!;
    await _cleanup();
    final dir = Directory.systemTemp.path;
    final sep = Platform.pathSeparator;
    final t = DateTime.now().microsecondsSinceEpoch;
    final path = '$dir${sep}aura_play$t.wav';
    _lastPath = path;
    await File(path).writeAsBytes(chunk.bytes);
    await player.setVolume(volume.clamp(0.0, 1.0));
    final completer = Completer<void>();
    _active = completer;
    await player.play(DeviceFileSource(path));
    await completer.future;
    await _cleanup();
  }

  @override
  Future<void> stop() async {
    final win = _win;
    if (win != null) return win.stop();
    _finishActive();
    try {
      await _player?.stop();
    } catch (e) {
      AppLogger.warn('[TTS] player stop failed: $e');
    }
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
    final win = _win;
    if (win != null) return win.dispose();
    await stop();
    await _completeSub?.cancel();
    await _player?.dispose();
  }
}