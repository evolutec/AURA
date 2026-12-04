// Native FFI implementation for mobile/desktop
// Uses dart:ffi to call the Rust core

import 'dart:ffi';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';

// Resolve the platform-specific library name
String _getLibraryName() {
  if (Platform.isAndroid) return 'libaura_core.so';
  if (Platform.isIOS) return 'aura_core.framework/aura_core';
  if (Platform.isMacOS) return 'libaura_core.dylib';
  if (Platform.isLinux) return 'libaura_core.so';
  if (Platform.isWindows) return 'aura_core.dll';
  throw UnsupportedError('Unsupported platform');
}

// Load the dynamic library
final DynamicLibrary _dylib = DynamicLibrary.open(_getLibraryName());

// C function signatures
typedef _AuraVersionC = Pointer<Utf8> Function();
typedef _AuraVersionDart = Pointer<Utf8> Function();

typedef _AuraHardwareJsonC = Pointer<Utf8> Function();
typedef _AuraHardwareJsonDart = Pointer<Utf8> Function();

typedef _AuraCatalogJsonC = Pointer<Utf8> Function();
typedef _AuraCatalogJsonDart = Pointer<Utf8> Function();
typedef _AuraCatalogCompatibleJsonC = Pointer<Utf8> Function();
typedef _AuraCatalogCompatibleJsonDart = Pointer<Utf8> Function();

typedef _AuraStringFreeC = Void Function(Pointer);
typedef _AuraStringFreeDart = void Function(Pointer);

typedef _AuraLastErrorC = Pointer<Utf8> Function();
typedef _AuraLastErrorDart = Pointer<Utf8> Function();

typedef _AuraEngineCreateC = Pointer<Void> Function(Pointer<Utf8>);
typedef _AuraEngineCreateDart = Pointer<Void> Function(Pointer<Utf8>);

typedef _AuraEngineGenerateC = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>);
typedef _AuraEngineGenerateDart = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>);

typedef _AuraEngineFreeC = Void Function(Pointer<Void>);
typedef _AuraEngineFreeDart = void Function(Pointer<Void>);

typedef _AuraSessionCreateC = Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>);
typedef _AuraSessionCreateDart = Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>);

typedef _AuraSessionSendC = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>);
typedef _AuraSessionSendDart = Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>);

typedef _AuraSessionFreeC = Void Function(Pointer<Void>);
typedef _AuraSessionFreeDart = void Function(Pointer<Void>);

typedef _AuraEngineCreateFromPathC = Pointer<Void> Function(Pointer<Utf8>);
typedef _AuraEngineCreateFromPathDart = Pointer<Void> Function(Pointer<Utf8>);

// Function lookups
final _auraVersion = _dylib.lookupFunction<_AuraVersionC, _AuraVersionDart>('aura_version');
final _auraHardwareJson = _dylib.lookupFunction<_AuraHardwareJsonC, _AuraHardwareJsonDart>('aura_hardware_json');
final _auraCatalogJson = _dylib.lookupFunction<_AuraCatalogJsonC, _AuraCatalogJsonDart>('aura_catalog_json');
final _auraCatalogCompatibleJson = _dylib.lookupFunction<_AuraCatalogCompatibleJsonC, _AuraCatalogCompatibleJsonDart>('aura_catalog_compatible_json');
final _auraStringFree = _dylib.lookupFunction<_AuraStringFreeC, _AuraStringFreeDart>('aura_string_free');
final _auraLastError = _dylib.lookupFunction<_AuraLastErrorC, _AuraLastErrorDart>('aura_last_error');
final _auraEngineCreate = _dylib.lookupFunction<_AuraEngineCreateC, _AuraEngineCreateDart>('aura_engine_create');
final _auraEngineGenerate = _dylib.lookupFunction<_AuraEngineGenerateC, _AuraEngineGenerateDart>('aura_engine_generate');
final _auraSessionCreate = _dylib.lookupFunction<_AuraSessionCreateC, _AuraSessionCreateDart>('aura_session_create');
final _auraSessionSend = _dylib.lookupFunction<_AuraSessionSendC, _AuraSessionSendDart>('aura_session_send');
final _auraSessionFree = _dylib.lookupFunction<_AuraSessionFreeC, _AuraSessionFreeDart>('aura_session_free');
final _auraEngineFree = _dylib.lookupFunction<_AuraEngineFreeC, _AuraEngineFreeDart>('aura_engine_free');
final _auraEngineCreateFromPath = _dylib.lookupFunction<_AuraEngineCreateFromPathC, _AuraEngineCreateFromPathDart>('aura_engine_create_from_path');

