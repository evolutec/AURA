import 'dart:io';
import 'dart:typed_data';

import '../../logger.dart';
import 'tts_engine.dart';

/// TTS de repli via LFM3-Omni (`llama-tts`), blocs WAV 24 kHz successifs.
class Lfm3TtsEngine implements TtsEngine {
  Lfm3TtsEngine({required this.modelsDir});

  final String modelsDir;

  String? _bin;
  String get _modelPath => '$modelsDir${Platform.pathSeparator}lfm3-omni.gguf';
  String get _mmprojPath =>
      '$modelsDir${Platform.pathSeparator}lfm3-omni-mmproj.gguf';

  @override
  String get name => 'lfm3-omni';

  @override
  bool isAvailable() => _findBin() != null && File(_modelPath).existsSync();

  @override
  Future<List<TtsChunk>> synthesize(
    String text, {
    TtsOptions options = const TtsOptions(),
    TtsSignal? signal,
  }) async {
    final bin = _bin ??= _findBin();
    if (bin == null || !File(_modelPath).existsSync()) {
      throw StateError('LFM3 TTS indisponible (binaire ou modèle manquant)');
    }
    final segments = splitTtsSegments(text);
    final chunks = <TtsChunk>[];
    var seq = 0;
    for (final seg in segments) {
      if (signal?.cancelled == true) break;
      final outPath = _tempPath();
      final args = <String>[
        '-m',
        _modelPath,
        '-mm',
        _mmprojPath,
        '--tts-lang',
        options.language,
        '--tts-voice',
        (options.voice != null && ['female', 'male'].contains(options.voice))
            ? options.voice!
            : 'female',
        '-p',
        seg,
        '-o',
        outPath,
      ];
      final r = await Process.run(
        bin,
        args,
        workingDirectory: File(bin).parent.path,
      );
      if (r.exitCode == 0 && File(outPath).existsSync()) {
        final bytes = await File(outPath).readAsBytes();
        chunks.add(TtsChunk(
          bytes: _applySpeed(Uint8List.fromList(bytes), options.speed),
          sampleRate: options.sampleRate,
          seq: seq++,
        ));
      } else {
        AppLogger.warn('[TTS] lfm3 segment failed: ${r.stderr}');
      }
      await File(outPath).delete().catchError((_) => File(outPath));
    }
    return chunks;
  }

  /// Ajuste la vitesse en réécrivant la fréquence d'échantillonnage de l'en-tête
  /// WAV (llama-tts n'expose pas de contrôle de vitesse). La hauteur varie avec
  /// la vitesse, mais la lecture est plus rapide/lente comme attendu.
  Uint8List _applySpeed(Uint8List bytes, double speed) {
    if (speed == 1.0 || bytes.length < 44) return bytes;
    final out = Uint8List.fromList(bytes);
    final sr = _readU32(out, 24);
    final br = _readU32(out, 28);
    if (sr == 0) return bytes;
    final newSr = (sr * speed).round();
    final newBr = (br * speed).round();
    _writeU32(out, 24, newSr);
    _writeU32(out, 28, newBr);
    return out;
  }

  int _readU32(Uint8List b, int o) =>
      (b[o] & 0xFF) |
      ((b[o + 1] & 0xFF) << 8) |
      ((b[o + 2] & 0xFF) << 16) |
      ((b[o + 3] & 0xFF) << 24);

  void _writeU32(Uint8List b, int o, int v) {
    b[o] = v & 0xFF;
    b[o + 1] = (v >> 8) & 0xFF;
    b[o + 2] = (v >> 16) & 0xFF;
    b[o + 3] = (v >> 24) & 0xFF;
  }

  String _tempPath() {
    final d = Directory.systemTemp.path;
    final sep = Platform.pathSeparator;
    final t = DateTime.now().microsecondsSinceEpoch;
    return '$d${sep}aura_tts$t.wav';
  }

  String? _findBin() {
    final names = ['llama-tts.exe', 'llama-tts'];
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final sep = Platform.pathSeparator;
    // Les DLL (ggml/llama) sont dans llama/cpu ou llama/cuda : les prioriser,
    // sinon le binaire à la racine échoue (DLL_NOT_FOUND, stderr vide).
    final dirs = <String>[
      '$exeDir${sep}llama${sep}cpu',
      '$exeDir${sep}llama${sep}cuda',
      '$exeDir${sep}llama',
      modelsDir,
      exeDir,
    ];
    for (final d in dirs) {
      for (final n in names) {
        final f = File('$d$sep$n');
        if (f.existsSync()) return f.path;
      }
    }
    return null;
  }
}