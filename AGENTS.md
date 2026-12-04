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

## Système vocal (architecture cible découplée — full-duplex)

> **Principe directeur : le cerveau, les agents et la chaîne audio sont
> indépendants et interchangeables.** Le full-duplex ne repose PAS sur un
> modèle omni unique : il résulte de la coordination temps réel de l'écoute,
> de la transcription, de l'orchestration, du streaming textuel, de la
> synthèse vocale et de l'annulation.

AURA est l'**unique interlocuteur** de l'utilisateur. Il reçoit des entrées
texte/vocales/multimodales, décide de répondre directement ou de déléguer à
des spécialistes, puis produit une réponse unifiée diffusée **en parallèle**
à l'écrit (interface) et à l'oral (TTS). L'utilisateur peut interrompre à
tout moment (barge-in) : arrêt immédiat de la lecture audio + de la diffusion
de l'ancienne réponse, puis traitement de la nouvelle intervention.

### Composants (chaîne logique)

```
TEXTE/FICHIERS ─┐
                ├─► INPUT NORMALIZER ─► AURA CORE (cerveau, LLM configurable)
MICRO ─► AUDIO GATEWAY ─► ASR ENGINE ─┘         │
        (capture, VAD, barge-in, AEC)           ├─► RÉPONSE DIRECTE
                ▲                               └─► AGENT MANAGER ─► AGENTS SPÉCIALISÉS
                │                                       (raisonnement, code, vision,
                │                                        recherche, données/SQL)
                │                                                │
                └────────── RESPONSE COMPOSER ◄──────────────────┘
                                   (synthèse, validation, formulation)
                                          │
                     ┌────────────────────┴────────────────────┐
              TEXT STREAM                                   TTS GATEWAY
           (vers l'interface)                              (Kokoro par défaut)
                                                               │
                                                          AUDIO STREAM
                                                               │
                                                          CLIENT AURA
                                                     (affichage + lecture audio)
```

### Rôles
- **Client AURA** : capture micro, envoi des flux, affichage transcription +
  réponse, lecture audio progressive (file de lecture vidée sur interruption),
  commandes d'interruption/annulation.
- **Audio Gateway** : point d'entrée/sortie audio temps réel. Capture,
  sessions, normalisation de format, VAD, détection de prise de parole
  pendant que le TTS parle, transmission des segments à l'ASR, purge des flux
  sortants sur interruption. Prévoir AEC ou recommander un casque.
- **ASR Engine** (indépendant du LLM) : **Whisper large-v3 via faster-whisper**
  (choix initial). Transcription française, détection de langue, segments
  partiels/finalisés horodatés. Distinguer provisoire vs finalisé.
- **AURA Core — orchestrateur central** : seul composant qui dialogue avec
  l'utilisateur. Comprend l'intention, décide réponse directe vs plan,
  sélectionne agents/modèles, transmet des tâches structurées à l'Agent
  Manager, suit sans bloquer, analyse les résultats, produit la réponse
  finale, alimente texte + voix. **Modèle interchangeable** (candidat initial
  famille Qwen pour instruction/raisonnement/tool calling ; choix final selon
  matériel/tests). Ne pas confondre avec l'ASR ou le TTS.
- **Agent Manager** : registre des agents/capacités, sélection modèle/endpoint,
  exécution parallèle/séquentielle, délais/erreurs/retries, suivi, retour au
  Core, annulation individuelle/collective, limites de concurrence. Les agents
  ne répondent jamais directement à l'utilisateur ; ils renvoient des
  résultats structurés + preuves + fichiers + état.
- **Response Composer** : synthèse des résultats, suppression des répétitions,
  cohérence, mise en forme, découpage en unités pour la lecture vocale. Préserve
  le sens ; adaptations orales sans modifier la réponse affichée.
- **TTS Gateway — Kokoro** (défaut) : isolé derrière une interface de service
  (remplaçable sans toucher au Core). Config : moteur, langue, voix (FR
  `ff_siwis` si dispo), débit, volume, format/fréquence, taille de blocs.
  Reçoit des **segments** (pas la réponse entière), génère des blocs audio
  successifs transmis dans l'ordre.

### Streaming simultané texte + voix
Le Core émet du texte progressif → le client affiche immédiatement → un
*chunk/sentence splitter* identifie des segments → segments envoyés au TTS →
blocs audio renvoyés au client → mis en file et lus dans l'ordre. Compromis
latence/qualité prosodique (segments trop courts = voix hachée ; trop longs =
latence).

