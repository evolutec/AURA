# Audit d’AURA

## Conclusion

AURA possède déjà des fondations intéressantes : application Flutter multiplateforme, moteur local, dock, navigateur intégré, outils et premières intégrations MCP. Mais la solution actuelle ressemble davantage à un **prototype fonctionnel ambitieux** qu’à un assistant autonome sécurisé et fiable.

La priorité n’est pas d’ajouter immédiatement davantage d’outils ou de modèles. Elle est de construire un **runtime d’agent fiable**, capable de préserver l’intention de l’utilisateur, contrôler les permissions, isoler les exécutions et conserver une trace des actions.

**Point urgent : la « sandbox » actuelle n’isole pas le code exécuté.** Il faut considérer les commandes et scripts proposés par le modèle comme pouvant agir avec les droits de l’utilisateur.

L’audit porte sur le code actuel, y compris les modifications navigateur réalisées précédemment. L’analyse UX est statique : je n’ai pas réalisé d’audit visuel complet sur mobile, ni testé de lecteur d’écran. Le parcours complet avec un modèle réel n’a pas été validé.

---

## 1. État réel des fonctionnalités

| Domaine | État observé |
|---|---|
| Chat avec modèle local | **Partiel** : génération et streaming présents, mais boucle agent fragile |
| Dock et navigateur | **Partiel** : WebView Windows et Playwright reliés ; scénario LLM complet à tester |
| Outils locaux | **Présents**, mais permissions et isolation insuffisantes |
| Parser d’appels d’outils | **Basique** : extraction textuelle et JSON non validé |
| Python, Rust, JavaScript | **Exécution présente**, mais non isolée |
| React | **Preview simple**, pas un environnement de projet complet |
| Skills | **Première ébauche** : téléchargement et injection partielle du contenu |
| MCP | **Client minimal** : découverte et appel d’outils, gestion des erreurs incomplète |
| Fournisseurs cloud | Configuration présente ; connexion au parcours de chat examiné non démontrée |
| RAG | Pièces jointes textuelles présentes ; pipeline RAG complet non trouvé dans le parcours examiné |
| Multi-agent | Profils d’agents présents ; orchestration multi-agent non démontrée |
| Serveur LLM | `llama-server` local présent ; interface serveur annoncée non reliée dans le parcours examiné |
| Persistance | Conversations stockées, mais sans historique complet et structuré des actions |
| Multiplateforme | Architecture prévue, mais couverture CI et validation réelle insuffisantes |

La vision exprimée dans le [README.md](./README.md) et la checklist [TASKS.md](./TASKS.md) sont plus ambitieuses que les fonctionnalités effectivement vérifiées. Il faudrait mettre à jour les statuts pour distinguer **prévu, partiel, opérationnel et testé**.

---

## 2. Problèmes prioritaires

### P0 — Sécurité et contrôle

#### 1. La sandbox n’est pas une sandbox

Dans [tool_runner.dart](./flutter_app/lib/tools/tool_runner.dart), le code est écrit dans un dossier temporaire puis lancé par Python, Node ou `rustc` comme un processus ordinaire.

Cela ne démontre pas d’isolation des fichiers, du réseau, des privilèges ou des processus descendants. Un timeout Dart ne garantit pas non plus leur arrêt.

**Recommandation immédiate :**

- désactiver par défaut l’exécution automatique de code et les commandes système ;
- afficher clairement qu’elles utilisent actuellement les droits de l’utilisateur ;
- exiger une approbation explicite ;
- ne présenter l’environnement comme « isolé » qu’après mise en place et tests d’une véritable frontière d’isolation.

#### 2. Les permissions ne doivent pas dépendre du prompt

Le modèle peut proposer un outil, mais le contrôle doit être effectué **au moment de l’exécution**, indépendamment de ce qui lui a été demandé dans les instructions.

Le parcours examiné dans [main.dart](./flutter_app/lib/main.dart) ne montre pas de vérification générale que l’outil demandé reste autorisé pour cet agent et cette session.

Il faut une politique centralisée :

