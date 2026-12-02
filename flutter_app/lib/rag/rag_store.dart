import 'dart:convert';

import 'rag_document.dart';
import 'rag_embedding.dart';

/// Résultat de recherche RAG avec provenance et citation.
class RagHit {
  final RagChunk chunk;
  final double score;
  final String snippet;

  const RagHit({required this.chunk, required this.score, required this.snippet});

  Map<String, dynamic> toJson() => {
        'chunk': chunk.toJson(),
        'score': score,
        'snippet': snippet,
        'citation': '[${chunk.source} v${chunk.version} #${chunk.index}]',
      };
}

/// Store RAG en mémoire : ingestion, découpage, index hybride, mise à jour et
/// suppression répercutées dans l'index.
class RagStore {
  final EmbeddingProvider embedding;
  final Map<String, RagDocument> _docs = {};
  final Map<String, List<double>> _vectors = {};

  RagStore({EmbeddingProvider? embedding})
      : embedding = embedding ?? const HashEmbeddingProvider();

  /// Ingère un document (texte brut) et le découpe avec provenance/version.
  RagDocument ingest({
    required String id,
    required String title,
    required String text,
    String source = '',
    int version = 1,
    int chunkSize = 800,
    int overlap = 100,
  }) {
    final chunks = _chunkText(
      text: text,
      docId: id,
      source: source,
      version: version,
      chunkSize: chunkSize,
      overlap: overlap,
    );
    final doc = RagDocument(
      id: id,
      title: title,
      source: source,
      version: version,
      chunkSize: chunkSize,
      overlap: overlap,
      chunks: chunks,
    );
    _index(doc);
    return doc;
  }

  /// Met à jour un document (incrémente la version et réindexe).
  RagDocument? update(
    String id, {
    String? title,
    String? text,
    String? source,
  }) {
    final existing = _docs[id];
    if (existing == null) return null;
    final newVersion = existing.version + 1;
    final newText = text ?? existing.chunks.map((c) => c.text).join('\n');
    final newSource = source ?? existing.source;
    _removeIndex(id);
    final chunks = _chunkText(
      text: newText,
      docId: id,
      source: newSource,
      version: newVersion,
      chunkSize: existing.chunkSize,
      overlap: existing.overlap,
    );
    final doc = existing.copyWith(
      title: title ?? existing.title,
      source: newSource,
      version: newVersion,
      chunks: chunks,
    );
    _index(doc);
    return doc;
  }

  /// Supprime un document et retire ses chunks de l'index.
  bool delete(String id) {
    if (!_docs.containsKey(id)) return false;
    _removeIndex(id);
    _docs.remove(id);
    return true;
  }

