import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_windows/webview_flutter_windows.dart';

import 'package:aura_app/chat/browser_registry.dart';
import 'package:aura_app/chat/chat_message.dart';
import 'package:aura_app/Parametres/Extensions/extension_store.dart';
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

  group('BrowserRegistry', () {
    test(
      'attends the requested controller and protects replacement sessions',
      () async {
        const session = 'registry-test';
        BrowserRegistry.begin(session);
        final waiting = BrowserRegistry.waitFor(session);
        final controller = WebviewController();
        BrowserRegistry.register(session, controller);
        expect(await waiting, same(controller));
        BrowserRegistry.unregister(session, WebviewController());
        expect(BrowserRegistry.get(session), same(controller));
        BrowserRegistry.unregister(session, controller);
        expect(BrowserRegistry.get(session), isNull);
      },
    );

    test('reports WebView initialization failures to waiting calls', () async {
      const session = 'registry-failure-test';
      BrowserRegistry.begin(session);
      final waiting = BrowserRegistry.waitFor(session);
      final assertion = expectLater(waiting, throwsStateError);
      BrowserRegistry.fail(session, StateError('WebView failed'));
      await assertion;
      await expectLater(BrowserRegistry.waitFor(session), throwsStateError);
    });
  });

  test(
    'browser instructions describe a shared dock page and sequential actions',
    () {
      final prompt = ToolRunner.buildSystemPrompt(
        '',
        tools: ExtensionStore.defaultTools()
            .where(
              (t) =>
                  t.id == 'tool_browser' || t.id == 'tool_browser_playwright',
            )
            .toList(),
      );
      expect(prompt, contains('même page WebView2 visible dans le dock'));
      expect(prompt, contains('"action":"observe"'));
      expect(prompt, contains('"action":"click"'));
      expect(prompt, contains('sans ouvrir de fenêtre séparée'));
    },
  );

  test(
    'updates obsolete browser descriptions without changing their settings',
    () async {
      SharedPreferences.setMockInitialValues({
        'extensions': jsonEncode([
          {
            'id': 'tool_browser_playwright',
            'name': 'Playwright Browser',
            'description':
                'Pilote un navigateur Chromium via Playwright (CDP) '
                'avec actions régies : navigate, click, fill, screenshot, '
                'evaluate, waitFor. Args: '
                '{"action":"navigate","url":"https://..."} ou '
                '{"action":"click","selector":"..."}.',
            'kind': 'tool',
            'enabled': false,
            'config': {'example': 'value'},
          },
        ]),
      });
      final items = await ExtensionStore.load();
      final browser = items.firstWhere(
        (e) => e.id == 'tool_browser_playwright',
      );
      expect(browser.description, contains('page WebView2 du dock'));
      expect(browser.enabled, isFalse);
      expect(browser.config['example'], 'value');
    },
  );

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
