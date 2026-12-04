# Conception technique — Persistance des modèles et continuité de session

Ce document décrit l'architecture de persistance et de reconnexion des modèles
(LLM locaux + modèles vocaux S2S) entre les redémarrages de l'application.

Il s'appuie sur l'existant : `LlamaServerProcess` (serverId + port fixe),
`_serverMeta` (SharedPreferences clé `servers`), `adopt()` et `_restoreServers()`.

---

## 1. Mécanisme de persistance : SQLite vs fichier (JSON/YAML)

### Comparaison

| Critère | SQLite | Fichier JSON/YAML |
|---|---|---|
| **Complexité** | Élevée (schéma, migrations, requêtes) | Faible (sérialisation/désérialisation) |
| **Performance** | Excellente sur gros volumes, requêtes indexées | Suffisante pour quelques dizaines d'entrées |
| **Concurrence** | Transactions ACID, verrous | Aucune (lecture/écriture globale) |
| **Portabilité** | Dépendance `sqflite` (natif par plateforme) | Aucune dépendance, pur Dart |
| **Lisibilité** | Binaire (non lisible sans outil) | Lisible, éditable à la main |
| **Migration** | Gestion de versions de schéma | Tolérant (champs optionnels) |
| **Cas d'usage** | Beaucoup de modèles, historique, stats | État de session, config, métadonnées |
| **Risque de corruption** | Faible (WAL, transactions) | Élevé si écriture interrompue |

### Recommandation : **Fichier JSON** (SharedPreferences) pour l'état de session

Le volume de données est faible (une entrée par modèle chargé : id, port, pid,
model, mmproj). JSON dans SharedPreferences est :
- **Persistant** après redémarrage.
- **Tolérant** (champs optionnels, fallback).
- **Sans dépendance** native supplémentaire.
- **Déjà en place** (clé `servers`).

**SQLite** serait justifié uniquement si on ajoutait : historique de sessions,
statistiques d'usage, journal des erreurs, files d'attente — ce qui n'est pas
le cas ici.

### Schéma JSON actuel (clé `servers`)

```json
[
  {
    "id": 0,                    // serverId stable (unique)
    "port": 64100,              // port fixe (résolution de conflits)
    "model": "Qwen3-4B-Q4_K_M.gguf",
    "mmproj": null,             // chemin mmproj optionnel
    "pid": 12345                // PID du process (si vivant)
  }
]
```

---

## 2. Gestion des process et stratégie de reconnexion

### 2.1 Protocole de mapping modèle ↔ PID

Chaque `LlamaServerProcess` reçoit un **`serverId` stable** (entier unique,
persisté). Le port est dérivé du serverId (`64100 + serverId * 7`) pour éviter
les conflits. Le mapping est stocké dans `_serverMeta` :

```dart
class _ServerMeta {
  final int id;        // serverId stable
  final int port;      // port fixe
  final String model;  // nom du fichier modèle
  final String? mmproj;
  final int? pid;      // PID (null si non démarré)
}
```

**À l'initialisation d'un serveur** :
1. `serverId` est alloué (`_nextServerId++`).
2. `port = 64100 + serverId * 7`.
3. Le process est lancé avec `-m <model> --mmproj <mmproj> --host 127.0.0.1 --port <port>`.
4. `_serverMeta[model] = _ServerMeta(id, port, model, mmproj, pid)`.
5. `_savePrefs()` sérialise `_serverMeta` dans SharedPreferences.

### 2.2 Logique de reconnexion au redémarrage

`_restoreServers()` (déjà en place) :

```
Pour chaque entrée de _serverMeta :
  1. Vérifie que le fichier modèle existe.
  2. Crée un LlamaServerProcess(serverId=entry.id, fixedPort=entry.port).
  3. Tente adopt(port) :
     - Si /health répond → le process est vivant → on l'adopte (pas de relance).
     - Sinon → le process a disparu.
  4. Si adopt échoue ET modèle chargé précédemment :
     - Relance avec le MÊME serverId/port → état restauré.
  5. Sinon → marqué "Stopped".
```

**Détection de process vivant** : `adopt()` appelle `_healthCheck(port)`
(GET `/health`). Si 200 → adopté. Sinon → à relancer.

### 2.3 Cycle de vie et relance automatique

- **Détection de terminaison** : `_procExited` (process exit event) + health check.
- **Relance** : si un modèle marqué "chargé" voit son process disparaître
  (VRAM libérée, crash), `_restoreServers()` ou un appel explicite le relance
  avec le même id/port.
- **Nettoyage** : à la fermeture, `sleep()` tue les process (libère VRAM) mais
  conserve `_serverMeta` → adopté au prochain lancement.

---

## 3. Restauration d'état multi-modèles

### Cas : 1 LLM local + 2 modèles vocaux (entrée S2S + sortie TTS)

```
Session avant fermeture :
  - LLM local     : serverId=0, port=64100, model=Qwen3-4B.gguf
  - S2S entrée    : serverId=1, port=64107, model=LFM3-Omni-2B.gguf (mmproj)
  - TTS sortie    : serverId=2, port=64114, model=Qwen3-TTS.gguf
```

### Workflow de restauration

