import 'dart:convert';

/// Simplified voice settings for the unified full-duplex architecture.
/// LFM3-Omni-2B gère nativement ASR + LLM + TTS ; les modèles locaux/cloud
/// sont des spécialistes délégués.
class VoiceSettings {
  const VoiceSettings({
    // Reasoning model (orchestrateur LFM3-Omni)
    this.provider = 'local',
    this.model = '',
    this.cloudProviderId = '',

    // ASR (LFM3-Omni natif)
    this.whisperModel = 'small',
    this.recognitionLanguage = 'fr',
    this.asrEngine = 'auto',

    // TTS (LFM3-Omni natif)
    this.ttsVoice = 'female',
    this.ttsLanguage = 'fr',
    this.ttsSpeed = 1.0,
    this.ttsEngine = 'auto',

    // VAD & Barge-in
    this.vadSensitivity = 0.5,
    this.bargeInEnabled = true,
    this.echoCancellation = true,

    // Runtime audio
    this.whisperDevice = 'cuda',
    this.whisperComputeType = 'float16',
  });

  final String provider;           // 'local' or 'cloud'
  final String model;              // Model ID for reasoning
  final String cloudProviderId;    // Cloud provider ID if provider == 'cloud'

  final String whisperModel;       // ASR model size
  final String recognitionLanguage; // Language code for ASR
  final String asrEngine;           // 'auto' | 'whisper' | 'lfm3'

  final String ttsVoice;           // TTS voice
  final String ttsLanguage;        // Language code for TTS
  final double ttsSpeed;           // TTS speed multiplier
  final String ttsEngine;          // 'auto' | 'kokoro' | 'lfm3'

  final double vadSensitivity;     // VAD threshold (0.2-0.9)
  final bool bargeInEnabled;       // Allow interruption during TTS
  final bool echoCancellation;     // AEC (recommandé sans casque)

  final String whisperDevice;      // 'cuda' or 'cpu'
  final String whisperComputeType; // 'float16', 'int8', 'float32'

  VoiceSettings copyWith({
    String? provider,
    String? model,
    String? cloudProviderId,
    String? whisperModel,
    String? recognitionLanguage,
    String? asrEngine,
    String? ttsVoice,
    String? ttsLanguage,
    double? ttsSpeed,
    String? ttsEngine,
    double? vadSensitivity,
    bool? bargeInEnabled,
    bool? echoCancellation,
    String? whisperDevice,
    String? whisperComputeType,
  }) {
    return VoiceSettings(
      provider: provider ?? this.provider,
      model: model ?? this.model,
      cloudProviderId: cloudProviderId ?? this.cloudProviderId,
      whisperModel: whisperModel ?? this.whisperModel,
      recognitionLanguage: recognitionLanguage ?? this.recognitionLanguage,
      asrEngine: asrEngine ?? this.asrEngine,
      ttsVoice: ttsVoice ?? this.ttsVoice,
      ttsLanguage: ttsLanguage ?? this.ttsLanguage,
      ttsSpeed: ttsSpeed ?? this.ttsSpeed,
      ttsEngine: ttsEngine ?? this.ttsEngine,
      vadSensitivity: vadSensitivity ?? this.vadSensitivity,
      bargeInEnabled: bargeInEnabled ?? this.bargeInEnabled,
      echoCancellation: echoCancellation ?? this.echoCancellation,
      whisperDevice: whisperDevice ?? this.whisperDevice,
      whisperComputeType: whisperComputeType ?? this.whisperComputeType,
    );
  }

  Map<String, dynamic> toJson() => {
    'provider': provider,
    'model': model,
    'cloudProviderId': cloudProviderId,
    'whisperModel': whisperModel,
    'recognitionLanguage': recognitionLanguage,
    'asrEngine': asrEngine,
    'ttsVoice': ttsVoice,
    'ttsLanguage': ttsLanguage,
    'ttsSpeed': ttsSpeed,
    'ttsEngine': ttsEngine,
    'vadSensitivity': vadSensitivity,
    'bargeInEnabled': bargeInEnabled,
    'echoCancellation': echoCancellation,
    'whisperDevice': whisperDevice,
    'whisperComputeType': whisperComputeType,
  };

