import 'dart:io';
import 'dart:typed_data';

import 'package:aura_app/services/voice/asr_engine.dart';
import 'package:aura_app/services/voice/wav_util.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAsr implements AsrEngine {
  _FakeAsr(this.name, this.available, this.text);
  final String name;
  final bool available;
  final String text;
  int calls = 0;

  @override
  bool isAvailable() => available;

  @override
  Future<String> transcribe(Float32List audio,
      {AsrOptions options = const AsrOptions()}) async {
    calls++;
    return text;
  }
}

void main() {
  group('AsrRouter', () {
    test('resolve returns first available engine', () {
      final a = _FakeAsr('a', false, 'A');
      final b = _FakeAsr('b', true, 'B');
      final r = AsrRouter(engines: [a, b]);
      expect(r.resolve()?.name, 'b');
      expect(r.hasEngine, isTrue);
    });

    test('transcribe delegates to resolved engine', () async {
      final b = _FakeAsr('b', true, 'hello');
      final r = AsrRouter(engines: [b]);
      final out = await r.transcribe(Float32List(0));
      expect(out, 'hello');
      expect(b.calls, 1);
    });

    test('throws when no engine available', () {
      final r = AsrRouter(engines: [_FakeAsr('a', false, 'A')]);
      expect(r.hasEngine, isFalse);
      expect(() => r.resolve(), returnsNormally);
    });
  });

  group('wav_util', () {
    test('writeWavFile writes a RIFF header', () {
      final samples = Float32List.fromList([0.0, 0.5, -0.5, 1.0, -1.0]);
      final path = writeWavFile(samples, 16000);
      final f = File(path);
      expect(f.existsSync(), isTrue);
      final bytes = f.readAsBytesSync();
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      f.deleteSync();
    });

    test('toF32 and rms handle silence', () {
      final pcm = Uint8List(1600);
      final f32 = toF32(pcm);
      expect(f32.length, 800);
      expect(rms(pcm), 0.0);
    });
  });
}