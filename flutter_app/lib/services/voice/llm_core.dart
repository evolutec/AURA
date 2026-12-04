import 'agent_manager.dart' show LlmSignal;

class LlmOptions {
  const LlmOptions({this.model, this.temperature});

  final String? model;
  final double? temperature;
}

abstract class Llm {
  Future<String> generate(
    List<Map<String, String>> messages, {
    List<String> tools = const [],
    LlmOptions options = const LlmOptions(),
    LlmSignal? signal,
  });
}

typedef LlmGenerator = Future<String> Function(
  List<Map<String, String>> messages, {
  List<String> tools,
  LlmOptions options,
  LlmSignal? signal,
});

/// Adaptateur `LLM.generate` autour d'un générateur injectable (FFI, cloud...).
class FunctionLlm implements Llm {
  FunctionLlm(this._gen);

  final LlmGenerator _gen;

  @override
  Future<String> generate(
    List<Map<String, String>> messages, {
    List<String> tools = const [],
    LlmOptions options = const LlmOptions(),
    LlmSignal? signal,
  }) =>
      _gen(messages, tools: tools, options: options, signal: signal);
}