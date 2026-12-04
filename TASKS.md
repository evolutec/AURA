# TASKS.md — Gap-analysis & plan : architecture découplée full-duplex

> Ce fichier confronte le **code actuel** (vérifié le 2026-12-04) à l'**architecture
> cible découplée** décrite dans `AGENTS.md` (« Système vocal »). Les cases `[x]`
> indiquent un travail réellement présent et compilé ; `[ ]` un travail à faire.

## Principe directeur (cible)
Le cerveau (Core LLM), les agents et la chaîne audio sont **indépendants et
interchangeables**. Le full-duplex résulte de la **coordination temps réel**
(écoute, transcription, orchestration, streaming texte, synthèse vocale,
annulation) — **pas** d'un modèle omni unique.

## État actuel (vérifié)
- **Monolithe LFM3-Omni-2B** : un seul modèle fait ASR + LLM + TTS + vision.
  - `core/crates/aura-core/src/orchestrator.rs` : `ModelOrchestrator` (load,
    register_specialist, query, query_delegated, query_delegated_parallel,
    query_multimodal, query_with_tools, continue_with_tools, transcribe,
    synthesize, set_audio_runtime, interrupt, status).
  - `core/crates/aura-core/src/audio/` : `OmniAudioRuntime` + `LlamaTtsRuntime`
    (binaire `llama-tts`, ASR `llama-mtmd-cli`).
  - `core/crates/aura-core/src/tools/` : `ToolRegistry`, `parse_tool_calls`.
  - FFI `aura_orchestrator_*` complet dans `ffi.rs`.
  - Dart : `lib/core/orchestrator.dart` (wrapper FFI + `initAuraOrchestrator`).
- **Pas de** WebSocket/contrat d'événements, **pas de** Agent Manager générique,
  **pas de** Response Composer explicite, **pas de** Audio Gateway unifié,
  **pas de** ASR Whisper/faster-whisper, **pas de** TTS Kokoro branché (Kokoro
  téléchargeable mais non branché au pipeline), **pas de** turn_id/epoch.
- `flutter_app/sidecar/` supprimé ; `build_all.bat` Flutter-only.
- Paramètres : page **Core** (modèle principal câblé + persisté `core_model`),
  page **Modèle vocal** (allégée), Kokoro téléchargeable.

---

## Phase 0 — Socle (déjà en place / à consolider)
- [x] Orchestrateur natif + FFI `aura_orchestrator_*`.
- [x] Tool calling + spécialistes locaux/cloud + délégation parallèle.
- [x] Multimodal (audio+image+texte) via LFM3-Omni.
- [x] Runtime audio `llama-tts` branché au démarrage.
- [x] Page Core : sélecteur de **modèle Core** câblé, persisté (`core_model`) et
      rechargement de l'orchestrateur au changement.
- [x] Documentation `AGENTS.md` mise à jour vers l'architecture cible.
- [ ] Consolider le contrat d'événements (voir Phase 1) au-dessus de l'existant.

## Phase 1 — Contrat d'événements & cycle de vie (WebSocket)
Gap : aucun bus d'événements ; appels FFI directs, synchrones.
- [x] Définir le schéma d'événements (`session_id`, `turn_id`, `event_id`,
      horodatage, `task_id` pour tâches) — `lib/services/voice/orchestrator_event.dart`.
- [x] Événements : `audio.input`, `vad.speech_started/ended`, `asr.partial/final`,
      `conversation.input`, `core.response.started`, `core.text.delta`,
      `agent.task.created/progress/completed/cancelled`, `tts.request`,
      `tts.audio.chunk`, `response.interrupt/cancelled/completed`.
- [x] Transport WebSocket (local) + bus in-process par défaut
      (`lib/services/voice/ws_relay.dart` + `event_bus.dart`).
- [x] Machine à états : `IDLE, LISTENING, TRANSCRIBING, THINKING, DELEGATING,
      RESPONDING, SPEAKING, INTERRUPTED, ERROR` (états **indépendants**) —
      `lib/services/voice/conversation_state.dart`.
- [x] `turn_id`/`epoch` portés par tout événement (`TurnManager.stamp`).
- [x] Rejet des sorties d'un ancien tour après interruption (client + backend) —
      `TurnManager.isStaleEvent` + `EventBus.rejectStale`.
