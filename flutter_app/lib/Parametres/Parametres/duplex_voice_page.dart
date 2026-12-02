import 'package:flutter_whisper_ggml/flutter_whisper.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../services/duplex_voice_service.dart';
import '../CloudProviders/cloud_provider.dart';
import 'settings_colors.dart';

class DuplexVoicePage extends StatefulWidget {
  const DuplexVoicePage({
    super.key,
    required this.settings,
    required this.localModels,
    required this.cloudProviders,
    required this.desktopAudioRuntimeAvailable,
    required this.voices,
    required this.onChanged,
    required this.loadedAsrModel,
    required this.loadedS2SModel,
    required this.onPrepareAsrModel,
    required this.onPrepareS2SModel,
    required this.listS2SModels,
    required this.onDeleteS2SModel,
    required this.listAsrEngines,
    required this.onDeleteAsrEngine,
  });

  final DuplexVoiceSettings settings;
  final List<String> localModels;
  final List<CloudProvider> cloudProviders;
  final bool desktopAudioRuntimeAvailable;
  final List<Map<String, String>> voices;
  final ValueChanged<DuplexVoiceSettings> onChanged;
  final String? loadedAsrModel;
  final String? loadedS2SModel;
  final Future<void> Function(
    String engine,
    String modelId,
    ValueChanged<double> onProgress,
  )
  onPrepareAsrModel;
  final Future<void> Function(
    String repo,
    String quantization,
    ValueChanged<double> onProgress,
  )
  onPrepareS2SModel;
  final List<Map<String, dynamic>> Function() listS2SModels;
  final Future<void> Function(String path) onDeleteS2SModel;
  final List<Map<String, dynamic>> Function() listAsrEngines;
  final Future<void> Function(String path) onDeleteAsrEngine;

  @override
  State<DuplexVoicePage> createState() => _DuplexVoicePageState();
}

class _DuplexVoicePageState extends State<DuplexVoicePage> {
  static const _locales = [
    ('fr', 'fr-FR', 'Français'),
    ('en', 'en-US', 'English'),
    ('es', 'es-ES', 'Español'),
  ];

  static const _whisperModels = [
    WhisperModels.smallQ5_1,
    WhisperModels.mediumQ5_0,
    WhisperModels.largeV3TurboQ5_0,
  ];

  static const _quantizations = ['Q4_K_M', 'Q4_0', 'Q8_0', 'F16'];

  String? _prepareError;
  String? _loadedAsrModel;
  String? _loadedS2SModel;
  bool _preparingModel = false;
  double _modelProgress = 0;
  late final TextEditingController _s2sRepoController;

  @override
  void initState() {
    super.initState();
    _loadedAsrModel = widget.loadedAsrModel;
    _loadedS2SModel = widget.loadedS2SModel;
    _s2sRepoController = TextEditingController(
      text: widget.settings.s2sModelRepo,
    );
  }

