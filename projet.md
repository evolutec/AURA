AURA --- Architecture d'un orchestrateur IA multimodal et vocal full-duplex
1. Vision du projet
AURA est un assistant IA centralisé qui constitue l'unique interlocuteur
de l'utilisateur. Il reçoit des demandes textuelles, vocales et
multimodales, les comprend, décide s'il peut y répondre directement ou
s'il doit déléguer une partie du travail à des modèles spécialisés, puis
construit une réponse unifiée.

La réponse est diffusée simultanément : - à l'écrit, dans l'interface
conversationnelle ; - à l'oral, avec un moteur TTS configurable et
Kokoro comme moteur vocal par défaut.

L'utilisateur doit pouvoir interrompre AURA à tout moment. Une
interruption arrête immédiatement la lecture audio et la diffusion de
l'ancienne réponse, puis permet à AURA de traiter la nouvelle
intervention.

Principe directeur : le cerveau, les agents et la chaîne audio sont
indépendants et interchangeables.
2. Objectifs fonctionnels
- Un interlocuteur central, même lorsque plusieurs agents travaillent
  en arrière-plan.
- Entrées : texte, microphone, images, documents et vidéos.
- Compréhension et transcription du français.
- Réponse écrite et vocale en parallèle.
- Génération progressive : ne pas attendre la réponse complète pour
  commencer à parler.
- Délégation à un ou plusieurs modèles spécialisés, en parallèle ou en
  séquence.
- Conversation maintenue pendant l'exécution des agents.
- Interruption immédiate (« barge-in ») et annulation des générations
  obsolètes.
- Voix, langue, débit et moteur TTS configurables.
- Modèles locaux ou distants utilisables derrière des interfaces
  communes.
- Historique conversationnel, suivi des tâches et traçabilité des
  appels aux agents.
3. Architecture logique
                    UTILISATEUR
                         |
             +-----------+-----------+
             |                       |
        TEXTE / FICHIERS          MICROPHONE
             |                       |
             |                 AUDIO GATEWAY
             |                 - capture audio
             |                 - VAD
             |                 - détection barge-in
             |                       |
             |                  ASR ENGINE
             |                 - transcription
             |                 - segments partiels
             |                       |
             +-----------+-----------+
                         |
                INPUT NORMALIZER
        texte / transcription / image / document
                         |
                  AURA CORE
          compréhension et orchestration
                         |
          +--------------+--------------+
          |                             |
     RÉPONSE DIRECTE              AGENT MANAGER
          |                    - planification
          |                    - sélection des modèles
          |                    - exécution parallèle
          |                    - suivi et annulation
          |                             |
          |                    AGENTS SPÉCIALISÉS
          |                    - raisonnement
          |                    - code
          |                    - vision
          |                    - recherche
          |                    - données / SQL
          |                             |
          |                       RÉSULTATS
          |                             |
          +--------------+--------------+
                         |
                RESPONSE COMPOSER
          synthèse, validation et formulation
                         |
                  OUTPUT STREAM
                         |
              +----------+----------+
              |                     |
        TEXT STREAM             TTS GATEWAY
        vers l'interface         moteur Kokoro
              |                 voix / débit /
              |                 langue / format
              |                     |
              |                 AUDIO STREAM
              |                     |
              +----------+----------+
                         |
                  CLIENT AURA
             affichage + lecture audio
4. Les composants
4.1 Client AURA
Application web ou desktop chargée de : - capturer le microphone ; -
envoyer les flux audio et les pièces jointes ; - afficher la
transcription et la réponse générée ; - lire les blocs audio au fur et à
mesure de leur arrivée ; - afficher l'état d'AURA et celui des agents
; - envoyer les commandes d'interruption et d'annulation.

Le client gère une file de lecture audio. Lors d'une interruption, cette
file est vidée immédiatement.
4.2 Audio Gateway
Point d'entrée et de sortie audio temps réel.

Responsabilités : - capture et transport du flux microphone ; - gestion
des sessions audio ; - normalisation du format audio ; - détection
d'activité vocale avec VAD ; - détection d'une prise de parole pendant
que Kokoro parle ; - transmission des segments à l'ASR ; - arrêt et
purge des flux audio sortants sur interruption.

Le VAD ne doit pas confondre systématiquement la voix d'AURA diffusée
par les haut-parleurs avec celle de l'utilisateur. Prévoir une stratégie
d'annulation d'écho acoustique (AEC), ou recommander un casque lorsque
l'AEC n'est pas disponible.
4.3 ASR Engine
Moteur de reconnaissance vocale indépendant du LLM.

Choix initial : Whisper large-v3 via faster-whisper.

Responsabilités : - transcription française ; - détection de langue si
nécessaire ; - émission de segments partiels ou finalisés ; - horodatage
des segments ; - transmission progressive au Core lorsque la stratégie
de conversation le permet.

