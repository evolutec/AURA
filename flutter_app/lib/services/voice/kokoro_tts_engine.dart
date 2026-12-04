import 'dart:io';
import 'dart:typed_data';

import '../../logger.dart';
import 'tts_engine.dart';

/// TTS Kokoro (défaut cible) via un binaire `kokoro-tts` optionnel.
///
/// CLI attendu : `kokoro-tts <texte> -o <sortie.wav> --voice <voix>
/// --lang <lang> --speed <vitesse>`. Si le binaire ou le modèle est absent,
/// `isAvailable()` renvoie false et le routeur bascule sur LFM3.
class KokoroTtsEngine implements TtsEngine {
  KokoroTtsEngine({
    required this.modelsDir,
    this.binary,
    this.voice = 'ff_siwis',
  });

  final String modelsDir;
  final String? binary;
  final String voice;

  String? _resolvedBin;

  @override
  String get name => 'kokoro';

  @override
  bool isAvailable() => _bin() != null && _modelDir().existsSync();

  String? _bin() {
    if (binary != null) return binary;
    if (_resolvedBin != null) return _resolvedBin;
    final names = ['kokoro-tts.exe', 'kokoro-tts', 'kokoro.exe', 'kokoro'];
    final dirs = <String>[
      modelsDir,
      File(Platform.resolvedExecutable).parent.path,
    ];
    for (final d in dirs) {
      for (final n in names) {
        final f = File('$d${Platform.pathSeparator}$n');
        if (f.existsSync()) return _resolvedBin = f.path;
      }
    }
    return null;
  }

  Directory _modelDir() =>
      Directory('$modelsDir${Platform.pathSeparator}kokoro');

  @override
  Future<List<TtsChunk>> synthesize(
    String text, {
    TtsOptions options = const TtsOptions(),
    TtsSignal? signal,
  }) async {
    final bin = _bin();
    if (bin == null || !_modelDir().existsSync()) {
      throw StateError('Kokoro indisponible (binaire ou modèle manquant)');
    }
    final segments = splitTtsSegments(text);
    final chunks = <TtsChunk>[];
    var seq = 0;
    for (final seg in segments) {
      if (signal?.cancelled == true) break;
      final outPath = _tempPath();
      final args = <String>[
        seg,
        '-o',
        outPath,
        '--voice',
        options.voice ?? voice,
        '--lang',
        options.language,
        '--speed',
        options.speed.toStringAsFixed(2),
      ];
      final r = await Process.run(
        bin,
        args,
        workingDirectory: File(bin).parent.path,
      );
      if (r.exitCode == 0 && File(outPath).existsSync()) {
        final bytes = await File(outPath).readAsBytes();
        chunks.add(TtsChunk(
          bytes: Uint8List.fromList(bytes),
          sampleRate: options.sampleRate,
          seq: seq++,
        ));
      } else {
        AppLogger.warn('[TTS] kokoro segment failed: ${r.stderr}');
      }
      await File(outPath).delete().catchError((_) => File(outPath));
    }
    return chunks;
  }

  String _tempPath() {
    final d = Directory.systemTemp.path;
    final sep = Platform.pathSeparator;
    final t = DateTime.now().microsecondsSinceEpoch;
    return '$d${sep}aura_kokoro$t.wav';
  }
}