  @override
  void didUpdateWidget(covariant DuplexVoicePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadedAsrModel != widget.loadedAsrModel) {
      _loadedAsrModel = widget.loadedAsrModel;
    }
    if (oldWidget.loadedS2SModel != widget.loadedS2SModel) {
      _loadedS2SModel = widget.loadedS2SModel;
    }
    if (oldWidget.settings.s2sModelRepo != widget.settings.s2sModelRepo &&
        _s2sRepoController.text != widget.settings.s2sModelRepo) {
      _s2sRepoController.text = widget.settings.s2sModelRepo;
    }
  }

  @override
  void dispose() {
    _s2sRepoController.dispose();
    super.dispose();
  }

  Future<void> _prepareAsrModel() async {
    final settings = widget.settings;
    final modelId = settings.asrEngine == 'fluidSpeech'
        ? settings.fluidSpeechModel
        : settings.whisperModel;
    setState(() {
      _prepareError = null;
      _preparingModel = true;
      _modelProgress = 0;
    });
    try {
      await widget.onPrepareAsrModel(settings.asrEngine, modelId, (progress) {
        if (mounted) setState(() => _modelProgress = progress);
      });
      if (mounted) {
        setState(() => _loadedAsrModel = '${settings.asrEngine}:$modelId');
      }
    } catch (error) {
      if (mounted) setState(() => _prepareError = error.toString());
    } finally {
      if (mounted) setState(() => _preparingModel = false);
    }
  }

  Future<void> _prepareS2SModel() async {
    final settings = widget.settings;
    setState(() {
      _prepareError = null;
      _preparingModel = true;
      _modelProgress = 0;
    });
    try {
      await widget.onPrepareS2SModel(
        settings.s2sModelRepo,
        settings.s2sQuantization,
        (progress) {
          if (mounted) setState(() => _modelProgress = progress);
        },
      );
      if (mounted) {
        setState(
          () => _loadedS2SModel =
              '${settings.s2sModelRepo}:${settings.s2sQuantization}',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _prepareError = error.toString());
    } finally {
      if (mounted) setState(() => _preparingModel = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = SettingsColors.of(context)!;
    final l = AppLocalizations.of(context);
    final settings = widget.settings;

    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
      children: [
        _header(colors, l),
        const SizedBox(height: 22),
        _card(colors, l.voiceMode, [
          _dropdownRow(
            colors,
            l.voiceMode,
            DropdownButton<String>(
              value: settings.mode,
              dropdownColor: colors.panel2,
              underline: const SizedBox(),
              items: [
                DropdownMenuItem(
                  value: 'pipeline',
                  child: Text(l.voicePipelineMode),
                ),
                DropdownMenuItem(
                  value: 's2s',
                  enabled: widget.desktopAudioRuntimeAvailable,
                  child: Text(l.voiceS2SMode),
                ),
              ],
              onChanged: (mode) {
                if (mode != null) {
                  widget.onChanged(settings.copyWith(mode: mode));
                }
              },
            ),
          ),
          const SizedBox(height: 6),
          Text(
            settings.mode == 's2s'
                ? l.voiceS2SDescription
                : l.voicePipelineDescription,
            style: TextStyle(fontSize: 13, color: colors.muted),
          ),
        ]),
        const SizedBox(height: 16),
        if (settings.mode == 'pipeline') ...[
          _pipelineAsrCard(colors, l, settings),
          const SizedBox(height: 16),
          _ttsCard(colors, l, settings),
        ] else ...[
          _s2sCard(colors, l, settings),
          const SizedBox(height: 16),
          _s2sVoiceCard(colors, l, settings),
        ],
        const SizedBox(height: 16),
        _sensitivityCard(colors, l, settings),
      ],
    );
  }

  Widget _header(SettingsColors colors, AppLocalizations l) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.graphic_eq, color: colors.accent),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.voiceMode,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                l.duplexVoiceDescription,
                style: TextStyle(color: colors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pipelineAsrCard(
    SettingsColors colors,
    AppLocalizations l,
    DuplexVoiceSettings settings,
  ) {
    final selectedModelId = settings.asrEngine == 'fluidSpeech'
        ? settings.fluidSpeechModel
        : settings.whisperModel;
    final loadedKey = '${settings.asrEngine}:$selectedModelId';
    final modelLoaded = _loadedAsrModel == loadedKey;
    return _card(colors, l.voiceRecognitionEngine, [
      _dropdownRow(
        colors,
        l.voiceRecognitionEngine,
        DropdownButton<String>(
          value: settings.asrEngine,
          dropdownColor: colors.panel2,
          underline: const SizedBox(),
          items: [
            DropdownMenuItem(value: 'whisper', child: Text(l.whisperModel)),
            DropdownMenuItem(
              value: 'fluidSpeech',
              enabled: widget.desktopAudioRuntimeAvailable,
              child: Text(
                widget.desktopAudioRuntimeAvailable
                    ? l.fluidSpeechModel
                    : l.fluidSpeechDesktopOnly,
              ),
            ),
          ],
          onChanged: _preparingModel
              ? null
              : (engine) {
                  if (engine == null) return;
                  widget.onChanged(settings.copyWith(asrEngine: engine));
                },
        ),
      ),
      if (settings.asrEngine == 'whisper') ...[
        Divider(height: 1, color: colors.border),
        _dropdownRow(
          colors,
          l.whisperModel,
          DropdownButton<String>(
            value:
                _whisperModels.any((model) => model.id == settings.whisperModel)
                ? settings.whisperModel
                : WhisperModels.largeV3TurboQ5_0.id,
            dropdownColor: colors.panel2,
            underline: const SizedBox(),
            items: _whisperModels
                .map(
                  (model) => DropdownMenuItem(
                    value: model.id,
                    child: Text('${model.id} · ${model.sizeLabel}'),
                  ),
                )
                .toList(),
            onChanged: (model) {
              if (model != null) {
                setState(() => _prepareError = null);
                widget.onChanged(settings.copyWith(whisperModel: model));
              }
            },
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l.whisperModelDescription,
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
      ] else ...[
        const SizedBox(height: 8),
        Text(
          l.fluidSpeechDescription,
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
        const SizedBox(height: 6),
        Text(
          'Fluid Speech Pro Q8_0 · 941 MB',
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
      ],
      const SizedBox(height: 12),
      _prepareButton(
        colors,
        l,
        loaded: modelLoaded,
        loadedLabel: l.asrModelLoaded,
        canPrepare:
            settings.asrEngine != 'fluidSpeech' ||
            widget.desktopAudioRuntimeAvailable,
        onPressed: _prepareAsrModel,
      ),
      if (settings.asrEngine == 'whisper') ...[
        const SizedBox(height: 8),
        Text(
          l.whisperLocalPrivacy,
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
      ],
      if (_preparingModel) _progress(colors),
      if (_prepareError != null) _error(colors),
      ..._asrEnginesSection(colors, settings),
      Divider(height: 1, color: colors.border),
      _dropdownRow(
        colors,
        l.voiceRecognitionLanguage,
        _localeDropdown(
          colors,
          settings.recognitionLocale,
          output: false,
          onChanged: (language, _) =>
              widget.onChanged(settings.copyWith(recognitionLocale: language)),
        ),
      ),
    ]);
  }

  List<Widget> _asrEnginesSection(
    SettingsColors colors,
    DuplexVoiceSettings settings,
  ) {
    final engines = widget.listAsrEngines();
    if (engines.isEmpty) return const [];
    return [
      const SizedBox(height: 12),
      _asrEnginesTable(colors, settings, engines),
    ];
  }

  Widget _asrEnginesTable(
    SettingsColors colors,
    DuplexVoiceSettings settings,
    List<Map<String, dynamic>> engines,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Text(
              'Moteurs de reconnaissance (${engines.length})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
          ),
          ...engines.map((e) => _asrEngineRow(colors, settings, e)),
        ],
      ),
    );
  }

  Widget _asrEngineRow(
    SettingsColors colors,
    DuplexVoiceSettings settings,
    Map<String, dynamic> engine,
  ) {
    final id = engine['id']?.toString() ?? '';
    final type = engine['type']?.toString() ?? '';
    final name = engine['name']?.toString() ?? id;
    final size = (engine['size'] as int?) ?? 0;
    final path = engine['path']?.toString() ?? '';
    final isActive = type == 'whisper'
        ? settings.asrEngine == 'whisper' && settings.whisperModel == id
        : settings.asrEngine == 'fluidSpeech';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Icon(
            isActive ? Icons.check_circle : Icons.circle_outlined,
            size: 16,
            color: isActive ? Colors.green.shade600 : colors.muted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(fontSize: 13, color: colors.text),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${type == 'whisper' ? 'Whisper' : 'Fluid Speech Pro'} · ${_formatSize(size)}',
                  style: TextStyle(fontSize: 11, color: colors.muted),
                ),
              ],
            ),
          ),
          if (!isActive)
            TextButton(
              onPressed: () {
                if (type == 'whisper') {
                  widget.onChanged(
                    settings.copyWith(asrEngine: 'whisper', whisperModel: id),
                  );
                } else {
                  widget.onChanged(settings.copyWith(asrEngine: 'fluidSpeech'));
                }
              },
              child: const Text('Activer'),
            ),
          IconButton(
            tooltip: 'Supprimer',
            icon: const Icon(Icons.delete_outline, size: 18),
            color: Colors.red.shade400,
            onPressed: () async {
              await widget.onDeleteAsrEngine(path);
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
    );
  }

  Widget _s2sCard(
    SettingsColors colors,
    AppLocalizations l,
    DuplexVoiceSettings settings,
  ) {
    final loadedKey = '${settings.s2sModelRepo}:${settings.s2sQuantization}';
    final modelLoaded = _loadedS2SModel == loadedKey;
    return _card(colors, l.voiceS2SModel, [
      Text(
        l.voiceS2SModelDescription,
        style: TextStyle(fontSize: 13, color: colors.muted),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _s2sRepoController,
        style: TextStyle(color: colors.text),
        decoration: InputDecoration(
          labelText: l.huggingFaceRepo,
          helperText: l.voiceS2SRepoHelp,
          filled: true,
          fillColor: colors.panel,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: colors.border),
          ),
        ),
        onChanged: (repo) {
          widget.onChanged(settings.copyWith(s2sModelRepo: repo));
          setState(() => _prepareError = null);
        },
      ),
      const SizedBox(height: 8),
      _dropdownRow(
        colors,
        l.quantization,
        DropdownButton<String>(
          value: _quantizations.contains(settings.s2sQuantization)
              ? settings.s2sQuantization
              : 'Q4_K_M',
          dropdownColor: colors.panel2,
          underline: const SizedBox(),
          items: _quantizations
              .map(
                (quantization) => DropdownMenuItem(
                  value: quantization,
                  child: Text(quantization),
                ),
              )
              .toList(),
          onChanged: (quantization) {
            if (quantization == null) return;
            widget.onChanged(settings.copyWith(s2sQuantization: quantization));
          },
        ),
      ),
      const SizedBox(height: 12),
      _prepareButton(
        colors,
        l,
        loaded: modelLoaded,
        loadedLabel: l.s2sModelLoaded,
        canPrepare: widget.desktopAudioRuntimeAvailable,
        onPressed: _prepareS2SModel,
      ),
      if (_preparingModel) _progress(colors),
      if (_prepareError != null) _error(colors),
      if (settings.s2sModelRepo.toLowerCase().contains('qwen2.5-omni')) ...[
        const SizedBox(height: 8),
        Text(
          l.qwenOmniInputOnly,
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
      ],
      ..._s2sModelsSection(colors, settings),
    ]);
  }

  List<Widget> _s2sModelsSection(
    SettingsColors colors,
    DuplexVoiceSettings settings,
  ) {
    final models = widget.listS2SModels();
    if (models.isEmpty) return const [];
    return [
      const SizedBox(height: 12),
      _s2sModelsTable(colors, settings, models),
    ];
  }

  Widget _s2sModelsTable(
    SettingsColors colors,
    DuplexVoiceSettings settings,
    List<Map<String, dynamic>> models,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Text(
              'Modèles S2S téléchargés (${models.length})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
          ),
          ...models.map((m) => _s2sModelRow(colors, settings, m)),
        ],
      ),
    );
  }

  Widget _s2sModelRow(
    SettingsColors colors,
    DuplexVoiceSettings settings,
    Map<String, dynamic> model,
  ) {
    final name = model['name']?.toString() ?? model['id']?.toString() ?? '';
    final size = (model['size'] as int?) ?? 0;
    final path = model['path']?.toString() ?? '';
    final repo = model['s2s_repo']?.toString() ?? '';
    final quant = model['s2s_quant']?.toString() ?? '';
    final isActive = repo.isNotEmpty &&
        settings.s2sModelRepo == repo &&
        settings.s2sQuantization == quant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Icon(
            isActive ? Icons.check_circle : Icons.graphic_eq,
            size: 16,
            color: isActive ? Colors.green.shade600 : colors.accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(fontSize: 13, color: colors.text),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  _formatSize(size),
                  style: TextStyle(fontSize: 11, color: colors.muted),
                ),
              ],
            ),
          ),
          if (!isActive && repo.isNotEmpty)
            TextButton(
              onPressed: () => widget.onChanged(
                settings.copyWith(s2sModelRepo: repo, s2sQuantization: quant),
              ),
              child: const Text('Activer'),
            ),
          IconButton(
            tooltip: 'Supprimer',
            icon: const Icon(Icons.delete_outline, size: 18),
            color: Colors.red.shade400,
            onPressed: () async {
              await widget.onDeleteS2SModel(path);
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes <= 0) return '';
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(2)} Go';
    return '${(bytes / mb).toStringAsFixed(0)} Mo';
  }

  Widget _s2sVoiceCard(
    SettingsColors colors,
    AppLocalizations l,
    DuplexVoiceSettings settings,
  ) {
    return _card(colors, l.voiceS2SMode, [
      _dropdownRow(
        colors,
        l.voiceRecognitionLanguage,
        _localeDropdown(
          colors,
          settings.recognitionLocale,
          output: false,
          onChanged: (language, _) =>
              widget.onChanged(settings.copyWith(recognitionLocale: language)),
        ),
      ),
      Divider(height: 1, color: colors.border),
      _dropdownRow(
        colors,
        l.s2sVoice,
        DropdownButton<String>(
          value: settings.s2sVoice,
          dropdownColor: colors.panel2,
          underline: const SizedBox(),
          items: [
            DropdownMenuItem(value: 'female', child: Text(l.voiceFemale)),
            DropdownMenuItem(value: 'male', child: Text(l.voiceMale)),
          ],
          onChanged: (voice) {
            if (voice != null) {
              widget.onChanged(settings.copyWith(s2sVoice: voice));
            }
          },
        ),
      ),
      const SizedBox(height: 8),
      Text(
        l.s2sHeadphonesRecommended,
        style: TextStyle(fontSize: 12, color: colors.muted),
      ),
    ]);
  }

  Widget _ttsCard(
    SettingsColors colors,
    AppLocalizations l,
    DuplexVoiceSettings settings,
  ) {
    final normalizedLocale = settings.ttsLocale
        .replaceAll('_', '-')
        .toLowerCase();
    final voiceNames = widget.voices
        .where((voice) {
          final locale = voice['locale'] ?? '';
          return (voice['name'] ?? '').isNotEmpty &&
              (locale.isEmpty ||
                  locale.replaceAll('_', '-').toLowerCase() ==
                      normalizedLocale);
        })
        .map((voice) => voice['name'] ?? '')
        .toSet()
        .toList();
    final voiceValue = voiceNames.contains(settings.voice)
        ? settings.voice
        : '';
    return _card(colors, l.voiceOutputVoice, [
      _dropdownRow(
        colors,
        l.voiceOutputLanguage,
        _localeDropdown(
          colors,
          settings.ttsLocale,
          output: true,
          onChanged: (_, locale) =>
              widget.onChanged(settings.copyWith(ttsLocale: locale, voice: '')),
        ),
      ),
      Divider(height: 1, color: colors.border),
      _dropdownRow(
        colors,
        l.voiceOutputVoice,
        DropdownButton<String>(
          value: voiceValue,
          dropdownColor: colors.panel2,
          underline: const SizedBox(),
          items: [
            DropdownMenuItem(value: '', child: Text(l.systemDefaultVoice)),
            ...voiceNames.map(
              (name) => DropdownMenuItem(
                value: name,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: Text(name, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ],
          onChanged: (voice) {
            if (voice != null) {
              widget.onChanged(settings.copyWith(voice: voice));
            }
          },
        ),
      ),
      Divider(height: 1, color: colors.border),
      _sliderRow(
        colors,
        l.voiceSpeed,
        settings.rate,
        settings.rate.toStringAsFixed(2),
        min: 0.25,
        max: 0.75,
        divisions: 10,
        onChanged: (rate) => widget.onChanged(settings.copyWith(rate: rate)),
      ),
    ]);
  }

  Widget _sensitivityCard(
    SettingsColors colors,
    AppLocalizations l,
    DuplexVoiceSettings settings,
  ) {
    return _card(colors, l.microphoneSensitivity, [
      Text(
        l.microphoneSensitivityDescription,
        style: TextStyle(fontSize: 12, color: colors.muted),
      ),
      _sliderRow(
        colors,
        l.microphoneSensitivity,
        settings.sensitivity,
        '${(settings.sensitivity * 100).round()}%',
        min: 0.2,
        max: 0.9,
        divisions: 7,
        onChanged: (value) =>
            widget.onChanged(settings.copyWith(sensitivity: value)),
      ),
    ]);
  }

  Widget _prepareButton(
    SettingsColors colors,
    AppLocalizations l, {
    required bool loaded,
    required String loadedLabel,
    required bool canPrepare,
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
        label: Text(loadedLabel),
      );
    }
    return FilledButton.icon(
      onPressed: _preparingModel || !canPrepare ? null : onPressed,
      icon: const Icon(Icons.download, size: 18),
      label: Text(l.whisperDownload),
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

  Widget _sliderRow(
    SettingsColors colors,
    String label,
    double value,
    String valueLabel, {
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: colors.text)),
          ),
          Text(valueLabel, style: TextStyle(color: colors.muted)),
          SizedBox(
            width: 180,
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              activeColor: colors.accent,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _localeDropdown(
    SettingsColors colors,
    String value, {
    required bool output,
    required void Function(String recognitionLocale, String ttsLocale)
    onChanged,
  }) {
    final localeValue = output
        ? _locales.map((locale) => locale.$2).contains(value)
              ? value
              : _locales.first.$2
        : _locales.map((locale) => locale.$1).contains(value)
        ? value
        : _locales.first.$1;
    return DropdownButton<String>(
      value: localeValue,
      dropdownColor: colors.panel2,
      underline: const SizedBox(),
      items: _locales
          .map(
            (locale) => DropdownMenuItem(
              value: output ? locale.$2 : locale.$1,
              child: Text(locale.$3),
            ),
          )
          .toList(),
      onChanged: (selected) {
        if (selected == null) return;
        final locale = _locales.firstWhere(
          (item) => (output ? item.$2 : item.$1) == selected,
        );
        onChanged(locale.$1, locale.$2);
      },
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

  Widget _dropdownRow(SettingsColors colors, String label, Widget control) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: colors.text)),
          ),
          Flexible(child: control),
        ],
      ),
    );
  }
}