/// Get the AURA core version
String auraVersion() {
  final ptr = _auraVersion();
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Get hardware information as JSON
String auraHardwareJson() {
  final ptr = _auraHardwareJson();
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Get last error
String auraLastError() {
  final ptr = _auraLastError();
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Get model catalog filtered by detected hardware
String auraCatalogCompatibleJson() {
  final ptr = _auraCatalogCompatibleJson();
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

Pointer<Utf8> _toNative(String s) {
  final units = utf8.encode(s);
  final ptr = malloc.allocate<Uint8>(units.length + 1);
  final list = ptr.asTypedList(units.length + 1);
  list.setRange(0, units.length, units);
  list[units.length] = 0;
  return ptr.cast<Utf8>();
}

/// Create an inference engine for a model id
Pointer<Void> auraEngineCreate(String modelId) {
  final ptr = _toNative(modelId);
  final engine = _auraEngineCreate(ptr);
  malloc.free(ptr);
  return engine;
}

/// Generate text synchronously
String auraEngineGenerate(Pointer<Void> engine, String prompt, String paramsJson) {
  final pPrompt = _toNative(prompt);
  final pParams = _toNative(paramsJson);
  final ptr = _auraEngineGenerate(engine, pPrompt, pParams);
  malloc.free(pPrompt);
  malloc.free(pParams);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Free an engine
void auraEngineDispose(Pointer<Void> engine) {
  _auraEngineFree(engine);
}

/// Create a chat session
Pointer<Void> auraSessionCreate(Pointer<Void> engine, String? systemPrompt) {
  final ptr = systemPrompt == null ? nullptr : _toNative(systemPrompt);
  final s = _auraSessionCreate(engine, ptr == nullptr ? nullptr : ptr);
  if (ptr != nullptr) malloc.free(ptr);
  return s;
}

/// Send a message in a session
String auraSessionSend(Pointer<Void> session, String text, String paramsJson) {
  final pText = _toNative(text);
  final pParams = _toNative(paramsJson);
  final ptr = _auraSessionSend(session, pText, pParams);
  malloc.free(pText);
  malloc.free(pParams);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Free a session
void auraSessionDispose(Pointer<Void> session) {
  _auraSessionFree(session);
}

/// Create an engine from a local model file path
Pointer<Void> auraEngineCreateFromPath(String path) {
  final ptr = _toNative(path);
  final engine = _auraEngineCreateFromPath(ptr);
  malloc.free(ptr);
  return engine;
}

// --- Orchestrator (LFM3-OMNI + spécialistes) --------------------------------

typedef _AuraOrchestratorCreateC = Pointer<Void> Function();
typedef _AuraOrchestratorCreateDart = Pointer<Void> Function();

typedef _AuraOrchestratorFreeC = Void Function(Pointer<Void>);
typedef _AuraOrchestratorFreeDart = void Function(Pointer<Void>);

typedef _AuraOrchestratorLoadC = Int32 Function(Pointer<Void>, Pointer<Utf8>);
typedef _AuraOrchestratorLoadDart = int Function(Pointer<Void>, Pointer<Utf8>);

typedef _AuraOrchestratorRegisterC =
    Int32 Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef _AuraOrchestratorRegisterDart =
    int Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);

typedef _AuraOrchestratorQueryC = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);
typedef _AuraOrchestratorQueryDart = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);

typedef _AuraOrchestratorQueryDelegatedC = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);
typedef _AuraOrchestratorQueryDelegatedDart = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);

typedef _AuraOrchestratorInterruptC = Void Function(Pointer<Void>);
typedef _AuraOrchestratorInterruptDart = void Function(Pointer<Void>);

typedef _AuraOrchestratorStatusC = Pointer<Utf8> Function(Pointer<Void>);
typedef _AuraOrchestratorStatusDart = Pointer<Utf8> Function(Pointer<Void>);

typedef _AuraOrchestratorQueryModeC = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);
typedef _AuraOrchestratorQueryModeDart = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);

typedef _AuraOrchestratorTranscribeC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, IntPtr);
typedef _AuraOrchestratorTranscribeDart =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, int);

typedef _AuraOrchestratorSynthesizeC =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>);
typedef _AuraOrchestratorSynthesizeDart =
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>);