1. **Chargement** : `_loadPrefs()` lit `_serverMeta` (3 entrées).
2. **Reconnexion** : `_restoreServers()` itère sur les 3 :
   - Pour chaque modèle, `adopt(port)` teste `/health`.
   - Process vivant → adopté (VRAM déjà occupée, pas de relance).
   - Process mort → relancé avec même id/port.
3. **Reconstruction** :
   - `_multiServers[LLM] = proc0` (LLM local).
   - `_s2sVoice` adopte son serveur (entrée S2S).
   - `_duplexVoice._llamaTts` adopte son serveur (sortie TTS).
4. **Vérification** : chaque serveur répond `/health` → session complète.

### Points d'attention

- **serverId unique** par modèle (pas de collision).
- **Ports fixes** persistés (pas de réassignation).
- **mmproj** persisté (requis pour S2S/TTS).
- **Ordre** : adopter d'abord les process vivants (rapide), relancer les morts.

---

## 4. Optimisation VRAM via cycle de vie (sleep/standby)

### Mécanisme "sleep"

`LlamaServerProcess.sleep()` tue le process (libère VRAM) mais conserve
`_serverMeta` (id/port/model). Le modèle reste "chargé" logiquement.

### Monitoring d'activité

- **idleMinutes** : paramètre par serveur. Un timer `_touchIdle()` est
  réinitialisé à chaque requête. Après `idleMinutes` sans activité → `sleep()`.
- **Priorité** : les modèles actifs (LLM en cours, S2S/TTS en session) ne
  dorment pas. Les inactifs dorment.

### Stratégie de priorisation

| État | Action |
|---|---|
| Modèle actif (requête récente) | Reste chargé (VRAM occupée) |
| Modèle inactif > idleMinutes | `sleep()` → VRAM libérée |
| Modèle "chargé" mais endormi | Adopté au réveil (relance) |
| Session vocale active | S2S + TTS + LLM maintenus (pas de sleep) |

### Réveil à la demande

Quand un modèle endormi est requis :
1. `start(modelPath, mmprojPath, port)` relance le process.
2. Même serverId/port → `_serverMeta` cohérent.
3. VRAM réallouée uniquement pour le modèle demandé.

### Exemple de configuration

```
LLM local      : idleMinutes=5  (dort après 5 min)
S2S entrée     : idleMinutes=0  (jamais de sleep pendant session)
TTS sortie     : idleMinutes=0  (jamais de sleep pendant session)
```

---

## 5. Explication des options de configuration S2S

### Voice-to-Voice model (modèle voix-à-voix)
Modèle qui prend l'audio en entrée et produit l'audio en sortie **directement**
(sans texte intermédiaire). C'est le S2S pur (ex. LFM3-Omni-2B). L'audio
entre, l'audio sort, géré par le modèle lui-même.

### Voice-to-Speech (S2S) (voix-à-voix S2S)
Variante du S2S où le modèle fait **voix→voix** mais avec un LLM de
raisonnement au milieu. L'entrée vocale est comprise, le LLM raisonne, puis
un modèle de sortie TTS génère la voix. C'est le pipeline chaîné :
`voix → ASR → LLM → TTS → voix`.

### Speech Synthesis (voix de synthèse)
Moteur TTS seul (dictée). Prend du **texte** en entrée et produit de la
**voix** en sortie. Pas de compréhension audio, pas de raisonnement — juste
la synthèse vocale (ex. Qwen3-TTS, Chatterbox, SAPI natif).

### Résumé

| Option | Entrée | Sortie | LLM ? |
|---|---|---|---|
| Voice-to-Voice | Audio | Audio | Non (modèle unique) |
| Voice-to-Speech (S2S) | Audio | Audio | Oui (au milieu) |
| Speech Synthesis | Texte | Audio | Non |

---

## 6. Flux de persistance complet

```
┌─────────────────────────────────────────────────────────────┐
│  AU DÉMARRAGE                                                │
│  1. _loadPrefs() → lit _serverMeta (SharedPreferences)      │
│  2. _restoreServers() → adopt() chaque process vivant       │
│  3. Process morts → relancés (même id/port)                 │
│  4. Session multi-modèles reconstruite                      │
└─────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────────┐
│  EN COURS D'UTILISATION                                      │
│  - Chaque requête → _touchIdle() (reset timer)              │
│  - Modèle inactif > idleMinutes → sleep() (VRAM libérée)    │
│  - Modèle requis → start() (réveil, même id/port)           │
└─────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────────┐
│  À LA FERMETURE                                              │
│  - sleep() tous les process (VRAM libérée)                  │
│  - _serverMeta conservé (id/port/model/mmproj)              │
│  - Prochain démarrage → adopt() ou relance                  │
└─────────────────────────────────────────────────────────────┘
```

## 7. Conclusion

- **Persistance** : JSON dans SharedPreferences (suffisant, sans dépendance).
- **Mapping** : serverId stable + port fixe + PID.
- **Reconnexion** : `adopt()` (health check) + relance même id/port.
- **Multi-modèles** : 3 serveurs indépendants, chacun adopté/relancé.
- **VRAM** : sleep/standby par idleMinutes, réveil à la demande.
- **S2S** : Voice-to-Voice (pur), Voice-to-Speech (avec LLM), Speech Synthesis (TTS seul).