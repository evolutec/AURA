import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_colors.dart';

/// Page Confidentialité : analytics opt-in, chiffrement au repos (optionnel).
class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key});

  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  bool _analyticsOptIn = false;
  bool _encryptionAtRest = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _analyticsOptIn = prefs.getBool('privacy_analytics_optin') ?? false;
      _encryptionAtRest = prefs.getBool('privacy_encryption_at_rest') ?? false;
      _loaded = true;
    });
  }

  Future<void> _save(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = SettingsColors.of(context)!;
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Confidentialité',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: colors.text,
          ),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          title: Text('Analytics (opt-in)', style: TextStyle(color: colors.text)),
          subtitle: Text(
            'Envoi anonyme de statistiques d\'usage. Désactivé par défaut.',
            style: TextStyle(color: colors.muted, fontSize: 13),
          ),
          value: _analyticsOptIn,
          onChanged: (v) {
            setState(() => _analyticsOptIn = v);
            _save('privacy_analytics_optin', v);
          },
          activeThumbColor: colors.accent,
        ),
        const Divider(),
        SwitchListTile(
          title: Text('Chiffrement au repos (SQLCipher)', style: TextStyle(color: colors.text)),
          subtitle: Text(
            'Chiffre la base de données locale. Optionnel, peut ralentir.',
            style: TextStyle(color: colors.muted, fontSize: 13),
          ),
          value: _encryptionAtRest,
          onChanged: (v) {
            setState(() => _encryptionAtRest = v);
            _save('privacy_encryption_at_rest', v);
          },
          activeThumbColor: colors.accent,
        ),
        const SizedBox(height: 16),
        Text(
          'Les clés API sont stockées dans le coffre sécurisé (keystore/keychain) '
          'et ne sont jamais envoyées à des tiers.',
          style: TextStyle(color: colors.muted, fontSize: 13),
        ),
      ],
    );
  }
}