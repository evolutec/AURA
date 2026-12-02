import 'dart:convert';

import 'package:aura_app/services/duplex_voice_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('duplex voice settings survive a preferences round trip', () {
    const settings = DuplexVoiceSettings(
      mode: 's2s',
      asrEngine: 'fluidSpeech',
      provider: 'cloud',
      model: 'voice-model',
      cloudProviderId: 'provider-id',
      recognitionLocale: 'en',
      ttsLocale: 'en-US',
      voice: 'voice-name',
      rate: 0.6,
      whisperModel: 'small-q5_1',
      sensitivity: 0.7,
      s2sModelRepo: 'LiquidAI/LFM3-Omni-2B-GGUF',
      s2sQuantization: 'Q4_K_M',
      s2sVoice: 'male',
    );

    final restored = DuplexVoiceSettings.decode(jsonEncode(settings.toJson()));

    expect(restored.toJson(), settings.toJson());
  });

  test('invalid provider and speech rate are normalized when loaded', () {
    final settings = DuplexVoiceSettings.fromJson({
      'provider': 'unsupported',
      'rate': 1.2,
      'recognitionLocale': 'fr_FR',
      'whisperModel': 'missing-model',
      'sensitivity': 1.0,
      's2sModelRepo': 'https://huggingface.co/foo',
    });

    expect(settings.provider, 'local');
    expect(settings.rate, 0.75);
    expect(settings.recognitionLocale, 'fr');
    expect(settings.whisperModel, 'large-v3-turbo-q5_0');
    expect(settings.sensitivity, 0.9);
    expect(settings.s2sModelRepo, 'LiquidAI/LFM3-Omni-2B-GGUF');
  });
}
