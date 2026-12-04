//! Runtime audio basé sur le binaire officiel LiquidAI `llama-tts`.
//!
//! LFM3-Omni-2B est publié en GGUF avec un mmproj (encodeur audio) et le
//! codec LiquidCodec. Le binaire `llama-tts` (fourni par LiquidAI) gère
//! l'ASR et le TTS de bout en bout :
//!
//! ```text
//! llama-tts -m LFM3-Omni-2B-Q4_K_M.gguf -mm mmproj.gguf \
//!           --tts-lang fr --tts-voice female -p "texte"
//! ```
//!
//! Ce runtime :
//! - `synthesize` : lance le binaire en mode TTS et lit le PCM 24 kHz en
//!   stout (f32 brut ou WAV selon [`OutputFormat`]).
//! - `transcribe` : écrit l'audio en WAV 16 kHz puis lance le binaire avec le
//!   prompt ASR `Perform ASR in <langue>.` et lit le texte en stdout.
//!
//! Les chemins du binaire et des modèles sont configurables
//! ([`LlamaTtsConfig`]) pour s'adapter à chaque plateforme (binaire bundlé).

use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::Command;

use super::OmniAudioRuntime;
use crate::error::{AuraError, AuraResult};

/// Format de sortie audio attendu du binaire.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum OutputFormat {
    /// PCM f32 brut (petit-boutiste) sur stdout.
    RawF32,
    /// Conteneur WAV (PCM 16 bits) sur stdout.
    Wav,
}

/// Configuration du runtime `llama-tts`.
#[derive(Debug, Clone)]
pub struct LlamaTtsConfig {
    /// Chemin du binaire `llama-tts` (TTS).
    pub binary: PathBuf,
    /// Chemin du binaire ASR (ex. `llama-mtmd-cli` / `llama-cli`). Repli sur `binary`.
    pub asr_binary: Option<PathBuf>,
    /// Chemin du GGUF LFM3-Omni.
    pub model: PathBuf,
    /// Chemin du mmproj (encodeur audio).
    pub mmproj: Option<PathBuf>,
    /// Langue TTS (ex. "fr", "en").
    pub lang: String,
    /// Voix TTS ("female" / "male").
    pub voice: String,
    /// Format de sortie audio.
    pub output: OutputFormat,
    /// Fréquence d'échantillonnage TTS (LFM3-Omni : 24000).
    pub sample_rate: u32,
}

impl LlamaTtsConfig {
    pub fn new(binary: impl Into<PathBuf>, model: impl Into<PathBuf>) -> Self {
        Self {
            binary: binary.into(),
            asr_binary: None,
            model: model.into(),
            mmproj: None,
            lang: "fr".into(),
            voice: "female".into(),
            output: OutputFormat::Wav,
            sample_rate: 24000,
        }
    }

    pub fn with_mmproj(mut self, mmproj: impl Into<PathBuf>) -> Self {
        self.mmproj = Some(mmproj.into());
        self
    }

    pub fn with_asr_binary(mut self, asr: impl Into<PathBuf>) -> Self {
        self.asr_binary = Some(asr.into());
        self
    }

    pub fn with_lang(mut self, lang: impl Into<String>) -> Self {
        self.lang = lang.into();
        self
    }

    pub fn with_voice(mut self, voice: impl Into<String>) -> Self {
        self.voice = voice.into();
        self
    }
}

/// Runtime audio pilotant `llama-tts`.
pub struct LlamaTtsRuntime {
    cfg: LlamaTtsConfig,
}

impl LlamaTtsRuntime {
    pub fn new(cfg: LlamaTtsConfig) -> Self {
        Self { cfg }
    }

    fn base_args(&self) -> Vec<String> {
        let mut args: Vec<String> = Vec::new();
        args.push("-m".into());
        args.push(self.cfg.model.to_string_lossy().to_string());
        if let Some(mm) = &self.cfg.mmproj {
            args.push("-mm".into());
            args.push(mm.to_string_lossy().to_string());
        }
        args
    }

