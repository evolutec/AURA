import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import '../ffi/ffi_bindings.dart';
import '../logger.dart';

/// Orchestrateur vocal AURA (LFM3-OMNI + modèles spécialistes).
///
/// Wrapper Dart au-dessus de la FFI Rust (`aura_orchestrator_*`). Le modèle
/// principal (LFM3-OMNI) est chargé au démarrage et peut déléguer des
/// sous-tâches à des spécialistes (math, knowledge, code, ...).
class ModelOrchestrator {
  Pointer<Void>? _ptr;

  ModelOrchestrator._();

  /// Crée un orchestrateur natif (aucun modèle chargé).
  factory ModelOrchestrator.create() {
    final o = ModelOrchestrator._();
    o._ptr = auraOrchestratorCreate();
    return o;
  }

  bool get isCreated => _ptr != null && _ptr != nullptr;

  /// Charge le modèle orchestrateur principal (LFM3-OMNI) depuis un GGUF.
  /// Retourne `true` si le chargement a réussi.
  bool load(String path) {
    if (_ptr == null) return false;
    final rc = auraOrchestratorLoad(_ptr!, path);
    return rc == 0;
  }

  /// Enregistre un modèle spécialiste (chargé au premier appel).
  void registerSpecialist(String name, String path, String kind) {
    if (_ptr == null) return;
    auraOrchestratorRegisterSpecialist(_ptr!, name, path, kind);
  }

  /// Requête directe vers l'orchestrateur. Retourne le texte complet.
  String query(String text, {String paramsJson = '{}'}) {
    if (_ptr == null) return '';
    return auraOrchestratorQuery(_ptr!, text, paramsJson);
  }

  /// Requête déléguée : orchestrateur + spécialistes, puis synthèse.
  /// `specialists` est la liste des noms à consulter (vide = tous).
  String queryDelegated(
    String text,
    List<String> specialists, {
    String paramsJson = '{}',
  }) {
    if (_ptr == null) return '';
    final specs = specialists.isEmpty ? '[]' : _encodeList(specialists);
    return auraOrchestratorQueryDelegated(_ptr!, text, paramsJson, specs);
  }

  /// Requête avec mode de génération LFM3-Omni ("text", "audio", "interleaved").
  String queryMode(String text, String mode, {String paramsJson = '{}'}) {
    if (_ptr == null) return '';
    return auraOrchestratorQueryMode(_ptr!, text, mode, paramsJson);
  }

  /// ASR natif LFM3-Omni : audio PCM f32 16 kHz → texte.
  String transcribe(Float32List audio) {
    if (_ptr == null) return '';
    return auraOrchestratorTranscribe(_ptr!, audio);
  }

  /// TTS natif LFM3-Omni : texte → JSON `{sample_rate, pcm}`.
  String synthesize(String text, {String voice = 'female'}) {
    if (_ptr == null) return '';
    return auraOrchestratorSynthesize(_ptr!, text, voice);
  }

  /// Branche le runtime audio `llama-tts` (binaire + GGUF + mmproj).
  /// `output` : "raw" (f32) ou "wav". Retourne `true` si succès.
  bool setAudioRuntime(String binary, String model,
      {String mmproj = '', String lang = 'fr', String output = 'wav',
      String asrBinary = ''}) {
    if (_ptr == null) return false;
    final rc = auraOrchestratorSetAudioRuntime(
        _ptr!, binary, model, mmproj, lang, output, asrBinary);
    return rc == 0;
  }

  /// Enregistre un outil externe (schema JSON).
  void registerTool(String schemaJson) {
    if (_ptr == null) return;
    auraOrchestratorRegisterTool(_ptr!, schemaJson);
  }

  /// Enregistre un outil builtin natif ("calculator" ou "echo").
  void registerBuiltinTool(String name) {
    if (_ptr == null) return;
    auraOrchestratorRegisterBuiltinTool(_ptr!, name);
  }

  /// Requête avec tool calling (LFM3-Omni parse/execute/regenere).
  String queryWithTools(String text,
      {String paramsJson = '{}', int maxRounds = 4}) {
    if (_ptr == null) return '';
    return auraOrchestratorQueryWithTools(_ptr!, text, paramsJson, maxRounds);
  }

  /// Suite avec outils externes executes par l'appelant.
  String continueWithTools(String resultsJson,
      {String paramsJson = '{}', int maxRounds = 4}) {
    if (_ptr == null) return '';
    return auraOrchestratorContinueWithTools(
        _ptr!, resultsJson, paramsJson, maxRounds);
  }

  /// Les derniers appels d'outils parses (JSON).
  String lastToolCallsJson() {
    if (_ptr == null) return '[]';
    return auraOrchestratorLastToolCallsJson(_ptr!);
  }

