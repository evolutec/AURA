import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('fr'),
  ];

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @newChat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get newChat;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @aura.
  ///
  /// In en, this message translates to:
  /// **'Aura'**
  String get aura;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to AURA'**
  String get welcome;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'The Swiss knife of AI'**
  String get tagline;

  /// No description provided for @placeholder.
  ///
  /// In en, this message translates to:
  /// **'Type a message...'**
  String get placeholder;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @attach.
  ///
  /// In en, this message translates to:
  /// **'Attach'**
  String get attach;

  /// No description provided for @voiceInput.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get voiceInput;

  /// No description provided for @voiceMode.
  ///
  /// In en, this message translates to:
  /// **'Voice mode'**
  String get voiceMode;

  /// No description provided for @voicePipelineMode.
  ///
  /// In en, this message translates to:
  /// **'Classic pipeline'**
  String get voicePipelineMode;

  /// No description provided for @voiceS2SMode.
  ///
  /// In en, this message translates to:
  /// **'Speech-to-speech (S2S)'**
  String get voiceS2SMode;

  /// No description provided for @voicePipelineDescription.
  ///
  /// In en, this message translates to:
  /// **'Input speech model → selected local or cloud reasoning model → native or selected TTS output.'**
  String get voicePipelineDescription;

  /// No description provided for @voiceS2SDescription.
  ///
  /// In en, this message translates to:
  /// **'Separate input ASR → selected local or cloud reasoning model → selected local speech output model. Barge-in cancels the current reply.'**
  String get voiceS2SDescription;

  /// No description provided for @voiceS2SDesktopOnly.
  ///
  /// In en, this message translates to:
  /// **'Local S2S voice is currently available only on desktop.'**
  String get voiceS2SDesktopOnly;

  /// No description provided for @voiceRecognitionEngine.
  ///
  /// In en, this message translates to:
  /// **'Recognition engine'**
  String get voiceRecognitionEngine;

  /// No description provided for @fluidSpeechModel.
  ///
  /// In en, this message translates to:
  /// **'Fluid Speech Pro'**
  String get fluidSpeechModel;

  /// No description provided for @fluidSpeechDesktopOnly.
  ///
  /// In en, this message translates to:
  /// **'Fluid Speech Pro (desktop only)'**
  String get fluidSpeechDesktopOnly;

  /// No description provided for @fluidSpeechDescription.
  ///
  /// In en, this message translates to:
  /// **'25-language ASR model. First use downloads its 941 MB GGUF and the small native runtime.'**
  String get fluidSpeechDescription;

  /// No description provided for @asrModelLoaded.
  ///
  /// In en, this message translates to:
  /// **'Recognition model ready'**
  String get asrModelLoaded;

  /// No description provided for @voiceS2SModel.
  ///
  /// In en, this message translates to:
  /// **'Speech-to-speech model'**
  String get voiceS2SModel;

  /// No description provided for @voiceS2SModelDescription.
  ///
  /// In en, this message translates to:
  /// **'This model synthesizes only the final answer from the reasoning model. LFM3-Omni is the verified preset; other repositories are experimental.'**
  String get voiceS2SModelDescription;

  /// No description provided for @huggingFaceRepo.
  ///
  /// In en, this message translates to:
  /// **'Hugging Face repository'**
  String get huggingFaceRepo;

  /// No description provided for @voiceS2SRepoHelp.
  ///
  /// In en, this message translates to:
  /// **'Public GGUF repository ID, for example LiquidAI/LFM3-Omni-2B-GGUF.'**
  String get voiceS2SRepoHelp;

  /// No description provided for @quantization.
  ///
  /// In en, this message translates to:
  /// **'Quantization'**
  String get quantization;

  /// No description provided for @s2sModelLoaded.
  ///
  /// In en, this message translates to:
  /// **'S2S model ready'**
  String get s2sModelLoaded;

  /// No description provided for @qwenOmniInputOnly.
  ///
  /// In en, this message translates to:
  /// **'The Qwen2.5-Omni GGUF currently supports audio input but not speech output in this runtime, so it cannot run as S2S.'**
  String get qwenOmniInputOnly;

  /// No description provided for @s2sVoice.
  ///
  /// In en, this message translates to:
  /// **'Generated voice'**
  String get s2sVoice;

  /// No description provided for @s2sHeadphonesRecommended.
  ///
  /// In en, this message translates to:
  /// **'Use headphones for the most reliable interruption behavior; desktop echo cancellation depends on the audio driver.'**
  String get s2sHeadphonesRecommended;

  /// No description provided for @voiceFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get voiceFemale;

  /// No description provided for @voiceMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get voiceMale;

  /// No description provided for @voiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get voiceMessage;

  /// No description provided for @stopVoiceMode.
  ///
  /// In en, this message translates to:
  /// **'Turn off voice mode'**
  String get stopVoiceMode;

  /// No description provided for @duplexVoiceDescription.
  ///
  /// In en, this message translates to:
  /// **'Keep listening during replies and interrupt by speaking. Availability depends on your platform\'s audio support.'**
  String get duplexVoiceDescription;

  /// No description provided for @voiceModel.
  ///
  /// In en, this message translates to:
  /// **'Intermediate reasoning model'**
  String get voiceModel;

  /// No description provided for @voiceModelDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the local or cloud model that reasons over each recognized voice turn in either mode.'**
  String get voiceModelDescription;

  /// No description provided for @voiceProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get voiceProvider;

  /// No description provided for @voiceModelChoice.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get voiceModelChoice;

  /// No description provided for @voiceRecognitionLanguage.
  ///
  /// In en, this message translates to:
  /// **'Recognition language'**
  String get voiceRecognitionLanguage;

  /// No description provided for @voiceOutputLanguage.
  ///
  /// In en, this message translates to:
  /// **'Speech language'**
  String get voiceOutputLanguage;

  /// No description provided for @voiceOutputVoice.
  ///
  /// In en, this message translates to:
  /// **'Speech voice'**
  String get voiceOutputVoice;

  /// No description provided for @testVoice.
  ///
  /// In en, this message translates to:
  /// **'Test voice'**
  String get testVoice;

  /// No description provided for @ttsVoiceIdHint.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to use the model default'**
  String get ttsVoiceIdHint;

  /// No description provided for @ttsVoiceIdDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter a voice ID supported by the selected TTS model.'**
  String get ttsVoiceIdDescription;

  /// No description provided for @microphoneSensitivity.
  ///
  /// In en, this message translates to:
  /// **'Microphone sensitivity'**
  String get microphoneSensitivity;

  /// No description provided for @microphoneSensitivityDescription.
  ///
  /// In en, this message translates to:
  /// **'Increase if quiet speech is missed; decrease in noisy rooms.'**
  String get microphoneSensitivityDescription;

  /// No description provided for @systemDefaultVoice.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemDefaultVoice;

  /// No description provided for @voiceSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speech rate'**
  String get voiceSpeed;

  /// No description provided for @voiceNoLocalModels.
  ///
  /// In en, this message translates to:
  /// **'No local models installed'**
  String get voiceNoLocalModels;

  /// No description provided for @voiceNoCloudModels.
  ///
  /// In en, this message translates to:
  /// **'No cloud models configured'**
  String get voiceNoCloudModels;

  /// No description provided for @voiceModelRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a model in Settings > Voice mode before starting voice mode.'**
  String get voiceModelRequired;

  /// No description provided for @whisperModel.
  ///
  /// In en, this message translates to:
  /// **'Local Whisper model'**
  String get whisperModel;

  /// No description provided for @whisperModelDescription.
  ///
  /// In en, this message translates to:
  /// **'A larger multilingual model usually improves French recognition. The selected model is downloaded once and runs entirely on this device.'**
  String get whisperModelDescription;

  /// No description provided for @whisperDownload.
  ///
  /// In en, this message translates to:
  /// **'Download and load model'**
  String get whisperDownload;

  /// No description provided for @whisperLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading local Whisper model'**
  String get whisperLoading;

  /// No description provided for @whisperLoaded.
  ///
  /// In en, this message translates to:
  /// **'Model loaded'**
  String get whisperLoaded;

  /// No description provided for @whisperLocalPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Voice recordings are transcribed locally and are not uploaded. The first download requires an internet connection.'**
  String get whisperLocalPrivacy;

  /// No description provided for @duplexUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice mode is unavailable. Check microphone permission and the selected local speech model.'**
  String get duplexUnavailable;

  /// No description provided for @stopVoiceInput.
  ///
  /// In en, this message translates to:
  /// **'Stop voice input'**
  String get stopVoiceInput;

  /// No description provided for @voiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Speech recognition unavailable. Check your microphone, its permissions, and the system speech engine.'**
  String get voiceUnavailable;

  /// No description provided for @voiceDraftChanged.
  ///
  /// In en, this message translates to:
  /// **'Dictation interrupted because the draft changed.'**
  String get voiceDraftChanged;

  /// No description provided for @resizeDockHeight.
  ///
  /// In en, this message translates to:
  /// **'Resize window height'**
  String get resizeDockHeight;

  /// No description provided for @agent.
  ///
  /// In en, this message translates to:
  /// **'Agent'**
  String get agent;

  /// No description provided for @provider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get provider;

  /// No description provided for @model.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get model;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'Recent chats'**
  String get history;

  /// No description provided for @user.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get user;

  /// No description provided for @online.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// No description provided for @settingsHub.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsHub;

  /// No description provided for @cloudModels.
  ///
  /// In en, this message translates to:
  /// **'Cloud models'**
  String get cloudModels;

  /// No description provided for @localModels.
  ///
  /// In en, this message translates to:
  /// **'Local models'**
  String get localModels;

  /// No description provided for @localModelsDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage the folder and downloaded models'**
  String get localModelsDesc;

  /// No description provided for @agents.
  ///
  /// In en, this message translates to:
  /// **'Agents'**
  String get agents;

  /// No description provided for @documents.
  ///
  /// In en, this message translates to:
  /// **'Documents & RAG'**
  String get documents;

  /// No description provided for @sandbox.
  ///
  /// In en, this message translates to:
  /// **'Sandbox & Terminal'**
  String get sandbox;

  /// No description provided for @device.
  ///
  /// In en, this message translates to:
  /// **'Device control'**
  String get device;

  /// No description provided for @server.
  ///
  /// In en, this message translates to:
  /// **'LLM server'**
  String get server;

  /// No description provided for @stats.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get stats;

  /// No description provided for @multiModels.
  ///
  /// In en, this message translates to:
  /// **'Multi-models'**
  String get multiModels;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance & preferences'**
  String get appearance;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSize;

  /// No description provided for @uiScale.
  ///
  /// In en, this message translates to:
  /// **'UI scale'**
  String get uiScale;

  /// No description provided for @font.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get font;

  /// No description provided for @interface.
  ///
  /// In en, this message translates to:
  /// **'Interface'**
  String get interface;

  /// No description provided for @me.
  ///
  /// In en, this message translates to:
  /// **'Me (user)'**
  String get me;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @ramHeadroom.
  ///
  /// In en, this message translates to:
  /// **'RAM headroom (MB)'**
  String get ramHeadroom;

  /// No description provided for @temperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get temperature;

  /// No description provided for @topP.
  ///
  /// In en, this message translates to:
  /// **'Top P'**
  String get topP;

  /// No description provided for @topK.
  ///
  /// In en, this message translates to:
  /// **'Top K'**
  String get topK;

  /// No description provided for @maxTokens.
  ///
  /// In en, this message translates to:
  /// **'Max tokens'**
  String get maxTokens;

  /// No description provided for @modelsFolder.
  ///
  /// In en, this message translates to:
  /// **'Models folder'**
  String get modelsFolder;

  /// No description provided for @browse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get browse;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @models.
  ///
  /// In en, this message translates to:
  /// **'models'**
  String get models;

  /// No description provided for @core.
  ///
  /// In en, this message translates to:
  /// **'Core'**
  String get core;

  /// No description provided for @startWith.
  ///
  /// In en, this message translates to:
  /// **'Start with'**
  String get startWith;

  /// No description provided for @suggestExplain.
  ///
  /// In en, this message translates to:
  /// **'Explain a concept'**
  String get suggestExplain;

  /// No description provided for @suggestWrite.
  ///
  /// In en, this message translates to:
  /// **'Help me write'**
  String get suggestWrite;

  /// No description provided for @suggestCode.
  ///
  /// In en, this message translates to:
  /// **'Write some code'**
  String get suggestCode;

  /// No description provided for @collapseSidebar.
  ///
  /// In en, this message translates to:
  /// **'Collapse sidebar'**
  String get collapseSidebar;

  /// No description provided for @expandSidebar.
  ///
  /// In en, this message translates to:
  /// **'Expand sidebar'**
  String get expandSidebar;

  /// No description provided for @lightMode.
  ///
  /// In en, this message translates to:
  /// **'Light mode'**
  String get lightMode;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get darkMode;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @regenerate.
  ///
  /// In en, this message translates to:
  /// **'Regenerate'**
  String get regenerate;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @reasoning.
  ///
  /// In en, this message translates to:
  /// **'Reasoning'**
  String get reasoning;

  /// No description provided for @renameChat.
  ///
  /// In en, this message translates to:
  /// **'Rename chat'**
  String get renameChat;

  /// No description provided for @deleteChat.
  ///
  /// In en, this message translates to:
  /// **'Delete chat'**
  String get deleteChat;

  /// No description provided for @chatTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat title'**
  String get chatTitle;

  /// No description provided for @select.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get select;

  /// No description provided for @cloudProviders.
  ///
  /// In en, this message translates to:
  /// **'Cloud providers'**
  String get cloudProviders;

  /// No description provided for @notConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get notConnected;

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @addProvider.
  ///
  /// In en, this message translates to:
  /// **'Add provider'**
  String get addProvider;

  /// No description provided for @selectFolderToSaveModels.
  ///
  /// In en, this message translates to:
  /// **'Select a folder to save models'**
  String get selectFolderToSaveModels;

  /// No description provided for @installedModels.
  ///
  /// In en, this message translates to:
  /// **'Installed models'**
  String get installedModels;

  /// No description provided for @noModelsInstalled.
  ///
  /// In en, this message translates to:
  /// **'No models installed'**
  String get noModelsInstalled;

  /// No description provided for @deleteModel.
  ///
  /// In en, this message translates to:
  /// **'Delete model'**
  String get deleteModel;

  /// No description provided for @configureModel.
  ///
  /// In en, this message translates to:
  /// **'Configure model'**
  String get configureModel;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @readyVram.
  ///
  /// In en, this message translates to:
  /// **'Ready (VRAM)'**
  String get readyVram;

  /// No description provided for @catalogue.
  ///
  /// In en, this message translates to:
  /// **'Catalogue'**
  String get catalogue;

  /// No description provided for @downloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get downloaded;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @noDocumentsImported.
  ///
  /// In en, this message translates to:
  /// **'No documents imported.'**
  String get noDocumentsImported;

  /// No description provided for @importDocument.
  ///
  /// In en, this message translates to:
  /// **'Import document'**
  String get importDocument;

  /// No description provided for @sandboxTerminal.
  ///
  /// In en, this message translates to:
  /// **'Sandbox & Terminal'**
  String get sandboxTerminal;

  /// No description provided for @terminalReady.
  ///
  /// In en, this message translates to:
  /// **'Terminal ready...'**
  String get terminalReady;

  /// No description provided for @deviceControl.
  ///
  /// In en, this message translates to:
  /// **'Device control'**
  String get deviceControl;

  /// No description provided for @deviceOverview.
  ///
  /// In en, this message translates to:
  /// **'Hardware overview'**
  String get deviceOverview;

  /// No description provided for @deviceModel.
  ///
  /// In en, this message translates to:
  /// **'Device model'**
  String get deviceModel;

  /// No description provided for @manufacturer.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer'**
  String get manufacturer;

  /// No description provided for @androidVersion.
  ///
  /// In en, this message translates to:
  /// **'Android version'**
  String get androidVersion;

  /// No description provided for @deviceModelUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Model information unavailable'**
  String get deviceModelUnavailable;

  /// No description provided for @noGpuDetected.
  ///
  /// In en, this message translates to:
  /// **'No GPU detected'**
  String get noGpuDetected;

  /// No description provided for @gpu.
  ///
  /// In en, this message translates to:
  /// **'GPU'**
  String get gpu;

  /// No description provided for @os.
  ///
  /// In en, this message translates to:
  /// **'OS'**
  String get os;

  /// No description provided for @arch.
  ///
  /// In en, this message translates to:
  /// **'Arch'**
  String get arch;

  /// No description provided for @cpu.
  ///
  /// In en, this message translates to:
  /// **'CPU'**
  String get cpu;

  /// No description provided for @cores.
  ///
  /// In en, this message translates to:
  /// **'Cores'**
  String get cores;

  /// No description provided for @ramMb.
  ///
  /// In en, this message translates to:
  /// **'RAM (MB)'**
  String get ramMb;

  /// No description provided for @vramMb.
  ///
  /// In en, this message translates to:
  /// **'VRAM (MB)'**
  String get vramMb;

  /// No description provided for @vendor.
  ///
  /// In en, this message translates to:
  /// **'Vendor'**
  String get vendor;

  /// No description provided for @runtime.
  ///
  /// In en, this message translates to:
  /// **'Runtime'**
  String get runtime;

  /// No description provided for @llmServer.
  ///
  /// In en, this message translates to:
  /// **'LLM server'**
  String get llmServer;

  /// No description provided for @serverNotRunning.
  ///
  /// In en, this message translates to:
  /// **'Server not running'**
  String get serverNotRunning;

  /// No description provided for @startServer.
  ///
  /// In en, this message translates to:
  /// **'Start server'**
  String get startServer;

  /// No description provided for @statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statistics;

  /// No description provided for @coreVersion.
  ///
  /// In en, this message translates to:
  /// **'Core version'**
  String get coreVersion;

  /// No description provided for @downloadManager.
  ///
  /// In en, this message translates to:
  /// **'Download manager'**
  String get downloadManager;

  /// No description provided for @noDownloads.
  ///
  /// In en, this message translates to:
  /// **'No downloads'**
  String get noDownloads;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @contextSize.
  ///
  /// In en, this message translates to:
  /// **'Context size'**
  String get contextSize;

  /// No description provided for @filteredByRam.
  ///
  /// In en, this message translates to:
  /// **'Filtered by available RAM. More models appear on a more powerful PC.'**
  String get filteredByRam;

  /// No description provided for @unloaded.
  ///
  /// In en, this message translates to:
  /// **'Unloaded'**
  String get unloaded;

  /// No description provided for @newAgent.
  ///
  /// In en, this message translates to:
  /// **'New agent'**
  String get newAgent;

  /// No description provided for @editAgent.
  ///
  /// In en, this message translates to:
  /// **'Edit agent'**
  String get editAgent;

  /// No description provided for @deleteAgent.
  ///
  /// In en, this message translates to:
  /// **'Delete agent'**
  String get deleteAgent;

  /// No description provided for @deleteAgentConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}? This cannot be undone.'**
  String deleteAgentConfirmation(Object name);

  /// No description provided for @agentName.
  ///
  /// In en, this message translates to:
  /// **'Agent name'**
  String get agentName;

  /// No description provided for @avatar.
  ///
  /// In en, this message translates to:
  /// **'Avatar'**
  String get avatar;

  /// No description provided for @systemPrompt.
  ///
  /// In en, this message translates to:
  /// **'System prompt'**
  String get systemPrompt;

  /// No description provided for @quickPrompts.
  ///
  /// In en, this message translates to:
  /// **'Suggested prompts'**
  String get quickPrompts;

  /// No description provided for @quickPromptsHint.
  ///
  /// In en, this message translates to:
  /// **'Enter one suggested prompt per line.'**
  String get quickPromptsHint;

  /// No description provided for @voiceArchitectureTitle.
  ///
  /// In en, this message translates to:
  /// **'Full-Duplex Voice Architecture'**
  String get voiceArchitectureTitle;

  /// No description provided for @voiceArchitectureDescription.
  ///
  /// In en, this message translates to:
  /// **'Microphone → VAD + Whisper ASR → LLM Reasoning → Kokoro TTS → Speaker. Continuous VAD enables barge-in during synthesis.'**
  String get voiceArchitectureDescription;

  /// No description provided for @whisperModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Whisper Model'**
  String get whisperModelLabel;

  /// No description provided for @whisperModelDescriptionSidecar.
  ///
  /// In en, this message translates to:
  /// **'faster-whisper model loaded by the Python sidecar. Larger models improve accuracy.'**
  String get whisperModelDescriptionSidecar;

  /// No description provided for @whisperDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get whisperDevice;

  /// No description provided for @whisperComputeType.
  ///
  /// In en, this message translates to:
  /// **'Compute Type'**
  String get whisperComputeType;

  /// No description provided for @kokoroTtsTitle.
  ///
  /// In en, this message translates to:
  /// **'Kokoro TTS'**
  String get kokoroTtsTitle;

  /// No description provided for @kokoroTtsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get kokoroTtsLanguage;

  /// No description provided for @kokoroTtsVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get kokoroTtsVoice;

  /// No description provided for @kokoroTtsSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get kokoroTtsSpeed;

  /// No description provided for @vadSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice Activity Detection & Barge-in'**
  String get vadSectionTitle;

  /// No description provided for @vadSectionDescription.
  ///
  /// In en, this message translates to:
  /// **'Silero VAD runs continuously in the sidecar. It detects speech for transcription and enables interruption during synthesis.'**
  String get vadSectionDescription;

  /// No description provided for @vadSensitivity.
  ///
  /// In en, this message translates to:
  /// **'VAD Sensitivity'**
  String get vadSensitivity;

  /// No description provided for @vadSensitivityDescription.
  ///
  /// In en, this message translates to:
  /// **'Lower = more sensitive (detects whispers). Higher = fewer false positives.'**
  String get vadSensitivityDescription;

  /// No description provided for @bargeInEnabled.
  ///
  /// In en, this message translates to:
  /// **'Barge-in Enabled'**
  String get bargeInEnabled;

  /// No description provided for @bargeInDescription.
  ///
  /// In en, this message translates to:
  /// **'Allow interrupting the response by speaking. VAD continues listening during synthesis.'**
  String get bargeInDescription;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