    /// Lit le PCM 24 kHz depuis la sortie stdout du binaire.
    fn parse_audio(&self, bytes: &[u8]) -> AuraResult<Vec<f32>> {
        match self.cfg.output {
            OutputFormat::RawF32 => {
                if bytes.len() % 4 != 0 {
                    return Err(AuraError::Engine(
                        "sortie PCM f32 invalide (taille non multiple de 4)".into(),
                    ));
                }
                let mut out = Vec::with_capacity(bytes.len() / 4);
                for chunk in bytes.chunks_exact(4) {
                    let v = f32::from_le_bytes([chunk[0], chunk[1], chunk[2], chunk[3]]);
                    out.push(v);
                }
                Ok(out)
            }
            OutputFormat::Wav => parse_wav_i16(bytes),
        }
    }

    /// Extrait le texte de la sortie stdout (ASR).
    fn parse_text(&self, bytes: &[u8]) -> String {
        String::from_utf8_lossy(bytes).trim().to_string()
    }
}

impl OmniAudioRuntime for LlamaTtsRuntime {
    fn is_available(&self) -> bool {
        self.cfg.binary.exists() && self.cfg.model.exists()
    }

    fn synthesize(&mut self, text: &str, voice: &str) -> AuraResult<Vec<f32>> {
        if !self.is_available() {
            return Err(AuraError::Invalid(format!(
                "runtime llama-tts indisponible (binaire: {}, modèle: {})",
                self.cfg.binary.display(),
                self.cfg.model.display()
            )));
        }
        let mut args = self.base_args();
        args.push("--tts-lang".into());
        args.push(self.cfg.lang.clone());
        args.push("--tts-voice".into());
        args.push(if voice.is_empty() {
            self.cfg.voice.clone()
        } else {
            voice.to_string()
        });
        args.push("-p".into());
        args.push(text.to_string());
        let out_path = write_temp_path("aura_tts");
        args.push("-o".into());
        args.push(out_path.to_string_lossy().to_string());

        let output = Command::new(&self.cfg.binary)
            .args(&args)
            .output()
            .map_err(|e| AuraError::Engine(format!("lancement llama-tts: {e}")))?;
        if !output.status.success() {
            let _ = std::fs::remove_file(&out_path);
            return Err(AuraError::Engine(format!(
                "llama-tts a échoué: {}",
                String::from_utf8_lossy(&output.stderr)
            )));
        }
        let bytes = std::fs::read(&out_path)
            .map_err(|e| AuraError::Engine(format!("lecture WAV TTS: {e}")))?;
        let _ = std::fs::remove_file(&out_path);
        parse_wav_i16(&bytes)
    }

    fn transcribe(&mut self, audio_16k: &[f32]) -> AuraResult<String> {
        if !self.is_available() {
            return Err(AuraError::Invalid(format!(
                "runtime llama-tts indisponible (binaire: {}, modèle: {})",
                self.cfg.binary.display(),
                self.cfg.model.display()
            )));
        }
        // Écrit l'audio en WAV 16 kHz mono 16 bits dans un fichier temporaire.
        let wav_path = write_temp_wav(audio_16k, 16000)?;
        let mut args = self.base_args();
        args.push("-p".into());
        args.push(format!("Perform ASR in {}.", self.cfg.lang));
        args.push("-f".into());
        args.push(wav_path.to_string_lossy().to_string());

        let asr_bin = self
            .cfg
            .asr_binary
            .clone()
            .unwrap_or_else(|| self.cfg.binary.clone());
        let result = Command::new(&asr_bin)
            .args(&args)
            .output()
            .map_err(|e| AuraError::Engine(format!("lancement ASR: {e}")));
        let _ = std::fs::remove_file(&wav_path);
        let output = result?;
        if !output.status.success() {
            return Err(AuraError::Engine(format!(
                "ASR a échoué: {}",
                String::from_utf8_lossy(&output.stderr)
            )));
        }
        Ok(self.parse_text(&output.stdout))
    }

    fn describe_image(&mut self, image_path: &str, prompt: &str) -> AuraResult<String> {
        if !self.is_available() {
            return Err(AuraError::Invalid(format!(
                "runtime llama-tts indisponible (binaire: {}, modèle: {})",
                self.cfg.binary.display(),
                self.cfg.model.display()
            )));
        }
        if !std::path::Path::new(image_path).exists() {
            return Err(AuraError::Invalid(format!(
                "image introuvable: {image_path}"
            )));
        }
        // llama-mtmd / llama-tts : -mm <mmproj> --image <img> -p <prompt>
        let mut args = self.base_args();
        args.push("--image".into());
        args.push(image_path.to_string());
        args.push("-p".into());
        args.push(prompt.to_string());

        let output = Command::new(&self.cfg.binary)
            .args(&args)
            .output()
            .map_err(|e| AuraError::Engine(format!("lancement llama-tts (vision): {e}")))?;
        if !output.status.success() {
            return Err(AuraError::Engine(format!(
                "llama-tts (vision) a échoué: {}",
                String::from_utf8_lossy(&output.stderr)
            )));
        }
        Ok(self.parse_text(&output.stdout))
    }
}

