import 'dart:async';

import 'agent_manager.dart' show LlmSignal;
import 'llm_core.dart';
import 'model_registry.dart';

/// Enveloppe le Core LLM choisi : injection du modèle, délai max, annulation.
class CoreLlm {
  CoreLlm({
    required this.delegate,
    this.registry,
    this.config = const CoreConfig(),
  });

  final Llm delegate;
  final ModelRegistry? registry;
  CoreConfig config;
  String? activeCoreId;
  LlmSignal? _signal;

  void selectCore(String? id) {
    activeCoreId = id;
    if (id != null) registry?.setLoaded(id, true);
  }

  Future<String> generate(
    List<Map<String, String>> messages, {
    List<String> tools = const [],
    LlmOptions options = const LlmOptions(),
    LlmSignal? signal,
  }) async {
    final s = signal ?? LlmSignal();
    _signal = s;
    final opts = (options.model == null && activeCoreId != null)
        ? LlmOptions(model: activeCoreId, temperature: options.temperature)
        : options;
    try {
      return await delegate
          .generate(messages, tools: tools, options: opts, signal: s)
          .timeout(Duration(milliseconds: config.timeoutMs));
    } on TimeoutException {
      s.cancel();
      throw StateError('Core LLM timeout (${config.timeoutMs}ms)');
    } finally {
      if (identical(_signal, s)) _signal = null;
    }
  }

  void cancel() => _signal?.cancel();
}