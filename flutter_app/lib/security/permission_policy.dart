/// Niveau d'autorisation d'un outil, indépendant du prompt et du modèle.
enum PermissionLevel { allowed, confirm, forbidden }

/// Politique d'autorisation pour un outil donné.
class ToolPolicy {
  final String id;
  final PermissionLevel level;
  final bool networkAllowed;
  final List<String> fileScope;
  final bool confirmationRequired;
  final int maxDurationSeconds;
  final String description;

  const ToolPolicy({
    required this.id,
    required this.level,
    this.networkAllowed = false,
    this.fileScope = const [],
    this.confirmationRequired = false,
    this.maxDurationSeconds = 60,
    this.description = '',
  });

  ToolPolicy copyWith({
    String? id,
    PermissionLevel? level,
    bool? networkAllowed,
    List<String>? fileScope,
    bool? confirmationRequired,
    int? maxDurationSeconds,
    String? description,
  }) {
    return ToolPolicy(
      id: id ?? this.id,
      level: level ?? this.level,
      networkAllowed: networkAllowed ?? this.networkAllowed,
      fileScope: fileScope ?? this.fileScope,
      confirmationRequired: confirmationRequired ?? this.confirmationRequired,
      maxDurationSeconds: maxDurationSeconds ?? this.maxDurationSeconds,
      description: description ?? this.description,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'level': level.index,
        'networkAllowed': networkAllowed,
        'fileScope': fileScope,
        'confirmationRequired': confirmationRequired,
        'maxDurationSeconds': maxDurationSeconds,
        'description': description,
      };

  factory ToolPolicy.fromJson(Map<String, dynamic> j) => ToolPolicy(
        id: j['id']?.toString() ?? '',
        level: PermissionLevel.values[j['level'] as int? ?? 0].name == '' ? PermissionLevel.forbidden : PermissionLevel.values[j['level'] as int? ?? 0],
        networkAllowed: j['networkAllowed'] as bool? ?? false,
        fileScope: (j['fileScope'] as List<dynamic>?)
                ?.cast<String>()
                ?.toList() ??
            const [],
        confirmationRequired: j['confirmationRequired'] != null ? j['confirmationRequired'] as bool : false,
        maxDurationSeconds:
            (j['maxDurationSeconds'] as num?)?.toInt() ?? 60,
        description: j['description']?.toString() ?? '',
      );
}

/// Résultat d'évaluation d'une demande d'exécution d'outil.
class PermissionVerdict {
  final bool allowed;
  final bool needsConfirmation;
  final String? reason;
  final ToolPolicy policy;

  PermissionVerdict({
    required this.allowed,
    required this.needsConfirmation,
    this.reason,
    required this.policy,
  });
}

/// Politique centralisée d'accès aux outils. Indépendante du modèle et du
/// prompt : c'est le runtime qui décide, à chaque appel, ce qui est autorisé.
class PermissionPolicy {
  final Map<String, ToolPolicy> _byId = {};
  ToolPolicy _default = const ToolPolicy(
    id: '*',
    level: PermissionLevel.forbidden,
    networkAllowed: false,
    confirmationRequired: true,
    maxDurationSeconds: 60,
  );

  PermissionPolicy() {
    _registerDefaults();
  }

