# AGENTS.md — AURA (Flutter + Rust core)

## Langue de l'agent
toujours repondre en francais

## Présentation du projet
AURA est un assistant IA multiplateforme (Android, iOS, Windows, Linux, macOS) construit avec Flutter, reposant sur un cœur Rust (`core/`) exposé via FFI (`flutter_app/lib/ffi_bindings.dart`). Il cible les LLM locaux et cloud, les agents, les skills, MCP, RAG, le sandbox, le contrôle d'appareil, les statistiques, et un mode serveur LLM. Voir `README.md` pour la spécification complète, `TASKS.md` pour la checklist d'implémentation, et `PLATEFORMS.md` pour les différences par plateforme.

## Structure du dépôt
- `core/` — crate Rust `aura-core` (détection matérielle, catalogue de modèles, gestionnaire de moteurs, FFI). Sorties de build dans `core/dist/` et `core/target/...`.
- `flutter_app/` — UI Flutter. Point d'entrée `lib/main.dart`. Bindings natifs dans `lib/ffi_bindings.dart` / `ffi_native.dart` / `ffi_stub.dart`. Services isolés dans `lib/services/` (ex. `app_ffi.dart` : chargement FFI + gestion d'erreurs). État extrait dans `lib/state/` (ex. `chat_controller.dart` : `ChangeNotifier` des chats/dock).
- `app/` — shell Electron (legacy, consomme `aura_node.node`).
- `Analyses/`, `Sources_inspiration/` — matériel de référence.

## Workflow de développement (Windows)
- Garder l'application Windows à l'écran en permanence pendant le développement.
- Lancer avec hot reload activé :
  ```
  cd flutter_app
  C:\Users\evolu\flutter\bin\flutter.bat run -d windows
  ```
- Après modification des fichiers Dart, appuyer sur `r` dans la console pour hot reload ou `R` pour hot restart afin de voir les changements immédiatement. Ne pas fermer la fenêtre ; la garder visible.
- La DLL native du cœur (`aura_core.dll`) doit être présente à côté de l'exécutable du runner (`build/windows/x64/runner/Debug/` ou `Release/`). La reconstruire avec :
  ```
  cd core
  cargo build --target x86_64-pc-windows-msvc --release -p aura-core
  ```
  puis copier `target/x86_64-pc-windows-msvc/release/aura_core.dll` dans le répertoire du runner Flutter.
- Lancer `flutter analyze` avant de committer ; zéro erreur requis.

## Architecture
- UI : Flutter + Material 3. L'état est géré dans des `StatefulWidget` (`AuraApp`, `HomePage`).
- Cœur : Rust `aura-core` via `dart:ffi`. Fonctions : `auraVersion`, `auraCatalogJson`, `auraHardwareJson`, `auraStringFree`.
- Persistance : `shared_preferences` (multiplateforme) pour les paramètres (langue, thème, barre latérale, agent/fournisseur/modèle, paramètres de génération, dossier des modèles, catégorie de paramètres).
- Abstractions de plateforme : `desktop_service.dart` (import conditionnel), `ffi_bindings.dart` (import conditionnel).
- Navigateur : WebView visible = `webview_flutter_windows` (WebView2/Edge, moteur Chromium). Playwright (`playwright_bridge.js`) utilise le **même moteur** via `channel: 'msedge'` (fallback Chromium bundlé). Les deux sont donc Chromium/Edge, unifiés.

## Conventions clés
- Pas de commentaires dans le code sauf demande explicite.
- Respecter le style existant (indentation 2 espaces, virgules trailing).
- Utiliser `const` quand possible ; éviter `const` avec des arguments non constants.
- Toutes les chaînes visibles par l'utilisateur passent par `_t(key)` avec les entrées dans `_translations`.
- Les paramètres sont persistés via `_savePrefs()` ; l'appeler après tout changement d'état qui doit survivre au redémarrage.
- La modale de paramètres utilise `StatefulBuilder` pour que la navigation de la barre latérale reconstruise le dialogue.