  /// Runtime audio (llama-tts) branché et disponible ?
  bool audioAvailable() {
    if (_ptr == null) return false;
    final s = statusJson();
    return s.contains('"audio_available":true') ||
        s.contains('"audio_available": true');
  }

  /// Délégation parallèle (streaming) : spécialistes en concurrence.
  String queryDelegatedParallel(String text,
      {List<String> specialists = const [], String paramsJson = '{}'}) {
    if (_ptr == null) return '';
    final specs = specialists.isEmpty ? '[]' : _encodeList(specialists);
    return auraOrchestratorQueryDelegatedParallel(
        _ptr!, text, paramsJson, specs);
  }

  /// Requête multimodale en un tour (audio + images + texte).
  String queryMultimodal(String text,
      {Float32List? audio, List<String> images = const [], String paramsJson = '{}'}) {
    if (_ptr == null) return '';
    return auraOrchestratorQueryMultimodal(
        _ptr!, text, audio, images, paramsJson);
  }

  /// Interrompt la génération en cours.
  void interrupt() {
    if (_ptr == null) return;
    auraOrchestratorInterrupt(_ptr!);
  }

  /// Instantané d'état (JSON).
  String statusJson() {
    if (_ptr == null) return '';
    return auraOrchestratorStatusJson(_ptr!);
  }

  /// Libère l'orchestrateur natif.
  void dispose() {
    if (_ptr != null) {
      auraOrchestratorFree(_ptr!);
      _ptr = null;
    }
  }

  static String _encodeList(List<String> values) {
    final escaped = values.map((v) => '"${v.replaceAll('"', r'\"')}"').join(',');
    return '[$escaped]';
  }
}

/// Instance globale chargée au démarrage de l'application.
ModelOrchestrator? auraOrchestrator;

/// Localise un binaire llama (llama-tts / llama-mtmd-cli) dans plusieurs
/// emplacements candidats (modelsDir, dossier de l'exe, sous-dossiers llama/*).
String? _findLlamaBinary(String modelsDir, List<String> names) {
  final exeDir = File(Platform.resolvedExecutable).parent.path;
  final sep = Platform.pathSeparator;
  // Les DLL (ggml/llama) sont dans llama/cpu ou llama/cuda : les prioriser,
  // sinon le binaire à la racine échoue (DLL_NOT_FOUND, stderr vide).
  final candidates = <String>[
    '$exeDir${sep}llama${sep}cpu',
    '$exeDir${sep}llama${sep}cuda',
    '$exeDir${sep}llama',
    modelsDir,
    exeDir,
  ];
  for (final dir in candidates) {
    for (final n in names) {
      final f = File('$dir$sep$n');
      if (f.existsSync()) return f.path;
    }
  }
  return null;
}

/// Crée l'orchestrateur global, enregistre les spécialistes par défaut et
/// charge le modèle Core (cerveau/orchestrateur) depuis `modelsDir`.
/// `modelFile` est le nom du fichier GGUF du Core (défaut `lfm3-omni.gguf`).
/// Branche le runtime audio `llama-tts` (+ ASR `llama-mtmd-cli`) si les binaires
/// et le mmproj sont présents.
bool initAuraOrchestrator(String modelsDir,
    {String modelFile = 'lfm3-omni.gguf'}) {
  try {
    final orch = ModelOrchestrator.create();
    orch.registerSpecialist('math', '$modelsDir/math-llm.gguf', 'llama');
    orch.registerSpecialist('knowledge', '$modelsDir/knowledge-llm.gguf', 'llama');
    orch.registerSpecialist('code', '$modelsDir/code-llm.gguf', 'llama');
    orch.registerBuiltinTool('calculator');
    orch.registerBuiltinTool('echo');
    final corePath = '$modelsDir${Platform.pathSeparator}$modelFile';
    final ok = orch.load(corePath);

    // Runtime audio : localise llama-tts (TTS) et llama-mtmd-cli (ASR).
    final ttsBin = _findLlamaBinary(
        modelsDir, const ['llama-tts.exe', 'llama-tts']);
    final asrBin = _findLlamaBinary(
        modelsDir, const ['llama-mtmd-cli.exe', 'llama-cli.exe', 'llama.exe']);
    final mm = '$modelsDir/lfm3-omni-mmproj.gguf';
    if (ttsBin != null && File(mm).existsSync()) {
      final audioOk = orch.setAudioRuntime(
          ttsBin, corePath,
          mmproj: mm, lang: 'fr', output: 'wav',
          asrBinary: asrBin ?? '');
      AppLogger.info(
          '[Orchestrator] audio runtime ${audioOk ? 'attached' : 'failed'} (tts=$ttsBin asr=$asrBin)');
    } else {
      AppLogger.info(
          '[Orchestrator] audio runtime not attached (llama-tts/mmproj missing)');
    }

    auraOrchestrator = orch;
    return ok;
  } catch (_) {
    auraOrchestrator = null;
    return false;
  }
}