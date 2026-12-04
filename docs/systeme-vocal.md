# Système vocal d'AURA — Architecture Full-Duplex Unifiée (v2)

Ce document décrit l'architecture vocale unifiée d'AURA : un seul mode full-duplex utilisant un sidecar Python pour le pipeline audio continu.

---

## 1. Architecture Unifiée

**Un seul mode vocal** : Pipeline streaming full-duplex avec sidecar Python

```
┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│  Microphone │───▶│    VAD      │───▶│  Whisper    │───▶│    LLM      │───▶│   Kokoro    │
│  (16 kHz)   │    │  (Silero)   │    │ (faster-    │    │ (chat_      │    │   TTS       │
└─────────────┘    └─────────────┘    │  whisper)   │    │  _composer) │    │ (streaming) │
       ▲                               └─────────────┘    └─────────────┘    └──────┬──────┘
       │                                                                  │
       │                         ┌─────────────┐                           │
       └────────────────────────▶│  Barge-in   │                           │
                                 │  Detection  │                           │
                                 └─────────────┘                           │
                                                                      ▼
                                                             ┌─────────────┐
                                                             │  Haut-parleur│
                                                             │  (24 kHz)    │
                                                             └─────────────┘
```

### Composants clés

| Composant | Technologie | Rôle |
|-----------|-------------|------|
| **VAD** | Silero VAD (Python) | Détection activité vocale continue, seuil configurable |
| **ASR** | faster-whisper (Python) | Transcription streaming, modèles tiny→large-v3 |
| **LLM** | llama-server (Rust) | Modèle de raisonnement (local GGUF ou cloud) |
| **TTS** | Kokoro ONNX (Python) | Synthèse vocale streaming, 54 voix multilingues |
| **Barge-in** | VAD continu | Interruption naturelle pendant la synthèse |

### Deux modèles chargés en permanence
1. **Modèle de raisonnement** : Choisi dans le `chat_composer` (local via llama-server ou cloud)
2. **Modèle TTS** : Kokoro via sidecar (voix, langue, vitesse configurables)

---

## 2. Pourquoi un sidecar Python ?

| Contrainte | Solution |
|------------|----------|
| **faster-whisper** | Pas de binding Flutter officiel, streaming natif Python |
| **Kokoro TTS streaming** | Support natif streaming chunks, pas dans flutter_tts |
| **Silero VAD temps réel** | Inférence PyTorch < 1ms, pas de port Dart |
| **Full-duplex vrai** | Threads audio séparés (input/output), pas de blocage Flutter |
| **Modèles swappables** | Mise à jour Whisper/Kokoro sans recompiler l'app Flutter |

---

## 3. Flux de conversation naturelle (type humain)

```
Utilisateur parle
       │
       ▼
VAD détecte parole → Whisper transcrit en streaming
       │
       ▼
LLM génère réponse token par token (streaming)
       │
       ▼
Kokoro synthétise chunk par chunk → Haut-parleur
       │
       ▼
[Si utilisateur parle pendant TTS] → VAD détecte → Coupe TTS → Nouveau tour
```

