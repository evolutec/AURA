import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/chat/chat_message.dart';
import 'package:aura_app/state/chat_controller.dart';
import 'package:aura_app/tools/tool_runner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ToolRunner.extractToolCall', () {
    test('parses a tool_call block', () {
      final r = ToolRunner.extractToolCall(
        '<tool_call>{"name":"tool_web_search","args":{"q":"test"}}</tool_call>',
      );
      expect(r, isNotNull);
      expect(r!.name, 'tool_web_search');
      expect(r.args['q'], 'test');
    });

    test('returns null when no tool call', () {
      final r = ToolRunner.extractToolCall('Bonjour, comment vas-tu ?');
      expect(r, isNull);
    });
  });

  group('ChatController', () {
    test('roundtrips messages through prefs', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ChatController();
      await c.load();
      expect(c.chatTitles, ['New Chat']);

      c.messages.add(ChatMessage(isUser: true, text: 'hello'));
      await c.save();

      final c2 = ChatController();
      await c2.load();
      expect(c2.messages.length, 1);
      expect(c2.messages.first.text, 'hello');
      expect(c2.messages.first.isUser, true);
    });
  });
}