  static VoiceSettings fromJson(Map<String, dynamic> json) {
    final whisperModel = json['whisperModel'] as String? ?? 'small';
    final recognitionLanguage = json['recognitionLanguage'] as String? ?? 'fr';
    final asrEngine = json['asrEngine'] as String? ?? 'auto';
    final ttsLanguage = json['ttsLanguage'] as String? ?? 'fr';
    final ttsEngine = json['ttsEngine'] as String? ?? 'auto';
    final whisperDevice = json['whisperDevice'] as String? ?? 'cuda';
    final whisperComputeType = json['whisperComputeType'] as String? ?? 'float16';
    final provider = json['provider'] as String? ?? 'local';

    return VoiceSettings(
      provider: ['local', 'cloud'].contains(provider) ? provider : 'local',
      model: json['model'] as String? ?? '',
      cloudProviderId: json['cloudProviderId'] as String? ?? '',
      whisperModel: kWhisperModels.any((m) => m.id == whisperModel) ? whisperModel : kWhisperModels.first.id,
      recognitionLanguage: kRecognitionLanguages.any((l) => l.code == recognitionLanguage) ? recognitionLanguage : kRecognitionLanguages.first.code,
      asrEngine: ['auto', 'whisper', 'lfm3'].contains(asrEngine) ? asrEngine : 'auto',
      ttsVoice: (json['ttsVoice'] as String? ?? 'female').trim().isEmpty
          ? 'female'
          : (json['ttsVoice'] as String).trim(),
      ttsLanguage: ['fr', 'en', 'es', 'de', 'ja', 'zh'].contains(ttsLanguage) ? ttsLanguage : 'fr',
      ttsSpeed: ((json['ttsSpeed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0),
      ttsEngine: ['auto', 'kokoro', 'lfm3'].contains(ttsEngine) ? ttsEngine : 'auto',
      vadSensitivity: ((json['vadSensitivity'] as num?)?.toDouble() ?? 0.5).clamp(0.2, 0.9),
      bargeInEnabled: json['bargeInEnabled'] as bool? ?? true,
      echoCancellation: json['echoCancellation'] as bool? ?? true,
      whisperDevice: ['cuda', 'cpu'].contains(whisperDevice) ? whisperDevice : 'cuda',
      whisperComputeType: ['float16', 'int8', 'float32'].contains(whisperComputeType) ? whisperComputeType : 'float16',
    );
  }

  static VoiceSettings decode(String value) =>
      fromJson(jsonDecode(value) as Map<String, dynamic>);

  /// Validate that reasoning model is configured
  bool isReasoningConfigured(List<String> localModels, List<dynamic> cloudProviders) {
    if (model.isEmpty) return false;
    if (provider == 'cloud') {
      return cloudProviders.any((p) =>
          p['enabled'] == true &&
          p['id'] == cloudProviderId &&
          (p['models'] as List).contains(model));
    }
    return localModels.contains(model);
  }
}

/// Available Whisper models (ASR)
const List<WhisperModelInfo> kWhisperModels = [
  WhisperModelInfo('tiny', 'Tiny', '~39 MB', 'Fastest, least accurate'),
  WhisperModelInfo('base', 'Base', '~74 MB', 'Fast, good for English'),
  WhisperModelInfo('small', 'Small', '~244 MB', 'Balanced speed/accuracy'),
  WhisperModelInfo('medium', 'Medium', '~769 MB', 'High accuracy'),
  WhisperModelInfo('large-v3', 'Large v3', '~1550 MB', 'Best accuracy'),
  WhisperModelInfo('large-v3-turbo', 'Large v3 Turbo', '~809 MB', 'Fast & accurate'),
];

class WhisperModelInfo {
  const WhisperModelInfo(this.id, this.name, this.size, this.description);
  final String id;
  final String name;
  final String size;
  final String description;
}

/// Supported recognition languages (ASR)
const List<LanguageInfo> kRecognitionLanguages = [
  LanguageInfo('fr', '🇫🇷 Français'),
  LanguageInfo('en', '🇬🇧 English'),
  LanguageInfo('es', '🇪🇸 Español'),
  LanguageInfo('de', '🇩🇪 Deutsch'),
  LanguageInfo('it', '🇮🇹 Italiano'),
  LanguageInfo('pt', '🇵🇹 Português'),
  LanguageInfo('ja', '🇯🇵 日本語'),
  LanguageInfo('ko', '🇰🇷 한국어'),
  LanguageInfo('zh', '🇨🇳 中文'),
  LanguageInfo('ru', '🇷🇺 Русский'),
  LanguageInfo('ar', '🇸🇦 العربية'),
  LanguageInfo('hi', '🇮🇳 हिन्दी'),
];

class LanguageInfo {
  const LanguageInfo(this.code, this.name);
  final String code;
  final String name;
}

/// Voix Kokoro disponibles (par langue). Utilisées quand le moteur TTS est
/// `kokoro`. Le code est passé tel quel au binaire `kokoro-tts` (`--voice`).
const List<KokoroVoiceInfo> kKokoroVoices = [
  KokoroVoiceInfo('ff_siwis', 'Siwis (féminine)', 'fr'),
  KokoroVoiceInfo('af_heart', 'Heart (féminine)', 'en'),
  KokoroVoiceInfo('af_bella', 'Bella (féminine)', 'en'),
  KokoroVoiceInfo('af_sarah', 'Sarah (féminine)', 'en'),
  KokoroVoiceInfo('af_nicole', 'Nicole (féminine)', 'en'),
  KokoroVoiceInfo('af_sky', 'Sky (féminine)', 'en'),
  KokoroVoiceInfo('af_alloy', 'Alloy (neutre)', 'en'),
  KokoroVoiceInfo('af_jessica', 'Jessica (féminine)', 'en'),
  KokoroVoiceInfo('af_river', 'River (neutre)', 'en'),
  KokoroVoiceInfo('am_michael', 'Michael (masculin)', 'en'),
  KokoroVoiceInfo('am_fenrir', 'Fenrir (masculin)', 'en'),
  KokoroVoiceInfo('bf_emma', 'Emma (féminine)', 'en'),
  KokoroVoiceInfo('bf_isabella', 'Isabella (féminine)', 'en'),
  KokoroVoiceInfo('ef_dora', 'Dora (féminine)', 'es'),
  KokoroVoiceInfo('em_alex', 'Alex (masculin)', 'es'),
  KokoroVoiceInfo('em_santa', 'Santa (masculin)', 'es'),
  KokoroVoiceInfo('if_sara', 'Sara (féminine)', 'it'),
  KokoroVoiceInfo('im_nicola', 'Nicola (masculin)', 'it'),
  KokoroVoiceInfo('jf_alpha', 'Alpha (féminine)', 'ja'),
  KokoroVoiceInfo('jf_gongitsune', 'Gongitsune (féminine)', 'ja'),
  KokoroVoiceInfo('jf_nezumi', 'Nezumi (féminine)', 'ja'),
  KokoroVoiceInfo('jm_kumo', 'Kumo (masculin)', 'ja'),
  KokoroVoiceInfo('zf_xiaoxiao', 'Xiaoxiao (féminine)', 'zh'),
  KokoroVoiceInfo('zf_xiaoyi', 'Xiaoyi (féminine)', 'zh'),
  KokoroVoiceInfo('zm_yunxi', 'Yunxi (masculin)', 'zh'),
  KokoroVoiceInfo('zm_yunyang', 'Yunyang (masculin)', 'zh'),
];

class KokoroVoiceInfo {
  const KokoroVoiceInfo(this.code, this.name, this.language);
  final String code;
  final String name;
  final String language;
}