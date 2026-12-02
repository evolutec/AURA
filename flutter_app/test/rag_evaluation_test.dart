import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/rag/rag_store.dart';
import 'package:aura_app/rag/rag_embedding.dart';

/// Jeu de questions RAG avec documents de référence (Phase critères mesurables).
///
/// Vérifie la pertinence et la présence de citations sur un corpus fixe.
void main() {
  late RagStore store;

  setUp(() {
    store = RagStore();
    store.ingest(
      id: 'doc_rust',
      title: 'Rust core',
      text: 'AURA repose sur un cœur Rust (aura-core) exposé via FFI. '
          'La détection matérielle, le catalogue de modèles et la gestion des '
          'moteurs sont implémentés en Rust. La DLL native aura_core.dll est '
          'chargée par Flutter sur Windows.',
      source: 'README.md',
      version: 1,
    );
    store.ingest(
      id: 'doc_sandbox',
      title: 'Sandbox',
      text: 'Le sandbox exécute du code dans un worker isolé (processus '
          'séparé). Le réseau est désactivé par défaut et l\'environnement est '
          'nettoyé pour ne transmettre aucune clé sensible. Les données '
          'temporaires sont supprimées après exécution.',
      source: 'AUDIT.md',
      version: 1,
    );
    store.ingest(
      id: 'doc_rag',
      title: 'RAG',
      text: 'La recherche RAG combine similarité vectorielle et mots-clés. '
          'Les chunks portent la provenance (source, version, index) et les '
          'réponses incluent des citations cliquables.',
      source: 'TASKS_AUDIT.md',
      version: 1,
    );
  });

  final questions = <(String, String, String)>[
    ('Quel langage pour le cœur ?', 'Rust', 'README.md'),
    ('Comment fonctionne le sandbox ?', 'worker isolé', 'AUDIT.md'),
    ('Que contient une citation RAG ?', 'provenance', 'TASKS_AUDIT.md'),
  ];

  for (final q in questions) {
    test('Q: "${q.$1}" -> source ${q.$3}', () {
      final hits = store.search(q.$1, topK: 3);
      expect(hits, isNotEmpty, reason: 'Aucun résultat pour "${q.$1}"');
      final top = hits.first;
      expect(top.chunk.source, q.$3,
          reason: 'Mauvaise source: ${top.chunk.source} (attendu ${q.$3})');
      expect(top.chunk.text.toLowerCase(), contains(q.$2.toLowerCase()),
          reason: 'Chunk sans le mot-clé "${q.$2}"');
      final citation = top.toJson()['citation'] as String;
      expect(citation, contains(q.$3));
      expect(top.score, greaterThan(0));
    });
  }

  test('pertinence : le bon document est en tête', () {
    final hits = store.search('sandbox réseau désactivé', topK: 3);
    expect(hits.first.chunk.source, 'AUDIT.md');
  });

  test('aucun résultat pour une requête hors sujet renvoie vide ou faible', () {
    final hits = store.search('zzzzzqqqqqxxxx', topK: 3);
    // Soit vide, soit scores très faibles.
    for (final h in hits) {
      expect(h.score, lessThan(0.5));
    }
  });

  test('sérialisation conserve les citations', () {
    final json = store.toJsonString();
    final restored = RagStore.fromJson(
      (jsonDecode(json) as Map<String, dynamic>),
    );
    final hits = restored.search('cœur Rust');
    expect(hits, isNotEmpty);
    expect(hits.first.toJson()['citation'], contains('README.md'));
  });
}