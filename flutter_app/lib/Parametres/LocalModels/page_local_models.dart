import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';

import '../../llama_server.dart';
import '../../l10n/app_localizations.dart';
import '../Parametres/settings_colors.dart';
import '../download_state.dart';
import 'huggingface_search_modal.dart';
import 'mmproj_modal.dart';
import 'model_capabilities.dart';

/// Page « Modèles locaux » : dossier, liste installée, configuration par modèle.
class LocalModelsPage extends StatefulWidget {
  final String modelsDir;
  final String coreModel;
  final int idleMinutes;
  final Map<String, dynamic> hardware;
  final Map<String, LlamaServerProcess> multiServers;
  final Map<String, String> multiStatus;
  final ValueChanged<String> onModelsDirChanged;
  final ValueChanged<String> onIdleMinutesChanged;
  final ValueChanged<String> showBanner;
  final VoidCallback onOpenCatalogue;
  final DownloadManager downloads;
  final void Function(String name) onConfigureModel;
  final ValueChanged<String> onDeleteModelFile;

  const LocalModelsPage({
    super.key,
    required this.modelsDir,
    required this.coreModel,
    required this.idleMinutes,
    required this.hardware,
    required this.multiServers,
    required this.multiStatus,
    required this.onModelsDirChanged,
    required this.onIdleMinutesChanged,
    required this.showBanner,
    required this.onOpenCatalogue,
    required this.downloads,
    required this.onConfigureModel,
    required this.onDeleteModelFile,
  });

  @override
  State<LocalModelsPage> createState() => _LocalModelsPageState();
}