  /// Recherche hybride (mots-clés + vecteurs) avec classement.
  List<RagHit> search(String query, {int topK = 5}) {
    if (query.trim().isEmpty) return [];
    final qVec = embedding.embed(query);
    final qTokens = _tokens(query);
    // IDF sur le corpus pour pondérer les termes rares.
    final idf = _idf(qTokens);
    final scored = <RagHit>[];
    for (final doc in _docs.values) {
      for (final chunk in doc.chunks) {
        final vec = _vectors[chunk.id];
        final vecScore = vec == null ? 0.0 : cosineSimilarity(qVec, vec);
        final kwScore = _keywordScore(qTokens, chunk.text, idf);
        // Hybride : 0.6 vecteur + 0.4 mots-clés (pondérés par IDF).
        final score = 0.6 * vecScore + 0.4 * kwScore;
        if (score <= 0) continue;
        scored.add(RagHit(
          chunk: chunk,
          score: score,
          snippet: _snippet(chunk.text, qTokens),
        ));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(topK).toList();
  }

  List<RagDocument> get documents => _docs.values.toList();

  /// Fusionne les documents d'un autre store (rechargement depuis la persistance).
  void ingestAll(RagStore other) {
    for (final d in other._docs.values) {
      _index(d);
    }
  }

  void _index(RagDocument doc) {
    _docs[doc.id] = doc;
    for (final c in doc.chunks) {
      _vectors[c.id] = embedding.embed(c.text);
    }
  }

  void _removeIndex(String docId) {
    final doc = _docs[docId];
    if (doc == null) return;
    for (final c in doc.chunks) {
      _vectors.remove(c.id);
    }
  }

  List<RagChunk> _chunkText({
    required String text,
    required String docId,
    required String source,
    required int version,
    required int chunkSize,
    required int overlap,
  }) {
    final clean = text.trim();
    if (clean.isEmpty) return [];
    final chunks = <RagChunk>[];
    final step = (chunkSize - overlap).clamp(1, chunkSize);
    var start = 0;
    var idx = 0;
    while (start < clean.length) {
      var end = (start + chunkSize).clamp(0, clean.length);
      if (end < clean.length) {
        // Coupe à la dernière frontière de phrase/mot pour un chunk propre.
        final window = clean.substring(start, end);
        final lastStop = _lastBoundary(window);
        if (lastStop > chunkSize ~/ 2) end = start + lastStop;
      }
      final piece = clean.substring(start, end).trim();
      if (piece.isNotEmpty) {
        chunks.add(RagChunk(
          id: '$docId::$idx',
          docId: docId,
          text: piece,
          index: idx,
          source: source,
          version: version,
        ));
        idx++;
      }
      if (end >= clean.length) break;
      start += step;
    }
    return chunks;
  }

  static int _lastBoundary(String s) {
    for (var i = s.length - 1; i >= 0; i--) {
      final c = s[i];
      if (c == '.' || c == '!' || c == '?' || c == '\n') return i + 1;
    }
    return s.length;
  }

  static List<String> _tokens(String text) {
    final out = <String>[];
    final re = RegExp(r"[a-z0-9à-ÿ]+");
    for (final m in re.allMatches(text.toLowerCase())) {
      final t = m.group(0)!;
      if (t.length >= 2 && !ragStopWords.contains(t)) out.add(t);
    }
    return out;
  }

  static double _keywordScore(
    List<String> qTokens,
    String text,
    Map<String, double> idf,
  ) {
    if (qTokens.isEmpty) return 0;
    final lower = text.toLowerCase();
    var weightedHits = 0.0;
    var totalWeight = 0.0;
    for (final t in qTokens) {
      final w = idf[t] ?? 1.0;
      totalWeight += w;
      if (lower.contains(t)) weightedHits += w;
    }
    if (totalWeight == 0) return 0;
    return weightedHits / totalWeight;
  }

  Map<String, double> _idf(List<String> qTokens) {
    final result = <String, double>{};
    final n = _docs.length;
    if (n == 0) return result;
    for (final t in qTokens.toSet()) {
      var df = 0;
      for (final doc in _docs.values) {
        final text = doc.chunks.map((c) => c.text).join(' ').toLowerCase();
        if (text.contains(t)) df++;
      }
      // IDF lissé pour éviter la division par zéro.
      result[t] = (n / (df + 1)).clamp(1.0, n.toDouble());
    }
    return result;
  }

  static String _snippet(String text, List<String> qTokens) {
    if (qTokens.isEmpty) {
      return text.length > 200 ? text.substring(0, 200) + '…' : text;
    }
    final lower = text.toLowerCase();
    var pos = -1;
    for (final t in qTokens) {
      final p = lower.indexOf(t);
      if (p >= 0 && (pos < 0 || p < pos)) pos = p;
    }
    if (pos < 0) return text.length > 200 ? text.substring(0, 200) + '…' : text;
    final start = (pos - 60).clamp(0, text.length);
    final end = (pos + 160).clamp(0, text.length);
    return (start > 0 ? '…' : '') +
        text.substring(start, end) +
        (end < text.length ? '…' : '');
  }

  Map<String, dynamic> toJson() => {
        'docs': _docs.values.map((d) => d.toJson()).toList(),
      };

  factory RagStore.fromJson(Map<String, dynamic> j, {EmbeddingProvider? emb}) {
    final store = RagStore(embedding: emb);
    final docs = (j['docs'] as List? ?? []).whereType<Map>();
    for (final d in docs) {
      final doc = RagDocument.fromJson(d.cast<String, dynamic>());
      store._index(doc);
    }
    return store;
  }

  String toJsonString() => jsonEncode(toJson());
}
