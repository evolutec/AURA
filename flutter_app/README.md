# aura_app

A new Flutter project.

## Navigateur et Playwright sous Windows

Les pages demandées à l'agent s'ouvrent dans le dock WebView2. L'outil
Playwright agit sur cette même page, y compris lorsqu'elle est détachée puis
rattachée. WebView2 utilise le runtime Microsoft Edge ; Google Chrome ne peut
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

## Mode vocal

Le mode vocal propose deux pipelines. Le pipeline classique combine Whisper ou
Fluid Speech Pro (ASR), le modèle de chat AURA sélectionné et la synthèse vocale
du système. Le mode S2S utilise un modèle GGUF compatible avec le WebSocket
temps réel de llama.cpp; LFM3-Omni est proposé par défaut, et un dépôt Hugging
Face public compatible peut être essayé dans les paramètres. L'audio est
transcrit localement; dans le pipeline classique, le texte peut être envoyé au
fournisseur de chat sélectionné s'il est cloud. Les premiers téléchargements
nécessitent Internet.
Qwen2.5-Omni en GGUF est actuellement limité à l'audio entrant dans ce runtime,
et Fluid Speech Pro est un moteur ASR, pas un modèle voix-à-voix. La saisie
vocale du bouton micro reste indépendante du mode vocal.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
