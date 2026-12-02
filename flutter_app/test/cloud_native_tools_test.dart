import 'dart:convert';
import 'dart:io';

import 'package:aura_app/Parametres/CloudProviders/cloud_provider.dart';
import 'package:aura_app/Parametres/CloudProviders/provider_capabilities.dart';
import 'package:aura_app/services/chat_backend.dart';
import 'package:aura_app/security/permission_policy.dart';
import 'package:aura_app/tools/native_tool_dispatcher.dart';
import 'package:aura_app/tools/tool_runner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('capacités communes : local vs cloud', () {
    expect(ProviderCapabilities.local.nativeTools, false);
    expect(ProviderCapabilities.cloud.nativeTools, true);
  });

  test('CloudBackend: capabilities et modèle', () {
    final cp = CloudProvider(
      id: 'p1',
      name: 'Test',
      baseUrl: 'https://api.example.com',
      apiKey: 'secret',
      models: ['m1'],
    );
    final b = CloudBackend(cp, 'm1');
    expect(b.capabilities, ProviderCapabilities.cloud);
    expect(b.model, 'm1');
  });

  test('CloudBackend: parsing des tool_calls natifs (SSE local)', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    server.listen((req) async {
      // Drain du corps.
      await req.drain<void>();
      req.response.headers.contentType = ContentType('text', 'plain');
      final chunks = <Map<String, dynamic>>[
        {
          'choices': [
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'id': 'call_1',
                    'function': {'name': 'tool_browser', 'arguments': ''},
                  },
                ],
              },
            },
          ],
        },
        {
          'choices': [
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'function': {'arguments': '{"url":'},
                  },
                ],
              },
            },
          ],
        },
        {
          'choices': [
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'function': {'arguments': '"https://x"}'},
                  },
                ],
              },
            },
          ],
        },
        {
          'choices': [
            {'delta': {}, 'finish_reason': 'tool_calls'},
          ],
        },
      ];
      for (final c in chunks) {
        req.response.write('data: ${jsonEncode(c)}\n\n');
      }
      req.response.write('data: [DONE]\n\n');
      await req.response.close();
    });

    final cp = CloudProvider(
      id: 'p',
      name: 'Local',
      baseUrl: 'http://127.0.0.1:$port',
      apiKey: '',
      models: ['m'],
    );
    final b = CloudBackend(cp, 'm');
    final res = await b.generateStreamMessages(
      [
        {'role': 'user', 'content': 'ouvre un site'},
      ],
      tools: [
        {
          'type': 'function',
          'function': {
            'name': 'tool_browser',
            'description': 'Ouvre une page',
            'parameters': {'type': 'object', 'properties': {}},
          },
        },
      ],
    );
    await server.close(force: true);

    expect(res.toolCalls, isNotNull);
    expect(res.toolCalls!.length, 1);
    final call = res.toolCalls!.first;
    expect(call['id'], 'call_1');
    final fn = call['function'] as Map;
    expect(fn['name'], 'tool_browser');
    final args = jsonDecode(fn['arguments'] as String) as Map;
    expect(args['url'], 'https://x');
  });

  test(
    'native dispatcher autorise le routage navigateur seulement après accord',
    () async {
      final events = <String>[];
      final dispatcher = NativeToolDispatcher(
        policy: PermissionPolicy(),
        isEnabled: (_) async => true,
        isCancelled: () => false,
        approve: (name, args) async {
          events.add('approve:$name');
          return true;
        },
        execute: (name, args) async {
          events.add('route:$name:${args['action']}:${args['url']}');
          return const ToolResult(true, 'Page ouverte dans le dock');
        },
      );
      final result = await dispatcher.dispatch('tool_browser_playwright', {
        'action': 'navigate',
        'url': 'https://google.fr',
      });
      expect(result.ok, isTrue);
      expect(events, [
        'approve:tool_browser_playwright',
        'route:tool_browser_playwright:navigate:https://google.fr',
      ]);
    },
  );

  test(
    'native dispatcher refuse les outils désactivés, invalides ou refusés',
    () async {
      var executed = 0;
      var enabled = false;
      final dispatcher = NativeToolDispatcher(
        policy: PermissionPolicy(),
        isEnabled: (_) async => enabled,
        isCancelled: () => false,
        approve: (_, __) async => false,
        execute: (_, __) async {
          executed++;
          return const ToolResult(true, 'ok');
        },
      );
      expect(
        (await dispatcher.dispatch('tool_browser_playwright', {
          'action': 'navigate',
        })).ok,
        isFalse,
      );
      enabled = true;
      expect(
        (await dispatcher.dispatch('tool_browser_playwright', {})).output,
        contains('action'),
      );
      expect(
        (await dispatcher.dispatch('tool_browser_playwright', {
          'action': 'navigate',
          'url': 'https://google.fr',
        })).output,
        contains('refusée'),
      );
      expect((await dispatcher.dispatch('unknown_tool', {})).ok, isFalse);
      expect(executed, 0);
    },
  );

  test('native dispatcher ne démarre rien après une annulation', () async {
    var cancelled = false;
    var executed = false;
    final dispatcher = NativeToolDispatcher(
      policy: PermissionPolicy(),
      isEnabled: (_) async => true,
      isCancelled: () => cancelled,
      approve: (_, __) async {
        cancelled = true;
        return true;
      },
      execute: (_, __) async {
        executed = true;
        return const ToolResult(true, 'ok');
      },
    );
    final result = await dispatcher.dispatch('tool_browser_playwright', {
      'action': 'navigate',
      'url': 'https://google.fr',
    });
    expect(result.ok, isFalse);
    expect(result.output, contains('annulée'));
    expect(executed, isFalse);
  });

  test(
    'native dispatcher vérifie encore l’activation après approbation',
    () async {
      var enabled = true;
      var executed = false;
      final dispatcher = NativeToolDispatcher(
        policy: PermissionPolicy(),
        isEnabled: (_) async => enabled,
        isCancelled: () => false,
        approve: (_, __) async {
          enabled = false;
          return true;
        },
        execute: (_, __) async {
          executed = true;
          return const ToolResult(true, 'ok');
        },
      );
      final result = await dispatcher.dispatch('tool_browser_playwright', {
        'action': 'navigate',
        'url': 'https://google.fr',
      });
      expect(result.ok, isFalse);
      expect(result.output, contains('non activé'));
      expect(executed, isFalse);
    },
  );

  test('native dispatcher conserve les arguments MCP structurés', () async {
    final policy = PermissionPolicy()..allow('mcp__test__search');
    Map<String, dynamic>? received;
    final dispatcher = NativeToolDispatcher(
      policy: policy,
      isEnabled: (_) async => true,
      isCancelled: () => false,
      approve: (_, __) async => true,
      execute: (_, args) async {
        received = args;
        return const ToolResult(true, 'ok');
      },
    );
    await dispatcher.dispatch('mcp__test__search', {
      'query': ['un', 'deux'],
      'options': {'limit': 3},
    });
    expect(received!['query'], ['un', 'deux']);
    expect(received!['options'], {'limit': 3});
  });

  test('tool_browser ne simule pas une ouverture sans session', () async {
    final result = await ToolRunner.execute('tool_browser', {
      'url': 'https://google.fr',
    });
    expect(result.ok, isFalse);
    expect(result.output, contains('Aucun navigateur'));
  });
}