Le système doit distinguer une transcription provisoire d'une
transcription finalisée afin d'éviter de déclencher plusieurs fois la
même action.
4.4 AURA Core --- orchestrateur central
Le Core est le cerveau conversationnel et décisionnel d'AURA. Il est le
seul composant chargé de dialoguer directement avec l'utilisateur.

Responsabilités : 1. comprendre l'intention et le contexte ; 2.
déterminer si une réponse directe suffit ; 3. établir un plan lorsque la
demande nécessite plusieurs opérations ; 4. sélectionner les agents et
modèles appropriés ; 5. transmettre des tâches structurées à l'Agent
Manager ; 6. suivre les tâches sans bloquer la conversation ; 7.
analyser les résultats reçus ; 8. demander des précisions si nécessaire
; 9. produire une réponse finale cohérente ; 10. alimenter les sorties
texte et voix.

Le modèle du Core doit être interchangeable. Une première implémentation
peut utiliser un modèle de la famille Qwen, à condition qu'il fournisse
de bonnes capacités de suivi d'instructions, de raisonnement et de tool
calling. Le choix définitif dépendra du matériel et des tests.

Le Core ne doit pas être confondu avec le moteur ASR ou le moteur TTS.
Il produit du contenu et des décisions ; les services audio s'occupent
de l'écoute et de la parole.
4.5 Agent Manager
Service indépendant chargé de l'exécution des tâches déléguées.

Fonctions : - registre des agents disponibles et de leurs capacités ; -
sélection du modèle et de l'endpoint ; - lancement de tâches en
parallèle ou en séquence ; - gestion des délais, erreurs et tentatives
; - suivi de progression ; - retour des résultats au Core ; - annulation
individuelle ou collective des tâches ; - limitation des ressources et
du nombre d'agents simultanés.

Exemples d'agents : - développement et revue de code ; - raisonnement et
analyse ; - vision et OCR ; - recherche documentaire ; - manipulation de
fichiers ; - analyse de données et SQL.

Les agents ne répondent pas directement à l'utilisateur. Ils retournent
au Core des résultats structurés, des éléments de preuve, des fichiers
produits et un état d'exécution.
4.6 Response Composer
Composant qui transforme la réponse du Core et les résultats des agents
en une réponse destinée à l'utilisateur.

Il assure : - la synthèse des résultats ; - la suppression des
répétitions ; - la cohérence avec la demande initiale ; - la mise en
forme du texte ; - le découpage en unités adaptées à la lecture vocale.

Il doit préserver le sens du texte. Les adaptations éventuelles pour
l'oral ne doivent pas modifier la réponse affichée sans raison.
4.7 TTS Gateway --- Kokoro
Kokoro est le moteur TTS par défaut d'AURA.

Il est isolé derrière une interface de service afin de pouvoir être
remplacé ultérieurement sans modifier le Core.

Paramètres configurables : - moteur TTS ; - langue ; - identifiant de
voix ; - débit ; - volume ; - format audio et fréquence
d'échantillonnage ; - taille des blocs de génération.

Pour le français, proposer une voix française Kokoro, par exemple
ff_siwis si elle est disponible dans la version et le packaging
déployés.

Le TTS reçoit des segments de texte plutôt que d'attendre la réponse
entière. Il génère des blocs audio successifs, transmis au client dans
l'ordre.

Kokoro peut fonctionner par segments ; l'architecture ne doit pas
supposer qu'il génère nécessairement un flux audio token par token. La
latence dépendra du serveur TTS, du matériel et de la taille des
segments.
5. Streaming simultané texte et voix
Le flux de réponse est partagé en deux branches dès que le Core commence
à générer :
AURA CORE — génération progressive
                 |
            TEXT BUFFER
                 |
        CHUNK / SENTENCE SPLITTER
                 |
          +------+------+
          |             |
      TEXT EVENT     TTS REQUEST
          |             |
      INTERFACE       KOKORO
          |             |
      affichage      AUDIO CHUNKS
          |             |
          +------+------+
                 |
             CLIENT
Séquence recommandée : 1. le Core émet progressivement du texte ; 2. le
client affiche immédiatement les fragments textuels ; 3. le splitter
identifie des segments adaptés à la synthèse ; 4. les segments sont
envoyés à Kokoro ; 5. les blocs audio sont renvoyés au client ; 6. le
client les met en file et les lit dans l'ordre ; 7. le processus
continue tant que la génération est active.

Prévoir un compromis entre faible latence et qualité prosodique : des
segments trop courts peuvent rendre la voix hachée, tandis que des
segments trop longs retardent la prise de parole.
6. Full-duplex et interruption (barge-in)
Le mode full-duplex permet au système de continuer à écouter pendant
qu'il parle.

