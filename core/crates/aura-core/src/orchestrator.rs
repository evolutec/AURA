//! Orchestrateur vocal AURA.
//!
//! Le modèle principal **LFM3-Omni-2B** est chargé au démarrage. C'est un
//! modèle omni unique de bout en bout : il inclut **nativement l'ASR**
//! (audio→texte), le **LLM** (raisonnement) et le **TTS** (texte→parole
//! 24 kHz), ainsi que la vision. Il remplace donc à lui seul une pile
//! ASR + LLM + TTS séparée (Whisper/Kokoro ne sont plus nécessaires).
//!
//! LFM3-Omni agit comme chef d'orchestre : il peut déléguer des sous-tâches
//! à des modèles spécialistes (math, knowledge, code, ...) chargés à la
//! demande, puis synthétiser leurs réponses en texte **et** en audio.
//!
//! Modes de génération de LFM3-Omni (via tokens spéciaux / `generation_mode`) :
//! - `Text`       : texte uniquement
//! - `Audio`      : parole 24 kHz uniquement (TTS)
//! - `Interleaved`: texte + parole entrelacés (streaming synchronisé)
//!
//! L'orchestrateur s'appuie sur [`EngineManager`] et le trait
//! [`InferenceEngine`]. L'ASR/TTS audio nécessite un runtime omni capable
//! (llama.cpp multimodal + LiquidCodec, ou ONNX), pas le backend texte seul.

use std::collections::HashMap;

use serde::{Deserialize, Serialize};

use crate::audio::OmniAudioRuntime;
use crate::engine::selector::EngineManager;
use crate::error::{AuraError, AuraResult};
use crate::tools::{parse_tool_calls, ToolCall, ToolRegistry};
use crate::types::{ChatMessage, EngineKind, GenerationParams, ModelDescriptor, Role};

/// États de l'orchestrateur.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum OrchestratorState {
    Idle,
    Listening,
    Thinking,
    Speaking,
    Delegating,
}

impl Default for OrchestratorState {
    fn default() -> Self {
        OrchestratorState::Idle
    }
}

/// Mode de génération de LFM3-Omni.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum GenerationMode {
    /// Texte uniquement.
    Text,
    /// Parole uniquement (TTS, 24 kHz).
    Audio,
    /// Texte + parole entrelacés (streaming synchronisé).
    Interleaved,
}

impl Default for GenerationMode {
    fn default() -> Self {
        GenerationMode::Text
    }
}

/// Capacités du modèle orchestrateur (LFM3-Omni les inclut toutes nativement).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct OmniCapabilities {
    pub asr: bool,
    pub tts: bool,
    pub vision: bool,
}

impl Default for OmniCapabilities {
    fn default() -> Self {
        OmniCapabilities {
            asr: true,
            tts: true,
            vision: true,
        }
    }
}

/// Configuration d'un modèle spécialiste.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SpecialistConfig {
    pub name: String,
    pub model: ModelDescriptor,
    #[serde(skip)]
    pub loaded: bool,
}

/// Résultat d'une requête vers un spécialiste.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ModelResult {
    pub model_name: String,
    pub response: String,
    pub success: bool,
}

/// Un spécialiste et son moteur (chargé paresseusement au premier appel).
struct Specialist {
    config: SpecialistConfig,
    mgr: Option<EngineManager>,
}

/// Orchestrateur principal.
pub struct ModelOrchestrator {
    main: EngineManager,
    main_loaded: bool,
    specialists: HashMap<String, Specialist>,
    state: OrchestratorState,
    history: Vec<ChatMessage>,
    caps: OmniCapabilities,
    audio: Option<Box<dyn OmniAudioRuntime>>,
    tools: ToolRegistry,
    last_tool_calls: Vec<ToolCall>,
}

impl ModelOrchestrator {
    /// Crée un orchestrateur vide.
    pub fn new() -> Self {
        ModelOrchestrator {
            main: EngineManager::new(),
            main_loaded: false,
            specialists: HashMap::new(),
            state: OrchestratorState::Idle,
            history: Vec::new(),
            caps: OmniCapabilities::default(),
            audio: None,
            tools: ToolRegistry::new(),
            last_tool_calls: Vec::new(),
        }
    }

    /// Enregistre un outil (schema + handler natif optionnel).
    pub fn register_tool(
        &mut self,
        name: &str,
        schema: serde_json::Value,
        handler: Option<Box<dyn crate::tools::ToolHandler>>,
    ) {
        self.tools.register(name, schema, handler);
    }