typedef _AuraOrchestratorSetAudioRuntimeC = Int32 Function(Pointer<Void>,
    Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef _AuraOrchestratorSetAudioRuntimeDart = int Function(
    Pointer<Void>,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>);

typedef _AuraOrchestratorRegisterToolC = Int32 Function(Pointer<Void>, Pointer<Utf8>);
typedef _AuraOrchestratorRegisterToolDart = int Function(Pointer<Void>, Pointer<Utf8>);

typedef _AuraOrchestratorRegisterBuiltinC = Int32 Function(Pointer<Void>, Pointer<Utf8>);
typedef _AuraOrchestratorRegisterBuiltinDart = int Function(Pointer<Void>, Pointer<Utf8>);

typedef _AuraOrchestratorQueryWithToolsC = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Int32, Pointer, Pointer);
typedef _AuraOrchestratorQueryWithToolsDart = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, int, Pointer, Pointer);

typedef _AuraOrchestratorContinueWithToolsC = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Int32, Pointer, Pointer);
typedef _AuraOrchestratorContinueWithToolsDart = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, int, Pointer, Pointer);

typedef _AuraOrchestratorLastToolCallsC = Pointer<Utf8> Function(Pointer<Void>);
typedef _AuraOrchestratorLastToolCallsDart = Pointer<Utf8> Function(Pointer<Void>);

typedef _AuraOrchestratorQueryDelegatedParallelC = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);
typedef _AuraOrchestratorQueryDelegatedParallelDart = Pointer<Utf8> Function(
    Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);

typedef _AuraOrchestratorQueryMultimodalC = Pointer<Utf8> Function(Pointer<Void>,
    Pointer<Utf8>, Pointer<Float>, IntPtr, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);
typedef _AuraOrchestratorQueryMultimodalDart = Pointer<Utf8> Function(Pointer<Void>,
    Pointer<Utf8>, Pointer<Float>, int, Pointer<Utf8>, Pointer<Utf8>, Pointer, Pointer);

final _auraOrchestratorCreate = _dylib
    .lookupFunction<_AuraOrchestratorCreateC, _AuraOrchestratorCreateDart>(
        'aura_orchestrator_create');
final _auraOrchestratorFree = _dylib
    .lookupFunction<_AuraOrchestratorFreeC, _AuraOrchestratorFreeDart>(
        'aura_orchestrator_free');
final _auraOrchestratorLoad = _dylib
    .lookupFunction<_AuraOrchestratorLoadC, _AuraOrchestratorLoadDart>(
        'aura_orchestrator_load');
final _auraOrchestratorRegister = _dylib
    .lookupFunction<_AuraOrchestratorRegisterC, _AuraOrchestratorRegisterDart>(
        'aura_orchestrator_register_specialist');
final _auraOrchestratorQuery = _dylib
    .lookupFunction<_AuraOrchestratorQueryC, _AuraOrchestratorQueryDart>(
        'aura_orchestrator_query');
final _auraOrchestratorQueryDelegated = _dylib.lookupFunction<
        _AuraOrchestratorQueryDelegatedC, _AuraOrchestratorQueryDelegatedDart>(
    'aura_orchestrator_query_delegated');
final _auraOrchestratorInterrupt = _dylib.lookupFunction<
        _AuraOrchestratorInterruptC, _AuraOrchestratorInterruptDart>(
    'aura_orchestrator_interrupt');
final _auraOrchestratorStatus = _dylib.lookupFunction<
        _AuraOrchestratorStatusC, _AuraOrchestratorStatusDart>(
    'aura_orchestrator_status_json');
final _auraOrchestratorQueryMode = _dylib.lookupFunction<
        _AuraOrchestratorQueryModeC, _AuraOrchestratorQueryModeDart>(
    'aura_orchestrator_query_mode');
final _auraOrchestratorTranscribe = _dylib.lookupFunction<
        _AuraOrchestratorTranscribeC, _AuraOrchestratorTranscribeDart>(
    'aura_orchestrator_transcribe');
final _auraOrchestratorSynthesize = _dylib.lookupFunction<
        _AuraOrchestratorSynthesizeC, _AuraOrchestratorSynthesizeDart>(
    'aura_orchestrator_synthesize');
final _auraOrchestratorSetAudioRuntime = _dylib.lookupFunction<
        _AuraOrchestratorSetAudioRuntimeC, _AuraOrchestratorSetAudioRuntimeDart>(
    'aura_orchestrator_set_audio_runtime');
final _auraOrchestratorRegisterTool = _dylib.lookupFunction<
        _AuraOrchestratorRegisterToolC, _AuraOrchestratorRegisterToolDart>(
    'aura_orchestrator_register_tool');
final _auraOrchestratorRegisterBuiltin = _dylib.lookupFunction<
        _AuraOrchestratorRegisterBuiltinC, _AuraOrchestratorRegisterBuiltinDart>(
    'aura_orchestrator_register_builtin_tool');
