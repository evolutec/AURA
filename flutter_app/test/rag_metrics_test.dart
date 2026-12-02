import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/rag/rag_store.dart';
import 'package:aura_app/rag/rag_evaluation.dart';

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

  test('precision@k, recall@k et MRR sur un jeu étiqueté', () {
    final cases = <RagEvalCase>[
      RagEvalCase('Quel langage pour le cœur ?', {'doc_rust'}),
      RagEvalCase('Comment fonctionne le sandbox ?', {'doc_sandbox'}),
      RagEvalCase('Que contient une citation RAG ?', {'doc_rag'}),
    ];
    final r = RagEvaluator.evaluate(store, cases, k: 1);
    expect(r.cases, 3);
    expect(r.precisionAtK, greaterThan(0.9));
    expect(r.recallAtK, greaterThan(0.9));
    expect(r.mrr, greaterThan(0.9));
  });

  test('MRR = 1 quand le bon document est toujours en tête', () {
    final cases = <RagEvalCase>[
      RagEvalCase('cœur Rust', {'doc_rust'}),
      RagEvalCase('sandbox réseau', {'doc_sandbox'}),
    ];
    final r = RagEvaluator.evaluate(store, cases, k: 1);
    expect(r.mrr, closeTo(1.0, 1e-9));
    expect(r.precisionAtK, closeTo(1.0, 1e-9));
  });

  test('requête hors sujet -> précision nulle', () {
    final cases = <RagEvalCase>[
      RagEvalCase('zzzzzqqqqqxxxx', {'doc_rust'}),
    ];
    final r = RagEvaluator.evaluate(store, cases, k: 3);
    expect(r.precisionAtK, 0.0);
    expect(r.mrr, 0.0);
  });
}