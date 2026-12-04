import 'package:material_ui/material_ui.dart';

import '../../services/voice_settings.dart';
import '../CloudProviders/cloud_provider.dart';
import 'settings_colors.dart';

/// Page des paramètres du modèle vocal.
///
/// Architecture LFM3-Omni-2B : un modèle omni unique (ASR + LLM + TTS + vision)
/// qui orchestre le dialogue et délègue aux modèles spécialistes.
class DuplexVoicePage extends StatefulWidget {
  const DuplexVoicePage({
    super.key,
    required this.settings,
    required this.localModels,
    required this.cloudProviders,
    required this.modelsDir,
    required this.onChanged,
    required this.onPrepareModel,
    required this.onTestTtsVoice,
    required this.onDownloadKokoro,
  });

  final VoiceSettings settings;
  final List<String> localModels;
  final List<CloudProvider> cloudProviders;
  final String modelsDir;
  final ValueChanged<VoiceSettings> onChanged;
  final Future<void> Function(
    String whisperModel,
    String device,
    String computeType,
    ValueChanged<double> onProgress,
  ) onPrepareModel;
  final Future<void> Function(String model, String voice, String lang) onTestTtsVoice;
  final Future<void> Function(String lang, ValueChanged<double> onProgress) onDownloadKokoro;

  @override
  State<DuplexVoicePage> createState() => _DuplexVoicePageState();
}

class _DuplexVoicePageState extends State<DuplexVoicePage> {
  @override
  Widget build(BuildContext context) {
    final colors = SettingsColors.of(context)!;
    final settings = widget.settings;

    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
      children: [
        _header(colors),
        const SizedBox(height: 22),
        _architectureDiagram(colors, settings),
        const SizedBox(height: 16),
        _runtimeAudioCard(colors, settings),
        const SizedBox(height: 16),
        _asrCard(colors, settings),
        const SizedBox(height: 16),
        _vadCard(colors, settings),
      ],
    );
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
          child: Icon(Icons.graphic_eq, color: colors.accent),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Modèle vocal',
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