- outil autorisé ou interdit ;
- périmètre de fichiers ;
- réseau autorisé ou non ;
- actions nécessitant confirmation ;
- durée et portée de l’autorisation ;
- validation à chaque appel, y compris MCP.

#### 3. L’arrêt ne garantit pas l’arrêt des actions

Le bouton d’arrêt ferme notamment les clients de streaming, mais la génération préalable et les processus d’outils ne sont pas clairement annulés. Le code peut continuer jusqu’à un appel d’outil après une demande d’arrêt.

Voir [main.dart](./flutter_app/lib/main.dart) et [llama_server.dart](./flutter_app/lib/llama_server.dart).

**Attendu :** une annulation unique traverse toute la chaîne : génération, attente d’approbation, MCP, navigateur et processus enfants. Après arrêt, aucun nouvel outil ne doit démarrer.

#### 4. Secrets et données dans les journaux

Les clés cloud sont sérialisées puis stockées via les préférences applicatives ; des arguments et résultats d’outils sont journalisés.

Voir [cloud_provider.dart](./flutter_app/lib/Parametres/CloudProviders/cloud_provider.dart) et [logger.dart](./flutter_app/lib/logger.dart).

**À faire :** coffre sécurisé du système, migration des secrets existants, masquage, journaux minimaux et politique de conservation configurable.

#### 5. Navigateur automatisé

La solution actuelle relie la WebView du dock à Playwright par un port CDP local. C’est le compromis choisi pour partager réellement la page, mais ce port n’est pas authentifié.

Voir [browser_registry.dart](./flutter_app/lib/chat/browser_registry.dart).

Il faut limiter sa durée de vie, rendre son activation visible et considérer les actions sensibles — envoi de formulaire, achat, suppression, publication — comme nécessitant une confirmation.

### P1 — Fiabilité du chat et des agents

#### 6. L’intention initiale peut être perdue après un appel d’outil

Dans la boucle actuelle, la demande courante est envoyée au premier appel du modèle, mais l’historique transmis après exécution d’un outil ne la réintroduit pas explicitement. Le modèle reçoit le résultat et sa propre réponse précédente, sans garantie de retrouver la demande initiale.

Voir [main.dart](./flutter_app/lib/main.dart).

Cela peut expliquer des comportements où le modèle ouvre une page puis ne sait plus précisément **quoi y faire**.

La génération de détection d’outil est aussi distincte de la génération finale en streaming : cela multiplie les appels et peut produire des réponses incohérentes.

**À construire :** une conversation canonique persistante, avec les rôles `user`, `assistant`, `tool_call` et `tool_result`, et une seule boucle d’exécution explicite.

#### 7. Résultats d’outils traités comme des messages utilisateur

Le résultat d’un outil est réinjecté dans un message de rôle `user`. Or une page web, un fichier ou un résultat MCP peut contenir des instructions malveillantes.

Il faut conserver leur origine et les traiter comme **données non fiables**, jamais comme une autorisation supplémentaire. Les permissions restent décidées par le runtime et l’utilisateur.

#### 8. Persistance trop limitée

[chat_controller.dart](./flutter_app/lib/state/chat_controller.dart) sauvegarde les conversations dans une entrée SharedPreferences. Les actions d’outils des messages et les pièces jointes structurées ne sont pas intégralement conservées.

**Recommandation :** SQLite avec migrations et transactions, en séparant conversations, messages, appels d’outils, approbations, pièces jointes et artefacts. Prévoir export et restauration.

---

## 3. Réponses à tes questions

### Parser JSON : oui, mais avec des contrats stricts

L’extraction actuelle dans [tool_runner.dart](./flutter_app/lib/tools/tool_runner.dart) repose sur des expressions régulières ; les arguments sont ensuite convertis en chaînes.

Je recommande :

1. utiliser les **appels d’outils natifs** des fournisseurs qui les prennent en charge ;
2. pour les modèles locaux incompatibles, prévoir un format textuel strict avec parseur JSON adapté au streaming ;
3. valider les arguments avec un **JSON Schema** ;
4. conserver les types : listes, objets, nombres et booléens ;
5. attribuer un identifiant à chaque appel ;
6. imposer des limites de taille, de profondeur et de nombre d’appels ;
7. renvoyer une erreur explicite au modèle en cas d’appel invalide.

