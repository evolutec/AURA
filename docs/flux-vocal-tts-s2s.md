# Flux vocal AURA — TTS vs S2S

Ce document explique la différence entre les deux modes vocaux et **où intervient le LLM**.

> ⚠️ **Point clé** : dans les DEUX modes, il y a un **LLM au centre** (raisonnement).
> Le TTS n'est PAS un remplaçant du LLM — c'est uniquement la **sortie vocale**.
> Le LLM (cloud ou local) est choisi dans `chat_composer`, indépendamment du mode vocal.

---

## Mode TTS (simple)

```
┌──────────┐   ┌─────────────┐   ┌──────────────────┐   ┌─────────────┐
│  Micro   │──▶│  ASR         │──▶│  LLM (raisonneur) │──▶│  Moteur TTS  │
│ (voix)   │   │  (Whisper /  │   │  cloud OU local   │   │  (dictée)    │
│          │   │   Fluid)     │   │  [chat_composer]  │   │              │
└──────────┘   └─────────────┘   └──────────────────┘   └─────────────┘
                                                                  │
                                                                  ▼
                                                          ┌──────────────┐
                                                          │ Haut-parleur  │
                                                          └──────────────┘
```

### Ce qui est configurable en mode TTS
- **Moteur TTS uniquement** (dans `Paramètres > Voix`) :
  - Natif (OS) — SAPI/Windows, aucune modèle
  - Qwen3-TTS (llama.cpp) — modèle GGUF, voix FR natif, clonage
  - Chatterbox (llama.cpp) — modèle GGUF, 23 langues
- **LLM** : choisi dans `chat_composer` (cloud ou local) — PAS dans les options vocales
- **ASR** : implicite (Whisper par défaut) — PAS configurable en mode TTS

### En résumé
En mode TTS, tu ne vois QUE le **moteur TTS**. L'ASR et le LLM sont implicites
(ASR = Whisper, LLM = celui du composeur).

---

## Mode S2S (configurable entrée/sortie)

```
┌──────────┐   ┌─────────────┐   ┌──────────────────┐   ┌─────────────┐
│  Micro   │──▶│  Modèle      │──▶│  LLM (raisonneur) │──▶│  Modèle      │
│ (voix)   │   │  d'ENTRÉE    │   │  cloud OU local   │   │  de SORTIE   │
│          │   │  (config)    │   │  [chat_composer]  │   │  (config)    │
└──────────┘   └─────────────┘   └──────────────────┘   └─────────────┘
                                                                  │
                                                                  ▼
                                                          ┌──────────────┐
                                                          │ Haut-parleur  │
                                                          └──────────────┘
```

### Ce qui est configurable en mode S2S
- **Modèle d'entrée** (dans `Paramètres > Voix`) : LFM3 (audio→audio) ou ASR
- **Modèle de sortie** (dans `Paramètres > Voix`) : Qwen3-TTS / Chatterbox + voix
- **LLM** : choisi dans `chat_composer` (cloud ou local) — PAS dans les options vocales

### En résumé
En mode S2S, tu vois le **modèle d'entrée** ET le **modèle de sortie**.
Le LLM du milieu reste celui du composeur.

---

## Comparaison

| Aspect | Mode TTS | Mode S2S |
|---|---|---|
| **LLM au centre** | ✅ Oui (cloud/local) | ✅ Oui (cloud/local) |
| **ASR** | Implicite (Whisper) | Configurable (entrée) |
| **Sortie vocale** | Moteur TTS configurable | Modèle de sortie configurable |
| **Config dans options vocales** | Moteur TTS seul | Entrée + Sortie |
| **LLM choisi dans** | chat_composer | chat_composer |

---

## Important

- Le **LLM n'est jamais dans les options vocales** — il est toujours dans `chat_composer`.
- Le **TTS n'est pas un LLM** — c'est un moteur de synthèse vocale (SAPI ou modèle).
- La **S2S n'est pas sans LLM** — le LLM du milieu fait le raisonnement.
- La différence TTS/S2S = **ce qui est configurable** (TTS = moteur seul, S2S = entrée + sortie).