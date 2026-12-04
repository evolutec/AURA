import 'package:aura_app/services/voice/audio_gateway.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VadGate', () {
    test('détecte début puis fin de parole', () {
      final g = VadGate(config: const VadConfig(threshold: 0.05, silenceChunks: 3));
      expect(g.process(0.01), isNull);
      final start = g.process(0.2);
      expect(start?.started, isTrue);
      expect(g.phase, VadPhase.speech);
      expect(g.process(0.2), isNull);
      expect(g.process(0.01), isNull);
      expect(g.process(0.01), isNull);
      final end = g.process(0.01);
      expect(end?.started, isFalse);
      expect(end?.peak, 0.2);
      expect(g.phase, VadPhase.idle);
    });

    test('reset remet à idle', () {
      final g = VadGate(config: const VadConfig(threshold: 0.05, silenceChunks: 2));
      g.process(0.2);
      expect(g.phase, VadPhase.speech);
      g.reset();
      expect(g.phase, VadPhase.idle);
    });

    test('pas de transition sous le seuil', () {
      final g = VadGate(config: const VadConfig(threshold: 0.05, silenceChunks: 2));
      for (var i = 0; i < 10; i++) {
        expect(g.process(0.04), isNull);
      }
      expect(g.phase, VadPhase.idle);
    });
  });
}
