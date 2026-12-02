import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/security/permission_policy.dart';

void main() {
  group('PermissionPolicy - outils non autorisés refusés', () {
    test('un outil interdit est refusé', () {
      final policy = PermissionPolicy();
      policy.forbid('tool_dangerous');
      final verdict = policy.evaluate('tool_dangerous', {});
      expect(verdict.allowed, isFalse);
      expect(verdict.needsConfirmation, isFalse);
      expect(verdict.reason, contains('interdit'));
    });

    test('un outil inconnu avec défaut forbidden est refusé', () {
      final policy = PermissionPolicy();
      policy.setDefault(const ToolPolicy(
        id: '*',
        level: PermissionLevel.forbidden,
        confirmationRequired: true,
      ));
      final verdict = policy.evaluate('tool_unknown_xyz', {});
      expect(verdict.allowed, isFalse);
    });

    test('allow puis forbid bascule correctement', () {
      final policy = PermissionPolicy();
      policy.allow('tool_x');
      expect(policy.evaluate('tool_x', {}).allowed, isTrue);
      policy.forbid('tool_x');
      expect(policy.evaluate('tool_x', {}).allowed, isFalse);
    });

    test('isAllowed reflète l\'état forbidden', () {
      final policy = PermissionPolicy();
      expect(policy.isAllowed('tool_web_search'), isTrue);
      policy.forbid('tool_web_search');
      expect(policy.isAllowed('tool_web_search'), isFalse);
    });

    test('masquage des secrets dans les args', () {
      final masked = PermissionPolicy.maskArgs({
        'command': 'echo hi',
        'apiKey': 'sk-secret-123',
        'token': 'tok-abc',
        'password': 'hunter2',
        'query': 'flutter',
      });
      expect(masked['command'], 'echo hi');
      expect(masked['apiKey'], '***');
      expect(masked['token'], '***');
      expect(masked['password'], '***');
      expect(masked['query'], 'flutter');
    });

    test('fileAllowed respecte le périmètre', () {
      final policy = PermissionPolicy();
      policy.register(const ToolPolicy(
        id: 'tool_scoped',
        level: PermissionLevel.allowed,
        fileScope: ['/tmp/aura/'],
      ));
      expect(policy.fileAllowed('tool_scoped', '/tmp/aura/file.txt'), isTrue);
      expect(policy.fileAllowed('tool_scoped', '/etc/passwd'), isFalse);
    });

    test('networkAllowed respecte la politique', () {
      final policy = PermissionPolicy();
      policy.register(const ToolPolicy(
        id: 'tool_net',
        level: PermissionLevel.allowed,
        networkAllowed: false,
      ));
      expect(policy.networkAllowed('tool_net'), isFalse);
    });

    test('evaluate retourne la policy associée', () {
      final policy = PermissionPolicy();
      final verdict = policy.evaluate('tool_web_search', {});
      expect(verdict.policy.id, 'tool_web_search');
    });
  });
}