    /// Les derniers appels d'outils parses (consommes par take_last_tool_calls).
    pub fn last_tool_calls(&self) -> &[ToolCall] {
        &self.last_tool_calls
    }

    /// Prend (draine) les derniers appels d'outils.
    pub fn take_last_tool_calls(&mut self) -> Vec<ToolCall> {
        std::mem::take(&mut self.last_tool_calls)
    }

    /// Branche un runtime audio omni (LFM3-Omni ASR/TTS).
    pub fn set_audio_runtime(&mut self, runtime: Box<dyn OmniAudioRuntime>) {
        self.audio = Some(runtime);
    }

    /// Indique si un runtime audio est branché et disponible.
    pub fn audio_available(&self) -> bool {
        self.audio.as_ref().map(|a| a.is_available()).unwrap_or(false)
    }

    /// Charge le modèle orchestrateur principal (LFM3-Omni) depuis un fichier GGUF.
    pub fn load_orchestrator(&mut self, path: &str) -> AuraResult<()> {
        self.load_orchestrator_kind(path, EngineKind::Llama)
    }

    /// Charge le modèle orchestrateur avec un type de moteur explicite.
    pub fn load_orchestrator_kind(&mut self, path: &str, kind: EngineKind) -> AuraResult<()> {
        let model = ModelDescriptor {
            id: "orchestrator".into(),
            name: "LFM3-Omni-2B".into(),
            family: "lfm3".into(),
            kind,
            // LFM3-Omni gère nativement texte + audio (ASR/TTS) + vision.
            modalities: vec![
                crate::types::Modality::Text,
                crate::types::Modality::Audio,
                crate::types::Modality::Vision,
            ],
            params_b: 2.17,
            quant: String::new(),
            size_mb: 0,
            ram_required_mb: 0,
            license: "LFM Open License v1.0".into(),
            source: "local".into(),
            path: Some(path.to_string()),
            download_url: None,
            mmproj_url: None,
        };
        self.main.ensure_model(&model)?;
        self.main_loaded = true;
        self.state = OrchestratorState::Idle;
        Ok(())
    }

    /// Capacités omni du modèle chargé (ASR/TTS/vision natives LFM3-Omni).
    pub fn capabilities(&self) -> OmniCapabilities {
        self.caps
    }

    /// ASR natif LFM3-Omni : audio 16 kHz → texte.
    ///
    /// Utilise le runtime audio branché ([`set_audio_runtime`]). Sans runtime,
    /// renvoie `Unsupported`.
    pub fn transcribe(&mut self, audio: &[f32]) -> AuraResult<String> {
        if !self.caps.asr {
            return Err(AuraError::Unsupported(
                "ASR non disponible : runtime omni requis (llama.cpp multimodal)".into(),
            ));
        }
        match self.audio.as_mut() {
            Some(rt) if rt.is_available() => rt.transcribe(audio),
            Some(_) => Err(AuraError::Unsupported(
                "runtime audio branché mais indisponible (binaire/modèle manquant)".into(),
            )),
            None => Err(AuraError::Unsupported(
                "ASR LFM3-Omni : aucun runtime audio branché (llama-tts/mmproj ou ONNX)".into(),
            )),
        }
    }

    /// TTS natif LFM3-Omni : texte → parole 24 kHz (PCM f32).
    ///
    /// Utilise le runtime audio branché. Sans runtime, renvoie `Unsupported`.
    pub fn synthesize(&mut self, text: &str, voice: &str) -> AuraResult<Vec<f32>> {
        if !self.caps.tts {
            return Err(AuraError::Unsupported(
                "TTS non disponible : runtime omni requis".into(),
            ));
        }
        match self.audio.as_mut() {
            Some(rt) if rt.is_available() => rt.synthesize(text, voice),
            Some(_) => Err(AuraError::Unsupported(
                "runtime audio branché mais indisponible (binaire/modèle manquant)".into(),
            )),
            None => Err(AuraError::Unsupported(
                "TTS LFM3-Omni : aucun runtime audio branché (llama-tts/mmproj ou ONNX)".into(),
            )),
        }
    }

    /// Enregistre un modèle spécialiste (chargé au premier appel).
    pub fn register_specialist(&mut self, name: &str, path: &str, kind: EngineKind) {
        let model = ModelDescriptor {
            id: name.to_string(),
            name: name.to_string(),
            family: "specialist".into(),
            kind,
            modalities: vec![],
            params_b: 0.0,
            quant: String::new(),
            size_mb: 0,
            ram_required_mb: 0,
            license: String::new(),
            source: "local".into(),
            path: Some(path.to_string()),
            download_url: None,
            mmproj_url: None,
        };
        self.specialists.insert(
            name.to_string(),
            Specialist {
                config: SpecialistConfig {
                    name: name.to_string(),
                    model,
                    loaded: false,
                },
                mgr: None,
            },
        );
    }

