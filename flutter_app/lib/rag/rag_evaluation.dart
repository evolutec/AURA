import 'rag_store.dart';

/// Cas d'évaluation : une requête et l'ensemble des identifiants de documents
/// jugés pertinents (ground truth).
class RagEvalCase {
  final String query;
  final Set<String> relevantIds;

  const RagEvalCase(this.query, this.relevantIds);
}

/// Rapport d'évaluation de la recherche RAG.
class RagEvalReport {
  final int k;
  final int cases;
  final double precisionAtK;
  final double recallAtK;
  final double mrr;

  const RagEvalReport({
    required this.k,
    required this.cases,
    required this.precisionAtK,
    required this.recallAtK,
    required this.mrr,
  });

  Map<String, dynamic> toJson() => {
        'k': k,
        'cases': cases,
        'precision_at_k': precisionAtK,
        'recall_at_k': recallAtK,
        'mrr': mrr,
      };

  @override
  String toString() =>
      'RagEvalReport(k=$k, cases=$cases, precision@$k=${precisionAtK.toStringAsFixed(3)}, '
      'recall@$k=${recallAtK.toStringAsFixed(3)}, mrr=${mrr.toStringAsFixed(3)})';
}

/// Évalue la pertinence de [RagStore.search] sur un jeu étiqueté.
///
/// - precision@k : proportion de documents pertinents parmi les k premiers.
/// - recall@k    : proportion de documents pertinents retrouvés dans les k.
/// - MRR         : inverse du rang du premier document pertinent.
class RagEvaluator {
  static RagEvalReport evaluate(
    RagStore store,
    List<RagEvalCase> cases, {
    int k = 3,
  }) {
    if (cases.isEmpty) {
      return RagEvalReport(
          k: k, cases: 0, precisionAtK: 0, recallAtK: 0, mrr: 0);
    }
    var sumPrecision = 0.0;
    var sumRecall = 0.0;
    var sumMrr = 0.0;
    for (final c in cases) {
      final hits = store.search(c.query, topK: k);
      final ids = hits.map((h) => h.chunk.docId).toList();
      var relevantRetrieved = 0;
      for (final id in ids) {
        if (c.relevantIds.contains(id)) relevantRetrieved++;
      }
      sumPrecision += relevantRetrieved / k;
      sumRecall += c.relevantIds.isEmpty
          ? 0.0
          : relevantRetrieved / c.relevantIds.length;
      var rank = 0;
      for (var i = 0; i < ids.length; i++) {
        if (c.relevantIds.contains(ids[i])) {
          rank = i + 1;
          break;
        }
      }
      sumMrr += rank == 0 ? 0.0 : 1.0 / rank;
    }
    final n = cases.length;
    return RagEvalReport(
      k: k,
      cases: n,
      precisionAtK: sumPrecision / n,
      recallAtK: sumRecall / n,
      mrr: sumMrr / n,
    );
  }
}