Lorsqu'une nouvelle prise de parole est détectée : 1. le client ou
l'Audio Gateway émet un événement BARGE_IN ; 2. le gestionnaire de
session invalide la réponse en cours ; 3. le client arrête immédiatement
la lecture audio et vide sa file ; 4. le TTS arrête la génération en
cours lorsque possible ; 5. le flux de sortie texte est fermé ; 6. la
génération du Core est annulée si elle est encore active ; 7. les tâches
des agents devenues inutiles sont annulées, selon la politique définie ;
8. la nouvelle entrée est transcrite et traitée.

Il faut distinguer l'interruption de la parole et l'annulation des
tâches : - Interruption de sortie : stop immédiat du texte et de
l'audio de la réponse courante. - Annulation de génération : arrêt
du LLM si son API le permet. - Annulation des agents : arrêt des
tâches explicitement devenues inutiles. - Conservation du travail
utile : certains agents peuvent continuer si leurs résultats restent
pertinents.
Protection contre les sorties tardives
Chaque tour de réponse possède un identifiant unique et un numéro de
génération (turn_id / epoch).

Tout événement de sortie porte ces identifiants. Après une interruption,
le client et le backend rejettent les événements associés à un ancien
tour. Cela évite qu'un fragment de texte ou un bloc audio retardataire
reprenne la lecture après l'arrêt.

L'arrêt côté client doit être immédiat, même si le fournisseur LLM ou
TTS ne sait pas annuler instantanément son calcul côté serveur.
7. Cycle de vie d'une conversation
États possibles : - IDLE : aucune activité ; - LISTENING : écoute
active ; - TRANSCRIBING : transcription en cours ; - THINKING :
analyse par le Core ; - DELEGATING : lancement ou suivi des agents ; -
RESPONDING : génération de texte ; - SPEAKING : lecture vocale ; -
INTERRUPTED : réponse interrompue ; - ERROR : erreur récupérable ou
affichée à l'utilisateur.

Ces états peuvent se chevaucher : AURA peut être en train de parler tout
en écoutant, ou suivre des agents pendant une conversation. Il est donc
préférable de gérer des états indépendants pour l'entrée audio, le Core,
les agents et la sortie, plutôt qu'un unique état global exclusif.
8. Contrat d'événements
Tous les composants communiquent avec des événements structurés,
transportés initialement par WebSocket.

Événements principaux :

  Événement                 Émetteur           Description
  audio.input             Client             Segment audio entrant
vad.speech_started      Audio Gateway      Début de parole
vad.speech_ended        Audio Gateway      Fin de parole
asr.partial             ASR                Transcription provisoire
asr.final               ASR                Transcription finalisée
conversation.input      Normalizer         Entrée prête pour le Core
core.response.started   Core               Début de réponse
core.text.delta         Core               Fragment de texte
agent.task.created      Agent Manager      Tâche créée
agent.task.progress     Agent Manager      Progression
agent.task.completed    Agent Manager      Résultat disponible
agent.task.cancelled    Agent Manager      Tâche annulée
tts.request             TTS Gateway        Demande de synthèse
tts.audio.chunk         TTS Gateway        Bloc audio prêt
response.interrupt      Client / Gateway   Interruption utilisateur
response.cancelled      Session Manager    Réponse invalidée
response.completed      Core               Réponse terminée

Chaque événement doit inclure au minimum session_id, turn_id,
event_id et un horodatage. Les événements liés à une tâche doivent
aussi inclure task_id.
9. API interne des services
Définir des interfaces stables afin de pouvoir remplacer les moteurs
sans réécrire l'application.

Exemples conceptuels :
- ASR.transcribeStream(audioStream, options)
- TTS.synthesize(text, voiceConfig, signal)
- LLM.generate(messages, tools, options, signal)
- AgentManager.createTask(agent, input, context)
- AgentManager.cancelTask(taskId)
- SessionManager.interrupt(sessionId, turnId)
- ModelRegistry.listModels()
Chaque génération longue doit accepter un mécanisme d'annulation
(AbortSignal ou équivalent).
10. Architecture technique proposée
Pour une première version :
  Couche                  Technologie proposée    Rôle
  Backend principal       Node.js / TypeScript    API, sessions,
orchestration

  Communication temps     WebSocket               Événements et streaming
réel                                            

  Transport audio         WebRTC si nécessaire    Audio bidirectionnel à
faible latence

  VAD                     Silero VAD              Détection de parole

  ASR                     faster-whisper /        Transcription française
Whisper large-v3        

  Orchestrateur           LLM configurable, Qwen  Compréhension et
en candidat initial     décisions

  Agents                  Modèles locaux ou API   Exécution spécialisée

  TTS                     Kokoro                  Synthèse vocale
française

  File de tâches          Gestionnaire interne au Exécution et annulation
