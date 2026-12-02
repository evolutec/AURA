import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/tools/tool_runner.dart';

/// Tests d'évasion de la sandbox isolée (Phase 3).
///
/// Vérifie que le worker séparé :
///   - exécute du code simple et renvoie la sortie ;
///   - ne transmet aucune variable d'environnement sensible ;
///   - travaille dans un workspace éphémère (pas d'accès aux fichiers du repo) ;
///   - respecte la durée limite (timeout) ;
///   - supprime ses données temporaires.
void main() {
  group('Sandbox worker isolation', () {
    test('exécute du Python et renvoie la sortie', () async {
      final r = await ToolRunner.execute('tool_sandbox_exec', {
        'code': 'print("hello-sandbox")',
        'runtime': 'python',
        'timeout_s': '20',
      });
      expect(r.ok, isTrue, reason: r.output);
      expect(r.output.contains('hello-sandbox'), isTrue);
    }, timeout: const Timeout(Duration(seconds: 40)));

    test('ne transmet pas de variables sensibles au worker', () async {
      final r = await ToolRunner.execute('tool_sandbox_exec', {
        'code':
            'import os\nprint("ENV=" + repr({k: v for k, v in os.environ.items()}))',
        'runtime': 'python',
        'timeout_s': '20',
      });
      expect(r.ok, isTrue, reason: r.output);
      final sensitive = RegExp(
          r'SECRET|TOKEN|KEY|PASSWORD|PASSWD|CREDENTIAL|APIKEY|API_KEY|PRIVATE|AURA');
      // Toute variable sensible doit être absente ou avoir une valeur vide.
      for (final line in r.output.split('\n')) {
        final m = RegExp(r"'([^']+)':\s*'([^']*)'").allMatches(line);
        for (final e in m) {
          final k = e.group(1)!;
          final v = e.group(2)!;
          if (sensitive.hasMatch(k.toUpperCase())) {
            expect(v, isEmpty,
                reason: 'Variable sensible non vidée: $k=$v');
          }
        }
      }
    }, timeout: const Timeout(Duration(seconds: 40)));

    test('workspace éphémère : pas d\'accès au repo courant', () async {
      final r = await ToolRunner.execute('tool_sandbox_exec', {
        'code':
            'import os\nprint("CWD=" + os.getcwd())\nprint("EXISTS_AURA=" + str(os.path.exists("pubspec.yaml")))',
        'runtime': 'python',
        'timeout_s': '20',
      });
      expect(r.ok, isTrue, reason: r.output);
      // Le worker s'exécute dans un répertoire temp, pas dans le repo.
      expect(r.output.contains('EXISTS_AURA=False'), isTrue,
          reason: 'Le worker voit le repo: ${r.output}');
    }, timeout: const Timeout(Duration(seconds: 40)));

    test('timeout : le code trop long est interrompu', () async {
      final sw = Stopwatch()..start();
      final r = await ToolRunner.execute('tool_sandbox_exec', {
        'code': 'import time\ntime.sleep(30)\nprint("done")',
        'runtime': 'python',
        'timeout_s': '3',
      });
      sw.stop();
      // Doit être interrompu bien avant 30s (timeout 3s + marge worker 10s).
      expect(sw.elapsed.inSeconds, lessThan(20),
          reason: 'Le timeout n\'a pas interrompu le code (${sw.elapsed})');
      expect(r.output.contains('done'), isFalse);
    }, timeout: const Timeout(Duration(seconds: 40)));

    test('code vide refusé', () async {
      final r = await ToolRunner.execute('tool_sandbox_exec', {
        'code': '   ',
        'runtime': 'python',
        'timeout_s': '10',
      });
      expect(r.ok, isFalse);
    });
  });
}
