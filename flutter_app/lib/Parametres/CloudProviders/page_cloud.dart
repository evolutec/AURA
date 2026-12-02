import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../Parametres/settings_colors.dart';
import 'cloud_provider.dart';
import 'cloud_provider_config_dialog.dart';
import 'cloud_provider_store.dart';
import 'cloud_presets.dart';

/// Page « Fournisseurs cloud » : presets des principaux fournisseurs (il suffit
/// de saisir la clé API), fournisseurs configurés et ajout personnalisé.
/// Inspiré de RikkaHub `ProviderSetting`.
class CloudPage extends StatefulWidget {
  const CloudPage({super.key});

  @override
  State<CloudPage> createState() => _CloudPageState();
}

class _CloudPageState extends State<CloudPage> {
  final _store = CloudProviderStore();
  List<CloudProvider> _providers = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final providers = await _store.load();
    if (!mounted) return;
    setState(() {
      _providers = providers;
      _loaded = true;
    });
  }

  Future<void> _persist() => _store.save(_providers);

  void _upsert(CloudProvider provider) {
    setState(() {
      final index = _providers.indexWhere((p) => p.id == provider.id);
      if (index >= 0) {
        _providers[index] = provider;
      } else {
        _providers.add(provider);
      }
    });
    _persist();
  }

  void _showAddProviderModal() {
    final colors = SettingsColors.of(context);
    if (colors == null) return;
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (_) => CloudProviderConfigDialog(
        colors: colors,
        l10n: l10n,
        onSave: _upsert,
      ),
    );
  }

  void _showPresetModal(CloudPreset preset) {
    final colors = SettingsColors.of(context);
    if (colors == null) return;
    final l10n = AppLocalizations.of(context);
    CloudProvider? existing;
    for (final p in _providers) {
      if (p.id == 'preset_${preset.id}') {
        existing = p;
        break;
      }
    }
    showDialog(
      context: context,
      builder: (_) => CloudProviderConfigDialog(
        colors: colors,
        l10n: l10n,
        preset: preset,
        initial: existing,
        onSave: _upsert,
      ),
    );
  }

  void _showConfigProviderModal(CloudProvider provider) {
    final colors = SettingsColors.of(context);
    if (colors == null) return;
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (_) => CloudProviderConfigDialog(
        colors: colors,
        l10n: l10n,
        initial: provider,
        onSave: _upsert,
      ),
    );
  }

  void _deleteProvider(CloudProvider provider) {
    setState(() => _providers.removeWhere((p) => p.id == provider.id));
    _persist();
  }

  void _toggleProvider(CloudProvider provider) {
    setState(() {
      final index = _providers.indexWhere((p) => p.id == provider.id);
      if (index >= 0) {
        _providers[index] = provider.copyWith(enabled: !provider.enabled);
      }
    });
    _persist();
  }

  bool _isPresetConfigured(CloudPreset preset) =>
      _providers.any((p) => p.id == 'preset_${preset.id}');

  @override
  Widget build(BuildContext context) {
    final colors = SettingsColors.of(context)!;
    final l10n = AppLocalizations.of(context);

    if (!_loaded) {
      return const Center(child: CircularProgressIndicator());
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = constraints.maxWidth > 900 ? 32.0 : 20.0;
        return ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            24,
            horizontalPadding,
            32,
          ),
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.cloud_rounded, color: colors.accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.cloudProviders,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_providers.length} ${l10n.cloudProviders}',
                        style: TextStyle(color: colors.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _showAddProviderModal,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addProvider),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Fournisseurs suggérés',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: CloudPreset.presets
                  .map((preset) => _PresetCard(
                        preset: preset,
                        colors: colors,
                        configured: _isPresetConfigured(preset),
                        onTap: () => _showPresetModal(preset),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 28),
            Text(
              'Fournisseurs configurés',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
            const SizedBox(height: 12),
            _ProviderList(
              providers: _providers,
              colors: colors,
              l10n: l10n,
              onConfigure: _showConfigProviderModal,
              onToggle: _toggleProvider,
              onDelete: _deleteProvider,
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}

class _PresetCard extends StatelessWidget {
  final CloudPreset preset;
  final SettingsColors colors;
  final bool configured;
  final VoidCallback onTap;

  const _PresetCard({
    required this.preset,
    required this.colors,
    required this.configured,
    required this.onTap,
  });

  IconData get _icon => switch (preset.icon) {
        'chat' => Icons.chat_bubble_outline,
        'star' => Icons.star_outline,
        'router' => Icons.account_tree_outlined,
        'memory' => Icons.memory,
        'bolt' => Icons.bolt,
        _ => Icons.cloud_outlined,
      };

  @override
  Widget build(BuildContext context) {
    return Card(
      color: colors.panel2,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_icon, color: colors.accent, size: 22),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    preset.name,
                    style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    configured ? 'Configuré' : 'Clé API requise',
                    style: TextStyle(
                      color: configured ? colors.accent : colors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Icon(
                configured ? Icons.check_circle : Icons.chevron_right,
                color: configured ? colors.accent : colors.muted,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderList extends StatelessWidget {
  final List<CloudProvider> providers;
  final SettingsColors colors;
  final AppLocalizations l10n;
  final void Function(CloudProvider provider) onConfigure;
  final void Function(CloudProvider provider) onToggle;
  final void Function(CloudProvider provider) onDelete;

  const _ProviderList({
    required this.providers,
    required this.colors,
    required this.l10n,
    required this.onConfigure,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    if (providers.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: colors.panel2,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          children: [
            Icon(Icons.cloud_off, color: colors.muted, size: 36),
            const SizedBox(height: 10),
            Text(
              'Aucun fournisseur configuré. Choisissez un fournisseur suggéré ci-dessus.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.muted, fontSize: 13),
            ),
          ],
        ),
      );
    }
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: providers
          .map((p) => _ProviderCard(
                provider: p,
                colors: colors,
                l10n: l10n,
                onConfigure: onConfigure,
                onToggle: onToggle,
                onDelete: onDelete,
              ))
          .toList(),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  final CloudProvider provider;
  final SettingsColors colors;
  final AppLocalizations l10n;
  final void Function(CloudProvider provider) onConfigure;
  final void Function(CloudProvider provider) onToggle;
  final void Function(CloudProvider provider) onDelete;

  const _ProviderCard({
    required this.provider,
    required this.colors,
    required this.l10n,
    required this.onConfigure,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: colors.panel2,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: Icon(
            provider.enabled ? Icons.cloud : Icons.cloud_off,
            color: provider.enabled ? colors.accent : colors.white70,
          ),
          title: Text(
            provider.name,
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w500,
            ),
          ),
          subtitle: Text(
            provider.baseUrl.isNotEmpty ? provider.baseUrl : l10n.notConnected,
            style: TextStyle(color: colors.muted, fontSize: 11),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(
                  provider.enabled ? Icons.visibility : Icons.visibility_off,
                  color: colors.white70,
                  size: 20,
                ),
                tooltip: provider.enabled ? 'Désactiver' : 'Activer',
                onPressed: () => onToggle(provider),
              ),
              FilledButton.tonalIcon(
                onPressed: () => onConfigure(provider),
                icon: const Icon(Icons.settings, size: 16),
                label: Text(l10n.configureModel),
                style: FilledButton.styleFrom(
                  backgroundColor:
                      colors.accent.withValues(alpha: colors.isDark ? 0.16 : 0.1),
                  foregroundColor: colors.accent,
                ),
              ),
              if (!provider.builtIn)
                IconButton(
                  icon: Icon(Icons.delete_outline, color: colors.muted, size: 20),
                  tooltip: 'Supprimer',
                  onPressed: () => onDelete(provider),
                ),
            ],
          ),
        ),
      ),
    );
  }
}