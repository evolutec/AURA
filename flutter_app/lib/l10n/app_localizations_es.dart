// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get cancel => 'Cancelar';

  @override
  String get newChat => 'Nuevo chat';

  @override
  String get chat => 'Chat';

  @override
  String get aura => 'Aura';

  @override
  String get welcome => 'Bienvenido a AURA';

  @override
  String get tagline => 'La navaja suiza de la IA';

  @override
  String get placeholder => 'Escribe un mensaje...';

  @override
  String get send => 'Enviar';

  @override
  String get stop => 'Detener';

  @override
  String get attach => 'Adjuntar';

  @override
  String get voiceInput => 'Entrada de voz';

  @override
  String get voiceMode => 'Modo de voz';

  @override
  String get voicePipelineMode => 'Cadena clásica';

  @override
  String get voiceS2SMode => 'Voz a voz (S2S)';

  @override
  String get voicePipelineDescription =>
      'Modelo de entrada de voz → razonamiento local o en la nube → voz nativa o motor TTS seleccionado.';

  @override
  String get voiceS2SDescription =>
      'ASR de entrada → razonamiento local o en la nube → modelo local de voz de salida. Interrumpir cancela la respuesta actual.';

  @override
  String get voiceS2SDesktopOnly =>
      'La voz S2S local solo está disponible actualmente en escritorio.';

  @override
  String get voiceRecognitionEngine => 'Motor de reconocimiento';

  @override
  String get fluidSpeechModel => 'Fluid Speech Pro';

  @override
  String get fluidSpeechDesktopOnly => 'Fluid Speech Pro (solo escritorio)';

  @override
  String get fluidSpeechDescription =>
      'ASR en 25 idiomas. La primera descarga incluye el modelo GGUF de 941 MB y un pequeño runtime nativo.';

  @override
  String get asrModelLoaded => 'Modelo de reconocimiento listo';

  @override
  String get voiceS2SModel => 'Modelo de voz a voz';

  @override
  String get voiceS2SModelDescription =>
      'Este modelo sintetiza solo la respuesta final del modelo de razonamiento. LFM3-Omni es el preset verificado; otros repositorios son experimentales.';

  @override
  String get huggingFaceRepo => 'Repositorio de Hugging Face';

  @override
  String get voiceS2SRepoHelp =>
      'ID de un repositorio GGUF público, por ejemplo LiquidAI/LFM3-Omni-2B-GGUF.';

  @override
  String get quantization => 'Cuantización';

  @override
  String get s2sModelLoaded => 'Modelo S2S listo';

  @override
  String get qwenOmniInputOnly =>
      'El GGUF de Qwen2.5-Omni admite entrada de audio, pero no salida de voz en este runtime; no puede usarse como S2S.';

  @override
  String get s2sVoice => 'Voz generada';

  @override
  String get s2sHeadphonesRecommended =>
      'Usa auriculares para interrumpir con mayor fiabilidad; la cancelación de eco en escritorio depende del controlador de audio.';

  @override
  String get voiceFemale => 'Femenina';

  @override
  String get voiceMale => 'Masculina';

  @override
  String get voiceMessage => 'Mensaje de voz';

  @override
  String get stopVoiceMode => 'Desactivar el modo de voz';

  @override
  String get duplexVoiceDescription =>
      'Mantiene la escucha durante las respuestas y permite interrumpir hablando. Depende del soporte de audio de la plataforma.';

  @override
  String get voiceModel => 'Modelo de razonamiento intermedio';

  @override
  String get voiceModelDescription =>
      'Elige el modelo local o en la nube que razona sobre cada turno de voz reconocido en ambos modos.';

  @override
  String get voiceProvider => 'Proveedor';

  @override
  String get voiceModelChoice => 'Modelo';

  @override
  String get voiceRecognitionLanguage => 'Idioma de reconocimiento';

  @override
  String get voiceOutputLanguage => 'Idioma de voz';

  @override
  String get voiceOutputVoice => 'Voz sintetizada';

  @override
  String get testVoice => 'Probar voz';

  @override
  String get ttsVoiceIdHint =>
      'Déjalo vacío para usar la voz predeterminada del modelo';

  @override
  String get ttsVoiceIdDescription =>
      'Introduce un identificador de voz compatible con el modelo TTS seleccionado.';

  @override
  String get microphoneSensitivity => 'Sensibilidad del micrófono';

  @override
  String get microphoneSensitivityDescription =>
      'Auméntala si no detecta voces bajas; redúcela si hay mucho ruido.';

  @override
  String get systemDefaultVoice => 'Predeterminada del sistema';

  @override
  String get voiceSpeed => 'Velocidad de voz';

  @override
  String get voiceNoLocalModels => 'No hay modelos locales instalados';

  @override
  String get voiceNoCloudModels => 'No hay modelos en la nube configurados';

  @override
  String get voiceModelRequired =>
      'Elige un modelo en Ajustes > Modo de voz antes de iniciar el modo de voz.';

  @override
  String get whisperModel => 'Modelo Whisper local';

  @override
  String get whisperModelDescription =>
      'Un modelo multilingüe más grande suele mejorar el reconocimiento del francés. Se descarga una vez y funciona completamente en este dispositivo.';

  @override
  String get whisperDownload => 'Descargar y cargar modelo';

  @override
  String get whisperLoading => 'Cargando el modelo Whisper local';

  @override
  String get whisperLoaded => 'Modelo cargado';

  @override
  String get whisperLocalPrivacy =>
      'El audio se transcribe localmente y no se envía. La primera descarga requiere conexión a Internet.';

  @override
  String get duplexUnavailable =>
      'El modo de voz no está disponible. Comprueba el permiso del micrófono y el modelo de voz local seleccionado.';

  @override
  String get stopVoiceInput => 'Detener entrada de voz';

  @override
  String get voiceUnavailable =>
      'Reconocimiento de voz no disponible. Comprueba el micrófono, sus permisos y el motor de voz del sistema.';

  @override
  String get voiceDraftChanged =>
      'Dictado interrumpido porque se modificó el borrador.';

  @override
  String get resizeDockHeight => 'Cambiar la altura de la ventana';

  @override
  String get agent => 'Agente';

  @override
  String get provider => 'Proveedor';

  @override
  String get model => 'Modelo';

  @override
  String get settings => 'Ajustes';

  @override
  String get about => 'Acerca de';

  @override
  String get history => 'Conversaciones recientes';

  @override
  String get user => 'Usuario';

  @override
  String get online => 'En línea';

  @override
  String get settingsHub => 'Ajustes';

  @override
  String get cloudModels => 'Modelos cloud';

  @override
  String get localModels => 'Modelos locales';

  @override
  String get localModelsDesc => 'Gestiona la carpeta y los modelos descargados';

  @override
  String get agents => 'Agentes';

  @override
  String get documents => 'Documentos & RAG';

  @override
  String get sandbox => 'Sandbox & Terminal';

  @override
  String get device => 'Control del dispositivo';

  @override
  String get server => 'Servidor LLM';

  @override
  String get stats => 'Estadísticas';

  @override
  String get multiModels => 'Multi-modelos';

  @override
  String get appearance => 'Apariencia & preferencias';

  @override
  String get textSize => 'Tamaño del texto';

  @override
  String get uiScale => 'Escala de la interfaz';

  @override
  String get font => 'Fuente';

  @override
  String get interface => 'Interfaz';

  @override
  String get me => 'Yo (usuario)';

  @override
  String get language => 'Idioma';

  @override
  String get theme => 'Tema';

  @override
  String get dark => 'Oscuro';

  @override
  String get light => 'Claro';

  @override
  String get ramHeadroom => 'Margen RAM (MB)';

  @override
  String get temperature => 'Temperatura';

  @override
  String get topP => 'Top P';

  @override
  String get topK => 'Top K';

  @override
  String get maxTokens => 'Tokens máx';

  @override
  String get modelsFolder => 'Carpeta de modelos';

  @override
  String get browse => 'Examinar';

  @override
  String get save => 'Guardar';

  @override
  String get close => 'Cerrar';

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
  String get collapseSidebar => 'Contraer barra lateral';

  @override
  String get expandSidebar => 'Expandir barra lateral';

  @override
  String get lightMode => 'Modo claro';

  @override
  String get darkMode => 'Modo oscuro';

  @override
  String get you => 'Tú';

  @override
  String get regenerate => 'Regenerar';

  @override
  String get copy => 'Copiar';

  @override
  String get reasoning => 'Razonamiento';

  @override
  String get renameChat => 'Renombrar chat';

  @override
  String get deleteChat => 'Eliminar chat';

  @override
  String get chatTitle => 'Título del chat';

  @override
  String get select => 'Seleccionar';

  @override
  String get cloudProviders => 'Proveedores cloud';

  @override
  String get notConnected => 'No conectado';

  @override
  String get connect => 'Conectar';

  @override
  String get addProvider => 'Añadir proveedor';

  @override
  String get selectFolderToSaveModels =>
      'Seleccionar carpeta para guardar modelos';

  @override
  String get installedModels => 'Modelos instalados';

  @override
  String get noModelsInstalled => 'Ningún modelo instalado';

  @override
  String get deleteModel => 'Eliminar modelo';

  @override
  String get configureModel => 'Configurar modelo';

  @override
  String get loading => 'Cargando...';

  @override
  String get readyVram => 'Listo (VRAM)';

  @override
  String get catalogue => 'Catálogo';

  @override
  String get downloaded => 'Descargado';

  @override
  String get download => 'Descargar';

  @override
  String get noDocumentsImported => 'Sin documentos importados.';

  @override
  String get importDocument => 'Importar documento';

  @override
  String get sandboxTerminal => 'Sandbox & Terminal';

  @override
  String get terminalReady => 'Terminal listo...';

  @override
  String get deviceControl => 'Control del dispositivo';

  @override
  String get deviceOverview => 'Resumen del hardware';

  @override
  String get deviceModel => 'Modelo del dispositivo';

  @override
  String get manufacturer => 'Fabricante';

  @override
  String get androidVersion => 'Versión de Android';

  @override
  String get deviceModelUnavailable => 'Información del modelo no disponible';

  @override
  String get noGpuDetected => 'Sin GPU detectada';

  @override
  String get gpu => 'GPU';

  @override
  String get os => 'SO';

  @override
  String get arch => 'Arq';

  @override
  String get cpu => 'CPU';

  @override
  String get cores => 'Núcleos';

  @override
  String get ramMb => 'RAM (MB)';

  @override
  String get vramMb => 'VRAM (MB)';

  @override
  String get vendor => 'Proveedor';

  @override
  String get runtime => 'Runtime';

  @override
  String get llmServer => 'Servidor LLM';

  @override
  String get serverNotRunning => 'Servidor no iniciado';

  @override
  String get startServer => 'Iniciar servidor';

  @override
  String get statistics => 'Estadísticas';

  @override
  String get coreVersion => 'Versión del núcleo';

  @override
  String get downloadManager => 'Gestor de descargas';

  @override
  String get noDownloads => 'Sin descargas';

  @override
  String get resume => 'Reanudar';

  @override
  String get pause => 'Pausar';

  @override
  String get contextSize => 'Tamaño del contexto';

  @override
  String get filteredByRam =>
      'Filtrado por RAM disponible. Más modelos aparecen en un PC más potente.';

  @override
  String get unloaded => 'Descargado';

  @override
  String get newAgent => 'Nuevo agente';

  @override
  String get editAgent => 'Editar agente';

  @override
  String get deleteAgent => 'Eliminar agente';

  @override
  String deleteAgentConfirmation(Object name) {
    return '¿Eliminar $name? Esta acción no se puede deshacer.';
  }

  @override
  String get agentName => 'Nombre del agente';

  @override
  String get avatar => 'Avatar';

  @override
  String get systemPrompt => 'Prompt del sistema';

  @override
  String get quickPrompts => 'Prompts sugeridos';

  @override
  String get quickPromptsHint => 'Escribe un prompt sugerido por línea.';

  @override
  String get voiceArchitectureTitle => 'Arquitectura de voz full-duplex';

  @override
  String get voiceArchitectureDescription =>
      'Micrófono → VAD + Whisper ASR → LLM Razonamiento → Kokoro TTS → Altavoz. VAD continuo para interrupción durante la síntesis.';

  @override
  String get whisperModelLabel => 'Modelo Whisper';

  @override
  String get whisperModelDescriptionSidecar =>
      'Modelo faster-whisper cargado por el sidecar Python. Modelos más grandes mejoran la precisión.';

  @override
  String get whisperDevice => 'Dispositivo';

  @override
  String get whisperComputeType => 'Tipo de cálculo';

  @override
  String get kokoroTtsTitle => 'Kokoro TTS';

  @override
  String get kokoroTtsLanguage => 'Idioma';

  @override
  String get kokoroTtsVoice => 'Voz';

  @override
  String get kokoroTtsSpeed => 'Velocidad';

  @override
  String get vadSectionTitle => 'Detección de actividad de voz y Barge-in';

  @override
  String get vadSectionDescription =>
      'Silero VAD se ejecuta continuamente en el sidecar. Detecta voz para transcripción y permite interrupción durante la síntesis.';

  @override
  String get vadSensitivity => 'Sensibilidad VAD';

  @override
  String get vadSensitivityDescription =>
      'Más bajo = más sensible (detecta susurros). Más alto = menos falsos positivos.';

  @override
  String get bargeInEnabled => 'Barge-in activado';

  @override
  String get bargeInDescription =>
      'Permite interrumpir la respuesta hablando. VAD sigue escuchando durante la síntesis.';
}
