// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get cancel => 'Annuler';

  @override
  String get newChat => 'Nouveau chat';

  @override
  String get chat => 'Chat';

  @override
  String get aura => 'Aura';

  @override
  String get welcome => 'Bienvenue dans AURA';

  @override
  String get tagline => 'Le couteau suisse de l’IA';

  @override
  String get placeholder => 'Écris un message...';

  @override
  String get send => 'Envoyer';

  @override
  String get stop => 'Stopper';

  @override
  String get attach => 'Joindre';

  @override
  String get voiceInput => 'Saisie vocale';

  @override
  String get voiceMode => 'Mode vocal';

  @override
  String get voicePipelineMode => 'Pipeline classique';

  @override
  String get voiceS2SMode => 'Voix-à-voix (S2S)';

  @override
  String get voicePipelineDescription =>
      'Modèle vocal d’entrée → raisonnement local ou cloud → voix système ou moteur TTS choisi.';

  @override
  String get voiceS2SDescription =>
      'ASR d’entrée → raisonnement local ou cloud → modèle vocal local de sortie. Une interruption annule la réponse en cours.';

  @override
  String get voiceS2SDesktopOnly =>
      'Le mode S2S local est actuellement disponible uniquement sur ordinateur.';

  @override
  String get voiceRecognitionEngine => 'Moteur de reconnaissance';

  @override
  String get fluidSpeechModel => 'Fluid Speech Pro';

  @override
  String get fluidSpeechDesktopOnly =>
      'Fluid Speech Pro (ordinateur uniquement)';

  @override
  String get fluidSpeechDescription =>
      'ASR en 25 langues. Le premier téléchargement inclut le modèle GGUF de 941 Mo et un petit runtime natif.';

  @override
  String get asrModelLoaded => 'Modèle de reconnaissance prêt';

  @override
  String get voiceS2SModel => 'Modèle voix-à-voix';

  @override
  String get voiceS2SModelDescription =>
      'Ce modèle synthétise uniquement la réponse finale du modèle de raisonnement. LFM3-Omni est le preset vérifié ; les autres dépôts sont expérimentaux.';

  @override
  String get huggingFaceRepo => 'Dépôt Hugging Face';

  @override
  String get voiceS2SRepoHelp =>
      'Identifiant d’un dépôt GGUF public, par exemple LiquidAI/LFM3-Omni-2B-GGUF.';

  @override
  String get quantization => 'Quantification';

  @override
  String get s2sModelLoaded => 'Modèle S2S prêt';

  @override
  String get qwenOmniInputOnly =>
      'Le GGUF Qwen2.5-Omni accepte l’audio en entrée, mais ne génère pas de voix avec ce runtime ; il ne peut donc pas servir en S2S.';

  @override
  String get s2sVoice => 'Voix générée';

  @override
  String get s2sHeadphonesRecommended =>
      'Utilisez un casque pour des interruptions fiables ; l’annulation d’écho sur ordinateur dépend du pilote audio.';

  @override
  String get voiceFemale => 'Féminine';

  @override
  String get voiceMale => 'Masculine';

  @override
  String get voiceMessage => 'Message vocal';

  @override
  String get stopVoiceMode => 'Désactiver le mode vocal';

  @override
  String get duplexVoiceDescription =>
      'Écoute pendant les réponses et permet de les interrompre en parlant. Le fonctionnement dépend de l’audio de la plateforme.';

  @override
  String get voiceModel => 'Modèle de raisonnement intermédiaire';

  @override
  String get voiceModelDescription =>
      'Choisissez le modèle local ou cloud qui raisonne sur chaque tour vocal reconnu dans les deux modes.';

  @override
  String get voiceProvider => 'Fournisseur';

  @override
  String get voiceModelChoice => 'Modèle';

  @override
  String get voiceRecognitionLanguage => 'Langue de reconnaissance';

  @override
  String get voiceOutputLanguage => 'Langue de sortie';

  @override
  String get voiceOutputVoice => 'Voix de synthèse';

  @override
  String get testVoice => 'Tester la voix';

  @override
  String get ttsVoiceIdHint =>
      'Laisser vide pour utiliser la voix par défaut du modèle';

  @override
  String get ttsVoiceIdDescription =>
      'Saisissez un identifiant de voix pris en charge par le modèle TTS sélectionné.';

  @override
  String get microphoneSensitivity => 'Sensibilité du microphone';

  @override
  String get microphoneSensitivityDescription =>
      'Augmentez-la si les voix faibles ne sont pas détectées ; baissez-la si la pièce est bruyante.';

  @override
  String get systemDefaultVoice => 'Voix par défaut du système';

  @override
  String get voiceSpeed => 'Vitesse de parole';

  @override
  String get voiceNoLocalModels => 'Aucun modèle local installé';

  @override
  String get voiceNoCloudModels => 'Aucun modèle cloud configuré';

  @override
  String get voiceModelRequired =>
      'Choisissez un modèle dans Paramètres > Mode vocal avant d’activer le mode vocal.';

  @override
  String get whisperModel => 'Modèle Whisper local';

  @override
  String get whisperModelDescription =>
      'Un modèle multilingue plus volumineux améliore généralement la reconnaissance du français. Il est téléchargé une fois puis fonctionne entièrement sur cet appareil.';

  @override
  String get whisperDownload => 'Télécharger et charger le modèle';

  @override
  String get whisperLoading => 'Chargement du modèle Whisper local';

  @override
  String get whisperLoaded => 'Modèle chargé';

  @override
  String get whisperLocalPrivacy =>
      'L’audio est transcrit localement et n’est pas envoyé. La première installation nécessite Internet.';

  @override
  String get duplexUnavailable =>
      'Mode vocal indisponible. Vérifiez l’autorisation du micro et le modèle vocal local sélectionné.';

  @override
  String get stopVoiceInput => 'Arrêter la saisie vocale';

  @override
  String get voiceUnavailable =>
      'Reconnaissance vocale indisponible. Vérifiez le microphone, ses autorisations et le moteur vocal du système.';

  @override
  String get voiceDraftChanged =>
      'Dictée interrompue : le brouillon a été modifié.';

  @override
  String get resizeDockHeight => 'Modifier la hauteur de la fenêtre';

  @override
  String get agent => 'Agent';

  @override
  String get provider => 'Fournisseur';

  @override
  String get model => 'Modèle';

  @override
  String get settings => 'Paramètres';

  @override
  String get about => 'À propos';

  @override
  String get history => 'Conversations récentes';

  @override
  String get user => 'Utilisateur';

  @override
  String get online => 'En ligne';

  @override
  String get settingsHub => 'Paramètres';

  @override
  String get cloudModels => 'Modèles cloud';

  @override
  String get localModels => 'Modèles locaux';

  @override
  String get localModelsDesc => 'Gérez le dossier et les modèles téléchargés';

  @override
  String get agents => 'Agents';

  @override
  String get documents => 'Documents & RAG';

  @override
  String get sandbox => 'Sandbox & Terminal';

  @override
  String get device => 'Contrôle appareil';

  @override
  String get server => 'Serveur LLM';

  @override
  String get stats => 'Statistiques';

  @override
  String get multiModels => 'Multi-modèles';

  @override
  String get appearance => 'Apparence & préférences';

  @override
  String get textSize => 'Taille du texte';

  @override
  String get uiScale => 'Mise à l’échelle UI';

  @override
  String get font => 'Police';

  @override
  String get interface => 'Interface';

  @override
  String get me => 'Moi (utilisateur)';

  @override
  String get language => 'Langue';

  @override
  String get theme => 'Thème';

  @override
  String get dark => 'Sombre';

  @override
  String get light => 'Clair';

  @override
  String get ramHeadroom => 'Marge RAM (Mo)';

  @override
  String get temperature => 'Température';

  @override
  String get topP => 'Top P';

  @override
  String get topK => 'Top K';

  @override
  String get maxTokens => 'Max tokens';

  @override
  String get modelsFolder => 'Dossier des modèles';

  @override
  String get browse => 'Parcourir';

  @override
  String get save => 'Enregistrer';

  @override
  String get close => 'Fermer';

  @override
  String get models => 'modèles';

  @override
  String get core => 'Cœur';

  @override
  String get startWith => 'Pour commencer';

  @override
  String get suggestExplain => 'Explique-moi un concept';

  @override
  String get suggestWrite => 'Aide-moi à écrire';

  @override
  String get suggestCode => 'Écris du code';

  @override
  String get collapseSidebar => 'Réduire la barre latérale';

  @override
  String get expandSidebar => 'Agrandir la barre latérale';

  @override
  String get lightMode => 'Mode clair';

  @override
  String get darkMode => 'Mode sombre';

  @override
  String get you => 'Vous';

  @override
  String get regenerate => 'Régénérer';

  @override
  String get copy => 'Copier';

  @override
  String get reasoning => 'Raisonnement';

  @override
  String get renameChat => 'Renommer le chat';

  @override
  String get deleteChat => 'Supprimer le chat';

  @override
  String get chatTitle => 'Titre du chat';

  @override
  String get select => 'Sélectionner';

  @override
  String get cloudProviders => 'Fournisseurs cloud';

  @override
  String get notConnected => 'Non connecté';

  @override
  String get connect => 'Connecter';

  @override
  String get addProvider => 'Ajouter un fournisseur';

  @override
  String get selectFolderToSaveModels =>
      'Sélectionner un dossier pour sauvegarder les modèles';

  @override
  String get installedModels => 'Modèles installés';

  @override
  String get noModelsInstalled => 'Aucun modèle installé';

  @override
  String get deleteModel => 'Supprimer le modèle';

  @override
  String get configureModel => 'Configurer le modèle';

  @override
  String get loading => 'Chargement...';

  @override
  String get readyVram => 'Prêt (VRAM)';

  @override
  String get catalogue => 'Catalogue';

  @override
  String get downloaded => 'Téléchargé';

  @override
  String get download => 'Télécharger';

  @override
  String get noDocumentsImported => 'Aucun document importé.';

  @override
  String get importDocument => 'Importer un document';

  @override
  String get sandboxTerminal => 'Sandbox & Terminal';

  @override
  String get terminalReady => 'Terminal prêt...';

  @override
  String get deviceControl => 'Contrôle appareil';

  @override
  String get deviceOverview => 'Vue d’ensemble du matériel';

  @override
  String get deviceModel => 'Modèle de l’appareil';

  @override
  String get manufacturer => 'Fabricant';

  @override
  String get androidVersion => 'Version Android';

  @override
  String get deviceModelUnavailable => 'Informations du modèle indisponibles';

  @override
  String get noGpuDetected => 'Aucun GPU détecté';

  @override
  String get gpu => 'GPU';

  @override
  String get os => 'OS';

  @override
  String get arch => 'Arch';

  @override
  String get cpu => 'CPU';

  @override
  String get cores => 'Cœurs';

  @override
  String get ramMb => 'RAM (Mo)';

  @override
  String get vramMb => 'VRAM (Mo)';

  @override
  String get vendor => 'Fournisseur';

  @override
  String get runtime => 'Runtime';

  @override
  String get llmServer => 'Serveur LLM';

  @override
  String get serverNotRunning => 'Serveur non démarré';

  @override
  String get startServer => 'Démarrer le serveur';

  @override
  String get statistics => 'Statistiques';

  @override
  String get coreVersion => 'Version du cœur';

  @override
  String get downloadManager => 'Gestionnaire de téléchargements';

  @override
  String get noDownloads => 'Aucun téléchargement';

  @override
  String get resume => 'Reprendre';

  @override
  String get pause => 'Pause';

  @override
  String get contextSize => 'Taille du contexte';

  @override
  String get filteredByRam =>
      'Filtré selon la RAM disponible. Plus de modèles apparaissent sur un PC plus puissant.';

  @override
  String get unloaded => 'Déchargé';

  @override
  String get newAgent => 'Nouvel agent';

  @override
  String get editAgent => 'Modifier l’agent';

  @override
  String get deleteAgent => 'Supprimer l’agent';

  @override
  String deleteAgentConfirmation(Object name) {
    return 'Supprimer $name ? Cette action est irréversible.';
  }

  @override
  String get agentName => 'Nom de l’agent';

  @override
  String get avatar => 'Avatar';

  @override
  String get systemPrompt => 'Prompt système';

  @override
  String get quickPrompts => 'Prompts suggérés';

  @override
  String get quickPromptsHint => 'Saisissez un prompt suggéré par ligne.';

  @override
  String get voiceArchitectureTitle => 'Architecture vocale full-duplex';

  @override
  String get voiceArchitectureDescription =>
      'Microphone → VAD + Whisper ASR → LLM Raisonnement → Kokoro TTS → Haut-parleur. VAD continu pour interruption pendant la synthèse.';

  @override
  String get whisperModelLabel => 'Modèle Whisper';

  @override
  String get whisperModelDescriptionSidecar =>
      'Modèle faster-whisper chargé par le sidecar Python. Les modèles plus gros améliorent la précision.';

  @override
  String get whisperDevice => 'Appareil';

  @override
  String get whisperComputeType => 'Type de calcul';

  @override
  String get kokoroTtsTitle => 'Kokoro TTS';

  @override
  String get kokoroTtsLanguage => 'Langue';

  @override
  String get kokoroTtsVoice => 'Voix';

  @override
  String get kokoroTtsSpeed => 'Vitesse';

  @override
  String get vadSectionTitle => 'Détection d\'activité vocale & Barge-in';

  @override
  String get vadSectionDescription =>
      'Silero VAD s\'exécute en continu dans le sidecar. Il détecte la parole pour la transcription et permet l\'interruption pendant la synthèse.';

  @override
  String get vadSensitivity => 'Sensibilité VAD';

  @override
  String get vadSensitivityDescription =>
      'Plus bas = plus sensible (détecte les murmures). Plus haut = moins de faux positifs.';

  @override
  String get bargeInEnabled => 'Barge-in activé';

  @override
  String get bargeInDescription =>
      'Permet d\'interrompre la réponse en parlant. Le VAD continue d\'écouter pendant la synthèse.';
}
