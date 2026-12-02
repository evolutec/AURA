import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../Parametres/CloudProviders/cloud_provider.dart';
import '../Parametres/CloudProviders/provider_capabilities.dart';
import '../llama_server.dart';
import '../logger.dart';

/// Résultat de génération en streaming, commun aux fournisseurs.
///
/// `toolCalls` contient les appels d'outils natifs (function calling) renvoyés
/// par le fournisseur, le cas échéant.
typedef ChatStreamResult = ({
  String text,
  int? completionTokens,
  int elapsedMs,
  List<Map<String, dynamic>>? toolCalls,
});

/// Abstraction d'un fournisseur de chat (local llama-server ou cloud).
///
/// Le runtime agent ne dépend que de cette interface : il peut piloter
/// indifféremment un serveur local ou un fournisseur cloud OpenAI-compatible,
/// avec les mêmes capacités (streaming, annulation, vision, outils natifs).
abstract class ChatBackend {
  /// Capacités déclarées du fournisseur (streaming, vision, outils natifs...).
  ProviderCapabilities get capabilities;

  Future<String> generate(
    String prompt, {
    int maxTokens,
    bool reasoning,
    String systemPrompt,
    List<Map<String, String>>? history,
  });

  Future<ChatStreamResult> generateStream(
    String prompt, {
    int maxTokens,
    bool reasoning,
    String systemPrompt,
    List<Map<String, String>>? history,
    List<String>? images,
    void Function(String delta)? onDelta,
  });

  /// Génération en streaming à partir d'une liste de messages complète
  /// (rôles `system`/`user`/`assistant`/`tool`) et d'outils natifs.
  ///
  /// Utilisé par la boucle agent quand [capabilities].nativeTools est vrai.
  Future<ChatStreamResult> generateStreamMessages(
    List<Map<String, dynamic>> messages, {
    int maxTokens,
    double temperature,
    List<Map<String, dynamic>>? tools,
    void Function(String delta)? onDelta,
  });

  void cancel();
}

/// Adaptateur local (llama-server).
class LlamaBackend implements ChatBackend {
  final LlamaServerProcess server;
  LlamaBackend(this.server);

  @override
  ProviderCapabilities get capabilities => ProviderCapabilities.local;

  @override
  Future<String> generate(
    String prompt, {
    int maxTokens = 128,
    bool reasoning = false,
    String systemPrompt = '',
    List<Map<String, String>>? history,
  }) =>
      server.generate(
        prompt,
        maxTokens: maxTokens,
        reasoning: reasoning,
        systemPrompt: systemPrompt,
        history: history,
      );

  @override
  Future<ChatStreamResult> generateStream(
    String prompt, {
    int maxTokens = 128,
    bool reasoning = false,
    String systemPrompt = '',
    List<Map<String, String>>? history,
    List<String>? images,
    void Function(String delta)? onDelta,
  }) async {
    final r = await server.generateStream(
      prompt,
      maxTokens: maxTokens,
      reasoning: reasoning,
      systemPrompt: systemPrompt,
      history: history,
      images: images,
      onDelta: onDelta,
    );
    return (
      text: r.text,
      completionTokens: r.completionTokens,
      elapsedMs: r.elapsedMs,
      toolCalls: null,
    );
  }

  @override
  Future<ChatStreamResult> generateStreamMessages(
    List<Map<String, dynamic>> messages, {
    int maxTokens = 512,
    double temperature = 0.7,
    List<Map<String, dynamic>>? tools,
    void Function(String delta)? onDelta,
  }) {
    throw UnsupportedError(
        'Outils natifs non supportés par le fournisseur local (llama-server).');
  }

  @override
  void cancel() => server.cancelGeneration();
}

/// Adaptateur cloud (OpenAI-compatible : /v1/chat/completions).
class CloudBackend implements ChatBackend {
  final CloudProvider provider;
  final String model;
  HttpClient? _active;

  CloudBackend(this.provider, this.model);

  @override
  ProviderCapabilities get capabilities => ProviderCapabilities.cloud;

