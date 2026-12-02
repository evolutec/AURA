import 'dart:convert';
import 'dart:typed_data';

/// Embeddings déterministes locaux (indépendants du modèle LLM).
///
/// Utilise un sac de mots (bag-of-words) projeté par hachage stable dans un
/// espace de dimension fixe, avec normalisation L2. Cette approche est
/// déterministe, réutilisable et ne nécessite aucun service externe ; elle peut
/// être remplacée par un embedding de modèle via [EmbeddingProvider].
Set<String> ragStopWords = {
  'le', 'la', 'les', 'un', 'une', 'des', 'du', 'de', 'et', 'ou', 'mais',
  'pour', 'sur', 'dans', 'par', 'avec', 'sans', 'sous', 'vers', 'chez',
  'ce', 'cet', 'cette', 'ces', 'mon', 'ma', 'mes', 'ton', 'ta', 'tes',
  'son', 'sa', 'ses', 'notre', 'nos', 'votre', 'vos', 'leur', 'leurs',
  'je', 'tu', 'il', 'elle', 'nous', 'vous', 'ils', 'elles', 'on',
  'que', 'qui', 'quoi', 'dont', 'ou', 'si', 'ne', 'pas', 'plus', 'moins',
  'est', 'sont', 'a', 'ont', 'etre', 'avoir', 'faire', 'dit', 'comme',
  'tout', 'tous', 'toute', 'toutes', 'autre', 'autres', 'meme', 'aussi',
  'bien', 'tres', 'peu', 'beaucoup', 'trop', 'assez', 'encore', 'deja',
  'ici', 'la', 'y', 'en', 'au', 'aux', 'a', 'l', 'd', 's', 'n', 't',
  'quel', 'quelle', 'quels', 'quelles', 'comment', 'pourquoi',
  'the', 'a', 'an', 'and', 'or', 'but', 'for', 'on', 'in', 'at', 'to',
  'of', 'with', 'by', 'from', 'as', 'is', 'are', 'was', 'were', 'be',
  'have', 'has', 'had', 'do', 'does', 'did', 'will', 'would', 'could',
  'should', 'may', 'might', 'can', 'this', 'that', 'these', 'those',
};

abstract class EmbeddingProvider {
  int get dimension;
  List<double> embed(String text);
}

class HashEmbeddingProvider implements EmbeddingProvider {
  @override
  final int dimension;
  final int seed;

  const HashEmbeddingProvider({this.dimension = 256, this.seed = 42});

  @override
  List<double> embed(String text) {
    final vec = Float64List(dimension);
    final tokens = _tokenize(text);
    for (final tok in tokens) {
      final h = _stableHash(tok, seed);
      final idx = h % dimension;
      // Signe dérivé d'un second hachage pour réduire les collisions.
      final sign = (_stableHash(tok, seed + 1) & 1) == 0 ? 1.0 : -1.0;
      vec[idx] += sign;
    }
    // Normalisation L2.
    var norm = 0.0;
    for (final v in vec) {
      norm += v * v;
    }
    norm = _sqrt(norm);
    if (norm == 0) return List<double>.filled(dimension, 0);
    return List<double>.generate(dimension, (i) => vec[i] / norm);
  }

  static List<String> _tokenize(String text) {
    final lower = text.toLowerCase();
    final out = <String>[];
    final re = RegExp(r"[a-z0-9à-ÿ]+");
    for (final m in re.allMatches(lower)) {
      final t = m.group(0)!;
      if (t.length >= 2 && !ragStopWords.contains(t)) out.add(t);
    }
    return out;
  }

  static int _stableHash(String s, int seed) {
    var h = seed & 0x7fffffff;
    for (final c in utf8.encode(s)) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h;
  }
}

double _sqrt(double v) {
  if (v <= 0) return 0;
  var x = v;
  var r = v;
  for (var i = 0; i < 20; i++) {
    r = (r + x / r) / 2;
  }
  return r;
}

/// Similarité cosinus entre deux vecteurs de même dimension.
double cosineSimilarity(List<double> a, List<double> b) {
  if (a.length != b.length) return 0;
  var dot = 0.0;
  var na = 0.0;
  var nb = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  if (na == 0 || nb == 0) return 0;
  return dot / (_sqrt(na) * _sqrt(nb));
}
