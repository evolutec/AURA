// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get cancel => 'Cancel';

  @override
  String get newChat => 'New chat';

  @override
  String get chat => 'Chat';

  @override
  String get aura => 'Aura';

  @override
  String get welcome => 'Welcome to AURA';

  @override
  String get tagline => 'The Swiss knife of AI';

  @override
  String get placeholder => 'Type a message...';

  @override
  String get send => 'Send';

  @override
  String get stop => 'Stop';

  @override
  String get attach => 'Attach';

  @override
  String get voiceInput => 'Voice input';

  @override
  String get voiceMode => 'Voice mode';

  @override
  String get voicePipelineMode => 'Classic pipeline';

  @override
  String get voiceS2SMode => 'Speech-to-speech (S2S)';

  @override
  String get voicePipelineDescription =>
      'Input speech model → selected local or cloud reasoning model → native or selected TTS output.';

  @override
  String get voiceS2SDescription =>
      'Separate input ASR → selected local or cloud reasoning model → selected local speech output model. Barge-in cancels the current reply.';

  @override
  String get voiceS2SDesktopOnly =>
      'Local S2S voice is currently available only on desktop.';

  @override
  String get voiceRecognitionEngine => 'Recognition engine';

  @override
  String get fluidSpeechModel => 'Fluid Speech Pro';

  @override
  String get fluidSpeechDesktopOnly => 'Fluid Speech Pro (desktop only)';

  @override
  String get fluidSpeechDescription =>
      '25-language ASR model. First use downloads its 941 MB GGUF and the small native runtime.';

  @override
  String get asrModelLoaded => 'Recognition model ready';

  @override
  String get voiceS2SModel => 'Speech-to-speech model';

  @override
  String get voiceS2SModelDescription =>
      'This model synthesizes only the final answer from the reasoning model. LFM3-Omni is the verified preset; other repositories are experimental.';

  @override
  String get huggingFaceRepo => 'Hugging Face repository';

  @override
  String get voiceS2SRepoHelp =>
      'Public GGUF repository ID, for example LiquidAI/LFM3-Omni-2B-GGUF.';

  @override
  String get quantization => 'Quantization';

  @override
  String get s2sModelLoaded => 'S2S model ready';

  @override
  String get qwenOmniInputOnly =>
      'The Qwen2.5-Omni GGUF currently supports audio input but not speech output in this runtime, so it cannot run as S2S.';

  @override
  String get s2sVoice => 'Generated voice';

  @override
  String get s2sHeadphonesRecommended =>
      'Use headphones for the most reliable interruption behavior; desktop echo cancellation depends on the audio driver.';

  @override
  String get voiceFemale => 'Female';

  @override
  String get voiceMale => 'Male';

  @override
  String get voiceMessage => 'Voice message';

  @override
  String get stopVoiceMode => 'Turn off voice mode';

  @override
  String get duplexVoiceDescription =>
      'Keep listening during replies and interrupt by speaking. Availability depends on your platform\'s audio support.';

  @override
  String get voiceModel => 'Intermediate reasoning model';

  @override
  String get voiceModelDescription =>
      'Choose the local or cloud model that reasons over each recognized voice turn in either mode.';

  @override
  String get voiceProvider => 'Provider';

  @override
  String get voiceModelChoice => 'Model';

  @override
  String get voiceRecognitionLanguage => 'Recognition language';

  @override
  String get voiceOutputLanguage => 'Speech language';

  @override
  String get voiceOutputVoice => 'Speech voice';

  @override
  String get testVoice => 'Test voice';

  @override
  String get ttsVoiceIdHint => 'Leave blank to use the model default';

  @override
  String get ttsVoiceIdDescription =>
      'Enter a voice ID supported by the selected TTS model.';

  @override
  String get microphoneSensitivity => 'Microphone sensitivity';

  @override
  String get microphoneSensitivityDescription =>
      'Increase if quiet speech is missed; decrease in noisy rooms.';

  @override
  String get systemDefaultVoice => 'System default';

  @override
  String get voiceSpeed => 'Speech rate';

  @override
  String get voiceNoLocalModels => 'No local models installed';

  @override
  String get voiceNoCloudModels => 'No cloud models configured';

  @override
  String get voiceModelRequired =>
      'Choose a model in Settings > Voice mode before starting voice mode.';

  @override
  String get whisperModel => 'Local Whisper model';

  @override
  String get whisperModelDescription =>
      'A larger multilingual model usually improves French recognition. The selected model is downloaded once and runs entirely on this device.';

  @override
  String get whisperDownload => 'Download and load model';

  @override
  String get whisperLoading => 'Loading local Whisper model';

  @override
  String get whisperLoaded => 'Model loaded';

  @override
  String get whisperLocalPrivacy =>
      'Voice recordings are transcribed locally and are not uploaded. The first download requires an internet connection.';

  @override
  String get duplexUnavailable =>
      'Voice mode is unavailable. Check microphone permission and the selected local speech model.';

  @override
  String get stopVoiceInput => 'Stop voice input';

  @override
  String get voiceUnavailable =>
      'Speech recognition unavailable. Check your microphone, its permissions, and the system speech engine.';

  @override
  String get voiceDraftChanged =>
      'Dictation interrupted because the draft changed.';

  @override
  String get resizeDockHeight => 'Resize window height';

  @override
  String get agent => 'Agent';

  @override
  String get provider => 'Provider';

  @override
  String get model => 'Model';

  @override
  String get settings => 'Settings';

  @override
  String get about => 'About';

  @override
  String get history => 'Recent chats';

  @override
  String get user => 'User';

  @override
  String get online => 'Online';

  @override
  String get settingsHub => 'Settings';

  @override
  String get cloudModels => 'Cloud models';

  @override
  String get localModels => 'Local models';

  @override
  String get localModelsDesc => 'Manage the folder and downloaded models';

  @override
  String get agents => 'Agents';

  @override
  String get documents => 'Documents & RAG';

  @override
  String get sandbox => 'Sandbox & Terminal';

  @override
  String get device => 'Device control';

  @override
  String get server => 'LLM server';

  @override
  String get stats => 'Statistics';

  @override
  String get multiModels => 'Multi-models';

  @override
  String get appearance => 'Appearance & preferences';

  @override
  String get textSize => 'Text size';

  @override
  String get uiScale => 'UI scale';

  @override
  String get font => 'Font';

  @override
  String get interface => 'Interface';

  @override
  String get me => 'Me (user)';

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get dark => 'Dark';

  @override
  String get light => 'Light';

  @override
  String get ramHeadroom => 'RAM headroom (MB)';

  @override
  String get temperature => 'Temperature';

  @override
  String get topP => 'Top P';

  @override
  String get topK => 'Top K';

  @override
  String get maxTokens => 'Max tokens';

  @override
  String get modelsFolder => 'Models folder';

  @override
  String get browse => 'Browse';

  @override
  String get save => 'Save';

  @override
  String get close => 'Close';

  @override
  String get models => 'models';

  @override
  String get core => 'Core';

  @override
  String get startWith => 'Start with';

  @override
  String get suggestExplain => 'Explain a concept';

  @override
  String get suggestWrite => 'Help me write';

  @override
  String get suggestCode => 'Write some code';

  @override
  String get collapseSidebar => 'Collapse sidebar';

  @override
  String get expandSidebar => 'Expand sidebar';

  @override
  String get lightMode => 'Light mode';

  @override
  String get darkMode => 'Dark mode';

  @override
  String get you => 'You';

  @override
  String get regenerate => 'Regenerate';

  @override
  String get copy => 'Copy';

  @override
  String get reasoning => 'Reasoning';

  @override
  String get renameChat => 'Rename chat';

  @override
  String get deleteChat => 'Delete chat';

  @override
  String get chatTitle => 'Chat title';

  @override
  String get select => 'Select';

  @override
  String get cloudProviders => 'Cloud providers';

  @override
  String get notConnected => 'Not connected';

  @override
  String get connect => 'Connect';

  @override
  String get addProvider => 'Add provider';

  @override
  String get selectFolderToSaveModels => 'Select a folder to save models';

  @override
  String get installedModels => 'Installed models';

  @override
  String get noModelsInstalled => 'No models installed';

  @override
  String get deleteModel => 'Delete model';

  @override
  String get configureModel => 'Configure model';

  @override
  String get loading => 'Loading...';

  @override
  String get readyVram => 'Ready (VRAM)';

  @override
  String get catalogue => 'Catalogue';

  @override
  String get downloaded => 'Downloaded';

  @override
  String get download => 'Download';

  @override
  String get noDocumentsImported => 'No documents imported.';

  @override
  String get importDocument => 'Import document';

  @override
  String get sandboxTerminal => 'Sandbox & Terminal';

  @override
  String get terminalReady => 'Terminal ready...';

  @override
  String get deviceControl => 'Device control';

  @override
  String get deviceOverview => 'Hardware overview';

  @override
  String get deviceModel => 'Device model';

  @override
  String get manufacturer => 'Manufacturer';

  @override
  String get androidVersion => 'Android version';

  @override
  String get deviceModelUnavailable => 'Model information unavailable';

  @override
  String get noGpuDetected => 'No GPU detected';

  @override
  String get gpu => 'GPU';

  @override
  String get os => 'OS';

  @override
  String get arch => 'Arch';

  @override
  String get cpu => 'CPU';

  @override
  String get cores => 'Cores';

  @override
  String get ramMb => 'RAM (MB)';

  @override
  String get vramMb => 'VRAM (MB)';

  @override
  String get vendor => 'Vendor';

  @override
  String get runtime => 'Runtime';

  @override
  String get llmServer => 'LLM server';

  @override
  String get serverNotRunning => 'Server not running';

  @override
  String get startServer => 'Start server';

  @override
  String get statistics => 'Statistics';

  @override
  String get coreVersion => 'Core version';

  @override
  String get downloadManager => 'Download manager';

  @override
  String get noDownloads => 'No downloads';

  @override
  String get resume => 'Resume';

  @override
  String get pause => 'Pause';

  @override
  String get contextSize => 'Context size';

  @override
  String get filteredByRam =>
      'Filtered by available RAM. More models appear on a more powerful PC.';

  @override
  String get unloaded => 'Unloaded';

  @override
  String get newAgent => 'New agent';

  @override
  String get editAgent => 'Edit agent';

  @override
  String get deleteAgent => 'Delete agent';

  @override
  String deleteAgentConfirmation(Object name) {
    return 'Delete $name? This cannot be undone.';
  }

  @override
  String get agentName => 'Agent name';

  @override
  String get avatar => 'Avatar';

  @override
  String get systemPrompt => 'System prompt';

  @override
  String get quickPrompts => 'Suggested prompts';

  @override
  String get quickPromptsHint => 'Enter one suggested prompt per line.';

  @override
  String get voiceArchitectureTitle => 'Full-Duplex Voice Architecture';

  @override
  String get voiceArchitectureDescription =>
      'Microphone → VAD + Whisper ASR → LLM Reasoning → Kokoro TTS → Speaker. Continuous VAD enables barge-in during synthesis.';

  @override
  String get whisperModelLabel => 'Whisper Model';

  @override
  String get whisperModelDescriptionSidecar =>
      'faster-whisper model loaded by the Python sidecar. Larger models improve accuracy.';

  @override
  String get whisperDevice => 'Device';

  @override
  String get whisperComputeType => 'Compute Type';

  @override
  String get kokoroTtsTitle => 'Kokoro TTS';

  @override
  String get kokoroTtsLanguage => 'Language';

  @override
  String get kokoroTtsVoice => 'Voice';

  @override
  String get kokoroTtsSpeed => 'Speed';

  @override
  String get vadSectionTitle => 'Voice Activity Detection & Barge-in';

  @override
  String get vadSectionDescription =>
      'Silero VAD runs continuously in the sidecar. It detects speech for transcription and enables interruption during synthesis.';

  @override
  String get vadSensitivity => 'VAD Sensitivity';

  @override
  String get vadSensitivityDescription =>
      'Lower = more sensitive (detects whispers). Higher = fewer false positives.';

  @override
  String get bargeInEnabled => 'Barge-in Enabled';

  @override
  String get bargeInDescription =>
      'Allow interrupting the response by speaking. VAD continues listening during synthesis.';
}