  Widget _architectureDiagram(SettingsColors colors, VoiceSettings settings) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _inputChip(colors, Icons.mic, 'Audio 16 kHz'),
              _inputChip(colors, Icons.image, 'Image'),
              _inputChip(colors, Icons.text_fields, 'Texte'),
            ],
          ),
          _flowArrow(colors),
          _flowBox(
            colors,
            Icons.psychology,
            'LFM3-Omni-2B',
            highlight: true,
            subtitle: 'ASR + LLM + TTS + Vision (natif) • orchestrateur',
          ),
          _flowArrow(colors),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _outputChip(colors, Icons.text_snippet, 'Texte (écran)'),
              _outputChip(colors, Icons.record_voice_over, 'Parole 24 kHz'),
            ],
          ),
          const SizedBox(height: 8),
          if (settings.bargeInEnabled)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.green.shade600),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.mic_none, size: 16, color: Colors.green.shade600),
                  const SizedBox(width: 6),
                  Text(
                    'Barge-in activé (interruption naturelle en parlant)',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _runtimeAudioCard(SettingsColors colors, VoiceSettings settings) {
    final isKokoro = settings.ttsEngine == 'kokoro';
    final kokoroList = kKokoroVoices;
    final voiceValue = isKokoro
        ? (kokoroList.any((v) => v.code == settings.ttsVoice)
            ? settings.ttsVoice
            : kokoroList.first.code)
        : (['female', 'male'].contains(settings.ttsVoice)
            ? settings.ttsVoice
            : 'female');
    return _card(colors, 'Runtime audio (llama-tts + LiquidCodec)', [
      Text(
        'LFM3-Omni inclut le TTS. Le runtime llama-tts (GGUF + mmproj) synthétise la parole 24 kHz et gère l\'ASR.',
        style: TextStyle(fontSize: 12, color: colors.muted),
      ),
      const SizedBox(height: 8),
      _dropdownRow(
        colors,
        'Moteur TTS',
        DropdownButton<String>(
          value: ['auto', 'kokoro', 'lfm3'].contains(settings.ttsEngine)
              ? settings.ttsEngine
              : 'auto',
          dropdownColor: colors.panel2,
          underline: const SizedBox(),
          isExpanded: true,
          items: const [
            DropdownMenuItem(value: 'auto', child: Text('Auto (Kokoro → LFM3)')),
            DropdownMenuItem(value: 'kokoro', child: Text('Kokoro (ff_siwis)')),
            DropdownMenuItem(value: 'lfm3', child: Text('LFM3-Omni (repli)')),
          ],
          onChanged: (v) {
            if (v != null) widget.onChanged(settings.copyWith(ttsEngine: v));
          },
        ),
      ),
      _dropdownRow(
        colors,
        'Langue TTS',
        DropdownButton<String>(
          value: ['fr', 'en', 'es', 'de', 'ja', 'zh'].contains(settings.ttsLanguage)
              ? settings.ttsLanguage
              : 'fr',
          dropdownColor: colors.panel2,
          underline: const SizedBox(),
          isExpanded: true,
          items: const [
            DropdownMenuItem(value: 'fr', child: Text('🇫🇷 Français')),
            DropdownMenuItem(value: 'en', child: Text('🇺🇸 English')),
            DropdownMenuItem(value: 'es', child: Text('🇪🇸 Español')),
            DropdownMenuItem(value: 'de', child: Text('🇩🇪 Deutsch')),
            DropdownMenuItem(value: 'ja', child: Text('🇯🇵 日本語')),
            DropdownMenuItem(value: 'zh', child: Text('🇨🇳 中文')),
          ],
          onChanged: (lang) {
            if (lang != null) {
              widget.onChanged(settings.copyWith(ttsLanguage: lang));
            }
          },
        ),
      ),
      _dropdownRow(
        colors,
        'Voix',
        DropdownButton<String>(
          value: voiceValue,
          dropdownColor: colors.panel2,
          underline: const SizedBox(),
          isExpanded: true,
          items: isKokoro
              ? [
                  for (final v in kokoroList)
                    DropdownMenuItem(
                      value: v.code,
                      child: Text('${v.name} · ${v.language}'),
                    ),
                ]
              : const [
                  DropdownMenuItem(value: 'female', child: Text('Voix féminine')),
                  DropdownMenuItem(value: 'male', child: Text('Voix masculine')),
                ],
          onChanged: (v) {
            if (v == null) return;
            if (isKokoro) {
              final info = kokoroList.firstWhere((e) => e.code == v);
              widget.onChanged(
                settings.copyWith(ttsVoice: v, ttsLanguage: info.language),
              );
            } else {
              widget.onChanged(settings.copyWith(ttsVoice: v));
            }
          },
        ),
      ),
      _sliderRow(
        colors,
        'Vitesse',
        settings.ttsSpeed,
        '${settings.ttsSpeed.toStringAsFixed(1)}x',
        min: 0.5,
        max: 2.0,
        divisions: 15,
        onChanged: (speed) => widget.onChanged(settings.copyWith(ttsSpeed: speed)),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => widget.onTestTtsVoice(
          'lfm3-omni',
          voiceValue,
          settings.ttsLanguage,
        ),
        icon: const Icon(Icons.play_arrow),
        label: const Text('Tester la voix'),
      ),
    ]);
  }

  Widget _asrCard(SettingsColors colors, VoiceSettings settings) {
    final asrValue =
        ['auto', 'whisper', 'lfm3'].contains(settings.asrEngine) ? settings.asrEngine : 'auto';
    return _card(colors, 'Reconnaissance vocale (ASR)', [
      Text(
        'L\'ASR est découplé du LLM. whisper.cpp (Whisper large-v3) est utilisé '
        'si disponible, sinon repli sur LFM3-Omni. La langue contrôle la transcription.',
        style: TextStyle(fontSize: 12, color: colors.muted),
      ),
      const SizedBox(height: 8),
      _dropdownRow(
        colors,
        'Moteur ASR',
        DropdownButton<String>(
          value: asrValue,
          dropdownColor: colors.panel2,
          underline: const SizedBox(),
          isExpanded: true,
          items: const [
            DropdownMenuItem(value: 'auto', child: Text('Auto (Whisper → LFM3)')),
            DropdownMenuItem(value: 'whisper', child: Text('Whisper (whisper.cpp)')),
            DropdownMenuItem(value: 'lfm3', child: Text('LFM3-Omni (repli)')),
          ],
          onChanged: (v) {
            if (v != null) widget.onChanged(settings.copyWith(asrEngine: v));
          },
        ),
      ),
      _dropdownRow(
        colors,
        'Langue ASR',
        DropdownButton<String>(
          value: kRecognitionLanguages.any((l) => l.code == settings.recognitionLanguage)
              ? settings.recognitionLanguage
              : 'fr',
          dropdownColor: colors.panel2,
          underline: const SizedBox(),
          isExpanded: true,
          items: [
            for (final l in kRecognitionLanguages)
              DropdownMenuItem(value: l.code, child: Text(l.name)),
          ],
          onChanged: (lang) {
            if (lang != null) {
              widget.onChanged(settings.copyWith(recognitionLanguage: lang));
            }
          },
        ),
      ),
    ]);
  }

  Widget _vadCard(SettingsColors colors, VoiceSettings settings) {
    return _card(colors, 'Détection d\'activité vocale (VAD) & Barge-in', [
      Text(
        'Le VAD détecte la parole et permet l\'interruption (barge-in) pendant la synthèse.',
        style: TextStyle(fontSize: 13, color: colors.muted),
      ),
      const SizedBox(height: 12),
      _sliderRow(
        colors,
        'Sensibilité VAD',
        settings.vadSensitivity,
        '${(settings.vadSensitivity * 100).round()}%',
        min: 0.2,
        max: 0.9,
        divisions: 7,
        onChanged: (value) => widget.onChanged(settings.copyWith(vadSensitivity: value)),
      ),
      const SizedBox(height: 8),
      Text(
        'Plus bas = plus sensible. Plus haut = moins de faux positifs.',
        style: TextStyle(fontSize: 12, color: colors.muted),
      ),
      const SizedBox(height: 12),
      SwitchListTile(
        title: Text('Barge-in activé', style: TextStyle(color: colors.text)),
        subtitle: Text(
          'Permet de couper la réponse en parlant.',
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
        value: settings.bargeInEnabled,
        activeColor: colors.accent,
        onChanged: (value) => widget.onChanged(settings.copyWith(bargeInEnabled: value)),
        contentPadding: EdgeInsets.zero,
      ),
      SwitchListTile(
        title: Text('Annulation d\'écho (AEC)', style: TextStyle(color: colors.text)),
        subtitle: Text(
          'Recommandé sans casque pour éviter que le TTS ne se réécoute.',
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
        value: settings.echoCancellation,
        activeColor: colors.accent,
        onChanged: (value) => widget.onChanged(settings.copyWith(echoCancellation: value)),
        contentPadding: EdgeInsets.zero,
      ),
    ]);
  }

  Widget _inputChip(SettingsColors colors, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.panel2,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colors.muted),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12, color: colors.text)),
        ],
      ),
    );
  }

  Widget _outputChip(SettingsColors colors, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.accent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colors.accent),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12, color: colors.text)),
        ],
      ),
    );
  }

  Widget _flowBox(
    SettingsColors colors,
    IconData icon,
    String label, {
    bool highlight = false,
    Widget? child,
    String? subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlight ? colors.accent.withValues(alpha: 0.15) : colors.panel2,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: highlight ? colors.accent : colors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: highlight ? colors.accent : colors.muted),
          const SizedBox(width: 10),
          Expanded(
            child: child ??
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.text,
                        fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null)
                      Text(subtitle, style: TextStyle(fontSize: 11, color: colors.muted)),
                  ],
                ),
          ),
        ],
      ),
    );
  }

  Widget _flowArrow(SettingsColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Icon(Icons.arrow_downward, size: 18, color: colors.muted),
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
          Expanded(child: Text(label, style: TextStyle(color: colors.text))),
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

  Widget _dropdownRow(SettingsColors colors, String label, Widget control) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(color: colors.text))),
          Flexible(child: control),
        ],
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