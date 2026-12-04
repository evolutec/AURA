// Stub implementation for platforms without FFI (web)
// Returns mock data for demonstration

import 'dart:ffi';
import 'dart:typed_data';

String auraVersion() => '0.1.0 (stub)';
String auraLastError() => '';

// ... existing ...

Pointer<Void> auraEngineCreate(String modelId) => nullptr;

String auraEngineGenerate(Pointer<Void> engine, String prompt, String paramsJson) => 'Mock response: $prompt';

Pointer<Void> auraEngineCreateFromPath(String path) => nullptr;

void auraEngineDispose(Pointer<Void> engine) {}

Pointer<Void> auraSessionCreate(Pointer<Void> engine, String? systemPrompt) => nullptr;

String auraSessionSend(Pointer<Void> session, String text, String paramsJson) => 'Mock response: $text';

void auraSessionDispose(Pointer<Void> session) {}

String auraHardwareJson() => '''
{
  "os": "Web",
  "arch": "wasm32",
  "cpu_name": "Browser",
  "cores": 4,
  "total_ram_mb": 0,
  "available_ram_mb": 0,
  "backends": ["CPU"],
  "npu": null
}
''';

String auraCatalogJson() => '''
[
  {"id": "mock", "name": "Mock Model", "kind": "mock", "params_b": 1.0, "ram_required_mb": 100},
  {"id": "llama", "name": "Llama 3.2 1B", "kind": "llama", "params_b": 1.2, "ram_required_mb": 1600}
]
''';

String auraCatalogCompatibleJson() => auraCatalogJson();

// --- Orchestrator stubs (web / no FFI) --------------------------------------

Pointer<Void> auraOrchestratorCreate() => nullptr;

void auraOrchestratorFree(Pointer<Void> orch) {}

int auraOrchestratorLoad(Pointer<Void> orch, String path) => -1;

int auraOrchestratorRegisterSpecialist(
    Pointer<Void> orch, String name, String path, String kind) =>
    -1;

String auraOrchestratorQuery(
    Pointer<Void> orch, String text, String paramsJson) =>
    'Mock orchestrator: $text';

String auraOrchestratorQueryDelegated(Pointer<Void> orch, String text,
    String paramsJson, String specialistsJson) =>
    'Mock delegated: $text';

void auraOrchestratorInterrupt(Pointer<Void> orch) {}

String auraOrchestratorStatusJson(Pointer<Void> orch) =>
    '{"loaded": false, "state": "Idle", "capabilities": {"asr": true, "tts": true, "vision": true}, "specialists": []}';

String auraOrchestratorQueryMode(Pointer<Void> orch, String text, String mode,
        String paramsJson) =>
    'Mock[$mode]: $text';

String auraOrchestratorTranscribe(Pointer<Void> orch, Float32List audio) =>
    'Mock transcript';

String auraOrchestratorSynthesize(
        Pointer<Void> orch, String text, String voice) =>
    '{"sample_rate": 24000, "pcm": []}';

int auraOrchestratorSetAudioRuntime(Pointer<Void> orch, String binary,
        String model, String mmproj, String lang, String output,
        [String asrBinary = '']) =>
    -1;

int auraOrchestratorRegisterTool(Pointer<Void> orch, String schemaJson) => -1;

int auraOrchestratorRegisterBuiltinTool(Pointer<Void> orch, String name) => -1;

String auraOrchestratorQueryWithTools(Pointer<Void> orch, String text,
        String paramsJson, int maxRounds) =>
    'Mock tools: $text';

String auraOrchestratorContinueWithTools(Pointer<Void> orch,
        String resultsJson, String paramsJson, int maxRounds) =>
    'Mock continue: $resultsJson';

String auraOrchestratorLastToolCallsJson(Pointer<Void> orch) => '[]';

String auraOrchestratorQueryDelegatedParallel(Pointer<Void> orch, String text,
        String paramsJson, String specialistsJson) =>
    'Mock parallel: $text';

String auraOrchestratorQueryMultimodal(Pointer<Void> orch, String text,
        Float32List? audio, List<String> images, String paramsJson) =>
    'Mock multimodal: $text';

// Stub - no-op for web
