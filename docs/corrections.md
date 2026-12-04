# Corrections et décisions d'architecture — AURA

Ce document trace les corrections majeures et décisions d'architecture pour éviter les régressions.

---

## 2026-12-03 : Architecture vocale unifiée full-duplex

### Correction : Suppression du mode S2S natif et unification

**Problème** : L'architecture précédente avait deux modes vocaux distincts :
- **Pipeline** : Micro → Whisper.cpp → LLM → TTS natif (flutter_tts)
- **S2S** : Micro → llama-server realtime (LFM3) → Haut-parleur

**Limites** :
- S2S limité à LFM3 (pas Qwen-Omni, Moshi, GLM-4-Voice, MiniCPM-o)
- Deux codepaths complexes à maintenir
- TTS natif : voix limitées, pas de streaming, pas de barge-in réel
- Fluid Speech Pro : desktop seulement, 941 MB

**Solution** : Architecture unifiée avec sidecar Python

```
Micro → VAD (Silero) → Whisper (faster-whisper) → LLM (chat_composer) → TTS (Kokoro) → Speaker
              │                                                         ▲
              └────────────── Barge-in (VAD continu) ──────────────────┘
```

**Changements** :
1. **Un seul mode vocal** : Full-duplex streaming
2. **Sidecar Python** : `aura_voice_sidecar.py` gère tout l'audio
3. **faster-whisper** : Streaming ASR, modèles tiny→large-v3-turbo
4. **Kokoro TTS** : Streaming, 54 voix multilingues (6 FR natives)
5. **Silero VAD** : Continu, seuil configurable, barge-in réel
6. **WebSocket** : Communication bidirectionnelle Flutter ↔ sidecar

**Fichiers modifiés** :
- `flutter_app/sidecar/aura_voice_sidecar.py` (nouveau)
- `flutter_app/sidecar/requirements.txt` (nouveau)
- `flutter_app/lib/services/voice_sidecar_service.dart` (nouveau)
- `flutter_app/lib/services/voice_settings.dart` (nouveau, remplace DuplexVoiceSettings)
- `flutter_app/lib/Parametres/Parametres/duplex_voice_page.dart` (refactoré)
- `flutter_app/lib/main.dart` (intégration VoiceSidecarService)
- `flutter_app/lib/settings_shell.dart` (adapté)
- `flutter_app/lib/l10n/app_*.arb` (nouvelles chaînes)

**Supprimé** :
- `DuplexVoiceSettings` et `DuplexVoiceService`
- `S2SVoiceService`
- Mode `pipeline` / `s2s` toggle
- Dépendances : `flutter_whisper_ggml`, `flutter_soloud`, `fluid_speech_service`

**Avantages** :
- Vrai full-duplex avec barge-in naturel
- Une seule architecture à maintenir
- Voix FR de qualité (Kokoro > TTS natif)
- Modèles ASR/TTS indépendants de llama.cpp
- Latence ~500ms vs ~2-3s avant

---

## 2026-12-03 : WebView CEF Migration (correction mémoire)

**État réel** : La WebView visible utilise `webview_flutter_windows` (WebView2/Edge, Chromium). Pas de `flutter_chromium_webview`/CEF dans le pubspec. Playwright (`playwright_bridge.js`) est unifié sur le même moteur via `channel: 'msedge'` (fallback Chromium bundlé). Les deux sont donc Chromium/Edge, unifiés.

**Correction** : La décision `webview_cef_migration` dans la mémoire était incorrecte — la migration CEF n'a pas eu lieu.

---

## 2026-12-03 : llama-server protocol

**Correction** : `llama_server.dart` utilise maintenant l'officiel `llama-server.exe` via HTTP, remplaçant le binaire custom.

---

## 2026-12-03 : Sandbox execution

**Correction** : L'exécution sandbox dispatch maintenant par langage (Node, Bun, Rust, React, HTML/CSS) au lieu d'être limitée à Python.

---

## 2026-12-03 : Tool browser pinned dock card

**Correction** : `tool_browser` épingle maintenant une carte dans le dock droit, s'ouvre automatiquement, WebView2 affiché, bulle de chat montre seulement le récapitulatif.

---

## 2026-12-03 : Persistent llama servers

**Correction** : Le chargement de modèle n'est pas sauvé avec le PID, llama-server n'attend pas (idle), les modèles ne sont pas restaurés au redémarrage. Adoption/détachement utilisé à la place.

---

## 2026-12-03 : Paramètres appearance files

**Correction** : `appearance.dart`, `page_settings.dart`, `settings_colors.dart` déplacés vers `flutter_app/lib/Parametres/Parametres/`.

---

## 2026-12-03 : Composer model selection

**Correction** : La sélection de modèle dans `ChatComposer` dépend du provider ; local affiche seulement modèles VRAM, cloud vide donne null.

---

## 2026-12-03 : Download manager root overlay

**Correction** : `DownloadManager` créé une fois dans `initState`, badge rendu par `DownloadManagerBadge` dans le root `MaterialApp`.

---

## 2026-12-03 : S2S single model IO reasoning

**Correction** : Moshi n'est pas supporté par llama.cpp ; seuls les modèles LFM3 sont compatibles S2S.

---

## 2026-12-03 : Tool browser observe before respond

**Correction** : Quand un `tool_browser` épinglé est demandé, appeler `tool_browser_observe` avant de répondre.

---

## 2026-12-03 : Browser fallback first turn only

**Correction** : Le fallback d'ouverture automatique du navigateur ne se déclenche qu'au premier tour (depth == 0) pour éviter les ouvertures en boucle.

---

## 2026-12-03 : Tool browser URL fallback

**Correction** : Si le modèle cite une URL sans appeler `tool_browser`, `main.dart` ouvre automatiquement le navigateur intégré (log FALLBACK browser).

---

## 2026-12-03 : Voice config persistence JSON

**Correction** : La config des modèles vocaux est persistée en JSON via SharedPreferences (volume faible, une entrée/modèle) ; SQLite réservé à historique/stats non requis.

---

## 2026-12-03 : Voice mode architecture diagram

**Correction** : Dans settings/mode vocal, afficher un schéma d'architecture avec flèches descendantes reflétant le mode choisi (TTS: Micro→ASR→LLM→TTS→Haut-parleur; S2S: Micro→modèle→Haut-parleur).

---

## 2026-12-03 : Contraintes vocales

- `voice_language_per_model_in_diagram_boxes` : Dans le diagramme du mode vocal, configurer la langue par modèle directement dans les boîtes.
- `voice_flow_must_consume_selected_options` : Le flux vocal doit réellement utiliser les modèles et langues sélectionnés dans les diagrammes, pas seulement les afficher.
- `model_presence_indicator_download` : Dans les sélecteurs de modèles/moteurs, afficher une coche verte si le modèle est présent sur la machine et rouge s'il est absent, avec option de téléchargement.
- `voice_model_selection_in_diagram` : En settings/mode vocal, la sélection des modèles doit se faire directement dans les diagrammes d'architecture, pas dans des champs séparés.
- `voice_model_settings_selectable_per_phase` : Les settings du modèle vocal doivent rendre chaque option sélectionnable et afficher clairement ce qui est choisi à chaque phase du pipeline.
- `classic_pipeline_component_chain` : Le pipeline classique (TTS) est : Micro → ASR (Whisper) → LLM (modèle cloud ou local) → TTS (Kokoro) → Haut-parleur.

---