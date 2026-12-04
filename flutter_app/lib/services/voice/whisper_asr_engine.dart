import 'dart:io';
import 'dart:typed_data';

import '../../logger.dart';
import 'asr_engine.dart';
import 'wav_util.dart';

/// ASR via whisper.cpp (`whisper-cli`). Aucun runtime Python requis.
class WhisperAsrEngine implements AsrEngine {
  WhisperAsrEngine({
    required this.modelsDir,
    this.modelSize = 'large-v3',
    this.binary,
  });

  final String modelsDir;
  final String modelSize;
  final String? binary;

  String? _resolvedBin;
  String? get _bin => _resolvedBin ??= _findBin();

  @override
  String get name => 'whisper.cpp';

  @override
  bool isAvailable() => _bin != null && _modelFile() != null;

  String? _modelFile() {
    final candidates = [
      '$modelsDir${Platform.pathSeparator}ggml-$modelSize.bin',
      '$modelsDir${Platform.pathSeparator}whisper-$modelSize.gguf',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return null;
  }

  @override
  Future<String> transcribe(Float32List audio, {AsrOptions options = const AsrOptions()}) async {
    final bin = _bin;
    final model = options.model ?? _modelFile();
    if (bin == null || model == null) {
      throw StateError('whisper.cpp introuvable ou modèle manquant');
    }
    final wav = writeWavFile(audio, 16000);
    try {
      final args = <String>[
        '-m',
        model,
        '-f',
        wav,
        '-l',
        options.language,
        '-nt',
      ];
      final r = await Process.run(
        bin,
        args,
        workingDirectory: File(bin).parent.path,
      );
      if (r.exitCode != 0) {
        throw StateError('whisper exit ${r.exitCode}: ${r.stderr}');
      }
      final text = (r.stdout as String).trim();
      AppLogger.info('[ASR] whisper: ${text.isEmpty ? '(empty)' : text}');
      return text;
    } finally {
      await File(wav).delete().catchError((_) => File(wav));
    }
  }

  String? _findBin() {
    if (binary != null) return binary;
    final names = ['whisper-cli.exe', 'whisper-cli', 'whisper.exe', 'main.exe'];
    final dirs = <String>[
      modelsDir,
      File(Platform.resolvedExecutable).parent.path,
    ];
    for (final d in dirs) {
      for (final n in names) {
        final f = File('$d${Platform.pathSeparator}$n');
        if (f.existsSync()) return f.path;
      }
    }
    for (final n in names) {
      final r = Process.runSync('where', [n]);
      if (r.exitCode == 0) {
        final line = (r.stdout as String).split('\n').first.trim();
        if (line.isNotEmpty) return line;
      }
    }
    return null;
  }
}