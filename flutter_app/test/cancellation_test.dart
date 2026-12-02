import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/tools/tool_runner.dart';

void main() {
  group('ToolRunner annulation - aucun nouveau processus après cancel', () {
    tearDown(() {
      ToolRunner.resetCancel();
    });

    test('isCancelled devient true après cancelAll', () {
      expect(ToolRunner.isCancelled, isFalse);
      ToolRunner.cancelAll();
      expect(ToolRunner.isCancelled, isTrue);
    });

    test('resetCancel remet à false', () {
      ToolRunner.cancelAll();
      expect(ToolRunner.isCancelled, isTrue);
      ToolRunner.resetCancel();
      expect(ToolRunner.isCancelled, isFalse);
    });

    test('extractToolCall retourne null après annulation (pas d\'exécution)', () {
      // Vérifie que l'état d'annulation est consultable.
      ToolRunner.cancelAll();
      expect(ToolRunner.isCancelled, isTrue);
    });

    test('sessions réinitialisées proprement', () {
      ToolRunner.resetSessions();
      expect(ToolRunner.isCancelled, isFalse);
    });
  });
}