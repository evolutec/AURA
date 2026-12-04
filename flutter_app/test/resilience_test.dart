import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/tools/tool_runner.dart';

void main() {
  group('Resilience - réponse JSON invalide', () {
    test('extractToolCallWithTypes renvoie name vide si JSON invalide', () {
      final r = ToolRunner.extractToolCallWithTypes(
        '<tool_call>{not valid json}</tool_call>',
      );
      expect(r, isNotNull);
      expect(r!.name, '');
    });

    test('extractToolCallWithTypes renvoie null si pas de motif', () {
      final r = ToolRunner.extractToolCallWithTypes('Bonjour sans outil');
      expect(r, isNull);
    });

    test('validateToolArgs signale un argument manquant', () {
      final err = ToolRunner.validateToolArgs('tool_web_search', {});
      expect(err, isNotNull);
      expect(err, contains('manquant'));
    });

    test('validateToolArgs signale un mauvais type', () {
      final err = ToolRunner.validateToolArgs(
        'tool_web_search',
        {'query': 42},
      );
      expect(err, isNotNull);
      expect(err, contains('chaîne'));
    });

    test('validateToolArgs accepte des args valides', () {
      final err = ToolRunner.validateToolArgs(
        'tool_web_search',
        {'query': 'flutter'},
      );
      expect(err, isNull);
    });

    test('extractToolCall (compat) convertit correctement', () {
      final r = ToolRunner.extractToolCall(
        '<tool_call>{"name":"tool_calculator","args":{"expression":"2+2"}}</tool_call>',
      );
      expect(r, isNotNull);
      expect(r!.name, 'tool_calculator');
      expect(r.args['expression'], '2+2');
    });

    test('extractToolCallWithTypes parse le format natif LFM3-Omni', () {
      final close = '</' 'parameter>';
      final r = ToolRunner.extractToolCallWithTypes(
        '<tool_call> <function=tool_browser_playwright> '
        '<parameter=action> navigate ' +
            close +
            '<parameter=url> https://www.google.fr ' +
            close +
            '</function> </tool_call>',
      );
      expect(r, isNotNull);
      expect(r!.name, 'tool_browser_playwright');
      expect(r.args['action'], 'navigate');
      expect(r.args['url'], 'https://www.google.fr');
    });

    test('parseMcpName décompose correctement', () {
      final parsed = ToolRunner.parseMcpName('mcp__github__search');
      expect(parsed, isNotNull);
      expect(parsed!.serverId, 'github');
      expect(parsed.tool, 'search');
    });

    test('parseMcpName renvoie null pour un nom non-MCP', () {
      expect(ToolRunner.parseMcpName('tool_web_search'), isNull);
    });
  });
}