  void _registerDefaults() {
    // Outils lecture seule / sans effet de bord.
    _set(ToolPolicy(
      id: 'tool_web_search',
      level: PermissionLevel.allowed,
      networkAllowed: true,
      maxDurationSeconds: 30,
      description: 'Recherche web (lecture seule).',
    ));
    _set(ToolPolicy(
      id: 'tool_calculator',
      level: PermissionLevel.allowed,
      maxDurationSeconds: 10,
      description: 'Calculatrice locale.',
    ));
    _set(ToolPolicy(
      id: 'tool_datetime',
      level: PermissionLevel.allowed,
      maxDurationSeconds: 10,
      description: 'Date/heure locale.',
    ));
    _set(ToolPolicy(
      id: 'tool_fs_list',
      level: PermissionLevel.allowed,
      confirmationRequired: false,
      maxDurationSeconds: 20,
      description: 'Listage de dossier (lecture seule).',
    ));
    _set(ToolPolicy(
      id: 'tool_tts',
      level: PermissionLevel.allowed,
      maxDurationSeconds: 30,
      description: 'Synthèse vocale locale.',
    ));

    // Outils nécessitant une approbation explicite (effets de bord ou données
    // utilisateur).
    _set(ToolPolicy(
      id: 'tool_browser',
      level: PermissionLevel.confirm,
      networkAllowed: true,
      confirmationRequired: true,
      maxDurationSeconds: 60,
      description: 'Ouvre une URL dans le navigateur embarqué.',
    ));
    _set(ToolPolicy(
      id: 'tool_browser_preview',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 60,
      description: 'Prévisualise du code HTML/React local.',
    ));
    _set(ToolPolicy(
      id: 'tool_browser_navigate',
      level: PermissionLevel.confirm,
      networkAllowed: true,
      confirmationRequired: true,
      maxDurationSeconds: 60,
      description: 'Navigue vers une URL.',
    ));
    _set(ToolPolicy(
      id: 'tool_browser_click',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 30,
      description: 'Clique sur un élément de page (action sensible).',
    ));
    _set(ToolPolicy(
      id: 'tool_browser_eval',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 30,
      description: 'Exécute du JS dans la page (action sensible).',
    ));
    _set(ToolPolicy(
      id: 'tool_browser_playwright',
      level: PermissionLevel.confirm,
      networkAllowed: true,
      confirmationRequired: true,
      maxDurationSeconds: 60,
      description: 'Pilote le navigateur via Playwright (action sensible).',
    ));
    _set(ToolPolicy(
      id: 'tool_clipboard',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 10,
      description: 'Lit/écrit le presse-papier système.',
    ));
    _set(ToolPolicy(
      id: 'tool_terminal',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      networkAllowed: false,
      maxDurationSeconds: 60,
      description: 'Exécute une commande système (droits utilisateur).',
    ));
    _set(ToolPolicy(
      id: 'tool_sandbox_exec',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      networkAllowed: false,
      maxDurationSeconds: 60,
      description: 'Exécute du code dans le sandbox.',
    ));
    _set(ToolPolicy(
      id: 'tool_python',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      networkAllowed: false,
      maxDurationSeconds: 60,
      description: 'Exécute du code Python.',
    ));
    _set(ToolPolicy(
      id: 'tool_adb_wifi',
      level: PermissionLevel.confirm,
      networkAllowed: true,
      confirmationRequired: true,
      maxDurationSeconds: 60,
      description: 'Contrôle un appareil Android via ADB.',
    ));
    _set(ToolPolicy(
      id: 'tool_process',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 30,
      description: 'Liste/tue des processus système.',
    ));
    _set(ToolPolicy(
      id: 'tool_file_writer',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 30,
      description: 'Écrit un fichier.',
    ));
    _set(ToolPolicy(
      id: 'tool_file_read',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 30,
      description: 'Lit un fichier.',
    ));
    _set(ToolPolicy(
      id: 'tool_git',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 60,
      description: 'Exécute git.',
    ));
    _set(ToolPolicy(
      id: 'tool_docker',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 60,
      description: 'Exécute docker.',
    ));
    _set(ToolPolicy(
      id: 'tool_sql_query',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 30,
      description: 'Exécute une requête SQL.',
    ));
    _set(ToolPolicy(
      id: 'tool_ocr',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 60,
      description: 'OCR sur une image.',
    ));
    _set(ToolPolicy(
      id: 'tool_stt',
      level: PermissionLevel.confirm,
      confirmationRequired: true,
      maxDurationSeconds: 60,
      description: 'Reconnaissance vocale.',
    ));
    _set(ToolPolicy(
      id: 'tool_fetch_url',
      level: PermissionLevel.confirm,
      networkAllowed: true,
      confirmationRequired: true,
      maxDurationSeconds: 30,
      description: 'Récupère le contenu d\'une URL.',
    ));
    _set(ToolPolicy(
      id: 'tool_http_request',
      level: PermissionLevel.confirm,
      networkAllowed: true,
      confirmationRequired: true,
      maxDurationSeconds: 30,
      description: 'Requête HTTP.',
    ));
  }

