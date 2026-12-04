import 'dart:typed_data';

import '../../logger.dart';

class AsrOptions {
  const AsrOptions({this.language = 'fr', this.model});

  final String language;
  final String? model;
}

abstract class AsrEngine {
  String get name;

  bool isAvailable();

  Future<String> transcribe(Float32List audio, {AsrOptions options});
}

class AsrRouter {
  AsrRouter({required List<AsrEngine> engines}) : _engines = engines;

  final List<AsrEngine> _engines;

  AsrEngine? resolve() {
    for (final e in _engines) {
      if (e.isAvailable()) return e;
    }
    return null;
  }

  bool get hasEngine => resolve() != null;

  Future<String> transcribe(Float32List audio, {AsrOptions options = const AsrOptions()}) async {
    final e = resolve();
    if (e == null) {
      throw StateError('Aucun moteur ASR disponible (whisper.cpp ou LFM3)');
    }
    AppLogger.info('[ASR] engine=${e.name} lang=${options.language} samples=${audio.length}');
    return e.transcribe(audio, options: options);
  }
}