final _auraOrchestratorQueryWithTools = _dylib.lookupFunction<
        _AuraOrchestratorQueryWithToolsC, _AuraOrchestratorQueryWithToolsDart>(
    'aura_orchestrator_query_with_tools');
final _auraOrchestratorContinueWithTools = _dylib.lookupFunction<
        _AuraOrchestratorContinueWithToolsC, _AuraOrchestratorContinueWithToolsDart>(
    'aura_orchestrator_continue_with_tools');
final _auraOrchestratorLastToolCalls = _dylib.lookupFunction<
        _AuraOrchestratorLastToolCallsC, _AuraOrchestratorLastToolCallsDart>(
    'aura_orchestrator_last_tool_calls_json');
final _auraOrchestratorQueryDelegatedParallel = _dylib.lookupFunction<
        _AuraOrchestratorQueryDelegatedParallelC,
        _AuraOrchestratorQueryDelegatedParallelDart>(
    'aura_orchestrator_query_delegated_parallel');
final _auraOrchestratorQueryMultimodal = _dylib.lookupFunction<
        _AuraOrchestratorQueryMultimodalC, _AuraOrchestratorQueryMultimodalDart>(
    'aura_orchestrator_query_multimodal');

/// Crée un orchestrateur (aucun modèle chargé).
Pointer<Void> auraOrchestratorCreate() => _auraOrchestratorCreate();

/// Libère un orchestrateur.
void auraOrchestratorFree(Pointer<Void> orch) => _auraOrchestratorFree(orch);

/// Charge le modèle orchestrateur (LFM3-OMNI) depuis un chemin GGUF.
/// Retourne 0 si succès, -1 sinon (voir [auraLastError]).
int auraOrchestratorLoad(Pointer<Void> orch, String path) {
  final p = _toNative(path);
  final rc = _auraOrchestratorLoad(orch, p);
  malloc.free(p);
  return rc;
}

/// Enregistre un modèle spécialiste.
int auraOrchestratorRegisterSpecialist(
    Pointer<Void> orch, String name, String path, String kind) {
  final pName = _toNative(name);
  final pPath = _toNative(path);
  final pKind = _toNative(kind);
  final rc = _auraOrchestratorRegister(orch, pName, pPath, pKind);
  malloc.free(pName);
  malloc.free(pPath);
  malloc.free(pKind);
  return rc;
}

