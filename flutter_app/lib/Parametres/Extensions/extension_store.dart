import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'extension_item.dart';

/// Persistance et catalogue des extensions (skills, outils, MCP).
class ExtensionStore {
  static const String _prefsKey = 'extensions';

  /// Outils de base proposés par défaut à l'installation.
  static List<ExtensionItem> defaultTools() => [
        ExtensionItem(
          id: 'tool_web_search',
          name: 'Recherche web',
          description:
              'Recherche des informations en temps réel sur le web (DuckDuckGo) '
              'et renvoie les résultats. À utiliser pour toute question d\'actualité '
              'ou nécessitant une source externe (ex: Wikipédia).',
          kind: ExtensionKind.tool,
          icon: 'search',
          config: {'provider': 'duckduckgo', 'max_results': '5'},
        ),
        // Outils dangereux : désactivés par défaut (Phase 0 sécurité).
        ExtensionItem(
          id: 'tool_terminal',
          name: 'Terminal PC',
          description:
              'Exécute RÉELLEMENT une commande dans le terminal du PC '
              '(Windows cmd / PowerShell / shell) et renvoie la sortie. '
              'Utilise-le pour ipconfig, dir, git, ping, systeminfo, etc. '
              'Args: {"command":"<commande>"}.',
          kind: ExtensionKind.tool,
          icon: 'terminal',
          enabled: false,
          config: {'timeout_s': '60'},
        ),
        ExtensionItem(
          id: 'tool_sandbox_exec',
          name: 'Exécution sandbox',
          description:
              'Exécute du code isolé dans le sandbox Aura (Python, JS/Node, Bun, '
              'TypeScript, Rust, React/JSX, HTML/CSS) pour les calculs et scripts.',
          kind: ExtensionKind.tool,
          icon: 'terminal',
          enabled: false,
          config: {'runtime': 'python', 'timeout_s': '30'},
        ),
        ExtensionItem(
          id: 'tool_adb_wifi',
          name: 'Contrôle smartphone (ADB Wi-Fi)',
          description:
              'Pilote un appareil Android via ADB over Wi-Fi (adb connect ip:port) : '
              'installer des APK, envoyer des commandes shell, captures. '
              'Alternative PC : contrôler le PC via un agent local (HTTP/CLI) plutôt qu\'ADB.',
          kind: ExtensionKind.tool,
          icon: 'phone_android',
          enabled: false,
          config: {'host': '127.0.0.1', 'port': '5555'},
        ),
        ExtensionItem(
          id: 'tool_clipboard',
          name: 'Presse-papier',
          description:
              'Lit ou écrit le presse-papier du système. '
              'Args: {"action":"read"} ou {"action":"write","text":"..."}.',
          kind: ExtensionKind.tool,
          icon: 'content_copy',
          enabled: false,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_process',
          name: 'Processus',
          description:
              'Liste ou tue des processus du système. '
              'Args: {"action":"list","filter":"chrome"} ou '
              '{"action":"kill","pid":1234} / {"action":"kill","name":"app.exe"}.',
          kind: ExtensionKind.tool,
          icon: 'memory',
          enabled: false,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_fs_list',
          name: 'Lister un dossier',
          description:
              'Liste le contenu d\'un dossier (fichiers + dossiers, tailles). '
              'Args: {"path":"C:/Users","ext":"gguf"}.',
          kind: ExtensionKind.tool,
          icon: 'folder',
          enabled: true,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_browser',
          name: 'Ouvrir le navigateur',
          description:
              'Ouvre une URL dans le navigateur WebView2 du dock. '
              'Args: {"url":"https://..."}.',
          kind: ExtensionKind.tool,
          icon: 'public',
          enabled: false,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_browser_preview',
          name: 'Prévisualiser HTML/React',
          description:
              'Rendu à l\'écran d\'un composant HTML ou React dans le navigateur '
              'embarqué. Args: {"code":"<jsx/html>","runtime":"react|html","title":"..."}.',
          kind: ExtensionKind.tool,
          icon: 'code',
          enabled: false,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_browser_playwright',
          name: 'Playwright Browser',
          description:
              'Ouvre TOUS les sites dans la page WebView2 du dock via Playwright '
              '(CDP). Pour ouvrir une page : {"action":"navigate","url":"https://..."}. '
              'Puis observe, click, fill, screenshot, evaluate, wait_for, url. '
              'C\'est l\'outil à utiliser pour toute ouverture de site.',
          kind: ExtensionKind.tool,
          icon: 'public',
          enabled: true,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_file_read',
          name: 'Lire un fichier',
          description:
              'Lit le contenu d\'un fichier (texte brut). '
              'Args: {"path":"C:/Users/evolu/notes.txt"}.',
          kind: ExtensionKind.tool,
          icon: 'folder_open',
          enabled: false,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_file_writer',
          name: 'Écrire un fichier',
          description:
              'Écrit un fichier texte à un chemin donné. '
              'Args: {"path":"C:/Users/evolu/out.txt","content":"..."}.',
          kind: ExtensionKind.tool,
          icon: 'edit_note',
          enabled: false,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_git',
          name: 'Git',
          description:
              'Exécute une commande git dans le terminal (clone, status, log, add, commit). '
              'Args: {"args":"status"}.',
          kind: ExtensionKind.tool,
          icon: 'code',
          enabled: false,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_docker',
          name: 'Docker',
          description:
              'Exécute une commande docker (ps, run, build, logs). '
              'Args: {"args":"ps"}.',
          kind: ExtensionKind.tool,
          icon: 'container',
          enabled: false,
          config: {},
        ),
        ExtensionItem(
          id: 'tool_sql_query',
          name: 'Requête SQL',
          description:
              'Exécute une requête SQL sur une base SQLite via sqlite3 CLI. '
              'Args: {"database":"/path/db.sqlite","query":"SELECT 1"}.',
          kind: ExtensionKind.tool,
          icon: 'storage',
          enabled: false,
          config: {},
        ),
      ];

static Future<List<ExtensionItem>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      final defaults = defaultTools();
      await save(defaults);
      // Les dangereux sont déjà désactivés dans les defaults.
      if (prefs.getBool('security_defaults_applied') != true) {
        await prefs.setBool('security_defaults_applied', true);
      }
      return defaults;
    }
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) => ExtensionItem.fromJson(e as Map<String, dynamic>))
          .toList();
      // Supprime les anciens outils navigateur disparus : seul tool_browser
      // doit rester visible (tous les handlers navigateur passent par celui-ci).
      final legacyBrowser = {
        'tool_browser_navigate',
        'tool_browser_back',
        'tool_browser_forward',
        'tool_browser_reload',
        'tool_browser_click',
        'tool_browser_eval',
      };
      final kept = list.where((e) => !legacyBrowser.contains(e.id)).toList();
      var changed = kept.length != list.length;
      list.clear();
      list.addAll(kept);
      final obsoleteBrowserDescriptions = <String, Set<String>>{
        'tool_browser': {
          'Ouvre une URL dans le navigateur système par défaut. '
              'Args: {"url":"https://..."}.',
          'DÉPRÉCIÉ : n\'ouvre PAS de site avec cet outil. Pour ouvrir une '
              'page, utilise tool_browser_playwright (action navigate).',
          'Ouvre une URL dans un navigateur Chromium embarqué (WebView2) '
              'affiché dans la conversation et le dock. Args: {"url":"https://..."}.',
        },
        'tool_browser_playwright': {
          'Pilote un navigateur Chromium via Playwright (CDP) avec actions '
              'régies : navigate, click, fill, screenshot, evaluate, waitFor. '
              'Args: {"action":"navigate","url":"https://..."} ou '
              '{"action":"click","selector":"..."}.',
          'Pilote la page WebView2 du dock via Playwright (CDP) : observe, '
              'navigate, click, fill, screenshot, evaluate, wait_for, url. '
              'Args: {"action":"navigate","url":"https://..."} ou '
              '{"action":"click","selector":"..."}.',
        },
      };
      final defaults = defaultTools();
      for (var i = 0; i < list.length; i++) {
        final item = list[i];
        final obsolete = obsoleteBrowserDescriptions[item.id];
        if (obsolete == null || !obsolete.contains(item.description)) continue;
        final updated = defaults.firstWhere((d) => d.id == item.id);
        list[i] = ExtensionItem(
          id: item.id,
          name: item.name,
          description: updated.description,
          kind: item.kind,
          icon: item.icon,
          enabled: item.enabled,
          config: item.config,
        );
        changed = true;
      }
      final existing = list.map((e) => e.id).toSet();
      for (final def in defaults) {
        if (existing.contains(def.id)) continue;
        list.add(def);
        changed = true;
      }
      // Phase 0 sécurité : les outils dangereux sont désactivés UNE SEULE FOIS
      // (premier chargement après installation), puis le choix de l'utilisateur
      // est respecté (sinon l'activation n'est jamais persistante).
      const dangerousDefaults = <String>{
        'tool_terminal',
        'tool_sandbox_exec',
        'tool_adb_wifi',
        'tool_clipboard',
        'tool_process',
        'tool_browser_preview',
        'tool_file_read',
        'tool_file_writer',
        'tool_git',
        'tool_docker',
        'tool_sql_query',
      };
      final securityApplied = prefs.getBool('security_defaults_applied') == true;
      if (!securityApplied) {
        list.forEach((e) {
          if (dangerousDefaults.contains(e.id) && e.enabled) {
            e.enabled = false;
            changed = true;
          }
        });
        await prefs.setBool('security_defaults_applied', true);
        changed = true;
      }
      if (changed) await save(list);
      return list;
    } catch (_) {
      final defaults = defaultTools();
      await save(defaults);
      return defaults;
    }
  }

  static Future<void> save(List<ExtensionItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }
}