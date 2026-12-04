//! Stable C ABI. Consumed by Flutter (`dart:ffi`), Kotlin Multiplatform
//! (`cinterop`), Tauri, and any other FFI-capable frontend.
//!
//! Memory contract:
//! - Strings returned as `*mut c_char` MUST be freed with [`aura_string_free`].
//! - Opaque handles (`*mut AuraEngine`, `*mut AuraSession`) MUST be freed with
//!   the matching `*_free` function.
//! - On error, functions returning strings/pointers return NULL; call
//!   [`aura_last_error`] (then free it) for details.
//! - A session borrows its engine: the engine must outlive the session.

use std::cell::RefCell;
use std::ffi::{CStr, CString};
use std::os::raw::{c_char, c_int, c_void};
use std::ptr;

use serde::Serialize;

use crate::engine::selector::EngineManager;
use crate::hardware;
use crate::model::ModelRegistry;
use crate::orchestrator::ModelOrchestrator;
use crate::session::ChatSession;
use crate::tools::ToolHandler;
use crate::types::{ChatMessage, EngineKind, GenerationParams, ModelDescriptor, Role};

thread_local! {
    static LAST_ERR: RefCell<Option<String>> = const { RefCell::new(None) };
}

fn set_err(msg: impl Into<String>) {
    LAST_ERR.with(|e| *e.borrow_mut() = Some(msg.into()));
}

fn cstr_to_string(p: *const c_char) -> Option<String> {
    if p.is_null() {
        return None;
    }
    unsafe { CStr::from_ptr(p).to_str().ok().map(|s| s.to_string()) }
}