Le parser ne doit jamais être la seule protection : même un JSON valide peut demander une action interdite.

### Sandbox isolée : indispensable

Pour Python, Rust et JavaScript, je recommande un **worker séparé du processus Flutter**, avec :

- espace de travail éphémère ;
- réseau désactivé par défaut ;
- accès uniquement aux fichiers explicitement montés ou copiés ;
- limites CPU, mémoire, durée, stockage et sortie ;
- arrêt effectif du processus et de ses descendants ;
- aucune clé ou variable d’environnement sensible transmise ;
- suppression contrôlée des données temporaires.

Sur desktop, une **VM légère ou une solution d’isolation équivalente éprouvée** est préférable pour exécuter du code non fiable. Un conteneur seul ne doit pas être présenté comme une frontière suffisante sans configuration et analyse adaptées.

Sur Android et iOS, les possibilités d’exécution native et de code téléchargé sont différentes : il faudra définir des capacités réellement disponibles par plateforme, plutôt que promettre le même comportement partout. Une option WASM peut couvrir certains usages, sans remplacer tous les runtimes.

### React : distinguer preview et projet exécutable

La preview actuelle dans [tool_runner.dart](./flutter_app/lib/tools/tool_runner.dart) utilise React/Babel via CDN et simplifie les imports. Ce n’est pas encore un environnement React complet.

Je propose deux modes :

- **Preview rapide** : composant simple, origine séparée, politique CSP restrictive, dépendances locales figées, réseau désactivé par défaut.
- **Projet complet** : fichiers, dépendances et build dans la sandbox ; sortie servie dans une preview distincte.

La page de preview ne doit pas partager automatiquement les privilèges ou les données du navigateur personnel.

### Rust et Python : oui, mais progressivement

- **Python** : scripts, analyse de données et fichiers fournis explicitement.
- **Rust** : compilation et exécution dans l’environnement isolé ; quotas de compilation et dépendances contrôlées.
- **JavaScript/TypeScript** : même politique d’isolation.
- **Dépendances externes** : installation désactivée par défaut, puis autorisation explicite avec versions figées et visibilité sur le réseau.

### Outils, skills et compétences : clarifier les rôles

| Élément | Rôle recommandé |
|---|---|
| **Outil** | Capacité exécutable avec schéma, permissions et résultat typé |
| **Skill** | Procédure déclarative spécialisée, chargée à la demande |
| **Agent** | Profil : instructions, outils autorisés, limites et objectifs |
| **Compétence** | Capacité produit observable, par exemple « rechercher puis citer » |
| **Politique** | Règles d’autorisation indépendantes du modèle et du skill |

Aujourd’hui, les profils d’agents sont surtout des prompts, et les skills téléchargés sont partiellement injectés dans le contexte. Voir [agent_profile.dart](./flutter_app/lib/Parametres/Agents/agent_profile.dart) et [skill_downloader.dart](./flutter_app/lib/Parametres/Extensions/skill_downloader.dart).

Pour les skills : manifeste, provenance, version, permissions demandées, consentement et chargement progressif. Un skill ne doit pas pouvoir s’accorder lui-même des droits.

### MCP : conserver, mais fiabiliser

Le client actuel est minimal et transforme certaines erreurs MCP en texte ensuite présenté comme un résultat réussi. Voir [mcp_client.dart](./flutter_app/lib/mcp/mcp_client.dart) et [main.dart](./flutter_app/lib/main.dart).

À améliorer : validation des schémas, erreurs structurées, permissions par serveur et outil, cycle de vie, annulation et configuration explicite des arguments. Un serveur MCP local est un programme exécuté sur la machine : son installation mérite une approbation claire.

---

## 4. Architecture cible