- [x] Tests : `test/voice_events_test.dart` (12 tests, tous verts).
- [x] **Câblage pipeline** : `voice_sidecar_service.dart` émet
      `vad.speech_started/ended`, `audio.input`, `asr.final`,
      `conversation.input`, `tts.request`, `response.interrupt/cancelled` et
      pilote `ConversationStateMachine` + `TurnManager` ; `main.dart` ouvre un
      tour pour les envois texte et émet `response.cancelled` sur
      `_stopGeneration`. (Les événements `core.*`/`agent.*` seront émis en
      Phases 5–6.)

## Phase 2 — ASR Engine découplé (Whisper / faster-whisper)
Gap : ASR = LFM3-Omni natif (monolithique). Cible : ASR indépendant.
- [x] Interface `ASR.transcribeStream(audioStream, options)` derrière un service
      (`lib/services/voice/asr_engine.dart` : `AsrEngine` + `AsrRouter` + `AsrOptions`).
- [x] Intégrer Whisper large-v3 via whisper.cpp (sans Python) : transcription FR,
      langue configurable (`whisper_asr_engine.dart`, `ggml-<size>.bin`).
      (faster-whisper/Python reste une alternative derrière la même interface.)
- [x] Brancher l'ASR sur le bus d'événements (`asr.final` émis dans `_transcribeSegment`).
- [x] Conserver LFM3-Omni ASR comme **fallback** (`lfm3_asr_engine.dart`, ordre via préférence).
- [x] Réglages Paramètres > Voix : moteur ASR (auto/whisper/lfm3), langue, modèle
      (`VoiceSettings.asrEngine`, `duplex_voice_page.dart`).

## Phase 3 — TTS Gateway découplé (Kokoro)
Gap : TTS = LFM3-Omni natif ; Kokoro téléchargeable mais non branché.
- [x] Interface `TTS.synthesize(text, voiceConfig, signal)` (annulable)
      (`lib/services/voice/tts_engine.dart` : `TtsEngine` + `TtsRouter` + `TtsSignal`).
- [x] Brancher Kokoro (FR `ff_siwis`) : blocs audio successifs
      (`kokoro_tts_engine.dart`, binaire `kokoro-tts` optionnel).
- [x] Découpage par segments (chunk/sentence splitter) → `tts.audio.chunk`
      (`splitTtsSegments`, émission `tts.request` dans `speak()`).
- [x] Lecture audio progressive (file de lecture) via `audioplayers`
      (`tts_player.dart` : `WavAudioPlayer`, ajout `audioplayers` au pubspec).
- [x] Réglages : moteur TTS (auto/kokoro/lfm3), voix, débit, langue
      (`VoiceSettings.ttsEngine`, `duplex_voice_page.dart`).
- [x] Conserver LFM3-Omni TTS comme **fallback** (`lfm3_tts_engine.dart`).
      (volume/format/fréquence avancés à affiner.)

## Phase 4 — Audio Gateway & barge-in
Gap : capture/VAD/barge-in partiellement dans `voice_sidecar_service.dart`
(stop/interrupt OK), mais pas de Gateway unifié ni AEC.
- [x] `AudioGateway` : cœur VAD pur `VadGate` (`lib/services/voice/audio_gateway.dart`)
      (capture via `record`, normalisation PCM 16 kHz, détection parole pendant TTS,
      purge des flux sortants sur interruption).
- [x] Intégrer VAD (RMS) + seuil/délai fin de parole réglables
      (`VadConfig`, `vadSensitivity`). (Silero = évolution possible derrière `VadGate`.)
- [x] AEC (`echoCancel` dans `RecordConfig`) + recommandation casque
      (`VoiceSettings.echoCancellation`, toggle Paramètres > Voix).
- [x] Émettre `vad.speech_started/ended` et `barge.in` sur le bus.
- [x] Séquence d'interruption complète (étapes 1→8) dans `interrupt()`.

