import 'dart:convert';
import 'dart:io';

import 'package:aura_app/Parametres/CloudProviders/cloud_provider.dart';
import 'package:aura_app/Parametres/CloudProviders/provider_capabilities.dart';
import 'package:aura_app/services/chat_backend.dart';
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
                  }
                ]
              }
            }
          ]
        },
        {
          'choices': [
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'function': {'arguments': '{"url":'},
                  }
                ]
              }
            }
          ]
        },
        {
          'choices': [
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'function': {'arguments': '"https://x"}'},
                  }
                ]
              }
            }
          ]
        },
        {'choices': [{'delta': {}, 'finish_reason': 'tool_calls'}]},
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
        {'role': 'user', 'content': 'ouvre un site'}
      ],
      tools: [
        {
          'type': 'function',
          'function': {
            'name': 'tool_browser',
            'description': 'Ouvre une page',
            'parameters': {'type': 'object', 'properties': {}},
          },
        }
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
}