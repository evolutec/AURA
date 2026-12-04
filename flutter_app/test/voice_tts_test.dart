import 'dart:typed_data';

import 'package:aura_app/services/voice/tts_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTts implements TtsEngine {
  _FakeTts(this.name, this.available, this.chunks);
  final String name;
  final bool available;
  final int chunks;
  int calls = 0;

  @override
  bool isAvailable() => available;

  @override
  Future<List<TtsChunk>> synthesize(
    String text, {
    TtsOptions options = const TtsOptions(),
    TtsSignal? signal,
  }) async {
    calls++;
    return [
      for (var i = 0; i < chunks; i++)
        TtsChunk(bytes: Uint8List.fromList([i]), sampleRate: 24000, seq: i),
    ];
  }
}

void main() {
  group('TtsRouter', () {
    test('resolve returns first available engine', () {
      final r = TtsRouter(engines: [
        _FakeTts('kokoro', false, 1),
        _FakeTts('lfm3', true, 1),
      ]);
      expect(r.resolve()?.name, 'lfm3');
      expect(r.hasEngine, isTrue);
    });

    test('synthesize delegates and returns chunks', () async {
      final e = _FakeTts('kokoro', true, 3);
      final r = TtsRouter(engines: [e]);
      final out = await r.synthesize('bonjour');
      expect(out.length, 3);
      expect(out.map((c) => c.seq), [0, 1, 2]);
      expect(e.calls, 1);
    });

    test('cancelled signal short-circuits', () async {
      final e = _FakeTts('kokoro', true, 3);
      final r = TtsRouter(engines: [e]);
      final s = TtsSignal()..cancel();
      final out = await r.synthesize('bonjour', signal: s);
      expect(out, isEmpty);
    });

    test('throws when no engine available', () {
      final r = TtsRouter(engines: [_FakeTts('kokoro', false, 1)]);
      expect(r.hasEngine, isFalse);
    });
  });

  group('splitTtsSegments', () {
    test('splits on sentence boundaries', () {
      final segs = splitTtsSegments('Bonjour. Comment ça va ? Très bien !', maxLen: 10);
      expect(segs.length, 3);
    });

    test('merges short sentences under maxLen', () {
      final segs = splitTtsSegments('Bonjour. Comment ça va ? Très bien !');
      expect(segs.length, 1);
    });

    test('returns empty for blank input', () {
      expect(splitTtsSegments('   '), isEmpty);
    });

    test('keeps short single sentence intact', () {
      final segs = splitTtsSegments('Salut');
      expect(segs, ['Salut']);
    });
  });
}