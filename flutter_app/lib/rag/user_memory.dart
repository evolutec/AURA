import 'dart:convert';

/// Mémoire utilisateur, distincte du RAG documentaire.
///
/// Visible, modifiable, supprimable et désactivable. Stockée séparément des
/// documents RAG pour éviter toute confusion de provenance.
class UserMemory {
  final String id;
  final String text;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserMemory({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory UserMemory.fromJson(Map<String, dynamic> j) => UserMemory(
        id: j['id']?.toString() ?? '',
        text: j['text']?.toString() ?? '',
        createdAt:
            DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
        updatedAt:
            DateTime.tryParse(j['updatedAt']?.toString() ?? '') ?? DateTime.now(),
      );
}

/// Gestionnaire de mémoire utilisateur (visible, modifiable, supprimable,
/// désactivable).
class UserMemoryStore {
  final Map<String, UserMemory> _items = {};
  bool _enabled = true;
  int _seq = 0;

  UserMemoryStore();

  bool get enabled => _enabled;
  set enabled(bool v) => _enabled = v;

  List<UserMemory> get items => _items.values.toList();

  void add(String text) {
    final now = DateTime.now();
    final id = 'mem_${now.microsecondsSinceEpoch}_${_seq++}';
    _items[id] = UserMemory(
      id: id,
      text: text,
      createdAt: now,
      updatedAt: now,
    );
  }

  void update(String id, String text) {
    final existing = _items[id];
    if (existing == null) return;
    _items[id] = UserMemory(
      id: existing.id,
      text: text,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now(),
    );
  }

  bool remove(String id) => _items.remove(id) != null;

  void clear() => _items.clear();

  /// Construit le bloc mémoire à injecter dans le prompt (vide si désactivé).
  String buildPromptBlock() {
    if (!_enabled || _items.isEmpty) return '';
    final b = StringBuffer('Mémoire utilisateur (faits durables connus) :\n');
    for (final m in _items.values) {
      b.writeln('- ${m.text}');
    }
    return b.toString();
  }

  Map<String, dynamic> toJson() => {
        'enabled': _enabled,
        'items': _items.values.map((m) => m.toJson()).toList(),
      };

  factory UserMemoryStore.fromJson(Map<String, dynamic> j) {
    final store = UserMemoryStore();
    store._enabled = j['enabled'] as bool? ?? true;
    for (final e in (j['items'] as List? ?? []).whereType<Map>()) {
      final m = UserMemory.fromJson(e.cast<String, dynamic>());
      store._items[m.id] = m;
    }
    return store;
  }

  String toJsonString() => jsonEncode(toJson());
}