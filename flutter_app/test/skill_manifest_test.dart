import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/skills/skill_manifest.dart';

void main() {
  test('manifeste : provenance, version, permissions et consentement', () {
    final m = SkillManifest(
      id: 'skill_git',
      name: 'Git',
      version: '1.2.0',
      source: 'registry://aura/skills/git',
      description: 'Aide Git',
      permissions: {'fs.read', 'shell.git'},
      loadedAt: DateTime(2026, 1, 1),
    );
    expect(m.provenanceLabel(), contains('v1.2.0'));
    expect(m.provenanceLabel(), contains('registry://aura/skills/git'));
    expect(m.hasConsent({'fs.read'}), isFalse);
    expect(m.hasConsent({'fs.read', 'shell.git'}), isTrue);
  });

  test('store : enregistrement + sérialisation', () {
    final store = SkillManifestStore();
    store.register(SkillManifest(
      id: 's1',
      name: 'S1',
      version: '0.1.0',
      source: 'local',
      loadedAt: DateTime(2026, 1, 1),
    ));
    final restored = SkillManifestStore.fromJson(
      (store.toJson()),
    );
    expect(restored.items.length, 1);
    expect(restored.get('s1')?.version, '0.1.0');
  });
}