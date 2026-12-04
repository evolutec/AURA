import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/orchestrator.dart';
import '../../services/voice/model_registry.dart';
import '../CloudProviders/cloud_provider.dart';
import '../LocalModels/model_capabilities.dart';
import '../Parametres/settings_colors.dart';

/// Page « Core » : gestion de l'orchestrateur LFM3-Omni-2B et des modèles
/// spécialistes & outils délégués.
///
/// LFM3-Omni-2B est l'orchestrateur central (ASR + LLM + TTS + vision natifs).
/// Il reçoit les entrées, raisonne, déclenche les outils et délègue le travail
/// aux spécialistes locaux (GGUF) et cloud.
class CorePage extends StatefulWidget {
  const CorePage({
    super.key,
    required this.localModels,
    required this.cloudProviders,
    required this.modelsDir,
    required this.onPrepareModel,
    this.selectedModel,
    this.onModelChanged,
    this.coreConfig,
    this.onCoreConfigChanged,
  });

  final List<String> localModels;
  final List<CloudProvider> cloudProviders;
  final String modelsDir;
  final Future<void> Function(
    String whisperModel,
    String device,
    String computeType,
    ValueChanged<double> onProgress,
  ) onPrepareModel;
  final String? selectedModel;
  final ValueChanged<String?>? onModelChanged;
  final CoreConfig? coreConfig;
  final ValueChanged<CoreConfig>? onCoreConfigChanged;

  @override
  State<CorePage> createState() => _CorePageState();
}

class _CorePageState extends State<CorePage> {
  String? _prepareError;
  bool _preparingModel = false;
  double _modelProgress = 0;