    /// Requête directe vers le modèle orchestrateur (streaming via `on_token`).
    pub fn query(
        &mut self,
        text: &str,
        params: &GenerationParams,
        on_token: &mut dyn FnMut(&str),
    ) -> AuraResult<String> {
        if !self.main_loaded {
            return Err(AuraError::NotLoaded);
        }
        self.state = OrchestratorState::Thinking;
        self.history.push(ChatMessage {
            role: Role::User,
            content: text.to_string(),
        });
        let result = self.main.generate(&self.history, params, on_token);
        self.state = OrchestratorState::Idle;
        match result {
            Ok(resp) => {
                self.history.push(ChatMessage {
                    role: Role::Assistant,
                    content: resp.clone(),
                });
                Ok(resp)
            }
            Err(e) => Err(e),
        }
    }

    /// Requête avec mode de génération explicite (Text / Audio / Interleaved).
    ///
    /// En mode texte, équivalent à [`query`]. Les modes audio/interleaved
    /// nécessitent le runtime omni (tokens spéciaux LFM3-Omni) ; à défaut, une
    /// instruction de mode est injectée dans le prompt.
    pub fn query_mode(
        &mut self,
        text: &str,
        mode: GenerationMode,
        params: &GenerationParams,
        on_token: &mut dyn FnMut(&str),
    ) -> AuraResult<String> {
        match mode {
            GenerationMode::Text => self.query(text, params, on_token),
            GenerationMode::Audio => {
                self.history.push(ChatMessage {
                    role: Role::System,
                    content: "Respond with speech only (TTS).".into(),
                });
                self.query(text, params, on_token)
            }
            GenerationMode::Interleaved => {
                self.history.push(ChatMessage {
                    role: Role::System,
                    content: "Respond in interleaved text and audio.".into(),
                });
                self.query(text, params, on_token)
            }
        }
    }

    /// Requête avec tool calling : LFM3-Omni génère, parse les appels d'outils,
    /// execute les handlers natifs, reinjecte les resultats et regenere.
    ///
    /// Si un outil sans handler natif (ex. outil cloud/externe) est appele, la
    /// boucle s'arrete et les appels sont disponibles via [`take_last_tool_calls`].
    pub fn query_with_tools(
        &mut self,
        text: &str,
        params: &GenerationParams,
        max_rounds: usize,
        on_token: &mut dyn FnMut(&str),
    ) -> AuraResult<String> {
        if !self.main_loaded {
            return Err(AuraError::NotLoaded);
        }
        let mut history = self.history.clone();

        // Injecte les schemas d'outils dans un message systeme (une fois).
        if !self.tools.is_empty() {
            let prompt = crate::tools::build_tools_prompt(&self.tools.schemas());
            history.insert(
                0,
                ChatMessage {
                    role: Role::System,
                    content: prompt,
                },
            );
        }

        history.push(ChatMessage {
            role: Role::User,
            content: text.to_string(),
        });

        let mut last = String::new();
        for _ in 0..max_rounds.max(1) {
            self.state = OrchestratorState::Thinking;
            let out = self.main.generate(&history, params, on_token)?;
            last = out.clone();

            let calls = parse_tool_calls(&out);
            if calls.is_empty() {
                self.state = OrchestratorState::Idle;
                self.history = history;
                self.history.push(ChatMessage {
                    role: Role::Assistant,
                    content: out.clone(),
                });
                return Ok(out);
            }

            self.last_tool_calls = calls.clone();

            // Execute les outils natifs ; detecte les externes.
            let mut has_external = false;
            let mut results: Vec<(String, String, bool)> = Vec::new();
            for c in &calls {
                if self.tools.has_handler(&c.name) {
                    match self.tools.execute(&c.name, &c.arguments) {
                        Ok(o) => results.push((c.name.clone(), o, true)),
                        Err(e) => results.push((c.name.clone(), e.to_string(), false)),
                    }
                } else {
                    has_external = true;
                    results.push((c.name.clone(), String::new(), false));
                }
            }

            if has_external {
                // Laisse l'appelant (Dart) executer les outils externes.
                self.state = OrchestratorState::Idle;
                return Ok(out);
            }

            // Reinjecte : message assistant (tool calls) + message tool (resultats).
            history.push(ChatMessage {
                role: Role::Assistant,
                content: out,
            });
            let results_json: Vec<serde_json::Value> = results
                .iter()
                .map(|(n, o, s)| {
                    serde_json::json!({"name": n, "output": o, "success": s})
                })
                .collect();
            history.push(ChatMessage {
                role: Role::Tool,
                content: serde_json::to_string(&results_json).unwrap_or_default(),
            });
        }

        self.state = OrchestratorState::Idle;
        self.history = history;
        Ok(last)
    }