```text
Interface Flutter
  Chat · Dock · Approbations · Historique · Paramètres
                         │
                         ▼
Runtime de conversation / agent
  État canonique · streaming · annulation · budgets · événements
                         │
          ┌──────────────┼────────────────┐
          ▼              ▼                ▼
   Fournisseurs LLM  Politique d'accès   Stockage SQLite
   local / cloud     permissions        conversations
   adaptateurs       approbations       actions / artefacts
          │              │
          └──────────────┼────────────────┐
                         ▼                ▼
                  Registre d'outils   Gestion des skills
                  schémas / MCP       provenance / versions
                         │
              ┌──────────┼─────────────┐
              ▼          ▼             ▼
         Navigateur    Fichiers    Worker isolé
         dock + CDP    contrôlés   Python / Rust / JS
```

Le cœur Rust peut accueillir des services partagés là où cela apporte réellement de la valeur. Il n’est pas nécessaire de tout réécrire en Rust avant de sécuriser la boucle existante.

---

## 5. Chat, connaissance et modèles

### Expérience de chat

Priorités fonctionnelles :

- rendu Markdown et blocs de code fiables, avec copie et indication du langage ;
- affichage clair des étapes : réflexion en cours, outil demandé, autorisation, exécution, résultat, erreur ;
- édition et relance d’un message, interruption fiable, reprise après incident ;
- pièces jointes avec taille, type, statut d’analyse et contrôle de ce qui est envoyé ;
- citations cliquables reliant une affirmation à une source ;
- recherche dans les conversations et export ;
- indication explicite du modèle, fournisseur, contexte et éventuel envoi cloud.

### RAG et mémoire

Le parcours actuel ajoute surtout le contenu de certains fichiers au prompt ; cela ne constitue pas encore un pipeline RAG complet. Voir [main.dart](./flutter_app/lib/main.dart).

Proposition :

1. ingestion contrôlée : texte, PDF et autres formats pris en charge ;
2. découpage avec provenance et version du document ;
3. embeddings réels, adaptés au modèle ;
4. recherche hybride texte + vecteurs, puis classement ;
5. citations et indication des passages utilisés ;
6. mises à jour et suppression répercutées dans l’index.

Le chemin ONNX examiné dans [onnx.rs](./core/crates/aura-core/src/engine/onnx.rs) nécessite encore un traitement correct des tokens et des embeddings avant de servir de base fiable.

La **mémoire utilisateur** doit rester distincte du RAG documentaire : visible, modifiable, supprimable et désactivable.

### Fournisseurs et paramètres

Le parcours de chat examiné utilise principalement `llama-server`. La configuration cloud existe, mais son branchement complet à ce parcours reste à établir. Certains paramètres, comme la température et la taille de contexte, sont actuellement fixés dans [llama_server.dart](./flutter_app/lib/llama_server.dart).

Créer une interface commune pour les fournisseurs, avec déclaration des capacités : streaming, vision, outils natifs, contexte maximal et annulation. Ne proposer dans l’interface que les options effectivement prises en charge.

Les téléchargements de modèles devraient aussi utiliser fichiers temporaires, validation d’intégrité lorsque disponible, reprise après interruption et installation atomique. Voir [download_state.dart](./flutter_app/lib/Parametres/download_state.dart).

---

## 6. Design et ergonomie

AURA devrait adopter une interface d’**espace de travail**, où le chat reste central et où le dock montre les ressources utilisées : navigateur, terminal, fichiers et previews.

Priorités :

1. **Confiance** : chaque action indique ce que le modèle veut faire, sur quelle cible et avec quels droits.
2. **Contrôle** : arrêter, refuser, modifier une demande et revenir au contexte restent faciles.
3. **Lisibilité** : distinguer texte du modèle, source externe, commande et résultat.
4. **Responsive** : remplacer si nécessaire la barre latérale fixe des paramètres par une navigation adaptée aux écrans étroits.
5. **Accessibilité** : agrandir les cibles tactiles, vérifier clavier, focus, lecteur d’écran, zoom texte et contrastes.
6. **Internationalisation** : supprimer progressivement les chaînes visibles codées en dur.

La modale de paramètres et certaines petites cibles d’action méritent des tests sur appareils réels : ce sont des risques identifiés par lecture du code, pas des défauts visuels mesurés. Voir [settings_shell.dart](./flutter_app/lib/settings_shell.dart) et [chat_message.dart](./flutter_app/lib/chat/chat_message.dart).

---

## 7. Tests et qualité : résultats constatés

