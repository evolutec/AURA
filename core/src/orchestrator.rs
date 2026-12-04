/// Orchestrateur Rust pour le système vocal AURA
/// Remplace le sidecar Python par une logique native Rust via FFI

/// États de l'orchestrateur
#[derive(Debug, Clone, PartialEq)]
pub enum OrchestratorState {
    Idle,
    Thinking,
    Speaking,
    Listening,
}

/// Configuration d'un modèle spécialiste
#[derive(Debug, Clone)]
pub struct SpecialistConfig {
    pub name: String,
    pub model_path: String,
    pub loaded: bool,
}

/// Résultat de.query d'un modèle
#[derive(Debug, Clone)]
pub struct ModelResult {
    pub model_name: String,
    pub response: String,
    pub success: bool,
}

/// Orchestrateur principal
pub struct ModelOrchestrator {
    specialists: std::collections::HashMap<String, SpecialistConfig>,
    state: OrchestratorState,
}

impl ModelOrchestrator {
    /// Crée un nouvel orchestrateur
    pub fn new() -> Self {
        ModelOrchestrator {
            specialists: std::collections::HashMap::new(),
            state: OrchestratorState::Idle,
        }
    }

    /// Enregistrer un modèle spécialiste
    pub fn register_specialist(&mut self, name: String, model_path: String) {
        self.specialists.insert(
            name.clone(),
            SpecialistConfig {
                name,
                model_path,
                loaded: false,
            },
        );
    }

    /// Charger un modèle (placeholder - à implémenter avec gguf-rs/onnxruntime-rs)
    pub async fn load_model(&mut self, _model_name: &str) -> Result<(), String> {
        // TODO: Implémenter avec gguf-rs pour GGUF et onnxruntime-rs pour ONNX
        Ok(())
    }

    /// Query un modèle spécialiste
    pub async fn query_specialist(&self, _model_name: &str, _input: &str) -> ModelResult {
        // TODO: Implémenter le routing vers le modèle approprié
        ModelResult {
            model_name: _model_name.to_string(),
            response: "Réponse en attente d'implémentation".to_string(),
            success: true,
        }
    }

    /// Interrompre la génération en cours
    pub fn interrupt(&mut self) {
        self.state = OrchestratorState::Idle;
    }

    /// Obtenir l'état actuel
    pub fn get_state(&self) -> OrchestratorState {
        self.state.clone()
    }

    /// Combiner les résultats de plusieurs spécialistes
    pub fn combine_results(&self, results: &[ModelResult]) -> String {
        if results.is_empty() {
            return "Aucune réponse".to_string();
        }
        results
            .iter()
            .filter(|r| r.success)
            .map(|r| format!("{} ({})", r.model_name, r.response))
            .collect::<Vec<_>>()
            .join(". ")
    }
}

/// Factory function - créer un orchestrateur avec les modèles par défaut
pub fn create_default_orchestrator() -> ModelOrchestrator {
    let mut orch = ModelOrchestrator::new();
    
    // Enregistrer les spécialistes par défaut
    orch.register_specialist("math".to_string(), "models/math-llm.gguf".to_string());
    orch.register_specialist("knowledge".to_string(), "models/knowledge-llm.gguf".to_string());
    orch.register_specialist("code".to_string(), "models/code-llm.gguf".to_string());
    orch.register_specialist("tts".to_string(), "models/tts-kokoro.onnx".to_string());
    
    orch
}