## Notes par plateforme
- Windows : `.dll` dans le répertoire du runner ; SmartScreen/AV peut bloquer les builds non signés.
- Android : `.so` par ABI ; permissions à l'exécution ; service de premier plan pour l'inférence.
- iOS/macOS : bibliothèques statiques (`.a`), Keychain, exception ATS loopback.
- Linux : `.so` dans le bundle ; AppImage/Flatpak.
- Web : mock `ffi_stub.dart` (pas de cœur natif).

## Tests
- `flutter analyze` (zéro erreur).
- `cargo test -p aura-core` (tests smoke du cœur).
- Manuel : lancer l'app Windows, vérifier la navigation de la barre latérale des paramètres, la persistance de la langue, la sélection du dossier des modèles locaux et le téléchargement.

## Règles
- Toute page/écran avec une liste de contenu long doit être rendue dans un `SingleChildScrollView` (ou `ListView`) pour éviter le "bottom overflowed".

## Système vocal (full voice)

Deux modes vocaux, sélectionnables dans `Paramètres > Voix`, pilotés par le bouton mode vocal du composeur. Le modèle de **raisonnement** (local/cloud) est choisi indépendamment dans `chat_composer` et n'est pas lié au moteur vocal.

### Mode Pipeline (recommandé)
`Micro → ASR (Whisper.cpp / Fluid Speech Pro) → LLM (local ou cloud) → TTS (natif plateforme via flutter_tts)`.
- ASR whisper : `flutter_whisper_ggml`, modèles `small-q5_1` / `medium-q5_0` / `large-v3-turbo-q5_0` (fichiers `ggml-<id>.bin`).
- ASR fluidSpeech : Fluid Speech Pro Q8_0 (desktop uniquement).
- VAD + barge-in + réduction bruit/écho côté client (`record`).

### Mode S2S (expérimental)
Voix-à-voix via WebSocket temps réel de `llama-server` (`/v1/realtime`, pcm16 16 kHz in / 24 kHz out, SoLoud).
- Modèle GGUF compatible S2S (repo + quant saisis librement, ex. `LiquidAI/LFM3-Omni-2B-GGUF` Q4_K_M).
- Événements : `session.update`, `input_audio_buffer.append/commit`, `response.create`, réception `response.audio.delta` / `response.audio_transcript.delta`.
- ⚠️ L'API realtime de llama.cpp ne supporte la **génération audio** que pour peu de modèles ; beaucoup d'omni GGUF (ex. Qwen2.5-Omni-3B) ne font qu'audio→texte. Si aucun audio reçu, message d'erreur explicite → utiliser le mode Pipeline.

### Téléchargement & gestion
- Modèles vocaux téléchargés via le **DownloadManager** partagé dans `modelsDir/voice/`.
- `_ensureVoiceModelFile()` (main.dart) : skip le téléchargement si le fichier existe déjà (nom/taille) → pas de re-téléchargement au redémarrage.
- Table des modèles S2S téléchargés dans les paramètres (taille + suppression).
- Repo S2S hors catalogue → fallback téléchargement direct HuggingFace par llama-server.

### Concurrence
S2S et modèles de chat locaux = processus `llama-server` séparés (ports distincts, instances indépendantes) → peuvent coexister. Limite = VRAM (les deux `-ngl 999`).

## Statut actuel
- Navigation de la barre latérale de la modale de paramètres corrigée.
- Toutes les catégories de paramètres ont des pages.
- Modèles locaux : sélecteur de dossier + téléchargement simulé.
- Les paramètres persistent après redémarrage.
- La DLL native du cœur se charge avec succès sur Windows.
- Système vocal : mode Pipeline (Whisper/Fluid + LLM + TTS) opérationnel ; mode S2S expérimental (dépend du modèle GGUF et du support realtime de llama.cpp).