  String get _base {
    var b = provider.baseUrl.trim();
    if (b.isEmpty) b = 'https://api.openai.com/v1';
    if (!b.endsWith('/v1') && !b.endsWith('/v1/')) b = '$b/v1';
    return b.replaceAll(RegExp(r'/+$'), '');
  }

  Map<String, String> _headers() {
    final h = <String, String>{'Content-Type': 'application/json'};
    if (provider.apiKey.isNotEmpty) {
      h['Authorization'] = 'Bearer ${provider.apiKey}';
    }
    for (final c in provider.customHeaders) {
      if (c.name.isNotEmpty) h[c.name] = c.value;
    }
    return h;
  }

  List<Map<String, dynamic>> _messages(
    String prompt,
    String systemPrompt,
    List<Map<String, String>>? history,
    List<String>? images,
  ) {
    final msgs = <Map<String, dynamic>>[
      if (systemPrompt.trim().isNotEmpty)
        {'role': 'system', 'content': systemPrompt.trim()},
      if (history != null) ...history,
    ];
    if (images != null && images.isNotEmpty) {
      final parts = <Map<String, dynamic>>[
        {'type': 'text', 'text': prompt},
        for (final p in images)
          {'type': 'image_url', 'image_url': {'url': _imageDataUrl(p)}},
      ];
      msgs.add({'role': 'user', 'content': parts});
    } else {
      msgs.add({'role': 'user', 'content': prompt});
    }
    return msgs;
  }