### Full-duplex & interruption (barge-in)
1. Client/Gateway émet `BARGE_IN` ; 2. la session invalide la réponse en cours ;
3. le client arrête la lecture et vide sa file ; 4. le TTS arrête la génération ;
5. le flux texte sortant est fermé ; 6. la génération du Core est annulée si
active ; 7. les tâches d'agents inutiles sont annulées (politique) ; 8. la
nouvelle entrée est transcrite/traitée.
Distinctions : **interruption de sortie** (stop texte+audio immédiat),
**annulation de génération** (arrêt LLM si l'API le permet), **annulation
d'agents** (tâches devenues inutiles), **conservation du travail utile**.
**Protection sorties tardives** : chaque tour a `turn_id`/`epoch` ; tout
événement de sortie les porte ; après interruption, client + backend rejettent
les événements d'un ancien tour. L'arrêt client doit être immédiat même si le
fournisseur ne sait pas annuler son calcul serveur.

### Cycle de vie (états indépendants, non exclusifs)
`IDLE`, `LISTENING`, `TRANSCRIBING`, `THINKING`, `DELEGATING`, `RESPONDING`,
`SPEAKING`, `INTERRUPTED`, `ERROR`. Gérer des états séparés pour l'entrée
audio, le Core, les agents et la sortie (AURA peut parler ET écouter).

### Contrat d'événements (WebSocket au départ)
`audio.input`, `vad.speech_started`, `vad.speech_ended`, `asr.partial`,
`asr.final`, `conversation.input`, `core.response.started`, `core.text.delta`,
`agent.task.created/progress/completed/cancelled`, `tts.request`,
`tts.audio.chunk`, `response.interrupt`, `response.cancelled`,
`response.completed`. Chaque événement inclut au minimum `session_id`,
`turn_id`, `event_id`, horodatage (+ `task_id` pour les tâches).

### API interne (interfaces stables, remplaçables)
`ASR.transcribeStream(audioStream, options)`,
`TTS.synthesize(text, voiceConfig, signal)`,
`LLM.generate(messages, tools, options, signal)`,
`AgentManager.createTask(agent, input, context)` / `cancelTask(taskId)`,
`SessionManager.interrupt(sessionId, turnId)`, `ModelRegistry.listModels()`.
Toute génération longue accepte un mécanisme d'annulation (AbortSignal/équivalent).

### Configuration utilisateur
- **Paramètres > Voix** : mode (texte/vocal/full-duplex), micro, moteur ASR,
  langue, moteur TTS, voix Kokoro, débit/volume, lecture auto, seuil VAD &
  délai fin de parole, périphériques micro/sortie, comportement d'interruption,
  couper le micro sans quitter la conversation.
- **Paramètres > Core** : **modèle Core (cerveau/orchestrateur)**, modèles
  disponibles, rôles/capacités des agents, endpoints locaux/distants, limites
  de concurrence, délais, politique d'annulation.

### Sécurité & robustesse
Secrets côté backend (jamais dans le client), permissions micro/fichiers,
limite taille/type des pièces jointes, délais max des agents, journalisation
sans enregistrement audio systématique, désactivation de l'écoute, isolation
des sessions, rejet des sorties d'un tour annulé, réponse de secours si
ASR/Core/Kokoro indisponible.

### Plan de réalisation (phases)
1. Socle conversationnel (session, WebSocket, Core LLM configurable, texte +
   streaming, historique). 2. Voix entrante (micro, VAD, ASR faster-whisper FR,
   transcription affichée). 3. Voix sortante (Kokoro, voix, découpage, génération
   par segments, lecture progressive). 4. Interruption (barge-in, purge buffers,
   annulation Core/TTS, turn_id/rejet sorties tardives). 5. Orchestration
   multi-agents (registre, tool calling, parallèle, suivi, annulation sélective).
   6. Full-duplex avancé (écoute pendant lecture, AEC, chevauchements, réponses
   intermédiaires). 7. Multimodal étendu (images/OCR, documents, vidéos).

### État actuel vs cible (important)
Le code actuel est encore **centré LFM3-Omni-2B** (modèle omni unique ASR+LLM+
TTS+vision, runtime `llama-tts`, FFI `aura_orchestrator_*`). La cible ci-dessus
découple ces rôles. La migration se fait par étapes (voir `TASKS.md`), en
préservant les interfaces. LFM3-Omni reste utilisable comme **candidate** au
rôle de Core, mais n'est plus imposé comme unique modèle.

### FFI & outils (existant, conservé)
`core/crates/aura-core/src/ffi.rs` : `aura_orchestrator_create/free/load/
register_specialist/query/query_mode/query_delegated/query_delegated_parallel/
query_multimodal/query_with_tools/continue_with_tools/last_tool_calls_json/
transcribe/synthesize/set_audio_runtime/register_tool/register_builtin_tool/
status_json`. `ToolRegistry` (nom → handler + schema JSON), `parse_tool_calls()`.
Outils builtins `calculator`/`echo` ; externes exécutés côté Dart puis
réinjectés via `continue_with_tools`. Spécialistes locaux GGUF (math/knowledge/
code), délégation parallèle (threads + mpsc) ou séquentielle.

### Sidecar Python
**Supprimé.** `flutter_app/sidecar/` et `flutter_app/assets/sidecar/` effacés.
`build_all.bat` est Flutter-only (build + copie `aura_core.dll`). La cible
réintroduira des services ASR (faster-whisper) et TTS (Kokoro) derrière des
interfaces, sans dépendance Python figée côté runtime.

## Statut actuel
- Navigation de la barre latérale de la modale de paramètres corrigée.
- Toutes les catégories de paramètres ont des pages (dont **Core** et **Modèle vocal**).
- Modèles locaux : sélecteur de dossier + téléchargement (dont mmproj LFM3).
- Les paramètres persistent après redémarrage.
- La DLL native du cœur se charge avec succès sur Windows.
- Implémentation actuelle : orchestrateur LFM3-Omni-2B (ASR+LLM+TTS+vision natifs),
  tool calling + spécialistes (locaux/cloud), délégation parallèle, multimodal,
  runtime audio llama-tts, barge-in.
- **En cours de migration** vers l'architecture cible découplée (Core LLM
  interchangeable, ASR Whisper/faster-whisper, TTS Kokoro, Agent Manager,
  Response Composer, Audio Gateway, contrat d'événements, full-duplex par
  coordination). Voir `TASKS.md` pour la gap-analysis et le plan.