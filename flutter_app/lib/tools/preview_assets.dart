import 'dart:io';

/// Dépendances de la preview React, figées et servies localement (sans CDN).
///
/// Les fichiers sont téléchargés une fois dans un cache temporaire (versions
/// épinglées), puis servis depuis l'origine isolée de la preview. En cas
/// d'échec de téléchargement, [ensure] renvoie `null` et l'appelant peut se
/// rabattre sur le CDN (dégradation, pas de blocage).
class PreviewAssets {
  /// Versions figées (épinglées) des dépendances.
  static const Map<String, String> pinned = {
    'react.js': 'https://unpkg.com/react@18.3.1/umd/react.development.js',
    'react-dom.js':
        'https://unpkg.com/react-dom@18.3.1/umd/react-dom.development.js',
    'babel.js': 'https://unpkg.com/@babel/standalone@7.25.6/babel.min.js',
  };

  static Directory? _dir;

  static Future<Directory> _cacheDir() async {
    final existing = _dir;
    if (existing != null) return existing;
    final base = Directory.systemTemp.createTempSync('aura_preview_assets');
    _dir = base;
    return base;
  }

  /// Télécharge (si absent) et renvoie les chemins locaux {nom: chemin}.
  /// Renvoie `null` si une dépendance ne peut pas être obtenue.
  static Future<Map<String, String>?> ensure() async {
    try {
      final dir = await _cacheDir();
      final out = <String, String>{};
      for (final e in pinned.entries) {
        final f = File('${dir.path}${Platform.pathSeparator}${e.key}');
        if (!await f.exists() || await f.length() == 0) {
          final client = HttpClient();
          try {
            final req = await client
                .getUrl(Uri.parse(e.value))
                .timeout(const Duration(seconds: 8));
            final res = await req.close();
            if (res.statusCode != 200) return null;
            final bytes = await res
                .fold<List<int>>(<int>[], (a, b) => a..addAll(b))
                .timeout(const Duration(seconds: 8));
            await f.writeAsBytes(bytes);
          } catch (_) {
            return null;
          } finally {
            client.close();
          }
        }
        out[e.key] = f.path;
      }
      return out;
    } catch (_) {
      return null;
    }
  }
}