class _LocalModelsPageState extends State<LocalModelsPage> {
  List<FileSystemEntity> get _installed => widget.modelsDir.isEmpty
      ? <FileSystemEntity>[]
      : Directory(widget.modelsDir)
            .listSync()
            .whereType<File>()
            .where(
              (f) => !f.path
                  .split(Platform.pathSeparator)
                  .last
                  .toLowerCase()
                  .contains('mmproj'),
            )
            .toList();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.downloads,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final colors = SettingsColors.of(context)!;
    final l10n = AppLocalizations.of(context)!;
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
                  child: Icon(Icons.view_module_rounded, color: colors.accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.localModels,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_installed.length} ${l10n.installedModels}',
                        style: TextStyle(color: colors.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _openHuggingFace(context, colors),
                  icon: const Icon(Icons.travel_explore, size: 18),
                  label: const Text('HuggingFace'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: widget.onOpenCatalogue,
                  icon: const Icon(Icons.list, size: 18),
                  label: Text(l10n.catalogue),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    readOnly: true,
                    controller: TextEditingController(text: widget.modelsDir),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: colors.panel2,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: colors.border),
                      ),
                    ),
                    style: TextStyle(color: colors.text),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _pickModelsDir,
                  child: Text(AppLocalizations.of(context)!.browse),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _OrchestratorMmprojCard(
              colors: colors,
              modelName: widget.coreModel,
              needsMmproj: _coreNeedsMmproj,
              installed: _coreMmprojInstalled,
              onDownload: _downloadCoreMmproj,
            ),
            const SizedBox(height: 12),
            ExpansionTile(
              title: Text(
                AppLocalizations.of(context)!.installedModels,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: colors.text,
                ),
              ),
              initiallyExpanded: true,
              children: _installed.isEmpty
                  ? [
                      Text(
                        AppLocalizations.of(context)!.noModelsInstalled,
                        style: TextStyle(color: colors.muted),
                      ),
                    ]
                  : _installed.map((f) {
                      final name = f.path.split(Platform.pathSeparator).last;
                      final enabled =
                          widget.multiServers.containsKey(name) &&
                          (widget.multiServers[name]?.isRunning ?? false);
                      final protectedOrchestrator = [
                        'lfm3-omni.gguf',
                        'lfm3-omni-mmproj.gguf',
                      ].contains(name.toLowerCase());
                      final status = widget.multiStatus[name] ?? 'Idle';
                      final baseCaps = ModelCaps.fromHF({'id': name});
                      final caps = ModelCaps(
                        vision: baseCaps.vision ||
                            widget.downloads.isVision(name) ||
                            name.toLowerCase().contains('lfm3-omni'),
                        tools: baseCaps.tools,
                        thinking: baseCaps.thinking,
                      );
                      const neon = Color(0xFF39FF14);
                      return Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: enabled
                              ? Border.all(color: neon, width: 2)
                              : Border.all(color: colors.border),
                        ),
                        child: Card(
                          color: colors.panel2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            leading: Icon(
                              Icons.insert_drive_file,
                              color: enabled ? neon : colors.white70,
                            ),
                            title: Text(
                              name,
                              style: TextStyle(color: colors.text),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  status,
                                  style: TextStyle(
                                    color: colors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                                if (caps.any) ...[
                                  const SizedBox(height: 4),
                                  CapabilityIcons(
                                    caps: caps,
                                    colors: colors,
                                    size: 14,
                                    mmprojInstalled: caps.requiresMmproj
                                        ? widget.downloads.mmprojFor(name) !=
                                            null
                                        : null,
                                  ),
                                ],
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    Icons.settings,
                                    color: colors.muted,
                                    size: 18,
                                  ),
                                  tooltip: AppLocalizations.of(context)!
                                      .configureModel,
                                  onPressed: () =>
                                      widget.onConfigureModel(name),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: protectedOrchestrator
                                        ? colors.muted.withValues(alpha: 0.35)
                                        : colors.muted,
                                    size: 18,
                                ),
                                tooltip: AppLocalizations.of(context)!
                                    .deleteModel,
                                onPressed: protectedOrchestrator
                                    ? null
                                    : () => widget.onDeleteModelFile(name),
                              ),
                              Switch(
                                value: enabled,
                                activeColor: Colors.green,
                                activeTrackColor: Colors.green,
                                onChanged: (v) async {
                                  if (protectedOrchestrator && !v) {
                                    widget.showBanner(
                                      'LFM3-Omni est toujours chargé comme orchestrateur principal.',
                                    );
                                    return;
                                  }
                                  if (v) {
                                    final server = LlamaServerProcess(
                                      idleMinutes:
                                          int.tryParse(
                                            widget.idleMinutes.toString(),
                                          ) ??
                                          5,
                                      gpuVendor: (widget.hardware['gpu'] is Map)
                                          ? (widget.hardware['gpu']
                                                    as Map)['vendor']
                                                ?.toString()
                                          : null,
                                      keepAlive:
                                          name.toLowerCase() ==
                                          'lfm3-omni.gguf',
                                    );
                                    widget.multiServers[name] = server;
                                    setState(
                                      () => widget.multiStatus[name] =
                                          AppLocalizations.of(context)!.loading,
                                    );
                                    widget.showBanner(
                                      'Starting llama.cpp server for $name...',
                                    );
                                    try {
                                      final mmproj = widget.downloads.mmprojFor(
                                        name,
                                      );
                                      await server.start(
                                        f.path,
                                        mmprojPath: mmproj,
                                      );
                                      if (!mounted) return;
                                      setState(
                                        () => widget.multiStatus[name] =
                                            AppLocalizations.of(context)!
                                                .readyVram,
                                      );
                                    } catch (e) {
                                      widget.multiServers.remove(name);
                                      if (!mounted) return;
                                      setState(
                                        () => widget.multiStatus[name] =
                                            'Error: $e',
                                      );
                                      widget.showBanner(
                                        'Failed to start server for $name: $e',
                                      );
                                    }
                                  } else {
                                    final server = widget.multiServers.remove(
                                      name,
                                    );
                                    await server?.kill();
                                    if (!mounted) return;
                                    setState(
                                      () => widget.multiStatus[name] =
                                          AppLocalizations.of(context)!
                                              .unloaded,
                                    );
                                    widget.showBanner('Unloading $name...');
                                  }
                                  if (!mounted) return;
                                  setState(() {});
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
            ),
          ],
        );
      },
    );
  }

  bool get _orchestratorMmprojInstalled {
    if (widget.modelsDir.isEmpty) return false;
    try {
      return File(
        '${widget.modelsDir}${Platform.pathSeparator}lfm3-omni-mmproj.gguf',
      ).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// Le cerveau actif est-il un modèle vision (mmproj requis) ?
  bool get _coreNeedsMmproj {
    final core = widget.coreModel.toLowerCase();
    if (core.isEmpty) return true;
    if (core == 'lfm3-omni.gguf') return true;
    return widget.downloads.isVision(widget.coreModel);
  }

  /// mmproj installé pour le cerveau actif.
  bool get _coreMmprojInstalled {
    final core = widget.coreModel.toLowerCase();
    if (core == 'lfm3-omni.gguf') return _orchestratorMmprojInstalled;
    if (core.isEmpty) return _orchestratorMmprojInstalled;
    return widget.downloads.mmprojFor(widget.coreModel) != null;
  }

  /// Lance le téléchargement du mmproj du cerveau actif.
  void _downloadCoreMmproj() {
    final core = widget.coreModel.toLowerCase();
    if (core.isEmpty || core == 'lfm3-omni.gguf') {
      _downloadOrchestratorMmproj();
      return;
    }
    // Autre modèle vision : ouvre la modale mmproj (repo HF ou fichier local).
    _openMmproj(widget.coreModel);
  }

  void _downloadOrchestratorMmproj() {
    const url =
        'https://huggingface.co/LiquidAI/LFM3-Omni-2B-GGUF/resolve/main/'
        'mmproj-LFM3-Omni-2B-Q4_K_M.gguf';
    if (widget.modelsDir.isEmpty) {
      widget.showBanner('Sélectionnez d\'abord un dossier de modèles.');
      return;
    }
    widget.downloads.start(
      'lfm3-omni-mmproj',
      'LFM3-Omni mmproj (vision)',
      context: context,
      modelsDir: widget.modelsDir,
      models: [
        {
          'id': 'lfm3-omni-mmproj',
          'name': 'LFM3-Omni mmproj (vision)',
          'download_url': url,
        },
      ],
      fileName: 'lfm3-omni-mmproj',
    );
    widget.showBanner('Téléchargement du mmproj LFM3-Omni en cours...');
  }

  void _openHuggingFace(BuildContext context, SettingsColors colors) {
    showDialog<void>(
      context: context,
      builder: (ctx) => HuggingFaceSearchModal(
        colors: colors,
        downloads: widget.downloads,
        modelsDir: widget.modelsDir,
        showBanner: widget.showBanner,
      ),
    );
  }

  void _openMmproj(String name) {
    final colors = SettingsColors.of(context)!;
    showDialog<void>(
      context: context,
      builder: (ctx) => MmprojModal(
        colors: colors,
        downloads: widget.downloads,
        modelsDir: widget.modelsDir,
        modelName: name,
        showBanner: widget.showBanner,
        initialRepo: widget.downloads.hfRepoFor(name),
      ),
    );
  }

  Future<void> _pickModelsDir() async {
    try {
      final dir = await FilePicker.platform.getDirectoryPath();
      if (dir != null) {
        setState(() {});
        widget.onModelsDirChanged(dir);
        widget.showBanner('Selected folder: $dir');
      }
    } catch (e) {
      widget.showBanner('Failed to open folder picker: $e');
    }
  }
}

/// Carte de téléchargement du mmproj (vision) du cerveau actif.
class _OrchestratorMmprojCard extends StatelessWidget {
  final SettingsColors colors;
  final String modelName;
  final bool needsMmproj;
  final bool installed;
  final VoidCallback onDownload;

  const _OrchestratorMmprojCard({
    required this.colors,
    required this.modelName,
    required this.needsMmproj,
    required this.installed,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = installed ? Colors.green.shade600 : Colors.orange.shade600;
    final label = modelName.isEmpty ? 'LFM3-Omni-2B' : modelName;
    final String subtitle;
    if (!needsMmproj) {
      subtitle = 'Cerveau texte : aucun mmproj requis.';
    } else if (installed) {
      subtitle = 'mmproj installé pour $label.';
    } else {
      subtitle = 'mmproj (vision) requis pour $label.';
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.panel2,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.extension, color: colors.accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cerveau actif : $label',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: colors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (!needsMmproj)
            Icon(Icons.check_circle, color: Colors.green.shade600, size: 22)
          else if (installed)
            Icon(Icons.check_circle, color: statusColor, size: 22)
          else
            FilledButton.icon(
              onPressed: onDownload,
              icon: const Icon(Icons.download, size: 18),
              label: const Text('Télécharger'),
            ),
        ],
      ),
    );
  }
}