  bool _fileExists(List<String> names) {
    try {
      for (final n in names) {
        if (File('${widget.modelsDir}${Platform.pathSeparator}$n').existsSync()) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  bool get _orchestratorPresent => _fileExists(const ['lfm3-omni.gguf']);
  bool get _mmprojPresent => _fileExists(const ['lfm3-omni-mmproj.gguf']);
  bool get _runtimePresent {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final sep = Platform.pathSeparator;
    final dirs = <String>[
      widget.modelsDir,
      exeDir,
      '$exeDir${sep}llama${sep}cpu',
      '$exeDir${sep}llama${sep}cuda',
    ];
    for (final d in dirs) {
      for (final n in const ['llama-tts.exe', 'llama-tts']) {
        if (File('$d$sep$n').existsSync()) return true;
      }
    }
    return false;
  }

  bool get _mathPresent => _fileExists(const ['math-llm.gguf']);
  bool get _knowledgePresent => _fileExists(const ['knowledge-llm.gguf']);
  bool get _codePresent => _fileExists(const ['code-llm.gguf']);

  String? get _orchestratorStatus {
    try {
      return auraOrchestrator?.statusJson();
    } catch (_) {
      return null;
    }
  }

  Future<void> _prepareModel() async {
    setState(() {
      _prepareError = null;
      _preparingModel = true;
      _modelProgress = 0;
    });
    try {
      await widget.onPrepareModel(
        'lfm3-omni',
        'cpu',
        'float16',
        (progress) {
          if (mounted) setState(() => _modelProgress = progress);
        },
      );
    } catch (error) {
      if (mounted) setState(() => _prepareError = error.toString());
    } finally {
      if (mounted) setState(() => _preparingModel = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = SettingsColors.of(context)!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
      children: [
        _header(colors),
        const SizedBox(height: 22),
        _brainCard(colors),
        const SizedBox(height: 16),
        _configCard(colors),
        const SizedBox(height: 16),
        _orchestratorCard(colors),
        const SizedBox(height: 16),
        _specialistsCard(colors),
      ],
    );
  }

  List<String> get _brainCandidates {
    final models = <String>[];
    for (final m in widget.localModels) {
      if (m.toLowerCase().endsWith('.gguf')) models.add(m);
    }
    for (final p in widget.cloudProviders) {
      for (final m in p.models) {
        if (m.trim().isNotEmpty) models.add(m.trim());
      }
    }
    return models.toSet().toList();
  }

  ModelCaps _capsFor(String m) {
    final base = ModelCaps.fromHF({'id': m});
    final lower = m.toLowerCase();
    return ModelCaps(
      vision: base.vision || lower.contains('lfm3-omni') || lower.contains('omni'),
      tools: base.tools,
      thinking: base.thinking,
    );
  }

  Widget _brainCard(SettingsColors colors) {
    final candidates = _brainCandidates;
    final current = widget.selectedModel ?? 'lfm3-omni.gguf';
    final hasCurrent = candidates.contains(current);
    return _card(colors, 'Cerveau (orchestrateur principal)', [
      Text(
        'Choisissez le modèle principal qui dialogue avec vous et délègue aux spécialistes.',
        style: TextStyle(fontSize: 12, color: colors.muted),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: hasCurrent ? current : null,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Modèle principal',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        items: candidates
            .map(
              (m) => DropdownMenuItem<String>(
                value: m,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(m, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 8),
                    CapabilityIcons(caps: _capsFor(m), colors: colors, size: 14),
                  ],
                ),
              ),
            )
            .toList(),
        onChanged: (value) => widget.onModelChanged?.call(value),
      ),
      const SizedBox(height: 8),
      Text(
        'Actuel : $current',
        style: TextStyle(fontSize: 11, color: colors.muted, fontFamily: 'monospace'),
),
    ]);
  }

  Widget _configCard(SettingsColors colors) {
    final cfg = widget.coreConfig ?? const CoreConfig();
    final concurrency = cfg.concurrency.clamp(1, 16);
    final timeout = cfg.timeoutMs;
    return _card(colors, 'Paramètres du Core', [
      Text(
        'Limites de concurrence, délais d’exécution et politique d’annulation du Core.',
        style: TextStyle(fontSize: 12, color: colors.muted),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
        initialValue: concurrency,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Concurrence max (agents simultanés)',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        items: [
          for (var i = 1; i <= 16; i++)
            DropdownMenuItem<int>(value: i, child: Text('$i')),
        ],
        onChanged: (v) =>
            widget.onCoreConfigChanged?.call(cfg.copyWith(concurrency: v ?? cfg.concurrency)),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
        initialValue: timeout,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Délai max du Core (ms)',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        items: const [
          DropdownMenuItem<int>(value: 30000, child: Text('30 s')),
          DropdownMenuItem<int>(value: 60000, child: Text('60 s')),
          DropdownMenuItem<int>(value: 120000, child: Text('120 s')),
          DropdownMenuItem<int>(value: 300000, child: Text('300 s')),
          DropdownMenuItem<int>(value: 600000, child: Text('600 s')),
        ],
        onChanged: (v) =>
            widget.onCoreConfigChanged?.call(cfg.copyWith(timeoutMs: v ?? cfg.timeoutMs)),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: cfg.cancelPolicy,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Politique d’annulation',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        items: const [
          DropdownMenuItem<String>(value: 'interrupt', child: Text('Interrompre (barge-in)')),
          DropdownMenuItem<String>(value: 'cancel', child: Text('Annuler la génération')),
          DropdownMenuItem<String>(value: 'keep', child: Text('Conserver le travail utile')),
        ],
        onChanged: (v) =>
            widget.onCoreConfigChanged?.call(cfg.copyWith(cancelPolicy: v ?? cfg.cancelPolicy)),
      ),
    ]);
  }

  Widget _header(SettingsColors colors) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.memory, color: colors.accent),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Core',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'LFM3-Omni-2B — orchestrateur omni (ASR + LLM + TTS + vision)',
                style: TextStyle(color: colors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _orchestratorCard(SettingsColors colors) {
    final status = _orchestratorStatus;
    return _card(colors, 'Orchestrateur LFM3-Omni-2B', [
      _statusRow(colors, Icons.model_training, 'Modèle (lfm3-omni.gguf)', _orchestratorPresent),
      _statusRow(colors, Icons.extension, 'Vision (mmproj)', _mmprojPresent),
      _statusRow(colors, Icons.record_voice_over, 'Runtime audio (llama-tts)', _runtimePresent),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          _capBadge(colors, 'ASR', true),
          _capBadge(colors, 'TTS', true),
          _capBadge(colors, 'Vision', true),
          _capBadge(colors, 'Tool calling', true),
        ],
      ),
      const SizedBox(height: 10),
      _prepareButton(colors, loaded: _orchestratorPresent, onPressed: _prepareModel),
      if (_preparingModel) _progress(colors),
      if (_prepareError != null) _error(colors),
      if (status != null) ...[
        const SizedBox(height: 8),
        SelectableText(
          status,
          style: TextStyle(fontSize: 10, color: colors.muted, fontFamily: 'monospace'),
        ),
      ],
    ]);
  }

  Widget _specialistsCard(SettingsColors colors) {
    return _card(colors, 'Modèles spécialistes & outils', [
      Text(
        'LFM3-Omni-2B délègue les tâches complexes aux spécialistes locaux (GGUF) et cloud via le tool calling.',
        style: TextStyle(fontSize: 12, color: colors.muted),
      ),
      const SizedBox(height: 8),
      _statusRow(colors, Icons.calculate, 'Math (math-llm.gguf)', _mathPresent),
      _statusRow(colors, Icons.menu_book, 'Knowledge (knowledge-llm.gguf)', _knowledgePresent),
      _statusRow(colors, Icons.code, 'Code (code-llm.gguf)', _codePresent),
      Divider(height: 1, color: colors.border),
      _statusRow(colors, Icons.extension, 'Outils builtins (calculator, echo)', true),
      _statusRow(
        colors,
        Icons.cloud,
        'Fournisseurs cloud (${widget.cloudProviders.length})',
        widget.cloudProviders.isNotEmpty,
      ),
      _statusRow(
        colors,
        Icons.memory,
        'Modèles locaux (${widget.localModels.length})',
        widget.localModels.isNotEmpty,
      ),
    ]);
  }

  Widget _capBadge(SettingsColors colors, String label, bool ok) {
    final c = ok ? Colors.green.shade600 : Colors.red.shade600;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ok ? Icons.check_circle : Icons.cancel, size: 14, color: c),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _statusRow(SettingsColors colors, IconData icon, String label, bool present) {
    final c = present ? Colors.green.shade600 : Colors.red.shade600;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colors.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: TextStyle(color: colors.text, fontSize: 13))),
          Icon(present ? Icons.check_circle : Icons.cancel, size: 18, color: c),
        ],
      ),
    );
  }

  Widget _prepareButton(
    SettingsColors colors, {
    required bool loaded,
    required VoidCallback onPressed,
  }) {
    if (loaded) {
      final green = Colors.green.shade600;
      return FilledButton.icon(
        onPressed: null,
        style: FilledButton.styleFrom(
          backgroundColor: green.withValues(alpha: 0.18),
          foregroundColor: green,
          disabledBackgroundColor: green.withValues(alpha: 0.18),
          disabledForegroundColor: green,
        ),
        icon: const Icon(Icons.check_circle, size: 18),
        label: const Text('Orchestrateur chargé'),
      );
    }
    return FilledButton.icon(
      onPressed: _preparingModel ? null : onPressed,
      icon: const Icon(Icons.download, size: 18),
      label: const Text('Charger LFM3-Omni-2B'),
    );
  }

  Widget _progress(SettingsColors colors) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(
            value: _modelProgress > 0 ? _modelProgress : null,
            color: colors.accent,
          ),
          const SizedBox(height: 4),
          Text(
            '${(_modelProgress * 100).round()}%',
            style: TextStyle(fontSize: 12, color: colors.muted),
          ),
        ],
      ),
    );
  }

  Widget _error(SettingsColors colors) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        _prepareError!,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }

  Widget _card(SettingsColors colors, String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.panel2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}