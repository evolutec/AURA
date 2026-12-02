import 'dart:io';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import 'rag_document.dart';
import 'rag_store.dart';

/// Résultat d'ingestion d'un fichier : texte extrait + métadonnées.
class IngestResult {
  final String text;
  final String format;
  final int pages;
  final String? error;

  const IngestResult({
    required this.text,
    required this.format,
    this.pages = 0,
    this.error,
  });

  bool get ok => error == null && text.trim().isNotEmpty;
}

/// Ingestion contrôlée multi-formats (texte, PDF, Markdown, JSON, CSV, HTML).
///
/// Le texte extrait est ensuite passé à [RagStore.ingest] pour être chunké et
/// indexé avec provenance et version.
class RagIngester {
  /// Formats texte pris en charge nativement (UTF-8).
  static const textFormats = {
    'txt': 'text',
    'md': 'markdown',
    'markdown': 'markdown',
    'json': 'json',
    'csv': 'csv',
    'log': 'log',
    'html': 'html',
    'htm': 'html',
    'xml': 'xml',
    'yaml': 'yaml',
    'yml': 'yaml',
    'dart': 'code',
    'js': 'code',
    'ts': 'code',
    'py': 'code',
    'rs': 'code',
    'java': 'code',
    'c': 'code',
    'cpp': 'code',
    'h': 'code',
  };

  /// Extrait le texte d'un fichier selon son extension.
  static Future<IngestResult> extractFile(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      return const IngestResult(text: '', format: 'unknown', error: 'Fichier introuvable');
    }
    final ext = _extension(path);
    switch (ext) {
      case 'pdf':
        return _extractPdf(file);
      default:
        if (textFormats.containsKey(ext)) {
          return _extractText(file, textFormats[ext]!);
        }
        // Fallback : tenter une lecture texte (certains formats sans extension).
        return _extractText(file, 'text');
    }
  }

  static Future<IngestResult> _extractText(File file, String format) async {
    try {
      final content = await file.readAsString();
      return IngestResult(text: content, format: format);
    } catch (e) {
      return IngestResult(text: '', format: format, error: 'Lecture échouée: $e');
    }
  }

  static Future<IngestResult> _extractPdf(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final document = PdfDocument(inputBytes: bytes);
      final extractor = PdfTextExtractor(document);
      final pages = document.pages.count;
      final buffer = StringBuffer();
      for (var i = 0; i < pages; i++) {
        final pageText = extractor.extractText(startPageIndex: i);
        if (pageText.trim().isNotEmpty) {
          buffer.writeln(pageText);
        }
      }
      document.dispose();
      final text = buffer.toString().trim();
      if (text.isEmpty) {
        return const IngestResult(
          text: '',
          format: 'pdf',
          error: 'Aucun texte extractible (PDF scanné/image ?)',
        );
      }
      return IngestResult(text: text, format: 'pdf', pages: pages);
    } catch (e) {
      return IngestResult(text: '', format: 'pdf', error: 'Extraction PDF échouée: $e');
    }
  }

  /// Ingère un fichier dans le store RAG.
  ///
  /// Retourne le document créé, ou `null` en cas d'échec d'extraction.
  static Future<RagDocument?> ingestIntoStore(
    RagStore store, {
    required String path,
    String? title,
    String? source,
    int? version,
    int chunkSize = 800,
    int overlap = 100,
  }) async {
    final result = await extractFile(path);
    if (!result.ok) return null;
    final id = 'file_${DateTime.now().microsecondsSinceEpoch}';
    return store.ingest(
      id: id,
      title: title ?? _basename(path),
      text: result.text,
      source: source ?? path,
      version: version ?? 1,
      chunkSize: chunkSize,
      overlap: overlap,
    );
  }

  static String _extension(String path) {
    final name = path.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  static String _basename(String path) {
    final name = path.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  /// Liste les formats pris en charge (pour l'UI).
  static List<String> supportedExtensions() {
    final all = <String>{'pdf', ...textFormats.keys};
    return all.toList()..sort();
  }
}