    /// Suite d'un tour avec outils externes : injecte les resultats fournis par
    /// l'appelant (JSON `[{name, output, success}]`) puis regenere.
    pub fn continue_with_tools(
        &mut self,
        results_json: &str,
        params: &GenerationParams,
        max_rounds: usize,
        on_token: &mut dyn FnMut(&str),
    ) -> AuraResult<String> {
        let mut history = self.history.clone();
        history.push(ChatMessage {
            role: Role::Tool,
            content: results_json.to_string(),
        });

        let mut last = String::new();
        for _ in 0..max_rounds.max(1) {
            self.state = OrchestratorState::Thinking;
            let out = self.main.generate(&history, params, on_token)?;
            last = out.clone();
            let calls = parse_tool_calls(&out);
            if calls.is_empty() {
                self.state = OrchestratorState::Idle;
                self.history = history;
                self.history.push(ChatMessage {
                    role: Role::Assistant,
                    content: out.clone(),
                });
                return Ok(out);
            }
            self.last_tool_calls = calls;
            self.state = OrchestratorState::Idle;
            return Ok(out);
        }
        self.state = OrchestratorState::Idle;
        self.history = history;
        Ok(last)
    }

    /// Requête orchestrée : le modèle principal répond, délègue aux spécialistes
    /// demandés, puis synthétise une réponse finale (streaming via `on_token`).
    ///
    /// `specialists` liste les noms à interroger ; s'il est vide, tous les
    /// spécialistes enregistrés sont utilisés.
    pub fn query_delegated(
        &mut self,
        text: &str,
        params: &GenerationParams,
        specialists: &[String],
        on_token: &mut dyn FnMut(&str),
    ) -> AuraResult<String> {
        if !self.main_loaded {
            return Err(AuraError::NotLoaded);
        }
        self.state = OrchestratorState::Thinking;

        let mut base_history = self.history.clone();
        base_history.push(ChatMessage {
            role: Role::User,
            content: text.to_string(),
        });

        // 1. Réponse initiale du chef d'orchestre (ex. « attendez, je me renseigne »).
        let initial = self.main.generate(&base_history, params, on_token)?;

        // 2. Détermination des spécialistes à consulter.
        let names: Vec<String> = if specialists.is_empty() {
            self.specialists.keys().cloned().collect()
        } else {
            specialists.to_vec()
        };

        // 3. Délégation (séquentielle : les moteurs sont mono-fichier).
        self.state = OrchestratorState::Delegating;
        let mut results: Vec<ModelResult> = Vec::new();
        for name in names {
            match self.delegate(&name, text, params) {
                Ok(resp) => results.push(ModelResult {
                    model_name: name,
                    response: resp,
                    success: true,
                }),
                Err(_) => results.push(ModelResult {
                    model_name: name,
                    response: String::new(),
                    success: false,
                }),
            }
        }

        // 4. Synthèse finale si des spécialistes ont répondu.
        if results.iter().all(|r| !r.success) {
            self.state = OrchestratorState::Idle;
            self.history = base_history;
            self.history.push(ChatMessage {
                role: Role::Assistant,
                content: initial.clone(),
            });
            return Ok(initial);
        }

        let combined = self.combine_results(&results);
        let mut final_history = base_history;
        final_history.push(ChatMessage {
            role: Role::Assistant,
            content: initial,
        });
        final_history.push(ChatMessage {
            role: Role::User,
            content: format!(
                "Voici les réponses de mes modèles spécialistes : {combined}. \
                 Synthétise une réponse finale cohérente pour l'utilisateur."
            ),
        });

        self.state = OrchestratorState::Thinking;
        let final_answer = self.main.generate(&final_history, params, on_token)?;
        self.state = OrchestratorState::Idle;

        self.history = final_history;
        self.history.push(ChatMessage {
            role: Role::Assistant,
            content: final_answer.clone(),
        });
        Ok(final_answer)
    }

