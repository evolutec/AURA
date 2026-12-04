import 'dart:io';
import 'dart:typed_data';

import '../../logger.dart';
import 'asr_engine.dart';
import 'wav_util.dart';

/// ASR de repli via LFM3-Omni (`llama-mtmd-cli`). Utilisé si whisper.cpp absent.
class Lfm3AsrEngine implements AsrEngine {
  Lfm3AsrEngine({required this.modelsDir, this.language = 'fr'});

  final String modelsDir;
  final String language;

  String? _bin;
  String get _modelPath => '$modelsDir${Platform.pathSeparator}lfm3-omni.gguf';
  String get _mmprojPath =>
      '$modelsDir${Platform.pathSeparator}lfm3-omni-mmproj.gguf';

  @override
  String get name => 'lfm3-omni';

  @override
  bool isAvailable() =>
      _findBin() != null && File(_modelPath).existsSync();

  @override
  Future<String> transcribe(Float32List audio, {AsrOptions options = const AsrOptions()}) async {
    final bin = _bin ??= _findBin();
    if (bin == null || !File(_modelPath).existsSync()) {
      throw StateError('LFM3 ASR indisponible (binaire ou modèle manquant)');
    }
    final wav = writeWavFile(audio, 16000);
    try {
      final langName = _langName(options.language);
      final args = <String>[
        '-m',
        _modelPath,
        '-mm',
        _mmprojPath,
        '--audio',
        wav,
        '-sys',
        'Perform ASR in $langName.',
        '-p',
        '<__media__>',
      ];
      final r = await Process.run(
        bin,
        args,
        workingDirectory: File(bin).parent.path,
      );
      if (r.exitCode != 0) {
        throw StateError('LFM3 ASR exit ${r.exitCode}: ${r.stderr}');
      }
      final text = (r.stdout as String).trim();
      AppLogger.info('[ASR] lfm3: ${text.isEmpty ? '(empty)' : text}');
      return text;
    } finally {
      await File(wav).delete().catchError((_) => File(wav));
    }
  }

  String? _findBin() {
    final names = [
      'llama-mtmd-cli.exe',
      'llama-cli.exe',
      'llama.exe',
    ];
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

  String _langName(String code) {
    const map = {
      'fr': 'French',
      'en': 'English',
      'es': 'Spanish',
      'de': 'German',
      'it': 'Italian',
      'pt': 'Portuguese',
      'ja': 'Japanese',
      'ko': 'Korean',
      'zh': 'Chinese',
      'ru': 'Russian',
      'ar': 'Arabic',
      'hi': 'Hindi',
    };
    return map[code] ?? 'French';
  }
}