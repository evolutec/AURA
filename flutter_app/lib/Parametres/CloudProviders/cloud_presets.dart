import 'cloud_provider.dart';

/// Fournisseur cloud préconfiguré : base URL et modèles par défaut.
///
/// L'utilisateur n'a qu'à renseigner sa clé API. Inspiré des presets de
/// RikkaHub (OpenAI, Anthropic, xAI, MiMo, MiniMax, OpenRouter).
class CloudPreset {
  final String id;
  final String name;
  final String baseUrl;
  final List<String> models;
  final String hint;
  final String icon;

  const CloudPreset({
    required this.id,
    required this.name,
    required this.baseUrl,
    this.models = const [],
    this.hint = '',
    this.icon = 'cloud',
  });

  /// Construit un [CloudProvider] à partir du preset et d'une clé API.
  CloudProvider toProvider(String apiKey, {bool enabled = true}) =>
      CloudProvider(
        id: 'preset_${id}_${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        baseUrl: baseUrl,
        apiKey: apiKey.trim(),
        authType: CloudAuthType.apiKey,
        models: models,
        enabled: enabled,
        builtIn: true,
      );

  /// Retrouve le preset correspondant à un fournisseur (par base URL + nom).
  static CloudPreset? fromProvider(CloudProvider p) {
    for (final preset in presets) {
      if (preset.baseUrl == p.baseUrl && preset.name == p.name) return preset;
    }
    return null;
  }

  static const List<CloudPreset> presets = [
    CloudPreset(
      id: 'openai',
      name: 'ChatGPT',
      baseUrl: 'https://api.openai.com/v1',
      models: ['gpt-4o', 'gpt-4o-mini', 'gpt-4.1', 'gpt-4.1-mini'],
      hint: 'OpenAI · sk-…',
      icon: 'chat',
    ),
    CloudPreset(
      id: 'anthropic',
      name: 'Claude',
      baseUrl: 'https://api.anthropic.com/v1',
      models: [
        'claude-3-5-sonnet-latest',
        'claude-3-5-haiku-latest',
      ],
      hint: 'Anthropic · sk-ant-… (endpoint OpenAI-compatible requis)',
      icon: 'star',
    ),
    CloudPreset(
      id: 'openrouter',
      name: 'OpenRouter',
      baseUrl: 'https://openrouter.ai/api/v1',
      models: [
        'openai/gpt-4o',
        'anthropic/claude-3.5-sonnet',
        'google/gemini-2.0-flash-001',
      ],
      hint: 'OpenRouter · sk-or-…',
      icon: 'router',
    ),
    CloudPreset(
      id: 'mimo',
      name: 'MiMo',
      baseUrl: 'https://api.mimo.ai/v1',
      models: ['mimo-7b'],
      hint: 'Xiaomi MiMo',
      icon: 'memory',
    ),
    CloudPreset(
      id: 'minimax',
      name: 'MiniMax',
      baseUrl: 'https://api.minimax.chat/v1',
      models: ['MiniMax-Text-01', 'abab6.5s-chat'],
      hint: 'MiniMax',
      icon: 'bolt',
    ),
    CloudPreset(
      id: 'grok',
      name: 'Grok',
      baseUrl: 'https://api.x.ai/v1',
      models: ['grok-2-latest', 'grok-3'],
      hint: 'xAI · xai-…',
      icon: 'bolt',
    ),
  ];
}