    /// Requête multimodale en un tour : combine audio (ASR), images (vision mmproj)
    /// et texte, puis laisse LFM3-Omni répondre.
    ///
    /// - `audio` : PCM f32 16 kHz (optionnel) → transcrit via le runtime audio.
    /// - `images` : chemins d'images (optionnel) → décrits via le runtime (mmproj).
    /// - `text` : prompt texte.
    pub fn query_multimodal(
        &mut self,
        text: &str,
        audio: Option<&[f32]>,
        images: &[String],
        params: &GenerationParams,
        on_token: &mut dyn FnMut(&str),
    ) -> AuraResult<String> {
        if !self.main_loaded {
            return Err(AuraError::NotLoaded);
        }
        let mut parts: Vec<String> = Vec::new();

        // 1. ASR de l'audio éventuel.
        if let Some(a) = audio {
            if !a.is_empty() {
                let transcript = self.transcribe(a)?;
                if !transcript.is_empty() {
                    parts.push(format!("Transcription audio: {transcript}"));
                }
            }
        }

        // 2. Description des images éventuelles (vision mmproj).
        for img in images {
            let desc = match self.audio.as_mut() {
                Some(rt) if rt.is_available() => rt.describe_image(img, text)?,
                _ => format!("[image: {img}]"),
            };
            if !desc.is_empty() {
                parts.push(format!("Image {img}: {desc}"));
            }
        }

        // 3. Prompt texte.
        if !text.trim().is_empty() {
            parts.push(text.to_string());
        }

        let combined = parts.join("\n");
        self.query(&combined, params, on_token)
    }

    /// Délégation parallèle : interroge plusieurs spécialistes en concurrence et
    /// streame leurs tokens au fur et à mesure (via `on_token`), puis synthétise.
    ///
    /// `specialists` liste les noms ; vide = tous. Les tokens de tous les
    /// spécialistes sont melanges dans l'ordre d'arrivee.
    pub fn query_delegated_parallel(
        &mut self,
        text: &str,
        params: &GenerationParams,
        specialists: &[String],
        on_token: &mut dyn FnMut(&str),
    ) -> AuraResult<String> {
        if !self.main_loaded {
            return Err(AuraError::NotLoaded);
        }
        let names: Vec<String> = if specialists.is_empty() {
            self.specialists.keys().cloned().collect()
        } else {
            specialists.to_vec()
        };

        // 1. Sort (take) les gestionnaires des spécialistes pour les déplacer
        //    dans les threads (EngineManager: Send).
        let mut taken: Vec<(String, Option<EngineManager>, ModelDescriptor)> = Vec::new();
        for name in &names {
            if let Some(spec) = self.specialists.get_mut(name) {
                let mgr = spec.mgr.take();
                taken.push((name.clone(), mgr, spec.config.model.clone()));
            }
        }

        // 2. Canal pour streamer les tokens depuis les threads.
        let (tx, rx) = std::sync::mpsc::channel::<(String, String)>();
        let mut handles = Vec::new();
        for (name, mgr, model) in taken {
            let tx = tx.clone();
            let input = text.to_string();
            let params = params.clone();
            handles.push(std::thread::spawn(move || {
                let mut mgr = mgr;
                if mgr.is_none() {
                    let mut m = EngineManager::new();
                    if let Err(e) = m.ensure_model(&model) {
                        return (name, mgr, Err(AuraError::Engine(e.to_string())));
                    }
                    mgr = Some(m);
                }
                let msgs = vec![ChatMessage {
                    role: Role::User,
                    content: input,
                }];
                let nm = name.clone();
                let res = mgr
                    .as_mut()
                    .ok_or(AuraError::NotLoaded)
                    .and_then(|m| m.generate(&msgs, &params, &mut |tok: &str| {
                        let _ = tx.send((nm.clone(), tok.to_string()));
                    }));
                (name, mgr, res)
            }));
        }
        drop(tx);

        // 3. Dispatcher : streame les tokens au fur et à mesure.
        for (_name, tok) in rx {
            on_token(&tok);
        }

        // 4. Récupère les résultats et remet les gestionnaires en place.
        self.state = OrchestratorState::Delegating;
        let mut results: Vec<ModelResult> = Vec::new();
        for h in handles {
            let (name, mgr, res) = h.join().map_err(|_| {
                AuraError::Engine("thread spécialiste a paniqué".into())
            })?;
            if let Some(spec) = self.specialists.get_mut(&name) {
                spec.mgr = mgr;
                spec.config.loaded = spec.mgr.is_some();
            }
            match res {
                Ok(r) => results.push(ModelResult {
                    model_name: name,
                    response: r,
                    success: true,
                }),
                Err(_) => results.push(ModelResult {
                    model_name: name,
                    response: String::new(),
                    success: false,
                }),
            }
        }

        // 5. Synthèse finale par LFM3-Omni.
        if results.iter().all(|r| !r.success) {
            self.state = OrchestratorState::Idle;
            return Ok("Aucune réponse des spécialistes".into());
        }
        let combined = self.combine_results(&results);
        let mut final_history = self.history.clone();
        final_history.push(ChatMessage {
            role: Role::User,
            content: text.to_string(),
        });
        final_history.push(ChatMessage {
            role: Role::User,
            content: format!(
                "Réponses des spécialistes : {combined}. Synthétise une réponse finale."
            ),
        });
        self.state = OrchestratorState::Thinking;
        let final_answer = self.main.generate(&final_history, params, on_token)?;
        self.state = OrchestratorState::Idle;
        self.history = final_history;
        self.history.push(ChatMessage {
            role: Role::Assistant,
            content: final_answer.clone(),
        });
        Ok(final_answer)
    }

