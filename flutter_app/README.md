# aura_app

A new Flutter project.

## Navigateur et Playwright sous Windows

Les pages demandées à l'agent s'ouvrent dans le dock WebView2. L'outil
Playwright agit sur cette même page, y compris lorsqu'elle est détachée puis
rattachée. WebView2 utilise le runtime Microsoft Edge ; Google Chrome ne peut
pas remplacer directement ce moteur embarqué.

Node.js et la dépendance Playwright du `package.json` à la racine sont
nécessaires. Depuis la racine du dépôt, exécuter `npm install` si les
dépendances ne sont pas encore installées. Le runtime WebView2 doit également
être installé.

Pour permettre la connexion Playwright, AURA active un port CDP local dynamique
lors de l'initialisation de WebView2. Ce port n'est pas authentifié : d'autres
processus locaux peuvent accéder aux pages et les contrôler tant que la
WebView est active. Ne pas utiliser cette fonctionnalité sur une machine
partagée non fiable.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
