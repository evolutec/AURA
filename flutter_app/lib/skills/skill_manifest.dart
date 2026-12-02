import 'dart:convert';

/// Manifeste d'un skill : provenance, version et permissions demandées.
///
/// Distinct de l'ExtensionItem (qui décrit l'installation) : le manifeste
/// documente d'où vient le skill, sa version et les permissions qu'il exige,
/// afin d'obtenir un consentement explicite avant chargement.
class SkillManifest {
  final String id;
  final String name;
  final String version;
  final String source;
  final String description;
  final Set<String> permissions;
  final DateTime loadedAt;

  const SkillManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.source,
    this.description = '',
    this.permissions = const {},
    required this.loadedAt,
  });

  /// Les permissions requises sont-elles couvertes par [granted] ?
  bool hasConsent(Set<String> granted) =>
      permissions.every(granted.contains);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'version': version,
        'source': source,
        'description': description,
        'permissions': permissions.toList(),
        'loadedAt': loadedAt.toIso8601String(),
      };

  factory SkillManifest.fromJson(Map<String, dynamic> j) => SkillManifest(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        version: j['version']?.toString() ?? '0.0.0',
        source: j['source']?.toString() ?? 'unknown',
        description: j['description']?.toString() ?? '',
        permissions:
            (j['permissions'] as List?)?.map((e) => e.toString()).toSet() ??
                <String>{},
        loadedAt:
            DateTime.tryParse(j['loadedAt']?.toString() ?? '') ?? DateTime.now(),
      );

  String toJsonString() => jsonEncode(toJson());

  /// Courte étiquette de provenance pour le prompt système.
  String provenanceLabel() =>
      'v$version · $source'
      '${permissions.isNotEmpty ? ' · perms: ${permissions.join(',')}' : ''}';
}

/// Registre en mémoire des manifestes de skills (chargement + consentement).
class SkillManifestStore {
  final Map<String, SkillManifest> _items = {};

  SkillManifestStore();

  List<SkillManifest> get items => _items.values.toList();

  void register(SkillManifest m) => _items[m.id] = m;

  SkillManifest? get(String id) => _items[id];

  bool remove(String id) => _items.remove(id) != null;

  Map<String, dynamic> toJson() =>
      {'items': _items.values.map((m) => m.toJson()).toList()};

  factory SkillManifestStore.fromJson(Map<String, dynamic> j) {
    final s = SkillManifestStore();
    for (final e in (j['items'] as List? ?? [])) {
      if (e is Map) {
        final m = SkillManifest.fromJson(e.cast<String, dynamic>());
        s._items[m.id] = m;
      }
    }
    return s;
  }

  String toJsonString() => jsonEncode(toJson());
}