    /// Interroge un seul spécialiste (chargement paresseux).
    pub fn delegate(
        &mut self,
        name: &str,
        input: &str,
        params: &GenerationParams,
    ) -> AuraResult<String> {
        let spec = self
            .specialists
            .get_mut(name)
            .ok_or_else(|| AuraError::Invalid(format!("unknown specialist: {name}")))?;

        if spec.mgr.is_none() {
            let mut mgr = EngineManager::new();
            mgr.ensure_model(&spec.config.model)?;
            spec.mgr = Some(mgr);
            spec.config.loaded = true;
        }

        let msgs = vec![ChatMessage {
            role: Role::User,
            content: input.to_string(),
        }];
        spec.mgr
            .as_mut()
            .ok_or(AuraError::NotLoaded)?
            .generate(&msgs, params, &mut |_| {})
    }

    /// Fusionne les réponses des spécialistes en un texte unique.
    pub fn combine_results(&self, results: &[ModelResult]) -> String {
        let ok: Vec<&ModelResult> = results.iter().filter(|r| r.success).collect();
        if ok.is_empty() {
            return "Aucune réponse des spécialistes".to_string();
        }
        ok.iter()
            .map(|r| format!("[{}] {}", r.model_name, r.response))
            .collect::<Vec<_>>()
            .join(" ")
    }

    /// Interrompt la génération en cours.
    pub fn interrupt(&mut self) {
        self.state = OrchestratorState::Idle;
    }

    /// État courant.
    pub fn state(&self) -> OrchestratorState {
        self.state
    }

    /// Le modèle orchestrateur est-il chargé ?
    pub fn is_loaded(&self) -> bool {
        self.main_loaded
    }

    /// Instantané d'état sérialisable (pour la FFI / le debug).
    pub fn status(&self) -> OrchestratorStatus {
        OrchestratorStatus {
            loaded: self.main_loaded,
            state: self.state,
            capabilities: self.caps,
            audio_available: self.audio_available(),
            specialists: self
                .specialists
                .values()
                .map(|s| SpecialistStatus {
                    name: s.config.name.clone(),
                    loaded: s.config.loaded,
                })
                .collect(),
        }
    }
}

impl Default for ModelOrchestrator {
    fn default() -> Self {
        Self::new()
    }
}

/// Instantané d'état de l'orchestrateur.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct OrchestratorStatus {
    pub loaded: bool,
    pub state: OrchestratorState,
    /// Capacités omni natives (ASR/TTS/vision).
    pub capabilities: OmniCapabilities,
    /// Runtime audio (llama-tts) branché et disponible.
    pub audio_available: bool,
    pub specialists: Vec<SpecialistStatus>,
}

/// État d'un spécialiste.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SpecialistStatus {
    pub name: String,
    pub loaded: bool,
}

/// Crée un orchestrateur avec les spécialistes par défaut.
pub fn create_default_orchestrator() -> ModelOrchestrator {
    let mut orch = ModelOrchestrator::new();
    orch.register_specialist("math", "models/math-llm.gguf", EngineKind::Llama);
    orch.register_specialist("knowledge", "models/knowledge-llm.gguf", EngineKind::Llama);
    orch.register_specialist("code", "models/code-llm.gguf", EngineKind::Llama);
    orch
}