- **Flutter** : 11 tests passent. Le test cloud émet toutefois un avertissement indiquant que le clic simulé n’atteint pas le bouton visé ; le smoke test fonctionne malgré une erreur de chargement FFI, donc ne démontre pas le fonctionnement natif.
- **Analyse Flutter** : 137 signalements, sans erreur de compilation relevée dans cette sortie ; la commande retourne néanmoins un échec.
- **Rust Windows** : 4 tests passent et 1 échoue dans [smoke.rs](./core/crates/aura-core/tests/smoke.rs), car le modèle mock recherché est absent du catalogue.
- La commande Rust complète rencontre aussi des erreurs de compilation dans deux exemples dont les initialiseurs de modèle ne sont plus à jour.
- La configuration [config.toml](./core/.cargo/config.toml) fixe actuellement Android comme cible par défaut et contient un chemin SDK propre à une machine : cela fragilise les commandes et la CI sur les autres environnements.
- La [CI](./.github/workflows/ci.yml) cible actuellement Windows, pas une matrice multiplateforme.

Le test précédent de la WebView et de Playwright a bien validé le partage de page sur Windows, mais **pas** le scénario complet « utilisateur → modèle → navigateur → réponse ».

---

## 8. Feuille de route recommandée

Estimations très indicatives en **semaines-personne**, à affiner après choix des plateformes et de la solution d’isolation.

| Phase | Priorité et durée indicative | Livrable et critère de sortie |
|---|---|---|
| **0. Sécuriser l’existant** | P0 · 1–3 semaines | Outils dangereux désactivés par défaut, approbations, secrets protégés, journaux expurgés, arrêt bloquant tout nouvel outil |
| **1. Fiabiliser le runtime** | P0/P1 · 3–5 semaines | Historique structuré, conservation de l’intention, résultats typés, parser validé, annulation de bout en bout |
| **2. Stockage et UX chat** | P1 · 2–4 semaines | SQLite, migration, historique des actions, pièces jointes et interface d’approbation |
| **3. Sandbox desktop** | P1 · 4–8 semaines | Worker isolé, quotas, réseau fermé par défaut, tests d’évasion en environnement jetable |
| **4. Fournisseurs et MCP** | P1 · 3–5 semaines | Adaptateurs local/cloud, outils natifs quand disponibles, erreurs et permissions MCP correctes |
| **5. Navigateur et previews** | P1/P2 · 2–4 semaines | Parcours LLM complet testé, confirmations sensibles, preview React isolée |
| **6. RAG et mémoire** | P2 · 4–7 semaines | Ingestion, indexation, recherche évaluée, citations et suppression vérifiable |
| **7. Multiplateforme et fonctions avancées** | P2 · selon périmètre | Matrice de capacités réelle, tests par plateforme, puis multi-agent et voix avancée |

**Dépendances importantes :** la sandbox et les permissions précèdent l’autonomie ; le runtime structuré précède le multi-agent ; la persistance précède la reprise fiable ; les évaluations de recherche précèdent les promesses de RAG.

### Critères mesurables à fixer dès le départ

- **Sécurité** : tous les appels d’outils non autorisés de la suite de tests sont refusés ; aucun nouveau processus ne démarre après annulation.
- **Intention** : un jeu de scénarios navigateur vérifie la conservation de la demande initiale sur plusieurs actions, y compris après erreur.
- **Fiabilité** : tests de reprise après arrêt, crash, timeout et réponse JSON invalide.
- **RAG** : jeu de questions avec documents de référence, mesure de pertinence et vérification des citations.
- **UX** : parcours testés au clavier, en écran étroit et avec agrandissement du texte.
- **Qualité** : CI verte sur les plateformes et fonctionnalités effectivement annoncées.

**Mon conseil :** commencer par les phases 0 et 1. Elles corrigent à la fois les risques les plus importants et le problème central que tu as rencontré : un modèle qui doit comprendre ton intention et la conserver pendant plusieurs actions.

*Note secondaire : une mise à jour du skill de design utilisé pour l’audit est disponible, de 4.10.0 vers 4.12.1 ; je ne l’ai pas installée.*
