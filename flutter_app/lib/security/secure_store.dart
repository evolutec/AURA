import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abstraction d'un coffre sécurisé pour les secrets (clés API, tokens).
///
/// Implémentation actuelle basée sur SharedPreferences (paramètres applicatifs)
/// pour conserver le comportement existant et compiler sans dépendance native
/// supplémentaire. Une vraie intégration (flutter_secure_storage, DPAPI,
/// Keychain, Keystore) s'implémente ici sans changer les appelants.
abstract class SecureStore {
  Future<void> write(String key, String value);
  Future<String?> read(String key);
  Future<void> delete(String key);
}

/// Coffre basé sur SharedPreferences (fallback jusqu'à un coffre natif).
class SharedPreferencesSecureStore implements SecureStore {
  static const String _key = 'aura_secure_vault';
  final SharedPreferences _prefs;

  SharedPreferencesSecureStore(this._prefs);

  Future<Map<String, String>> _data() async {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final map = jsonDecode(raw) as Map<dynamic, dynamic>;
      return map.map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      return <String, String>{};
    }
  }

  Future<void> _save(Map<String, String> data) async {
    await _prefs.setString(_key, jsonEncode(data));
  }

  @override
  Future<void> write(String key, String value) async {
    final data = await _data();
    data[key] = value;
    await _save(data);
  }

  @override
  Future<String?> read(String key) async {
    final data = await _data();
    return data[key];
  }

  @override
  Future<void> delete(String key) async {
    final data = await _data();
    data.remove(key);
    await _save(data);
  }

  /// N'efface qu'une clé spécifique (ne touche pas les autres entrées).
  Future<void> clearKey(String key) => delete(key);
}

/// Coffre basé sur flutter_secure_storage (keystore/keychain natif).
class FlutterSecureStorageSecureStore implements SecureStore {
  final FlutterSecureStorage _storage;

  FlutterSecureStorageSecureStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  @override
  Future<void> write(String key, String value) async {
    await _storage.write(key: key, value: value);
  }

  @override
  Future<String?> read(String key) async {
    return _storage.read(key: key);
  }

  @override
  Future<void> delete(String key) async {
    await _storage.delete(key: key);
  }
}
