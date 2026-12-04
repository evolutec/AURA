import 'dart:convert';

enum ModelKind { local, cloud }

class ModelInfo {
  const ModelInfo({
    required this.id,
    required this.name,
    this.kind = ModelKind.local,
    this.endpoint,
    this.capabilities = const [],
    this.loaded = false,
  });

  final String id;
  final String name;
  final ModelKind kind;
  final String? endpoint;
  final List<String> capabilities;
  final bool loaded;

  ModelInfo copyWith({bool? loaded, String? endpoint, List<String>? capabilities}) =>
      ModelInfo(
        id: id,
        name: name,
        kind: kind,
        endpoint: endpoint ?? this.endpoint,
        capabilities: capabilities ?? this.capabilities,
        loaded: loaded ?? this.loaded,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'endpoint': endpoint,
        'capabilities': capabilities,
        'loaded': loaded,
      };

  factory ModelInfo.fromJson(Map<String, dynamic> j) => ModelInfo(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? j['id']?.toString() ?? '',
        kind: j['kind'] == 'cloud' ? ModelKind.cloud : ModelKind.local,
        endpoint: j['endpoint']?.toString(),
        capabilities: (j['capabilities'] as List?)?.map((e) => e.toString()).toList() ??
            const [],
        loaded: j['loaded'] as bool? ?? false,
      );
}

/// Limites et politique du Core (concurrence, délai, annulation).
class CoreConfig {
  const CoreConfig({
    this.concurrency = 4,
    this.timeoutMs = 120000,
    this.cancelPolicy = 'interrupt',
  });

  final int concurrency;
  final int timeoutMs;
  final String cancelPolicy;

  CoreConfig copyWith({int? concurrency, int? timeoutMs, String? cancelPolicy}) =>
      CoreConfig(
        concurrency: concurrency ?? this.concurrency,
        timeoutMs: timeoutMs ?? this.timeoutMs,
        cancelPolicy: cancelPolicy ?? this.cancelPolicy,
      );

  Map<String, dynamic> toJson() => {
        'concurrency': concurrency,
        'timeoutMs': timeoutMs,
        'cancelPolicy': cancelPolicy,
      };

  factory CoreConfig.fromJson(Map<String, dynamic> j) => CoreConfig(
        concurrency: (j['concurrency'] as num?)?.toInt() ?? 4,
        timeoutMs: (j['timeoutMs'] as num?)?.toInt() ?? 120000,
        cancelPolicy: j['cancelPolicy']?.toString() ?? 'interrupt',
      );

  String encode() => jsonEncode(toJson());
}

/// Registre des modèles disponibles (locaux + distants) pour le Core.
class ModelRegistry {
  ModelRegistry({List<ModelInfo> models = const []}) {
    for (final m in models) {
      register(m);
    }
  }

  final Map<String, ModelInfo> _models = {};

  void register(ModelInfo m) => _models[m.id] = m;

  void unregister(String id) => _models.remove(id);

  ModelInfo? get(String id) => _models[id];

  List<ModelInfo> listModels() => _models.values.toList(growable: false);

  List<ModelInfo> localModels() =>
      _models.values.where((m) => m.kind == ModelKind.local).toList();

  List<ModelInfo> cloudModels() =>
      _models.values.where((m) => m.kind == ModelKind.cloud).toList();

  void setLoaded(String id, bool loaded) {
    final m = _models[id];
    if (m != null) _models[id] = m.copyWith(loaded: loaded);
  }

  List<String> listModelIds() => _models.keys.toList(growable: false);
}