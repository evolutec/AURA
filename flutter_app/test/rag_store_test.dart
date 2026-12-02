import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/rag/rag_store.dart';
import 'package:aura_app/rag/rag_embedding.dart';
import 'package:aura_app/rag/user_memory.dart';

void main() {
  group('RagStore ingestion & chunking', () {
    test('ingère et découpe un document avec provenance', () {
      final store = RagStore();
      final text = List.generate(
          20, (i) => 'Phrase numéro $i sur le projet Aura Flutter.').join(' ');
      final doc = store.ingest(
        id: 'doc1',
        title: 'Doc Aura',
        text: text,
        source: 'README.md',
        version: 2,
        chunkSize: 200,
        overlap: 40,
      );
      expect(doc.chunks.isNotEmpty, isTrue);
      expect(doc.chunks.first.source, 'README.md');
      expect(doc.chunks.first.version, 2);
      expect(store.documents.length, 1);
    });

    test('met à jour un document en incrémentant la version', () {
      final store = RagStore();
      store.ingest(id: 'd', title: 'D', text: 'Ancien contenu', source: 'a');
      final updated = store.update('d', text: 'Nouveau contenu', source: 'b');
      expect(updated, isNotNull);
      expect(updated!.version, 2);
      expect(updated.source, 'b');
      expect(updated.chunks.first.text.contains('Nouveau'), isTrue);
    });

    test('supprime un document et retire ses chunks de l\'index', () {
      final store = RagStore();
      store.ingest(id: 'd', title: 'D', text: 'contenu', source: 'a');
      expect(store.delete('d'), isTrue);
      expect(store.documents, isEmpty);
      expect(store.search('contenu'), isEmpty);
      expect(store.delete('d'), isFalse);
    });
  });

  group('RagStore recherche hybride', () {
    test('retourne le bon chunk avec citation', () {
      final store = RagStore();
      store.ingest(
        id: 'doc',
        title: 'Guide',
        text: 'Aura utilise un cœur Rust exposé via FFI. '
            'Le sandbox exécute du code isolé. '
            'La recherche RAG combine vecteurs et mots-clés.',
        source: 'GUIDE.md',
      );
      final hits = store.search('sandbox code isolé', topK: 3);
      expect(hits.isNotEmpty, isTrue);
      final top = hits.first;
      expect(top.chunk.source, 'GUIDE.md');
      expect(top.toJson()['citation'], contains('GUIDE.md'));
      expect(top.score, greaterThan(0));
    });

    test('sérialisation aller-retour conserve l\'index', () {
      final store = RagStore();
      store.ingest(id: 'd', title: 'D', text: 'contenu important', source: 's');
      final restored = RagStore.fromJson(store.toJson());
      expect(restored.documents.length, 1);
      expect(restored.search('important').isNotEmpty, isTrue);
    });
  });

  group('Embedding', () {
    test('déterministe et normalisé', () {
      const emb = HashEmbeddingProvider(dimension: 64);
      final a = emb.embed('aura flutter rust');
      final b = emb.embed('aura flutter rust');
      expect(a, b);
      final norm = a.map((v) => v * v).reduce((x, y) => x + y);
      expect(norm, closeTo(1.0, 1e-6));
    });

    test('cosinus plus élevé pour textes proches', () {
      const emb = HashEmbeddingProvider(dimension: 128);
      final base = emb.embed('le chat noir dort');
      final close = emb.embed('le chat noir dort sur le canapé');
      final far = emb.embed('quantum physics equations');
      expect(cosineSimilarity(base, close),
          greaterThan(cosineSimilarity(base, far)));
    });
  });

  group('UserMemory', () {
    test('ajout, modification, suppression', () {
      final mem = UserMemoryStore();
      mem.add('Je préfère le français');
      expect(mem.items.length, 1);
      final id = mem.items.first.id;
      mem.update(id, 'Je préfère le français et le Rust');
      expect(mem.items.first.text, contains('Rust'));
      expect(mem.remove(id), isTrue);
      expect(mem.items, isEmpty);
    });

    test('désactivable : prompt vide', () {
      final mem = UserMemoryStore();
      mem.add('fait durable');
      expect(mem.buildPromptBlock(), isNotEmpty);
      mem.enabled = false;
      expect(mem.buildPromptBlock(), isEmpty);
    });

    test('sérialisation aller-retour', () {
      final mem = UserMemoryStore();
      mem.add('a');
      mem.add('b');
      final restored = UserMemoryStore.fromJson(mem.toJson());
      expect(restored.items.length, 2);
      expect(restored.enabled, isTrue);
    });
  });
}