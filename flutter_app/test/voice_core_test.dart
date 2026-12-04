import 'dart:async';

import 'package:aura_app/services/voice/agent_manager.dart' show LlmSignal;
import 'package:aura_app/services/voice/core_llm.dart';
import 'package:aura_app/services/voice/llm_core.dart';
import 'package:aura_app/services/voice/model_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ModelRegistry', () {
    test('register + listModels', () {
      final r = ModelRegistry(models: const [
        ModelInfo(id: 'a', name: 'A'),
        ModelInfo(id: 'b', name: 'B', kind: ModelKind.cloud, endpoint: 'http://x'),
      ]);
      expect(r.listModels().length, 2);
      expect(r.localModels().single.id, 'a');
      expect(r.cloudModels().single.endpoint, 'http://x');
    });

    test('setLoaded met à jour', () {
      final r = ModelRegistry(models: const [ModelInfo(id: 'a', name: 'A')]);
      expect(r.get('a')!.loaded, isFalse);
      r.setLoaded('a', true);
      expect(r.get('a')!.loaded, isTrue);
    });

    test('unregister retire', () {
      final r = ModelRegistry(models: const [ModelInfo(id: 'a', name: 'A')]);
      r.unregister('a');
      expect(r.listModels(), isEmpty);
    });

    test('CoreConfig json roundtrip', () {
      final c = const CoreConfig(concurrency: 8, timeoutMs: 5000, cancelPolicy: 'cancel');
      final back = CoreConfig.fromJson(c.toJson());
      expect(back.concurrency, 8);
      expect(back.timeoutMs, 5000);
      expect(back.cancelPolicy, 'cancel');
    });
  });

  group('CoreLlm', () {
    test('injecte le modèle Core actif', () async {
      final reg = ModelRegistry(models: const [ModelInfo(id: 'core', name: 'Core')]);
      final core = CoreLlm(
        registry: reg,
        delegate: FunctionLlm((msgs, {tools = const [], options = const LlmOptions(), signal}) async =>
            options.model ?? 'none'),
      );
      core.selectCore('core');
      final out = await core.generate(const []);
      expect(out, 'core');
      expect(reg.get('core')!.loaded, isTrue);
    });

    test('timeout lève et annule', () async {
      final core = CoreLlm(
        config: const CoreConfig(timeoutMs: 20),
        delegate: FunctionLlm((msgs, {tools = const [], options = const LlmOptions(), signal}) async {
          await Future.delayed(const Duration(milliseconds: 200));
          return 'late';
        }),
      );
      expect(() => core.generate(const []), throwsA(isA<StateError>()));
    });

    test('cancel interrompt', () async {
      var seen = false;
      final core = CoreLlm(
        delegate: FunctionLlm((msgs, {tools = const [], options = const LlmOptions(), signal}) async {
          seen = signal?.cancelled == true;
          return 'ok';
        }),
      );
      final s = LlmSignal()..cancel();
      await core.generate(const [], signal: s);
      expect(seen, isTrue);
    });
  });
}