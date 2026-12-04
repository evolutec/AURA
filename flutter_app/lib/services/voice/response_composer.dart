import 'tts_engine.dart' show splitTtsSegments;

/// Synthèse des résultats d'agents : déduplication, cohérence, mise en forme,
/// découpage en unités pour la lecture vocale.
class ResponseComposer {
  String compose(List<String> results, {List<String> history = const []}) {
    final seen = <String>{};
    final parts = <String>[];
    for (final r in results) {
      final t = r.trim();
      if (t.isEmpty) continue;
      final key = t.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if (seen.contains(key)) continue;
      seen.add(key);
      parts.add(t);
    }
    return parts.join('\n\n');
  }

  List<String> chunkForSpeech(String text) => splitTtsSegments(text);
}