### Caractéristiques
- **Latence faible** : Streaming à chaque étape (pas d'attente fin de phrase)
- **Barge-in réel** : L'utilisateur coupe la réponse en parlant naturellement
- **VAD continu** : Écoute pendant la synthèse (seuil configurable 0.2-0.9)
- **Interruption propre** : Arrêt immédiat TTS, reprise écoute

---

## 4. Configuration utilisateur (Paramètres > Voix)

### Modèle de raisonnement (depuis chat_composer)
- **Provider** : Local / Cloud
- **Modèle** : Sélectionnable selon provider

### ASR (Whisper via sidecar)
- **Modèle** : tiny / base / small / medium / large-v3 / large-v3-turbo
- **Device** : CUDA / CPU
- **Compute Type** : float16 / int8 / float32
- **Langue** : fr, en, es, de, it, pt, ja, ko, zh, ru, ar, hi

### TTS (Kokoro via sidecar)
- **Langue** : fr, en, es, de, ja, zh (54 voix disponibles)
- **Voix** : Liste filtrée par langue (ex: af_heart, af_bella, am_adam pour fr)
- **Vitesse** : 0.5x - 2.0x

### VAD & Barge-in
- **Sensibilité** : 0.2 (très sensible) → 0.9 (peu sensible)
- **Barge-in** : Activé/Désactivé

---

## 5. Implémentation technique

### Fichiers créés/modifiés

| Fichier | Rôle |
|---------|------|
| `flutter_app/sidecar/aura_voice_sidecar.py` | Sidecar Python full-duplex |
| `flutter_app/sidecar/requirements.txt` | Dépendances Python |
| `flutter_app/lib/services/voice_sidecar_service.dart` | Client WebSocket Flutter |
| `flutter_app/lib/services/voice_settings.dart` | Nouveaux settings simplifiés |
| `flutter_app/lib/Parametres/Parametres/duplex_voice_page.dart` | UI simplifiée |
| `flutter_app/lib/main.dart` | Intégration VoiceSidecarService |

### Communication Flutter ↔ Sidecar
- **WebSocket** : `ws://127.0.0.1:8765`
- **Messages** : JSON bidirectionnel
- **Types** : `started`, `transcript`, `interrupted`, `tts_start`, `tts_end`, `audio_chunk`, `error`, `config`, `interrupt`, `tts`

### Démarrage du sidecar
```dart
await _voiceSidecar.start(
  modelsDir: _modelsDir,
  onTranscript: _queueVoiceTranscript,
  onInterruption: () => _stopGeneration(),
  whisperModel: settings.whisperModel,
  ttsVoice: settings.ttsVoice,
  ttsLang: settings.ttsLanguage,
  vadThreshold: settings.vadSensitivity * 0.02,
  bargeInEnabled: settings.bargeInEnabled,
  llmModel: settings.model,
);
```

---

## 6. Modèles supportés

### Whisper (ASR) - faster-whisper
| Modèle | Taille | Vitesse | Précision |
|--------|--------|---------|-----------|
| tiny | 39 MB | ~32x | Faible |
| base | 74 MB | ~16x | Moyenne |
| **small** | **244 MB** | **~6x** | **Bonne** |
| medium | 769 MB | ~2x | Haute |
| large-v3 | 1550 MB | ~1x | Très haute |
| large-v3-turbo | 809 MB | ~4x | Haute |

**Recommandé** : `small` (équilibré) ou `large-v3-turbo` (rapide et précis)

### Kokoro (TTS) - 54 voix
| Langue | Voix féminines | Voix masculines |
|--------|----------------|-----------------|
| **Français** | af_heart, af_bella, af_nicole, af_sarah | am_adam, am_michael |
| **English** | af_sky, af_nova, af_alloy | am_onyx, am_echo, am_fable |
| **Español** | ef_dora | em_alex |
| **Deutsch** | gf_anna | gm_hans |
| **日本語** | jf_alpha | jm_kumo |
| **中文** | zf_xiaobei | zm_yunjian |

---

## 7. Avantages de l'architecture unifiée

| Aspect | Avant (Pipeline + S2S) | Après (Unifié) |
|--------|------------------------|----------------|
| **Modes** | 2 (Pipeline, S2S) | 1 (Full-duplex) |
| **ASR** | Whisper.cpp / Fluid Speech | faster-whisper (streaming) |
| **TTS** | Natif / Qwen3-TTS / Chatterbox | Kokoro (streaming, 54 voix) |
| **Barge-in** | Partiel (écho cancellation) | Vrai (VAD continu) |
| **Latence** | ~2-3s (attente fin phrase) | ~500ms (streaming) |
| **Voix FR** | Limitée (TTS natif) | 6 voix FR natives |
| **Maintenance** | 2 codepaths complexes | 1 codepath unifié |
| **Modèles** | Liés à llama.cpp | Indépendants (Python) |

---

## 8. Contraintes et limites

| Limite | Impact | Mitigation |
|--------|--------|------------|
| **Sidecar Python** | Dépendance Python + modèles | Bundle sidecar dans distribution |
| **VRAM** | Whisper + Kokoro + LLM | Quantization int8, offload CPU |
| **Windows** | Python installation requise | Embedded Python ou installer |
| **Latence réseau** | WebSocket localhost | ~1ms, négligeable |
| **Modèles lourds** | large-v3 = 1.5 GB | Default small (244 MB) |

---

## 9. Migration depuis l'ancienne architecture

### Supprimé
- `DuplexVoiceSettings` (remplacé par `VoiceSettings`)
- `DuplexVoiceService` (remplacé par `VoiceSidecarService`)
- `S2SVoiceService` (plus de mode S2S natif)
- Mode `pipeline` / `s2s` toggle
- Fluid Speech Pro (remplacé par faster-whisper)
- `flutter_whisper_ggml`, `flutter_soloud` dependencies

### Ajouté
- `VoiceSettings` (simplifié)
- `VoiceSidecarService` (WebSocket client)
- `aura_voice_sidecar.py` (Python sidecar)
- `kWhisperModels`, `kKokoroVoices`, `kRecognitionLanguages` constants

---

## 10. Développement futur

- [ ] Support Piper TTS comme alternative à Kokoro
- [ ] VAD ONNX pour éviter PyTorch
- [ ] Modèles Whisper distillés (tiny.en, etc.)
- [ ] Clonage de voix via Kokoro speaker embeddings
- [ ] Support mobile (Android/iOS) via sidecar compilé

---

*Dernière mise à jour : 2026-12-03 — Architecture unifiée full-duplex avec sidecar Python*