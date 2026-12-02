import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/Parametres/CloudProviders/provider_capabilities.dart';
import 'package:aura_app/Parametres/CloudProviders/native_tool_support.dart';
import 'package:aura_app/Parametres/CloudProviders/cloud_provider.dart';
import 'package:aura_app/mcp/mcp_client.dart';

void main() {
  group('ProviderCapabilities', () {
    test('cloud expose streaming, vision et outils natifs', () {
      const c = ProviderCapabilities.cloud;
      expect(c.streaming, isTrue);
      expect(c.vision, isTrue);
      expect(c.nativeTools, isTrue);
      expect(c.cancellation, isTrue);
    });

    test('local expose streaming mais pas de function calling', () {
      const c = ProviderCapabilities.local;
      expect(c.streaming, isTrue);
      expect(c.nativeTools, isFalse);
    });

    test(' sérialisation aller-retour', () {
      const c = ProviderCapabilities(
        streaming: false,
        vision: true,
        nativeTools: false,
        cancellation: false,
        maxContext: 2048,
        notes: 'test',
      );
      final back = ProviderCapabilities.fromJson(c.toJson());
      expect(back.streaming, isFalse);
      expect(back.vision, isTrue);
      expect(back.nativeTools, isFalse);
      expect(back.cancellation, isFalse);
      expect(back.maxContext, 2048);
      expect(back.notes, 'test');
    });
  });

  group('CloudProvider capabilities', () {
    test('capabilities par défaut = cloud', () {
      const p = CloudProvider(id: 'x', name: 'X');
      expect(p.capabilities.nativeTools, isTrue);
    });

    test('aller-retour JSON conserve les capacités', () {
      const p = CloudProvider(
        id: 'x',
        name: 'X',
        capabilities: ProviderCapabilities.local,
      );
      final back = CloudProvider.fromJson(p.toJson());
      expect(back.capabilities.nativeTools, isFalse);
      expect(back.capabilities.maxContext, 8192);
    });
  });

  group('NativeToolSupport', () {
    test('construit un schéma tools OpenAI', () {
      final tools = [
        const McpTool(
          name: 'search',
          description: 'Recherche',
          inputSchema: {
            'type': 'object',
            'properties': {'q': {'type': 'string'}},
          },
        ),
      ];
      final payload = NativeToolSupport.buildToolsPayload(tools);
      expect(payload.length, 1);
      expect(payload.first['type'], 'function');
      expect((payload.first['function'] as Map)['name'], 'search');
    });

    test('parse les tool_calls en arguments typés', () {
      final msg = {
        'tool_calls': [
          {
            'function': {
              'name': 'search',
              'arguments': '{"q":"flutter","n":3}',
            },
          },
        ],
      };
      final calls = NativeToolSupport.parseToolCalls(msg);
      expect(calls.length, 1);
      expect(calls.first.name, 'search');
      expect(calls.first.args['q'], 'flutter');
      expect(calls.first.args['n'], 3);
    });

    test('ignore une réponse sans tool_calls', () {
      expect(NativeToolSupport.parseToolCalls({}), isEmpty);
    });
  });
}