import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../security/secure_store.dart';
import 'cloud_provider.dart';

/// Persistance des fournisseurs cloud.
///
/// Les clés API sont stockées dans un coffre sécurisé natif
/// ([FlutterSecureStorageSecureStore] : DPAPI/Keychain/Keystore) lorsque la
/// plateforme le permet, avec repli automatique sur un coffre SharedPreferences
/// masqué. Les fournisseurs sérialisés ne contiennent jamais la clé API en
/// clair. Les clés héritées de l'ancien stockage SharedPreferences sont
/// migrées vers le coffre au premier accès.
class CloudProviderStore {
  static const _key = 'aura_cloud_providers_v1';
  static const _legacyApiPrefix = '${_key}_api_';

  SecureStore? _secure;
  SharedPreferences? _prefs;

  Future<SecureStore> _store() async {
    final existing = _secure;
    if (existing != null) return existing;
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    // Tente le coffre natif ; au moindre échec, bascule sur SharedPreferences.
    try {
      final native = FlutterSecureStorageSecureStore();
      await native.write('__aura_probe__', '1');
      await native.delete('__aura_probe__');
      _secure = native;
    } catch (_) {
      _secure = SharedPreferencesSecureStore(prefs);
    }
    return _secure!;
  }

  Future<List<CloudProvider>> load() async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final store = await _store();
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final result = <CloudProvider>[];
      for (final e in list) {
        if (e is! Map) continue;
        var cp = CloudProvider.fromJson(e as Map<String, dynamic>);
        // Clé API depuis le coffre sécurisé.
        var apiKey = await store.read('api_${cp.id}');
        if (apiKey == null || apiKey.isEmpty) {
          // Migration depuis l'ancien stockage SharedPreferences.
          final legacy = prefs.getString('$_legacyApiPrefix${cp.id}');
          if (legacy != null && legacy.isNotEmpty) {
            apiKey = legacy;
            await store.write('api_${cp.id}', legacy);
            await prefs.remove('$_legacyApiPrefix${cp.id}');
          }
        }
        if (apiKey != null && apiKey.isNotEmpty) {
          cp = cp.copyWith(apiKey: apiKey);
        }
        result.add(cp);
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<CloudProvider> providers) async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    final store = await _store();
    final seen = <String>{};
    for (final cp in providers) {
      if (cp.apiKey.isNotEmpty) {
        seen.add(cp.id);
        await store.write('api_${cp.id}', cp.apiKey);
        // Nettoie un éventuel doublon legacy.
        if (prefs.containsKey('$_legacyApiPrefix${cp.id}')) {
          await prefs.remove('$_legacyApiPrefix${cp.id}');
        }
      }
    }
    // Sérialise les fournisseurs sans la clé API (elle vit dans le coffre).
    final exportList = providers.map((cp) {
      final j = cp.toJson();
      j.remove('apiKey');
      return j;
    }).toList();
    await prefs.setString(_key, jsonEncode(exportList));
    // Supprime les clés de coffre orphelines (fournisseur retiré).
    for (final id in _knownIds) {
      if (!seen.contains(id)) await store.delete('api_$id');
    }
    _knownIds
      ..clear()
      ..addAll(seen);
    onChanged?.call();
  }

  final Set<String> _knownIds = <String>{};

  /// Callback appelé après chaque sauvegarde (rechargement côté runtime).
  static void Function()? onChanged;
}