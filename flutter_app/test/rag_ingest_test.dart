import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/rag/rag_ingest.dart';
import 'package:aura_app/rag/rag_store.dart';

void main() {
  group('RagIngester formats texte', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('aura_ingest_');
    });

    tearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });

    test('ingère un fichier .txt', () async {
      final f = File('${tmp.path}/note.txt')
        ..writeAsStringSync('Aura est un assistant IA avec un cœur Rust.');
      final res = await RagIngester.extractFile(f.path);
      expect(res.ok, isTrue);
      expect(res.format, 'text');
      expect(res.text, contains('Rust'));
    });

    test('ingère un fichier .md', () async {
      final f = File('${tmp.path}/readme.md')
        ..writeAsStringSync('# Titre\n\nContenu Markdown.');
      final res = await RagIngester.extractFile(f.path);
      expect(res.ok, isTrue);
      expect(res.format, 'markdown');
    });

    test('ingère un fichier .json', () async {
      final f = File('${tmp.path}/data.json')
        ..writeAsStringSync('{"cle":"valeur"}');
      final res = await RagIngester.extractFile(f.path);
      expect(res.ok, isTrue);
      expect(res.format, 'json');
    });

    test('ingère dans le store RAG avec provenance', () async {
      final f = File('${tmp.path}/doc.txt')
        ..writeAsStringSync('Texte à indexer dans le RAG.');
      final store = RagStore();
      final doc = await RagIngester.ingestIntoStore(
        store,
        path: f.path,
        title: 'Mon Doc',
      );
      expect(doc, isNotNull);
      expect(doc!.source, f.path);
      expect(store.documents.length, 1);
      expect(store.search('indexer').isNotEmpty, isTrue);
    });

    test('fichier introuvable -> erreur', () async {
      final res = await RagIngester.extractFile('${tmp.path}/absent.txt');
      expect(res.ok, isFalse);
      expect(res.error, isNotNull);
    });

    test('liste des extensions supportées inclut pdf', () {
      final exts = RagIngester.supportedExtensions();
      expect(exts.contains('pdf'), isTrue);
      expect(exts.contains('txt'), isTrue);
      expect(exts.contains('md'), isTrue);
    });
  });
}