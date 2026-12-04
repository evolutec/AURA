import 'dart:typed_data';

import '../../logger.dart';

class TtsOptions {
  const TtsOptions({
    this.voice,
    this.language = 'fr',
    this.speed = 1.0,
    this.volume = 1.0,
    this.sampleRate = 24000,
  });

  final String? voice;
  final String language;
  final double speed;
  final double volume;
  final int sampleRate;
}

class TtsSignal {
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  void cancel() => _cancelled = true;
}

class TtsChunk {
  const TtsChunk({
    required this.bytes,
    required this.sampleRate,
    required this.seq,
  });

  final Uint8List bytes;
  final int sampleRate;
  final int seq;
}

abstract class TtsEngine {
  String get name;

  bool isAvailable();

  Future<List<TtsChunk>> synthesize(
    String text, {
    TtsOptions options = const TtsOptions(),
    TtsSignal? signal,
  });
}

class TtsRouter {
  TtsRouter({required List<TtsEngine> engines}) : _engines = engines;

  final List<TtsEngine> _engines;

  TtsEngine? resolve() {
    for (final e in _engines) {
      if (e.isAvailable()) return e;
    }
    return null;
  }

  bool get hasEngine => resolve() != null;

  Future<List<TtsChunk>> synthesize(
    String text, {
    TtsOptions options = const TtsOptions(),
    TtsSignal? signal,
  }) async {
    final e = resolve();
    if (e == null) {
      throw StateError('Aucun moteur TTS disponible (Kokoro ou LFM3)');
    }
    if (signal?.cancelled == true) return [];
    AppLogger.info('[TTS] engine=${e.name} chars=${text.length}');
    final chunks = await e.synthesize(text, options: options, signal: signal);
    if (signal?.cancelled == true) return [];
    return chunks;
  }
}

/// Découpe un texte en segments adaptés à la lecture vocale (phrases courtes).
List<String> splitTtsSegments(String text, {int maxLen = 160}) {
  final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.isEmpty) return const [];
  final segments = <String>[];
  final parts = clean.split(RegExp(r'(?<=[.!?…])\s+'));
  final buf = StringBuffer();
  void flush() {
    final s = buf.toString().trim();
    if (s.isNotEmpty) segments.add(s);
    buf.clear();
  }

  for (final p in parts) {
    if (buf.isNotEmpty && (buf.length + p.length) > maxLen) flush();
    buf.write(p);
    buf.write(' ');
    if (buf.length >= maxLen) flush();
  }
  flush();
  return segments;
}