/// Requête directe (texte complet retourné).
String auraOrchestratorQuery(
    Pointer<Void> orch, String text, String paramsJson) {
  final pText = _toNative(text);
  final pParams = _toNative(paramsJson);
  final ptr = _auraOrchestratorQuery(orch, pText, pParams, nullptr, nullptr);
  malloc.free(pText);
  malloc.free(pParams);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Requête déléguée (orchestrateur + spécialistes, puis synthèse).
String auraOrchestratorQueryDelegated(Pointer<Void> orch, String text,
    String paramsJson, String specialistsJson) {
  final pText = _toNative(text);
  final pParams = _toNative(paramsJson);
  final pSpecs = _toNative(specialistsJson);
  final ptr =
      _auraOrchestratorQueryDelegated(orch, pText, pParams, pSpecs, nullptr, nullptr);
  malloc.free(pText);
  malloc.free(pParams);
  malloc.free(pSpecs);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Interrompt la génération en cours.
void auraOrchestratorInterrupt(Pointer<Void> orch) =>
    _auraOrchestratorInterrupt(orch);

/// Instantané d'état (JSON).
String auraOrchestratorStatusJson(Pointer<Void> orch) {
  final ptr = _auraOrchestratorStatus(orch);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Requête avec mode de génération ("text", "audio", "interleaved").
String auraOrchestratorQueryMode(Pointer<Void> orch, String text, String mode,
    String paramsJson) {
  final pText = _toNative(text);
  final pMode = _toNative(mode);
  final pParams = _toNative(paramsJson);
  final ptr =
      _auraOrchestratorQueryMode(orch, pText, pMode, pParams, nullptr, nullptr);
  malloc.free(pText);
  malloc.free(pMode);
  malloc.free(pParams);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// ASR natif LFM3-Omni : audio PCM f32 16 kHz → texte.
String auraOrchestratorTranscribe(
    Pointer<Void> orch, Float32List audio) {
  final pAudio = malloc.allocate<Float>(audio.length);
  pAudio.asTypedList(audio.length).setAll(0, audio);
  final ptr = _auraOrchestratorTranscribe(orch, pAudio, audio.length);
  malloc.free(pAudio);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// TTS natif LFM3-Omni : texte → JSON `{sample_rate, pcm}`.
String auraOrchestratorSynthesize(
    Pointer<Void> orch, String text, String voice) {
  final pText = _toNative(text);
  final pVoice = _toNative(voice);
  final ptr = _auraOrchestratorSynthesize(orch, pText, pVoice);
  malloc.free(pText);
  malloc.free(pVoice);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Branche le runtime audio `llama-tts` (binaire + GGUF + mmproj).
/// `output` : "raw" (f32) ou "wav". Retourne 0 si succès, -1 sinon.
int auraOrchestratorSetAudioRuntime(Pointer<Void> orch, String binary,
    String model, String mmproj, String lang, String output,
    [String asrBinary = '']) {
  final pBin = _toNative(binary);
  final pModel = _toNative(model);
  final pMm = _toNative(mmproj);
  final pLang = _toNative(lang);
  final pOut = _toNative(output);
  final pAsr = _toNative(asrBinary);
  final rc = _auraOrchestratorSetAudioRuntime(
      orch, pBin, pModel, pMm, pLang, pOut, pAsr);
  malloc.free(pBin);
  malloc.free(pModel);
  malloc.free(pMm);
  malloc.free(pLang);
  malloc.free(pOut);
  malloc.free(pAsr);
  return rc;
}

/// Enregistre un outil externe (schema JSON).
int auraOrchestratorRegisterTool(Pointer<Void> orch, String schemaJson) {
  final p = _toNative(schemaJson);
  final rc = _auraOrchestratorRegisterTool(orch, p);
  malloc.free(p);
  return rc;
}

/// Enregistre un outil builtin natif ("calculator" ou "echo").
int auraOrchestratorRegisterBuiltinTool(Pointer<Void> orch, String name) {
  final p = _toNative(name);
  final rc = _auraOrchestratorRegisterBuiltin(orch, p);
  malloc.free(p);
  return rc;
}

/// Requête avec tool calling. Retourne le texte final.
String auraOrchestratorQueryWithTools(Pointer<Void> orch, String text,
    String paramsJson, int maxRounds) {
  final pText = _toNative(text);
  final pParams = _toNative(paramsJson);
  final ptr =
      _auraOrchestratorQueryWithTools(orch, pText, pParams, maxRounds, nullptr, nullptr);
  malloc.free(pText);
  malloc.free(pParams);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Suite avec outils externes (resultats JSON). Retourne le texte final.
String auraOrchestratorContinueWithTools(Pointer<Void> orch,
    String resultsJson, String paramsJson, int maxRounds) {
  final pRes = _toNative(resultsJson);
  final pParams = _toNative(paramsJson);
  final ptr = _auraOrchestratorContinueWithTools(
      orch, pRes, pParams, maxRounds, nullptr, nullptr);
  malloc.free(pRes);
  malloc.free(pParams);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Les derniers appels d'outils parses (JSON).
String auraOrchestratorLastToolCallsJson(Pointer<Void> orch) {
  final ptr = _auraOrchestratorLastToolCalls(orch);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Délégation parallèle (streaming) : spécialistes en concurrence.
String auraOrchestratorQueryDelegatedParallel(Pointer<Void> orch, String text,
    String paramsJson, String specialistsJson) {
  final pText = _toNative(text);
  final pParams = _toNative(paramsJson);
  final pSpecs = _toNative(specialistsJson);
  final ptr = _auraOrchestratorQueryDelegatedParallel(
      orch, pText, pParams, pSpecs, nullptr, nullptr);
  malloc.free(pText);
  malloc.free(pParams);
  malloc.free(pSpecs);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

/// Requête multimodale en un tour (audio + images + texte).
String auraOrchestratorQueryMultimodal(Pointer<Void> orch, String text,
    Float32List? audio, List<String> images, String paramsJson) {
  final pText = _toNative(text);
  final pParams = _toNative(paramsJson);
  final pImages = _toNative(_encodeList(images));
  Pointer<Float> pAudio = nullptr;
  if (audio != null && audio.isNotEmpty) {
    pAudio = malloc.allocate<Float>(audio.length);
    pAudio.asTypedList(audio.length).setAll(0, audio);
  }
  final ptr = _auraOrchestratorQueryMultimodal(
      orch, pText, pAudio, audio?.length ?? 0, pImages, pParams, nullptr, nullptr);
  malloc.free(pText);
  malloc.free(pParams);
  malloc.free(pImages);
  if (pAudio != nullptr) malloc.free(pAudio);
  if (ptr == nullptr) return '';
  final str = ptr.toDartString();
  _auraStringFree(ptr);
  return str;
}

String _encodeList(List<String> values) {
  final escaped = values.map((v) => '"${v.replaceAll('"', r'\"')}"').join(',');
  return '[$escaped]';
}


