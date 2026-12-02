import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/tools/tool_runner.dart';

/// Vérifie l'isolation de la preview React (Phase 5) :
///   - en-tête CSP restrictive ;
///   - réseau sortant désactivé (connect-src 'none') ;
///   - pas de mise en cache.
void main() {
  test('preview sert une CSP restrictive et sans réseau', () async {
    final url = await ToolRunner.buildPreviewUrl(
      '<h1>Hi</h1>',
      'html',
      title: 'IsoTest',
    );
    expect(url.startsWith('http://127.0.0.1:'), isTrue,
        reason: 'URL preview inattendue: $url');
    final uri = Uri.parse(url);
    final client = HttpClient();
    try {
      final req = await client.getUrl(uri);
      final res = await req.close();
      final csp = res.headers.value('content-security-policy') ?? '';
      expect(csp.contains("default-src 'none'"), isTrue,
          reason: 'CSP manquante: $csp');
      expect(csp.contains("connect-src 'none'"), isTrue,
          reason: 'Réseau non désactivé: $csp');
      // Les dépendances sont servies localement ('self') ou, en repli, via CDN.
      expect(
        csp.contains("script-src 'self'") || csp.contains('unpkg.com'),
        isTrue,
        reason: 'script-src non restrictif: $csp',
      );
      final cache = res.headers.value('cache-control') ?? '';
      expect(cache.contains('no-store'), isTrue);
      final nosniff = res.headers.value('x-content-type-options') ?? '';
      expect(nosniff, 'nosniff');
      await res.drain();
    } finally {
      client.close();
    }
  });

  test('mode projet : le code JSX est servi séparément', () async {
    final code = 'function App(){ return <h1>Projet</h1>; }';
    final url = await ToolRunner.buildPreviewUrl(code, 'react',
        title: 'Proj', project: true);
    final id = Uri.parse(url).pathSegments.last;
    final client = HttpClient();
    try {
      final req = await client.getUrl(
        Uri.parse('http://127.0.0.1:${Uri.parse(url).port}/app/$id.jsx'),
      );
      final res = await req.close();
      expect(res.statusCode, HttpStatus.ok);
      final body = await res.transform(utf8.decoder).join();
      expect(body, contains('function App'));
    } finally {
      client.close();
    }
  });
}