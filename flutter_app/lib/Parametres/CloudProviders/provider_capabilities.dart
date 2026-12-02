/// Capacités déclarées d'un fournisseur (local ou cloud).
///
/// Indépendant du modèle : décrit ce que l'adaptateur sait faire. Le runtime
/// s'appuie sur ces capacités pour choisir le mode de génération (streaming,
/// outils natifs, vision) et refuser proprement ce qui n'est pas supporté.
class ProviderCapabilities {
  final bool streaming;
  final bool vision;
  final bool nativeTools;
  final bool cancellation;
  final int maxContext;
  final String notes;

  const ProviderCapabilities({
    this.streaming = true,
    this.vision = false,
    this.nativeTools = false,
    this.cancellation = true,
    this.maxContext = 4096,
    this.notes = '',
  });

  ProviderCapabilities copyWith({
    bool? streaming,
    bool? vision,
    bool? nativeTools,
    bool? cancellation,
    int? maxContext,
    String? notes,
  }) {
    return ProviderCapabilities(
      streaming: streaming ?? this.streaming,
      vision: vision ?? this.vision,
      nativeTools: nativeTools ?? this.nativeTools,
      cancellation: cancellation ?? this.cancellation,
      maxContext: maxContext ?? this.maxContext,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'streaming': streaming,
        'vision': vision,
        'nativeTools': nativeTools,
        'cancellation': cancellation,
        'maxContext': maxContext,
        'notes': notes,
      };

  factory ProviderCapabilities.fromJson(Map<String, dynamic> j) =>
      ProviderCapabilities(
        streaming: j['streaming'] as bool? ?? true,
        vision: j['vision'] as bool? ?? false,
        nativeTools: j['nativeTools'] as bool? ?? false,
        cancellation: j['cancellation'] as bool? ?? true,
        maxContext: (j['maxContext'] as num?)?.toInt() ?? 4096,
        notes: j['notes']?.toString() ?? '',
      );

  /// Capacités par défaut d'un fournisseur cloud OpenAI-compatible.
  static const cloud = ProviderCapabilities(
    streaming: true,
    vision: true,
    nativeTools: true,
    cancellation: true,
    maxContext: 128000,
    notes: 'Cloud OpenAI-compatible (streaming, vision, function calling).',
  );

  /// Capacités par défaut d'un serveur local llama-server.
  static const local = ProviderCapabilities(
    streaming: true,
    vision: false,
    nativeTools: false,
    cancellation: true,
    maxContext: 8192,
    notes: 'Local llama-server (streaming, pas de function calling natif).',
  );
}