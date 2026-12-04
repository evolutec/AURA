import 'dart:async';

import 'package:aura_app/services/voice/agent_manager.dart';
import 'package:aura_app/services/voice/llm_core.dart';
import 'package:aura_app/services/voice/response_composer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AgentManager', () {
    test('register + runSequential complète', () async {
      final m = AgentManager(executor: (a, i, {spec, context, signal}) async => '$a:$i');
      m.register(const AgentSpec(name: 'math', capabilities: ['calc']));
      expect(m.agentNames, ['math']);
      final t = m.createTask('math', '2+2');
      final out = await m.runSequential([t]);
      expect(out.single.status, AgentTaskStatus.completed);
      expect(out.single.result, 'math:2+2');
    });

    test('runParallel exécute toutes les tâches', () async {
      final m = AgentManager(
        maxConcurrency: 2,
        executor: (a, i, {spec, context, signal}) async {
          await Future.delayed(const Duration(milliseconds: 5));
          return i;
        },
      );
      final tasks = [for (var i = 0; i < 5; i++) m.createTask('all', 'in$i')];
      final out = await m.runParallel(tasks);
      expect(out.length, 5);
      expect(out.every((t) => t.status == AgentTaskStatus.completed), isTrue);
    });

    test('cancelTask annule une tâche', () async {
      final m = AgentManager(
        executor: (a, i, {spec, context, signal}) async {
          await Future.delayed(const Duration(seconds: 1));
          return 'done';
        },
      );
      final t = m.createTask('all', 'x');
      await m.cancelTask(t.id);
      expect(t.status, AgentTaskStatus.cancelled);
      expect(t.signal.cancelled, isTrue);
    });

    test('executor qui échoue → failed', () async {
      final m = AgentManager(
        executor: (a, i, {spec, context, signal}) async => throw StateError('boom'),
      );
      final t = m.createTask('all', 'x');
      final out = await m.runSequential([t]);
      expect(out.single.status, AgentTaskStatus.failed);
      expect(out.single.error, contains('boom'));
    });

    test('maxRetries retente avant d’échouer', () async {
      var calls = 0;
      final m = AgentManager(
        maxRetries: 2,
        executor: (a, i, {spec, context, signal}) async {
          calls++;
          if (calls < 3) throw StateError('retry');
          return 'ok';
        },
      );
      final t = m.createTask('all', 'x');
      final out = await m.runSequential([t]);
      expect(calls, 3);
      expect(out.single.status, AgentTaskStatus.completed);
      expect(out.single.result, 'ok');
    });

    test('spec.model est transmis à l’executor', () async {
      String? seen;
      final m = AgentManager(
        executor: (a, i, {spec, context, signal}) async {
          seen = spec?.model;
          return 'ok';
        },
      );
      m.register(const AgentSpec(name: 'math', model: 'qwen-math'));
      final t = m.createTask('math', 'x');
      await m.runSequential([t]);
      expect(seen, 'qwen-math');
    });
  });

  group('ResponseComposer', () {
    test('déduplique et ignore les vides', () {
      final c = ResponseComposer();
      final out = c.compose(['  Bonjour  ', 'bonjour', '', 'Au revoir']);
      expect(out, 'Bonjour\n\nAu revoir');
    });

    test('chunkForSpeech découpe', () {
      final c = ResponseComposer();
      expect(c.chunkForSpeech('Un. Deux.').length, 1);
    });
  });

  group('FunctionLlm', () {
    test('generate délègue au générateur', () async {
      final llm = FunctionLlm((msgs, {tools = const [], options = const LlmOptions(), signal}) async {
        expect(msgs.single['role'], 'user');
        return 'ok';
      });
      final out = await llm.generate([
        {'role': 'user', 'content': 'salut'}
      ]);
      expect(out, 'ok');
    });

    test('signal annulé est transmis', () async {
      final s = LlmSignal()..cancel();
      final llm = FunctionLlm((msgs, {tools = const [], options = const LlmOptions(), signal}) async {
        return signal?.cancelled == true ? 'cancelled' : 'ok';
      });
      expect(await llm.generate(const [], signal: s), 'cancelled');
    });
  });
}