import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/Parametres/CloudProviders/cloud_presets.dart';

void main() {
  test('presets : base URL + modèles + construction fournisseur', () {
    expect(CloudPreset.presets.length, greaterThanOrEqualTo(6));
    final or = CloudPreset.presets.firstWhere((p) => p.id == 'openrouter');
    expect(or.baseUrl, 'https://openrouter.ai/api/v1');
    expect(or.models, isNotEmpty);

    final provider = or.toProvider('sk-or-test');
    expect(provider.name, 'OpenRouter');
    expect(provider.baseUrl, or.baseUrl);
    expect(provider.apiKey, 'sk-or-test');
    expect(provider.models, or.models);
    expect(provider.builtIn, isTrue);
    expect(provider.id, startsWith('preset_openrouter_'));
  });

  test('fromProvider retrouve le preset', () {
    final preset = CloudPreset.presets.first;
    final provider = preset.toProvider('k');
    expect(CloudPreset.fromProvider(provider)?.id, preset.id);
  });
}