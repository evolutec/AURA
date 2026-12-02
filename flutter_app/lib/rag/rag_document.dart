import 'dart:convert';

/// Un chunk (segment) d'un document, avec provenance et version.
class RagChunk {
  final String id;
  final String docId;
  final String text;
  final int index;
  final String source;
  final int version;
  final Map<String, dynamic> metadata;

  const RagChunk({
    required this.id,
    required this.docId,
    required this.text,
    required this.index,
    required this.source,
    this.version = 1,
    this.metadata = const {},
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'docId': docId,
        'text': text,
        'index': index,
        'source': source,
        'version': version,
        'metadata': metadata,
      };

  factory RagChunk.fromJson(Map<String, dynamic> j) => RagChunk(
        id: j['id']?.toString() ?? '',
        docId: j['docId']?.toString() ?? '',
        text: j['text']?.toString() ?? '',
        index: (j['index'] as num?)?.toInt() ?? 0,
        source: j['source']?.toString() ?? '',
        version: (j['version'] as num?)?.toInt() ?? 1,
        metadata: (j['metadata'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
}

/// Un document ingéré dans le RAG.
class RagDocument {
  final String id;
  final String title;
  final String source;
  final int version;
  final int chunkSize;
  final int overlap;
  final List<RagChunk> chunks;

  const RagDocument({
    required this.id,
    required this.title,
    required this.source,
    this.version = 1,
    this.chunkSize = 800,
    this.overlap = 100,
    this.chunks = const [],
  });

  RagDocument copyWith({
    String? id,
    String? title,
    String? source,
    int? version,
    int? chunkSize,
    int? overlap,
    List<RagChunk>? chunks,
  }) {
    return RagDocument(
      id: id ?? this.id,
      title: title ?? this.title,
      source: source ?? this.source,
      version: version ?? this.version,
      chunkSize: chunkSize ?? this.chunkSize,
      overlap: overlap ?? this.overlap,
      chunks: chunks ?? this.chunks,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'source': source,
        'version': version,
        'chunkSize': chunkSize,
        'overlap': overlap,
        'chunks': chunks.map((c) => c.toJson()).toList(),
      };

  factory RagDocument.fromJson(Map<String, dynamic> j) => RagDocument(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        source: j['source']?.toString() ?? '',
        version: (j['version'] as num?)?.toInt() ?? 1,
        chunkSize: (j['chunkSize'] as num?)?.toInt() ?? 800,
        overlap: (j['overlap'] as num?)?.toInt() ?? 100,
        chunks: (j['chunks'] as List?)
                ?.whereType<Map>()
                .map((c) => RagChunk.fromJson(c.cast<String, dynamic>()))
                .toList() ??
            const [],
      );

  String toJsonString() => jsonEncode(toJson());

  factory RagDocument.fromJsonString(String s) =>
      RagDocument.fromJson(jsonDecode(s) as Map<String, dynamic>);
}