/// Génère un chemin de fichier temporaire unique (suffixe .wav).
fn write_temp_path(prefix: &str) -> PathBuf {
    let mut path = std::env::temp_dir();
    let pid = std::process::id();
    path.push(format!("{prefix}_{pid}_{}.wav", unique_suffix()));
    path
}

/// Écrit un WAV PCM 16 bits mono dans un fichier temporaire unique.
fn write_temp_wav(samples: &[f32], sample_rate: u32) -> AuraResult<PathBuf> {
    let path = write_temp_path("aura_asr");
    let mut f = std::fs::File::create(&path)
        .map_err(|e| AuraError::Engine(format!("création WAV temp: {e}")))?;

    let data_len = (samples.len() * 2) as u32;
    let mut header = Vec::with_capacity(44);
    header.extend_from_slice(b"RIFF");
    header.extend_from_slice(&(36 + data_len).to_le_bytes());
    header.extend_from_slice(b"WAVE");
    header.extend_from_slice(b"fmt ");
    header.extend_from_slice(&16u32.to_le_bytes()); // PCM
    header.extend_from_slice(&1u16.to_le_bytes()); // PCM
    header.extend_from_slice(&1u16.to_le_bytes()); // mono
    header.extend_from_slice(&sample_rate.to_le_bytes());
    header.extend_from_slice(&(sample_rate * 2).to_le_bytes()); // byte rate
    header.extend_from_slice(&2u16.to_le_bytes()); // block align
    header.extend_from_slice(&16u16.to_le_bytes()); // bits
    header.extend_from_slice(b"data");
    header.extend_from_slice(&data_len.to_le_bytes());
    f.write_all(&header)
        .map_err(|e| AuraError::Engine(format!("écriture en-tête WAV: {e}")))?;

    let mut pcm = Vec::with_capacity(samples.len() * 2);
    for &s in samples {
        let v = (s.clamp(-1.0, 1.0) * i16::MAX as f32) as i16;
        pcm.extend_from_slice(&v.to_le_bytes());
    }
    f.write_all(&pcm)
        .map_err(|e| AuraError::Engine(format!("écriture PCM WAV: {e}")))?;
    Ok(path)
}

/// Parse un WAV PCM 16 bits mono en f32.
fn parse_wav_i16(bytes: &[u8]) -> AuraResult<Vec<f32>> {
    if bytes.len() < 44 || &bytes[0..4] != b"RIFF" {
        return Err(AuraError::Engine("WAV invalide (en-tête RIFF absent)".into()));
    }
    // Recherche du chunk "data".
    let mut i = 12usize;
    let mut data_off = None;
    let mut data_len = 0usize;
    while i + 8 <= bytes.len() {
        let id = &bytes[i..i + 4];
        let len = u32::from_le_bytes([bytes[i + 4], bytes[i + 5], bytes[i + 6], bytes[i + 7]])
            as usize;
        if id == b"data" {
            data_off = Some(i + 8);
            data_len = len;
            break;
        }
        i += 8 + len;
    }
    let off = data_off.ok_or_else(|| AuraError::Engine("chunk data absent".into()))?;
    let end = (off + data_len).min(bytes.len());
    let mut out = Vec::with_capacity((end - off) / 2);
    for chunk in bytes[off..end].chunks_exact(2) {
        let v = i16::from_le_bytes([chunk[0], chunk[1]]) as f32 / i16::MAX as f32;
        out.push(v);
    }
    Ok(out)
}

fn unique_suffix() -> u128 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_nanos())
        .unwrap_or(0)
}

/// Indique si un chemin pointe vers un binaire llama-tts plausible.
pub fn looks_like_llama_tts(path: &Path) -> bool {
    let name = path
        .file_name()
        .map(|n| n.to_string_lossy().to_lowercase())
        .unwrap_or_default();
    name.contains("llama-tts") || name.contains("llama-mtmd") || name.contains("llama_omni")
}