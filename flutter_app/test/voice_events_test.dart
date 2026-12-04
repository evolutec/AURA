import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/services/voice/voice_events.dart';

void main() {
  group('OrchestratorEvent JSON', () {
    test('round-trip conserve tous les champs', () {
      final e = OrchestratorEvent(
        type: VoiceEventType.coreTextDelta,
        sessionId: 's1',
        turnId: 3,
        epoch: 2,
        timestamp: 1234,
        eventId: 'e9',
        taskId: 't7',
        data: {'delta': 'bonjour', 'n': 1},
      );
      final back = OrchestratorEvent.fromJson(
        jsonDecode(e.toJsonString()) as Map<String, dynamic>,
      );
      expect(back.type, VoiceEventType.coreTextDelta);
      expect(back.sessionId, 's1');
      expect(back.turnId, 3);
      expect(back.epoch, 2);
      expect(back.timestamp, 1234);
      expect(back.eventId, 'e9');
      expect(back.taskId, 't7');
      expect(back.data['delta'], 'bonjour');
    });

    test('encoder wire inclut task_id seulement pour les tâches', () {
      final task = OrchestratorEvent(
        type: VoiceEventType.agentTaskCreated,
        sessionId: 's',
        turnId: 1,
        epoch: 0,
        timestamp: 0,
        taskId: 'a1',
      );
      final json = jsonDecode(task.toJsonString()) as Map<String, dynamic>;
      expect(json['type'], 'agent.task.created');
      expect(json['task_id'], 'a1');

      final plain = OrchestratorEvent(
        type: VoiceEventType.asrFinal,
        sessionId: 's',
        turnId: 1,
        epoch: 0,
        timestamp: 0,
      );
      final pj = jsonDecode(plain.toJsonString()) as Map<String, dynamic>;
      expect(pj.containsKey('task_id'), isFalse);
    });

    test('type inconnu lève FormatException', () {
      expect(
        () => OrchestratorEvent.fromJson({'type': 'nope.nope'}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('TurnManager', () {
    test('beginTurn incrémente le turn_id', () {
      final tm = TurnManager();
      final a = tm.beginTurn();
      final b = tm.beginTurn();
      expect(a.turnId, 1);
      expect(b.turnId, 2);
      expect(tm.turnId, 2);
    });

    test('interrupt incrémente epoch et invalide le tour courant', () {
      final tm = TurnManager();
      tm.beginTurn();
      expect(tm.isStale(turnId: 1, epoch: 0), isFalse);
      tm.interrupt();
      expect(tm.epoch, 1);
      expect(tm.isStale(turnId: 1, epoch: 0), isTrue);
      expect(tm.current, isNull);
    });

    test('isStaleEvent ignore les événements de contrôle', () {
      final tm = TurnManager();
      tm.beginTurn();
      tm.interrupt();
      final ctrl = OrchestratorEvent(
        type: VoiceEventType.responseInterrupt,
        sessionId: 's',
        turnId: 1,
        epoch: 0,
        timestamp: 0,
      );
      expect(tm.isStaleEvent(ctrl), isFalse);
    });
  });

  group('EventBus', () {
    test('rejette les événements d’un ancien tour', () async {
      final tm = TurnManager();
      final bus = EventBus(turnManager: tm);
      final received = <OrchestratorEvent>[];
      final sub = bus.stream.listen(received.add);

      final ctx = tm.beginTurn();
      bus.emit(OrchestratorEvent(
        type: VoiceEventType.coreTextDelta,
        sessionId: 's',
        turnId: ctx.turnId,
        epoch: ctx.epoch,
        timestamp: 0,
        data: {'delta': 'ok'},
      ));
      tm.interrupt();
      bus.emit(OrchestratorEvent(
        type: VoiceEventType.coreTextDelta,
        sessionId: 's',
        turnId: ctx.turnId,
        epoch: ctx.epoch,
        timestamp: 0,
        data: {'delta': 'late'},
      ));

      await Future<void>.delayed(Duration.zero);
      expect(received.length, 1);
      expect(received.single.data['delta'], 'ok');
      expect(bus.droppedCount, 1);

      final ctrl = OrchestratorEvent(
        type: VoiceEventType.responseInterrupt,
        sessionId: 's',
        turnId: ctx.turnId,
        epoch: ctx.epoch,
        timestamp: 0,
      );
      bus.emit(ctrl);
      await Future<void>.delayed(Duration.zero);
      expect(received.length, 2);

      await sub.cancel();
      await bus.close();
    });

    test('emitFromJson transite par le bus', () async {
      final bus = EventBus();
      final received = <OrchestratorEvent>[];
      final sub = bus.stream.listen(received.add);
      bus.emitFromJson(jsonEncode({
        'type': 'asr.partial',
        'session_id': 's',
        'turn_id': 1,
        'epoch': 0,
        'timestamp': 5,
        'data': {'text': 'salut'},
      }));
      await Future<void>.delayed(Duration.zero);
      expect(received.single.type, VoiceEventType.asrPartial);
      expect(received.single.data['text'], 'salut');
      await sub.cancel();
      await bus.close();
    });
  });

  group('ConversationStateMachine', () {
    test('états indépendants et occupation multiple', () {
      final sm = ConversationStateMachine();
      sm.set(listening: true);
      sm.set(speaking: true);
      final states = sm.status.states;
      expect(states, contains(ConversationState.listening));
      expect(states, contains(ConversationState.speaking));
      expect(sm.status.isBusy, isTrue);
    });

    test('applyInterrupt coupe la sortie mais garde l’écoute', () {
      final sm = ConversationStateMachine();
      sm.set(listening: true, speaking: true, responding: true);
      sm.applyInterrupt();
      expect(sm.status.speaking, isFalse);
      expect(sm.status.responding, isFalse);
      expect(sm.status.listening, isTrue);
      expect(sm.status.interrupted, isTrue);
    });

    test('idle quand aucun état actif', () {
      final sm = ConversationStateMachine();
      expect(sm.status.states, {ConversationState.idle});
    });
  });

  group('WebSocketRelay', () {
    test('relaie les événements aux clients connectés', () async {
      final bus = EventBus();
      final relay = WebSocketRelay(bus);
      final port = await relay.start();
      expect(port, greaterThan(0));
      expect(relay.isRunning, isTrue);

      final ws = await WebSocket.connect('ws://127.0.0.1:$port');
      final got = Completer<String>();
      ws.listen((data) {
        if (!got.isCompleted) got.complete(data.toString());
      });
      await Future<void>.delayed(const Duration(milliseconds: 200));

      bus.emit(OrchestratorEvent(
        type: VoiceEventType.conversationInput,
        sessionId: 's',
        turnId: 1,
        epoch: 0,
        timestamp: 7,
        data: {'text': 'bonjour'},
      ));

      final frame = await got.future.timeout(const Duration(seconds: 5));
      final json = jsonDecode(frame) as Map<String, dynamic>;
      expect(json['type'], 'conversation.input');
      expect((json['data'] as Map)['text'], 'bonjour');

      await ws.close();
      await relay.stop();
      await bus.close();
      expect(relay.isRunning, isFalse);
    });
  });
}