# aura_app

A new Flutter project.

## Navigateur et Playwright sous Windows

Les pages demandées à l'agent s'ouvrent dans le dock WebView2. L'outil
Playwright agit sur cette même page, y compris lorsqu'elle est détachée puis
rattrapée. WebView2 utilise le runtime Microsoft Edge ; Google Chrome ne peut
pas remplacer directement ce moteur embarqué.

Activez l'outil Playwright dans les extensions et autorisez son utilisation
lorsque l'application le demande. Pour un modèle local comme pour un modèle
cloud, AURA crée d'abord la page dans le dock puis la transmet à Playwright.
Une action refusée ou un échec d'ouverture ne signifie pas que la page a été
ouverte.

Node.js et la dépendance Playwright du `package.json` à la racine sont
nécessaires. Depuis la racine du dépôt, exécuter `npm install` si les
dépendances ne sont pas encore installées. Le runtime WebView2 doit également
être installé.

Pour permettre la connexion Playwright, AURA active un port CDP local dynamique
lors de l'initialisation de WebView2. Ce port n'est pas authentifié : d'autres
processus locaux peuvent accéder aux pages et les contrôler tant que la
WebView est active. Ne pas utiliser cette fonctionnalité sur une machine
partagée non fiable.

## Mode vocal (Full-Duplex Unifié)

Architecture unique full-duplex via sidecar Python :

```
Micro → VAD (Silero) → Whisper (faster-whisper) → LLM (chat_composer) → Kokoro TTS → Speaker
     ▲                                                                     │
     └───────────────── Barge-in (VAD continu pendant TTS) ────────────────┘
```

**Deux modèles chargés en permanence :**
1. **Modèle de raisonnement** : choisi dans le `chat_composer` (local via llama-server GGUF ou cloud)
2. **Modèle TTS** : Kokoro ONNX via sidecar (54 voix multilingues, 6 FR natives, vitesse configurable)

**Caractéristiques :**
- **Vrai full-duplex** : streaming à chaque étape (VAD → ASR → LLM → TTS)
- **Barge-in naturel** : interruption en parlant pendant la synthèse (VAD continu)
- **Latence ~500ms** : pas d'attente fin de phrase
- **Modèles indépendants** : Whisper (tiny→large-v3-turbo) + Kokoro (54 voix) gérés par le sidecar Python

**Configuration (Paramètres > Voix) :**
- Modèle de raisonnement : local (GGUF) ou cloud
- ASR Whisper : tiny / base / small / medium / large-v3 / large-v3-turbo (device CUDA/CPU, compute float16/int8/float32)
- TTS Kokoro : langue (fr/en/es/de/ja/zh), voix (54 disponibles), vitesse (0.5x-2.0x)
- VAD Silero : sensibilité 0.2-0.9, barge-in activable/désactivable

**Sidecar Python** (`flutter_app/sidecar/aura_voice_sidecar.py`) :
- WebSocket `ws://127.0.0.1:8765` pour communication Flutter ↔ Python
- Dépendances : `faster-whisper`, `kokoro-onnx`, `silero-vad`, `websockets`, `sounddevice`, `torch`
- Lance automatiquement au démarrage du mode vocal

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.