  String _imageDataUrl(String path) {
    try {
      final bytes = File(path).readAsBytesSync();
      final ext = path.split('.').last.toLowerCase();
      final mime = switch (ext) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/png',
      };
      return 'data:$mime;base64,${base64Encode(bytes)}';
    } catch (_) {
      return '';
    }
  }

  @override
  Future<String> generate(
    String prompt, {
    int maxTokens = 128,
    bool reasoning = false,
    String systemPrompt = '',
    List<Map<String, String>>? history,
  }) async {
    final client = HttpClient();
    _active = client;
    try {
      final req = await client
          .postUrl(Uri.parse('$_base/chat/completions'))
          .timeout(const Duration(seconds: 15));
      _headers().forEach(req.headers.set);
      final body = <String, dynamic>{
        'model': model,
        'messages': _messages(prompt, systemPrompt, history, null),
        'max_tokens': maxTokens,
        'temperature': 0.7,
        'stream': false,
      };
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close().timeout(const Duration(minutes: 5));
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        return 'Error: HTTP ${res.statusCode} $text';
      }
      final decoded = jsonDecode(text) as Map<String, dynamic>;
      final choices = decoded['choices'];
      if (choices is List && choices.isNotEmpty && choices.first is Map) {
        final msg = (choices.first as Map)['message'];
        if (msg is Map) return msg['content']?.toString() ?? '';
      }
      return text;
    } catch (e) {
      return 'Error: $e';
    } finally {
      client.close();
      _active = null;
    }
  }

  @override
  Future<ChatStreamResult> generateStream(
    String prompt, {
    int maxTokens = 128,
    bool reasoning = false,
    String systemPrompt = '',
    List<Map<String, String>>? history,
    List<String>? images,
    void Function(String delta)? onDelta,
  }) {
    return generateStreamMessages(
      _messages(prompt, systemPrompt, history, images),
      maxTokens: maxTokens,
      onDelta: onDelta,
    );
  }

  @override
  Future<ChatStreamResult> generateStreamMessages(
    List<Map<String, dynamic>> messages, {
    int maxTokens = 512,
    double temperature = 0.7,
    List<Map<String, dynamic>>? tools,
    void Function(String delta)? onDelta,
  }) async {
    final sw = Stopwatch()..start();
    final client = HttpClient();
    _active = client;
    final buffer = StringBuffer();
    int? completionTokens;
    // Accumulateur d'appels d'outils natifs par index.
    final toolAcc = <int, Map<String, dynamic>>{};
    AppLogger.info(
        'CLOUD req model=$model url=$_base/chat/completions '
        'tools=${tools?.length ?? 0} msgs=${messages.length}');
    try {
      final req = await client
          .postUrl(Uri.parse('$_base/chat/completions'))
          .timeout(const Duration(seconds: 15));
      _headers().forEach(req.headers.set);
      final body = <String, dynamic>{
        'model': model,
        'messages': messages,
        'max_tokens': maxTokens,
        'temperature': temperature,
        'stream': true,
      };
      if (tools != null && tools.isNotEmpty) {
        body['tools'] = tools;
        body['tool_choice'] = 'auto';
      }
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close().timeout(const Duration(minutes: 5));
      if (res.statusCode != 200) {
        final err = await res.transform(utf8.decoder).join();
        AppLogger.error(
            'CLOUD HTTP ${res.statusCode} ${err.length > 800 ? err.substring(0, 800) : err}');
        return (
          text: 'Error: HTTP ${res.statusCode} $err',
          completionTokens: null,
          elapsedMs: sw.elapsedMilliseconds,
          toolCalls: null,
        );
      }
      final lines = res.transform(utf8.decoder).transform(const LineSplitter());
      await for (final line in lines) {
        if (!line.startsWith('data:')) continue;
        final data = line.substring(5).trim();
        if (data.isEmpty) continue;
        if (data == '[DONE]') break;
        try {
          final decoded = jsonDecode(data) as Map<String, dynamic>;
          final usage = decoded['usage'];
          if (usage is Map && usage['completion_tokens'] is int) {
            completionTokens = usage['completion_tokens'] as int;
          }
          final choices = decoded['choices'];
          if (choices is List && choices.isNotEmpty && choices.first is Map) {
            final delta = (choices.first as Map)['delta'];
            if (delta is Map) {
              if (delta['content'] != null) {
                final piece = delta['content'].toString();
                if (piece.isNotEmpty) {
                  buffer.write(piece);
                  onDelta?.call(piece);
                }
              }
              final tcs = delta['tool_calls'];
              if (tcs is List) {
                for (final tc in tcs) {
                  if (tc is! Map) continue;
                  final idx = (tc['index'] as int?) ?? 0;
                  final acc = toolAcc.putIfAbsent(
                      idx,
                      () => {
                            'id': tc['id']?.toString() ?? '',
                            'type': 'function',
                            'function': {
                              'name': '',
                              'arguments': '',
                            },
                          });
                  if (tc['id'] != null) acc['id'] = tc['id'].toString();
                  final fn = tc['function'];
                  if (fn is Map) {
                    final f = acc['function'] as Map<String, dynamic>;
                    if (fn['name'] != null) {
                      f['name'] = (f['name'] ?? '') + fn['name'].toString();
                    }
                    if (fn['arguments'] != null) {
                      f['arguments'] =
                          (f['arguments'] ?? '') + fn['arguments'].toString();
                    }
                  }
                }
              }
            }
          }
        } catch (_) {}
      }
      final toolCalls = toolAcc.isNotEmpty
          ? toolAcc.values
              .where((e) => (e['function'] as Map)['name'] != '')
              .toList()
          : null;
      AppLogger.info(
          'CLOUD done chars=${buffer.length} toolCalls=${toolCalls?.length ?? 0} '
          'tokens=$completionTokens elapsed=${sw.elapsedMilliseconds}ms');
      return (
        text: buffer.toString(),
        completionTokens: completionTokens,
        elapsedMs: sw.elapsedMilliseconds,
        toolCalls: toolCalls,
      );
    } catch (e) {
      AppLogger.error('CLOUD error: $e');
      return (
        text: buffer.isNotEmpty ? buffer.toString() : 'Error: $e',
        completionTokens: completionTokens,
        elapsedMs: sw.elapsedMilliseconds,
        toolCalls: null,
      );
    } finally {
      client.close();
      _active = null;
    }
  }

  @override
  void cancel() {
    try {
      _active?.close(force: true);
    } catch (_) {}
  }
}