départ                  
Persistance             Base de données         Conversations, tâches,
configuration
Ne pas introduire Redis ou une infrastructure distribuée dès la première
version si un gestionnaire de tâches interne suffit. Garder toutefois
les interfaces permettant cette évolution.

Les services Python peuvent héberger les moteurs ASR et TTS si leurs
implémentations l'exigent ; le backend Node.js conserve la
responsabilité des sessions et de l'orchestration.
11. Configuration utilisateur
Prévoir une page de paramètres dédiée à la voix :
- Mode : texte, vocal ou full-duplex ;
- activation du microphone ;
- moteur ASR ;
- langue de reconnaissance ;
- moteur TTS ;
- voix Kokoro ;
- débit et volume ;
- lecture automatique ou non ;
- seuil VAD et délai de fin de parole ;
- périphérique microphone ;
- périphérique de sortie ;
- comportement d'interruption ;
- possibilité de couper le micro sans quitter la conversation.
Prévoir également une configuration des modèles : - modèle Core ; -
modèles disponibles ; - rôles et capacités des agents ; - endpoints
locaux ou distants ; - limites de concurrence ; - délais d'exécution ; -
politique d'annulation.
12. Sécurité, confidentialité et robustesse
- Ne jamais exposer les clés API dans le client.
- Conserver les secrets côté backend.
- Contrôler les permissions microphone et les flux de fichiers.
- Limiter la taille et le type des pièces jointes.
- Prévoir des délais maximaux pour les agents.
- Journaliser les événements techniques sans enregistrer
  systématiquement les conversations audio.
- Permettre la désactivation de l'écoute.
- Isoler les tâches et les sessions entre utilisateurs.
- Rejeter systématiquement les sorties associées à un tour annulé.
- Prévoir une réponse de secours si l'ASR, le Core ou Kokoro devient
  indisponible.
13. Plan de réalisation progressif
Phase 1 --- Socle conversationnel
- Backend de session.
- Connexion WebSocket.
- Core LLM configurable.
- Conversation texte.
- Streaming textuel.
- Historique des échanges.
Phase 2 --- Voix entrante
- Capture microphone.
- VAD.
- ASR français avec faster-whisper.
- Transcription affichée.
- Transmission au Core.
Phase 3 --- Voix sortante
- Service Kokoro.
- Configuration des voix.
- Découpage du texte.
- Génération audio par segments.
- Lecture progressive synchronisée avec le texte.
Phase 4 --- Interruption
- Détection de barge-in.
- Arrêt immédiat de la lecture.
- Purge des buffers.
- Annulation du Core et du TTS.
- Gestion des identifiants de tour et rejet des sorties tardives.
Phase 5 --- Orchestration multi-agents
- Registre des agents.
- Tool calling du Core.
- Exécution parallèle.
- Suivi de progression.
- Retour des résultats au Core.
- Annulation sélective des tâches.
Phase 6 --- Full-duplex avancé
- Écoute pendant la lecture.
- Annulation d'écho acoustique.
- Gestion des chevauchements de parole.
- Réponses intermédiaires pendant les tâches longues.
- Ajustement de la latence et de la qualité audio.
Phase 7 --- Multimodal étendu
- Images et OCR.
- Documents.
- Vidéos.
- Routage vers des modèles de vision ou multimodaux.
- Contexte partagé avec les agents.
14. Critères de validation
AURA sera considéré comme fonctionnel sur son socle vocal lorsque les
tests suivants seront réussis :
1. Une demande parlée en français est transcrite et comprise.
2. Le Core commence à afficher sa réponse avant d'avoir terminé de la
   générer.
3. Kokoro commence à parler avant la fin de la génération complète.
4. Le texte et la voix correspondent et restent dans le bon ordre.
5. Une interruption utilisateur arrête immédiatement le son en cours.
6. Aucun ancien fragment texte ou audio ne réapparaît après
   l'interruption.
7. Le Core traite la nouvelle demande sans redémarrer la session.
8. Le Core peut lancer plusieurs agents sans bloquer la conversation.
9. Les résultats des agents sont intégrés dans une réponse unique.
10. Le moteur TTS ou le modèle Core peut être remplacé par
    configuration.
15. Décision d'architecture
L'architecture cible d'AURA repose sur un Core LLM indépendant, un
Agent Manager asynchrone, une chaîne audio découplée et un TTS
Kokoro configurable.

Le full-duplex ne dépend pas d'un modèle unique qui ferait tout. Il est
obtenu par la coordination temps réel de l'écoute, de la transcription,
de l'orchestration, du streaming textuel, de la synthèse vocale et de
l'annulation.

Cette séparation permet de faire évoluer indépendamment les modèles, les
moteurs vocaux et les agents, sans remettre en cause le fonctionnement
global d'AURA.