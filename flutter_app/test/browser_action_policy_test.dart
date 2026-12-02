import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/security/browser_action_policy.dart';

void main() {
  group('BrowserActionPolicy', () {
    test('détecte un envoi de formulaire', () {
      final r = BrowserActionPolicy.reason(
          'tool_browser_click', {'text': 'Submit form'});
      expect(r, isNotNull);
      expect(r, contains('formulaire'));
    });

    test('détecte un achat', () {
      final r = BrowserActionPolicy.reason(
          'tool_browser_click', {'text': 'Buy now'});
      expect(r, isNotNull);
      expect(r, contains('Achat'));
    });

    test('détecte une suppression', () {
      final r = BrowserActionPolicy.reason(
          'tool_browser_playwright', {'selector': '#delete-btn'});
      expect(r, isNotNull);
      expect(r, contains('Suppression'));
    });

    test('détecte une publication', () {
      final r = BrowserActionPolicy.reason(
          'tool_browser_click', {'text': 'Publish post'});
      expect(r, isNotNull);
      expect(r, contains('Publication'));
    });

    test('ignore une action non sensible', () {
      final r = BrowserActionPolicy.reason(
          'tool_browser_click', {'text': 'Next page'});
      expect(r, isNull);
    });

    test('ignore les outils non navigateur', () {
      final r = BrowserActionPolicy.reason(
          'tool_terminal', {'command': 'rm -rf /'});
      expect(r, isNull);
    });
  });
}