fn json_to_c<T: Serialize>(v: &T) -> *mut c_char {
    match serde_json::to_string(v) {
        Ok(s) => CString::new(s)
            .map(|c| c.into_raw())
            .unwrap_or(ptr::null_mut()),
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}

fn parse_params(p: *const c_char) -> GenerationParams {
    match cstr_to_string(p) {
        Some(s) if !s.trim().is_empty() => serde_json::from_str(&s).unwrap_or_default(),
        _ => GenerationParams::default(),
    }
}

/// Streaming callback: receives each token chunk and the opaque `user_data`.
pub type AuraTokenCb = extern "C" fn(token: *const c_char, user_data: *mut c_void);

// --- version / errors -------------------------------------------------------

#[no_mangle]
pub extern "C" fn aura_version() -> *mut c_char {
    CString::new("0.1.0").map(|c| c.into_raw()).unwrap_or(ptr::null_mut())
}

#[no_mangle]
pub extern "C" fn aura_string_free(p: *mut c_char) {
    if !p.is_null() {
        unsafe {
            drop(CString::from_raw(p));
        }
    }
}

#[no_mangle]
pub extern "C" fn aura_last_error() -> *mut c_char {
    LAST_ERR.with(|e| {
        let guard = e.borrow();
        match &*guard {
            Some(s) => CString::new(s.as_str()).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
            None => ptr::null_mut(),
        }
    })
}

// --- hardware / catalog -----------------------------------------------------

#[no_mangle]
pub extern "C" fn aura_hardware_json() -> *mut c_char {
    let hw = hardware::detect();
    json_to_c(&hw)
}

#[no_mangle]
pub extern "C" fn aura_catalog_json() -> *mut c_char {
    let reg = ModelRegistry::with_builtin_catalog();
    json_to_c(&reg.all().to_vec())
}

/// Catalog filtered by detected hardware (all modalities), keeping 512 MB headroom.
#[no_mangle]
pub extern "C" fn aura_catalog_compatible_json() -> *mut c_char {
    let hw = hardware::detect();
    let reg = ModelRegistry::with_builtin_catalog();
    let owned: Vec<ModelDescriptor> = reg
        .compatible(&hw, &[], 512)
        .into_iter()
        .cloned()
        .collect();
    json_to_c(&owned)
}

// --- engine handle ----------------------------------------------------------

/// Opaque engine handle.
pub struct AuraEngine {
    mgr: EngineManager,
}

#[no_mangle]
pub extern "C" fn aura_engine_create(model_id: *const c_char) -> *mut AuraEngine {
    let id = match cstr_to_string(model_id) {
        Some(s) => s,
        None => {
            set_err("model_id is null");
            return ptr::null_mut();
        }
    };
    let reg = ModelRegistry::with_builtin_catalog();
    let model = match reg.get(&id) {
        Some(m) => m.clone(),
        None => {
            set_err(format!("unknown model id: {id}"));
            return ptr::null_mut();
        }
    };
    let mut mgr = EngineManager::new();
    if let Err(e) = mgr.ensure_model(&model) {
        set_err(e.to_string());
        return ptr::null_mut();
    }
    Box::into_raw(Box::new(AuraEngine { mgr }))
}

#[no_mangle]
pub extern "C" fn aura_engine_create_from_path(path: *const c_char) -> *mut AuraEngine {
    let p = match cstr_to_string(path) {
        Some(s) => s,
        None => {
            set_err("path is null");
            return ptr::null_mut();
        }
    };
    let model = ModelDescriptor {
        id: p.clone(),
        name: p.clone(),
        family: "llama".into(),
        kind: EngineKind::Llama,
        modalities: vec![],
        params_b: 0.0,
        quant: "".into(),
        size_mb: 0,
        ram_required_mb: 0,
        license: "".into(),
        source: "local".into(),
        path: Some(p),
        download_url: None,
        mmproj_url: None,
    };
    let mut mgr = EngineManager::new();
    if let Err(e) = mgr.ensure_model(&model) {
        set_err(e.to_string());
        return ptr::null_mut();
    }
    Box::into_raw(Box::new(AuraEngine { mgr }))
}

#[no_mangle]
pub extern "C" fn aura_engine_loaded_model(engine: *mut AuraEngine) -> *mut c_char {
    if engine.is_null() {
        set_err("engine is null");
        return ptr::null_mut();
    }
    let e = unsafe { &*engine };
    match e.mgr.current_model() {
        Some(m) => json_to_c(m),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub extern "C" fn aura_engine_generate(
    engine: *mut AuraEngine,
    prompt: *const c_char,
    params_json: *const c_char,
) -> *mut c_char {
    if engine.is_null() {
        set_err("engine is null");
        return ptr::null_mut();
    }
    let e = unsafe { &mut *engine };
    let user = match cstr_to_string(prompt) {
        Some(s) => s,
        None => {
            set_err("prompt is null");
            return ptr::null_mut();
        }
    };
    let params = parse_params(params_json);
    let msgs = vec![ChatMessage { role: Role::User, content: user }];
    match e.mgr.generate(&msgs, &params, &mut |_tok| {}) {
        Ok(s) => CString::new(s).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(err) => {
            set_err(err.to_string());
            ptr::null_mut()
        }
    }
}

#[no_mangle]
pub extern "C" fn aura_engine_generate_stream(
    engine: *mut AuraEngine,
    prompt: *const c_char,
    params_json: *const c_char,
    cb: Option<AuraTokenCb>,
    user_data: *mut c_void,
) -> *mut c_char {
    if engine.is_null() {
        set_err("engine is null");
        return ptr::null_mut();
    }
    let e = unsafe { &mut *engine };
    let user = match cstr_to_string(prompt) {
        Some(s) => s,
        None => {
            set_err("prompt is null");
            return ptr::null_mut();
        }
    };
    let params = parse_params(params_json);
    let msgs = vec![ChatMessage { role: Role::User, content: user }];
    let mut acc = String::new();
    let mut cb = cb;
    let result = e.mgr.generate(&msgs, &params, &mut |tok: &str| {
        acc.push_str(tok);
        if let Some(f) = cb {
            if let Ok(cs) = CString::new(tok) {
                f(cs.as_ptr(), user_data);
            }
        }
    });
    match result {
        Ok(_) => CString::new(acc).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(err) => {
            set_err(err.to_string());
            ptr::null_mut()
        }
    }
}

#[no_mangle]
pub extern "C" fn aura_engine_embed(engine: *mut AuraEngine, text: *const c_char) -> *mut c_char {
    if engine.is_null() {
        set_err("engine is null");
        return ptr::null_mut();
    }
    let e = unsafe { &mut *engine };
    let txt = match cstr_to_string(text) {
        Some(s) => s,
        None => {
            set_err("text is null");
            return ptr::null_mut();
        }
    };
    match e.mgr.embed(&txt) {
        Ok(v) => json_to_c(&v),
        Err(err) => {
            set_err(err.to_string());
            ptr::null_mut()
        }
    }
}

#[no_mangle]
pub extern "C" fn aura_engine_unload(engine: *mut AuraEngine) {
    if !engine.is_null() {
        unsafe {
            (*engine).mgr.unload();
        }
    }
}

#[no_mangle]
pub extern "C" fn aura_engine_free(engine: *mut AuraEngine) {
    if !engine.is_null() {
        unsafe {
            drop(Box::from_raw(engine));
        }
    }
}

pub struct AuraSession {
    engine: *mut AuraEngine,
    session: ChatSession,
}

#[no_mangle]
pub extern "C" fn aura_session_create(
    engine: *mut AuraEngine,
    system_prompt: *const c_char,
) -> *mut AuraSession {
    if engine.is_null() {
        set_err("engine is null");
        return ptr::null_mut();
    }
    let sp = cstr_to_string(system_prompt);
    Box::into_raw(Box::new(AuraSession {
        engine,
        session: ChatSession::new(sp),
    }))
}

#[no_mangle]
pub extern "C" fn aura_session_send(
    session: *mut AuraSession,
    text: *const c_char,
    params_json: *const c_char,
) -> *mut c_char {
    if session.is_null() {
        set_err("session is null");
        return ptr::null_mut();
    }
    let s = unsafe { &mut *session };
    if s.engine.is_null() {
        set_err("engine is null");
        return ptr::null_mut();
    }
    let txt = match cstr_to_string(text) {
        Some(s) => s,
        None => {
            set_err("text is null");
            return ptr::null_mut();
        }
    };
    let params = parse_params(params_json);
    s.session.push_user(txt);
    let e = unsafe { &mut *s.engine };
    match e.mgr.generate(&s.session.messages, &params, &mut |_tok| {}) {
        Ok(resp) => {
            s.session.push_assistant(resp.clone());
            CString::new(resp).map(|c| c.into_raw()).unwrap_or(ptr::null_mut())
        }
        Err(err) => {
            set_err(err.to_string());
            ptr::null_mut()
        }
    }
}

#[no_mangle]
pub extern "C" fn aura_session_messages_json(session: *mut AuraSession) -> *mut c_char {
    if session.is_null() {
        set_err("session is null");
        return ptr::null_mut();
    }
    let s = unsafe { &*session };
    json_to_c(&s.session.messages)
}

#[no_mangle]
pub extern "C" fn aura_session_free(session: *mut AuraSession) {
    if !session.is_null() {
        unsafe {
            drop(Box::from_raw(session));
        }
    }
}

// --- orchestrator -----------------------------------------------------------

/// Parse a textual engine kind ("llama", "onnx", "mock", ...).
fn parse_engine_kind(s: &str) -> EngineKind {
    match s.to_ascii_lowercase().as_str() {
        "llama" | "gguf" => EngineKind::Llama,
        "onnx" => EngineKind::Onnx,
        "sherpa" | "sherpa-onnx" => EngineKind::SherpaOnnx,
        "whisper" => EngineKind::Whisper,
        "litert" | "litertlm" => EngineKind::LiteRtLm,
        "minicpm" | "minicpm-v" => EngineKind::MiniCpmV,
        "diffusion" => EngineKind::Diffusion,
        _ => EngineKind::Mock,
    }
}

/// Opaque orchestrator handle.
pub struct AuraOrchestrator {
    orch: ModelOrchestrator,
}

/// Create a new orchestrator (no model loaded yet).
#[no_mangle]
pub extern "C" fn aura_orchestrator_create() -> *mut AuraOrchestrator {
    Box::into_raw(Box::new(AuraOrchestrator {
        orch: ModelOrchestrator::new(),
    }))
}

/// Free an orchestrator handle.
#[no_mangle]
pub extern "C" fn aura_orchestrator_free(orch: *mut AuraOrchestrator) {
    if !orch.is_null() {
        unsafe {
            drop(Box::from_raw(orch));
        }
    }
}

/// Load the main orchestrator model (LFM3-OMNI) from a GGUF path.
/// Returns 0 on success, -1 on error (see `aura_last_error`).
#[no_mangle]
pub extern "C" fn aura_orchestrator_load(orch: *mut AuraOrchestrator, path: *const c_char) -> c_int {
    if orch.is_null() {
        set_err("orchestrator is null");
        return -1;
    }
    let p = match cstr_to_string(path) {
        Some(s) => s,
        None => {
            set_err("path is null");
            return -1;
        }
    };
    let o = unsafe { &mut *orch };
    match o.orch.load_orchestrator(&p) {
        Ok(()) => 0,
        Err(e) => {
            set_err(e.to_string());
            -1
        }
    }
}

/// Register a specialist model (name, path, kind). Returns 0 on success, -1 on error.
#[no_mangle]
pub extern "C" fn aura_orchestrator_register_specialist(
    orch: *mut AuraOrchestrator,
    name: *const c_char,
    path: *const c_char,
    kind: *const c_char,
) -> c_int {
    if orch.is_null() {
        set_err("orchestrator is null");
        return -1;
    }
    let name = match cstr_to_string(name) {
        Some(s) => s,
        None => {
            set_err("name is null");
            return -1;
        }
    };
    let path = cstr_to_string(path).unwrap_or_default();
    let kind = parse_engine_kind(&cstr_to_string(kind).unwrap_or_default());
    let o = unsafe { &mut *orch };
    o.orch.register_specialist(&name, &path, kind);
    0
}

/// Direct query to the orchestrator (streaming). Returns the full text (must be freed).
#[no_mangle]
pub extern "C" fn aura_orchestrator_query(
    orch: *mut AuraOrchestrator,
    text: *const c_char,
    params_json: *const c_char,
    cb: Option<AuraTokenCb>,
    user_data: *mut c_void,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let prompt = match cstr_to_string(text) {
        Some(s) => s,
        None => {
            set_err("text is null");
            return ptr::null_mut();
        }
    };
    let params = parse_params(params_json);
    let o = unsafe { &mut *orch };
    let result = o.orch.query(&prompt, &params, &mut |tok: &str| {
        if let Some(f) = cb {
            if let Ok(cs) = CString::new(tok) {
                f(cs.as_ptr(), user_data);
            }
        }
    });
    match result {
        Ok(s) => CString::new(s).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}

/// Delegated query: orchestrator + specialists, then synthesis (streaming).
/// `specialists_json` is a JSON array of specialist names (empty array = all).
#[no_mangle]
pub extern "C" fn aura_orchestrator_query_delegated(
    orch: *mut AuraOrchestrator,
    text: *const c_char,
    params_json: *const c_char,
    specialists_json: *const c_char,
    cb: Option<AuraTokenCb>,
    user_data: *mut c_void,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let prompt = match cstr_to_string(text) {
        Some(s) => s,
        None => {
            set_err("text is null");
            return ptr::null_mut();
        }
    };
    let params = parse_params(params_json);
    let specialists: Vec<String> = match cstr_to_string(specialists_json) {
        Some(s) if !s.trim().is_empty() => serde_json::from_str(&s).unwrap_or_default(),
        _ => Vec::new(),
    };
    let o = unsafe { &mut *orch };
    let result = o.orch.query_delegated(&prompt, &params, &specialists, &mut |tok: &str| {
        if let Some(f) = cb {
            if let Ok(cs) = CString::new(tok) {
                f(cs.as_ptr(), user_data);
            }
        }
    });
    match result {
        Ok(s) => CString::new(s).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}

/// Interrupt the current generation.
#[no_mangle]
pub extern "C" fn aura_orchestrator_interrupt(orch: *mut AuraOrchestrator) {
    if !orch.is_null() {
        unsafe {
            (*orch).orch.interrupt();
        }
    }
}

/// Status snapshot as JSON (must be freed).
#[no_mangle]
pub extern "C" fn aura_orchestrator_status_json(orch: *mut AuraOrchestrator) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let o = unsafe { &*orch };
    json_to_c(&o.orch.status())
}

/// Parse a textual generation mode ("text", "audio", "interleaved").
fn parse_generation_mode(s: &str) -> crate::orchestrator::GenerationMode {
    use crate::orchestrator::GenerationMode;
    match s.to_ascii_lowercase().as_str() {
        "audio" | "speech" | "tts" => GenerationMode::Audio,
        "interleaved" | "mixed" => GenerationMode::Interleaved,
        _ => GenerationMode::Text,
    }
}

/// Query with an explicit generation mode ("text", "audio", "interleaved").
#[no_mangle]
pub extern "C" fn aura_orchestrator_query_mode(
    orch: *mut AuraOrchestrator,
    text: *const c_char,
    mode: *const c_char,
    params_json: *const c_char,
    cb: Option<AuraTokenCb>,
    user_data: *mut c_void,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let prompt = match cstr_to_string(text) {
        Some(s) => s,
        None => {
            set_err("text is null");
            return ptr::null_mut();
        }
    };
    let mode = parse_generation_mode(&cstr_to_string(mode).unwrap_or_default());
    let params = parse_params(params_json);
    let o = unsafe { &mut *orch };
    let result = o.orch.query_mode(&prompt, mode, &params, &mut |tok: &str| {
        if let Some(f) = cb {
            if let Ok(cs) = CString::new(tok) {
                f(cs.as_ptr(), user_data);
            }
        }
    });
    match result {
        Ok(s) => CString::new(s).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}

/// ASR natif LFM3-Omni : audio PCM f32 16 kHz → texte (JSON string, must be freed).
/// `audio` pointe sur `n_samples` flottants.
#[no_mangle]
pub extern "C" fn aura_orchestrator_transcribe(
    orch: *mut AuraOrchestrator,
    audio: *const f32,
    n_samples: usize,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let slice: &[f32] = if audio.is_null() || n_samples == 0 {
        &[]
    } else {
        unsafe { std::slice::from_raw_parts(audio, n_samples) }
    };
    let o = unsafe { &mut *orch };
    match o.orch.transcribe(slice) {
        Ok(text) => CString::new(text).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}

/// TTS natif LFM3-Omni : texte → parole 24 kHz.
/// Retourne un JSON `{ "sample_rate": 24000, "pcm": [f32...] }` (must be freed).
#[no_mangle]
pub extern "C" fn aura_orchestrator_synthesize(
    orch: *mut AuraOrchestrator,
    text: *const c_char,
    voice: *const c_char,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let text = cstr_to_string(text).unwrap_or_default();
    let voice = cstr_to_string(voice).unwrap_or_else(|| "female".into());
    let o = unsafe { &mut *orch };
    match o.orch.synthesize(&text, &voice) {
        Ok(pcm) => {
            #[derive(Serialize)]
            struct TtsOut {
                sample_rate: u32,
                pcm: Vec<f32>,
            }
            json_to_c(&TtsOut {
                sample_rate: 24000,
                pcm,
            })
        }
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}

/// Branche un runtime audio `llama-tts` (binaire + GGUF + mmproj).
/// `output` : "raw" (f32) ou "wav". Retourne 0 si succès, -1 sinon.
#[no_mangle]
pub extern "C" fn aura_orchestrator_set_audio_runtime(
    orch: *mut AuraOrchestrator,
    binary: *const c_char,
    model: *const c_char,
    mmproj: *const c_char,
    lang: *const c_char,
    output: *const c_char,
    asr_binary: *const c_char,
) -> c_int {
    if orch.is_null() {
        set_err("orchestrator is null");
        return -1;
    }
    let binary = cstr_to_string(binary).unwrap_or_default();
    let model = cstr_to_string(model).unwrap_or_default();
    if binary.is_empty() || model.is_empty() {
        set_err("binary and model paths are required");
        return -1;
    }
    let lang = cstr_to_string(lang).unwrap_or_else(|| "fr".into());
    let output = cstr_to_string(output).unwrap_or_else(|| "wav".into());
    let mut cfg = crate::audio::LlamaTtsConfig::new(binary, model).with_lang(lang);
    if let Some(mm) = cstr_to_string(mmproj) {
        if !mm.is_empty() {
            cfg = cfg.with_mmproj(mm);
        }
    }
    if let Some(asr) = cstr_to_string(asr_binary) {
        if !asr.is_empty() {
            cfg = cfg.with_asr_binary(asr);
        }
    }
    cfg.output = if output.eq_ignore_ascii_case("raw") {
        crate::audio::OutputFormat::RawF32
    } else {
        crate::audio::OutputFormat::Wav
    };
    let o = unsafe { &mut *orch };
    o.orch
        .set_audio_runtime(Box::new(crate::audio::LlamaTtsRuntime::new(cfg)));
    0
}

// --- tool calling -----------------------------------------------------------

/// Enregistre un outil externe (schema JSON, sans handler natif).
/// Retourne 0 si succès, -1 sinon.
#[no_mangle]
pub extern "C" fn aura_orchestrator_register_tool(
    orch: *mut AuraOrchestrator,
    schema_json: *const c_char,
) -> c_int {
    if orch.is_null() {
        set_err("orchestrator is null");
        return -1;
    }
    let schema_str = cstr_to_string(schema_json).unwrap_or_default();
    let schema: serde_json::Value = match serde_json::from_str(&schema_str) {
        Ok(v) => v,
        Err(e) => {
            set_err(format!("invalid schema json: {e}"));
            return -1;
        }
    };
    let name = schema
        .get("function")
        .and_then(|f| f.get("name"))
        .and_then(|n| n.as_str())
        .unwrap_or("tool")
        .to_string();
    let o = unsafe { &mut *orch };
    o.orch.register_tool(&name, schema, None);
    0
}

/// Enregistre un outil natif builtin ("calculator" ou "echo").
/// Retourne 0 si succès, -1 sinon.
#[no_mangle]
pub extern "C" fn aura_orchestrator_register_builtin_tool(
    orch: *mut AuraOrchestrator,
    name: *const c_char,
) -> c_int {
    if orch.is_null() {
        set_err("orchestrator is null");
        return -1;
    }
    let name = cstr_to_string(name).unwrap_or_default();
    let o = unsafe { &mut *orch };
    match name.as_str() {
        "calculator" => {
            let h = crate::tools::CalculatorTool;
            o.orch.register_tool("calculator", h.schema(), Some(Box::new(h)));
            0
        }
        "echo" => {
            let h = crate::tools::EchoTool;
            o.orch.register_tool("echo", h.schema(), Some(Box::new(h)));
            0
        }
        _ => {
            set_err(format!("unknown builtin tool: {name}"));
            -1
        }
    }
}

/// Requête avec tool calling (streaming). Retourne le texte final.
/// Les appels d'outils externes sont disponibles via `aura_orchestrator_last_tool_calls_json`.
#[no_mangle]
pub extern "C" fn aura_orchestrator_query_with_tools(
    orch: *mut AuraOrchestrator,
    text: *const c_char,
    params_json: *const c_char,
    max_rounds: c_int,
    cb: Option<AuraTokenCb>,
    user_data: *mut c_void,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let prompt = match cstr_to_string(text) {
        Some(s) => s,
        None => {
            set_err("text is null");
            return ptr::null_mut();
        }
    };
    let params = parse_params(params_json);
    let rounds = if max_rounds <= 0 { 4 } else { max_rounds as usize };
    let o = unsafe { &mut *orch };
    let result = o
        .orch
        .query_with_tools(&prompt, &params, rounds, &mut |tok: &str| {
            if let Some(f) = cb {
                if let Ok(cs) = CString::new(tok) {
                    f(cs.as_ptr(), user_data);
                }
            }
        });
    match result {
        Ok(s) => CString::new(s).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}

/// Suite avec outils externes (resultats JSON). Retourne le texte final.
#[no_mangle]
pub extern "C" fn aura_orchestrator_continue_with_tools(
    orch: *mut AuraOrchestrator,
    results_json: *const c_char,
    params_json: *const c_char,
    max_rounds: c_int,
    cb: Option<AuraTokenCb>,
    user_data: *mut c_void,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let results = cstr_to_string(results_json).unwrap_or_else(|| "[]".into());
    let params = parse_params(params_json);
    let rounds = if max_rounds <= 0 { 4 } else { max_rounds as usize };
    let o = unsafe { &mut *orch };
    let result = o
        .orch
        .continue_with_tools(&results, &params, rounds, &mut |tok: &str| {
            if let Some(f) = cb {
                if let Ok(cs) = CString::new(tok) {
                    f(cs.as_ptr(), user_data);
                }
            }
        });
    match result {
        Ok(s) => CString::new(s).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}

/// Les derniers appels d'outils parses en JSON (must be freed).
#[no_mangle]
pub extern "C" fn aura_orchestrator_last_tool_calls_json(
    orch: *mut AuraOrchestrator,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let o = unsafe { &*orch };
    json_to_c(&o.orch.last_tool_calls())
}

/// Délégation parallèle (streaming) : interroge les spécialistes en concurrence.
#[no_mangle]
pub extern "C" fn aura_orchestrator_query_delegated_parallel(
    orch: *mut AuraOrchestrator,
    text: *const c_char,
    params_json: *const c_char,
    specialists_json: *const c_char,
    cb: Option<AuraTokenCb>,
    user_data: *mut c_void,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let prompt = match cstr_to_string(text) {
        Some(s) => s,
        None => {
            set_err("text is null");
            return ptr::null_mut();
        }
    };
    let params = parse_params(params_json);
    let specialists: Vec<String> = match cstr_to_string(specialists_json) {
        Some(s) if !s.trim().is_empty() => serde_json::from_str(&s).unwrap_or_default(),
        _ => Vec::new(),
    };
    let o = unsafe { &mut *orch };
    let result = o.orch.query_delegated_parallel(
        &prompt,
        &params,
        &specialists,
        &mut |tok: &str| {
            if let Some(f) = cb {
                if let Ok(cs) = CString::new(tok) {
                    f(cs.as_ptr(), user_data);
                }
            }
        },
    );
    match result {
        Ok(s) => CString::new(s).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}

/// Requête multimodale en un tour (audio + images + texte).
/// `audio` : PCM f32 16 kHz (peut être null). `images_json` : JSON array de chemins.
#[no_mangle]
pub extern "C" fn aura_orchestrator_query_multimodal(
    orch: *mut AuraOrchestrator,
    text: *const c_char,
    audio: *const f32,
    n_samples: usize,
    images_json: *const c_char,
    params_json: *const c_char,
    cb: Option<AuraTokenCb>,
    user_data: *mut c_void,
) -> *mut c_char {
    if orch.is_null() {
        set_err("orchestrator is null");
        return ptr::null_mut();
    }
    let prompt = cstr_to_string(text).unwrap_or_default();
    let audio_slice: Option<&[f32]> = if audio.is_null() || n_samples == 0 {
        None
    } else {
        Some(unsafe { std::slice::from_raw_parts(audio, n_samples) })
    };
    let images: Vec<String> = match cstr_to_string(images_json) {
        Some(s) if !s.trim().is_empty() => serde_json::from_str(&s).unwrap_or_default(),
        _ => Vec::new(),
    };
    let params = parse_params(params_json);
    let o = unsafe { &mut *orch };
    let result = o.orch.query_multimodal(
        &prompt,
        audio_slice,
        &images,
        &params,
        &mut |tok: &str| {
            if let Some(f) = cb {
                if let Ok(cs) = CString::new(tok) {
                    f(cs.as_ptr(), user_data);
                }
            }
        },
    );
    match result {
        Ok(s) => CString::new(s).map(|c| c.into_raw()).unwrap_or(ptr::null_mut()),
        Err(e) => {
            set_err(e.to_string());
            ptr::null_mut()
        }
    }
}
