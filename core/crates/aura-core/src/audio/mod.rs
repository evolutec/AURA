//! Runtime audio omni pour LFM3-Omni (ASR + TTS natifs).
//!
//! LFM3-Omni-2B inclut nativement l'ASR (audio→texte) et le TTS
//! (texte→parole 24 kHz) via l'encodeur audio causal + LiquidCodec. Ce module
//! fournit une abstraction [`OmniAudioRuntime`] et une implémentation
//! concrète [`LlamaTtsRuntime`] qui pilote le binaire officiel LiquidAI
//! (`llama-tts` / `llama-mtmd`) avec le GGUF + mmproj.
//!
//! L'implémentation ONNX (`ort`) peut être ajoutée derrière le même trait.

pub mod llama_tts;

pub use llama_tts::{LlamaTtsConfig, LlamaTtsRuntime, OutputFormat};

use crate::error::AuraResult;

/// Runtime audio omni (ASR + TTS).
///
/// `transcribe` reçoit de l'audio PCM f32 mono 16 kHz et renvoie le texte.
/// `synthesize` reçoit du texte et renvoie du PCM f32 mono 24 kHz.
/// `describe_image` (optionnel) gère la vision via le mmproj.
pub trait OmniAudioRuntime: Send {
    /// Le runtime est-il prêt (binaire/modèle présents) ?
    fn is_available(&self) -> bool;

    /// ASR : audio 16 kHz → texte.
    fn transcribe(&mut self, audio_16k: &[f32]) -> AuraResult<String>;

    /// TTS : texte → PCM 24 kHz.
    fn synthesize(&mut self, text: &str, voice: &str) -> AuraResult<Vec<f32>>;

    /// Vision : décrit une image (chemin) avec un prompt. Par défaut non supporté.
    fn describe_image(&mut self, _image_path: &str, _prompt: &str) -> AuraResult<String> {
        Err(crate::error::AuraError::Unsupported(
            "vision non supportée par ce runtime audio".into(),
        ))
    }
}