  void _set(ToolPolicy p) => _byId[p.id] = p;

  /// Définit la politique par défaut appliquée aux outils non enregistrés.
  void setDefault(ToolPolicy policy) => _default = policy;

  /// Enregistre ou met à jour la politique d'un outil.
  void register(ToolPolicy policy) => _set(policy);

  /// Désactive (interdit) un outil.
  void forbid(String id) {
    final existing = _byId[id];
    if (existing != null) {
      _byId[id] = existing.copyWith(level: PermissionLevel.forbidden);
    } else {
      _byId[id] = ToolPolicy(
        id: id,
        level: PermissionLevel.forbidden,
        confirmationRequired: true,
      );
    }
  }

  /// Autorise un outil (niveau allowed) sans confirmation.
  void allow(String id) {
    final existing = _byId[id];
    _byId[id] = (existing ?? const ToolPolicy(id: '*', level: PermissionLevel.allowed))
        .copyWith(id: id, level: PermissionLevel.allowed, confirmationRequired: false);
  }

  /// Évalue une demande d'exécution d'outil.
  PermissionVerdict evaluate(String id, Map<String, String> args) {
    final policy = _byId[id] ?? _default;
    if (policy.level == PermissionLevel.forbidden) {
      return PermissionVerdict(
        allowed: false,
        needsConfirmation: false,
        reason: 'Outil interdit par la politique de sécurité: $id',
        policy: policy,
      );
    }
    if (policy.level == PermissionLevel.confirm &&
        !policy.confirmationRequired) {
      return PermissionVerdict(
        allowed: true,
        needsConfirmation: false,
        policy: policy,
      );
    }
    return PermissionVerdict(
      allowed: true,
      needsConfirmation: policy.confirmationRequired,
      policy: policy,
    );
  }

  /// Indique si l'outil est autorisé (quel que soit le niveau de confirmation).
  bool isAllowed(String id) => _byId[id]?.level != PermissionLevel.forbidden;

  /// Indique si l'outil nécessite une confirmation explicite avant exécution.
  bool needsConfirmation(String id) {
    final p = _byId[id] ?? _default;
    return p.confirmationRequired && p.level != PermissionLevel.forbidden;
  }

  /// Vérifie que l'accès réseau est autorisé pour l'outil.
  bool networkAllowed(String id) => (_byId[id] ?? _default).networkAllowed;

  /// Vérifie qu'un chemin de fichier est dans le périmètre autorisé.
  bool fileAllowed(String id, String path) {
    final policy = _byId[id] ?? _default;
    if (policy.fileScope.isEmpty) return true;
    return policy.fileScope.any((scope) => path.startsWith(scope));
  }

  /// Masque les valeurs sensibles dans les arguments avant journalisation.
  static Map<String, String> maskArgs(Map<String, String> args) {
    final secretKeys = {
      'apiKey',
      'apikey',
      'api_key',
      'token',
      'password',
      'passwd',
      'secret',
      'authorization',
      'key',
      'github_token',
    };
    return args.map((k, v) {
      final lk = k.toLowerCase();
      if (secretKeys.contains(lk) || lk.contains('secret') || lk.contains('token') || lk.contains('key')) {
        return MapEntry(k, '***');
      }
      return MapEntry(k, v);
    });
  }

  /// Liste toutes les politiques enregistrées.
  List<ToolPolicy> get policies => _byId.values.toList();

  /// Politique brute pour sérialisation/persistance.
  List<Map<String, dynamic>> toJsonList() =>
      policies.map((p) => p.toJson()).toList();

  /// Charge des politiques depuis JSON.
  void fromJsonList(List<dynamic> list) {
    for (final e in list) {
      if (e is! Map) continue;
      try {
        _set(ToolPolicy.fromJson(e as Map<String, dynamic>));
      } catch (_) {}
    }
  }
}