## Phase 5 — Agent Manager & Response Composer
Gap : délégation via `query_delegated*` (spécialistes figés), pas de registre
générique ni de composer explicite.
- [x] `AgentManager` : registre agents/capacités, exécution parallèle/séquentielle,
      annulation, concurrence, retries (`AgentManager.maxRetries`/`retryDelay`)
      (`lib/services/voice/agent_manager.dart`).
      (sélection modèle/endpoint via `AgentSpec.model/endpoint` transmis à l'executor.)
- [x] `AgentManager.createTask(agent, input, context)` / `cancelTask(taskId)` / `cancelAll()`.
- [x] Événements `agent.task.*` émis via `onTask` (les agents ne répondent pas au client).
- [x] `ResponseComposer` : synthèse, déduplication, cohérence, découpage lecture
      (`lib/services/voice/response_composer.dart`).
- [x] `LLM.generate(messages, tools, options, signal)` pour le Core (annulable)
      (`lib/services/voice/llm_core.dart` : `Llm` + `FunctionLlm`).
- [x] Câblage service : `_agents`/`_composer`, `delegate()`, émission `agent.task.*`.

## Phase 6 — Core LLM interchangeable (Qwen candidat)
Gap : Core imposé = LFM3-Omni ; sélecteur câblé mais l'audio runtime reste LFM3.
- [x] Sélecteur de modèle Core (persistance `core_model`, rechargement orchestrateur).
- [x] `ModelRegistry.listModels()` + endpoints locaux/distants
      (`lib/services/voice/model_registry.dart` : `ModelInfo`, `ModelKind.local/cloud`,
      `endpoint`, `capabilities`, `loaded`).
- [x] Charger le Core choisi (GGUF local ou endpoint cloud) via `LLM.generate`
      (`lib/services/voice/core_llm.dart` : `CoreLlm` injecte `activeCoreId`, délai max
      `CoreConfig.timeoutMs`, annulation `LlmSignal` ; câblé dans `voice_sidecar_service`
      via `_coreRegistry`/`_coreLlm`/`selectCore()`).
- [x] Découpler ASR/TTS du Core (le Core ne fait plus ASR/TTS si un ASR/TTS
      séparé est actif) — moteurs `AsrEngine`/`TtsEngine` indépendants (Phases 2–3).
- [x] Paramètres > Core : modèle, endpoints, limites concurrence, délais,
      politique d'annulation (`CoreConfig` {concurrency, timeoutMs, cancelPolicy}
      UI avancée dans `core_page.dart` `_configCard`, câblée via `settings_shell`
      et persistée dans `main.dart` `core_config`).

## Phase 7 — Full-duplex avancé
- [ ] Écoute pendant lecture (chevauchements), réponses intermédiaires.
- [ ] AEC, gestion des échos, politique de conservation du travail utile.
- [ ] Isolation des sessions, sécurité (secrets backend, permissions).

## Phase 8 — Multimodal étendu
- [ ] Images/OCR, documents, vidéos (au-delà de l'image+audio+texte actuel).

---

## Critères de validation (acceptation)
- [ ] Transcription FR correcte + détection de langue.
- [ ] Texte streamé avant la fin de génération.
- [ ] Kokoro produit de l'audio avant la fin (segments).
- [ ] Ordre texte/voix cohérent.
- [ ] Arrêt immédiat sur interruption (texte + audio).
- [ ] Aucune résurgence d'un ancien tour après interruption.
- [ ] Nouvelle demande traitée sans redémarrage.
- [ ] Agents sans blocage du Core (asynchrone).
- [ ] Intégration des résultats d'agents dans la réponse finale.
- [ ] TTS et Core remplaçables par configuration.

## Points d'attention
1. **Ne pas casser l'existant** : LFM3-Omni reste fonctionnel pendant la migration.
2. **Interfaces stables** : `ASR.transcribeStream`, `TTS.synthesize`,
   `LLM.generate`, `AgentManager.*`, `SessionManager.interrupt`,
   `ModelRegistry.listModels` — remplaçables sans toucher au Core.
3. **Annulation** : toute génération longue accepte un signal d'annulation.
4. **Lecteur audio** : `audioplayers` ajouté au `pubspec.yaml` pour la lecture
   des blocs WAV (Kokoro/LFM3 TTS) via `WavAudioPlayer`.
5. **VRAM/RAM** : Core + spécialistes + ASR + TTS doivent tenir ; décharger sinon.