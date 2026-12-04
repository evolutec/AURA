//! Tool calling pour l'orchestrateur LFM3-Omni-2B.
//!
//! LFM3-Omni-2B emet des appels d'outils sous la forme d'un bloc
//! `<tool_call>` contenant un `<function=NOM>` et des `<parameter=CLE>`.
//! Les valeurs sont du JSON (ou une chaine simple). L'orchestrateur parse
//! ces appels, execute l'outil (natif local ou cloud), puis reinjecte le
//! resultat et regenere.
//!
//! Voir la documentation officielle "Tool calling from spoken requests".

use std::collections::HashMap;

use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};

use crate::error::{AuraError, AuraResult};

/// Un appel d'outil parse depuis la sortie de LFM3-Omni.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolCall {
    pub name: String,
    pub arguments: Map<String, Value>,
}

/// Resultat d'un appel d'outil.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolResult {
    pub name: String,
    pub output: String,
    pub success: bool,
}

/// Handler d'outil natif (local).
pub trait ToolHandler: Send + Sync {
    /// Schema JSON de la fonction (pour le prompt `<tools>`).
    fn schema(&self) -> Value;
    /// Execute l'outil avec les arguments.
    fn execute(&self, args: &Map<String, Value>) -> AuraResult<String>;
}

/// Un outil enregistre : schema + handler optionnel.
pub struct RegisteredTool {
    pub schema: Value,
    pub handler: Option<Box<dyn ToolHandler>>,
}

/// Registre d'outils de l'orchestrateur.
#[derive(Default)]
pub struct ToolRegistry {
    tools: HashMap<String, RegisteredTool>,
}

impl ToolRegistry {
    pub fn new() -> Self {
        Self {
            tools: HashMap::new(),
        }
    }

    /// Enregistre un outil avec un schema et un handler (optionnel).
    pub fn register(&mut self, name: &str, schema: Value, handler: Option<Box<dyn ToolHandler>>) {
        self.tools
            .insert(name.to_string(), RegisteredTool { schema, handler });
    }

    /// Schema d'un outil.
    pub fn schema(&self, name: &str) -> Option<&Value> {
        self.tools.get(name).map(|t| &t.schema)
    }

    /// Liste des schemas (pour injecter dans le prompt outils).
    pub fn schemas(&self) -> Vec<Value> {
        self.tools.values().map(|t| t.schema.clone()).collect()
    }

    /// L'outil a-t-il un handler natif executable ?
    pub fn has_handler(&self, name: &str) -> bool {
        self.tools
            .get(name)
            .map(|t| t.handler.is_some())
            .unwrap_or(false)
    }

    /// Execute un outil (handler natif). Echoue si absent ou sans handler.
    pub fn execute(&self, name: &str, args: &Map<String, Value>) -> AuraResult<String> {
        let tool = self
            .tools
            .get(name)
            .ok_or_else(|| AuraError::Invalid(format!("unknown tool: {name}")))?;
        let handler = tool
            .handler
            .as_ref()
            .ok_or_else(|| AuraError::Invalid(format!("tool '{name}' has no native handler")))?;
        handler.execute(args)
    }

    pub fn is_empty(&self) -> bool {
        self.tools.is_empty()
    }
}

fn close_tag(name: &str) -> String {
    format!("</{}>", name)
}

/// Parse les appels d'outils depuis un texte de sortie LFM3-Omni.
pub fn parse_tool_calls(text: &str) -> Vec<ToolCall> {
    let open = "<tool_call>";
    let close = close_tag("tool_call");
    let func_close = close_tag("function");
    let param_close = close_tag("parameter");

    let mut calls = Vec::new();
    let mut rest = text;
    while let Some(start) = rest.find(open) {
        let after = &rest[start + open.len()..];
        let end = match after.find(&close) {
            Some(e) => e,
            None => break,
        };
        let block = &after[..end];
        rest = &after[end + close.len()..];

        // Nom de la fonction.
        let fname = block.find("<function=").and_then(|fs| {
            let v = &block[fs + "<function=".len()..];
            v.find('>').map(|fe| v[..fe].to_string())
        });
        let name = match fname {
            Some(n) if !n.is_empty() => n,
            _ => continue,
        };

        // Parametres.
        let mut args = Map::new();
        let mut params = block;
        while let Some(ps) = params.find("<parameter=") {
            let after_p = &params[ps + "<parameter=".len()..];
            let key_end = match after_p.find('>') {
                Some(e) => e,
                None => break,
            };
            let key = after_p[..key_end].to_string();
            let value_part = &after_p[key_end + 1..];
            let vend = match value_part.find(&param_close) {
                Some(e) => e,
                None => break,
            };
            let raw = value_part[..vend].trim();
            let value: Value = serde_json::from_str(raw).unwrap_or_else(|_| Value::String(raw.to_string()));
            args.insert(key, value);
            params = &value_part[vend + param_close.len()..];
        }

        let _ = func_close;
        calls.push(ToolCall { name, arguments: args });
    }
    calls
}

/// Construit le texte `<tools>` injecte dans le system prompt.
pub fn build_tools_prompt(schemas: &[Value]) -> String {
    if schemas.is_empty() {
        return String::new();
    }
    let list: Vec<String> = schemas.iter().map(|s| s.to_string()).collect();
    format!("<tools>\n{}\n</tools>", list.join("\n"))
}

/// Outil natif : calcul arithmetique simple.
pub struct CalculatorTool;

impl ToolHandler for CalculatorTool {
    fn schema(&self) -> Value {
        serde_json::json!({
            "type": "function",
            "function": {
                "name": "calculator",
                "description": "Evalue une expression arithmetique simple (+, -, *, /).",
                "parameters": {
                    "type": "object",
                    "properties": {
                        "expression": {"type": "string", "description": "Expression, ex '2+2*3'"}
                    },
                    "required": ["expression"]
                }
            }
        })
    }

    fn execute(&self, args: &Map<String, Value>) -> AuraResult<String> {
        let expr = args
            .get("expression")
            .and_then(|v| v.as_str())
            .ok_or_else(|| AuraError::Invalid("missing 'expression'".into()))?;
        eval_arith(expr)
            .map(|v| v.to_string())
            .ok_or_else(|| AuraError::Invalid(format!("cannot evaluate: {expr}")))
    }
}

/// Outil natif : echo.
pub struct EchoTool;

impl ToolHandler for EchoTool {
    fn schema(&self) -> Value {
        serde_json::json!({
            "type": "function",
            "function": {
                "name": "echo",
                "description": "Renevoie le texte fourni.",
                "parameters": {
                    "type": "object",
                    "properties": {
                        "text": {"type": "string"}
                    },
                    "required": ["text"]
                }
            }
        })
    }

    fn execute(&self, args: &Map<String, Value>) -> AuraResult<String> {
        Ok(args
            .get("text")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string())
    }
}

/// Evalue une expression arithmetique simple (parser descendant).
fn eval_arith(expr: &str) -> Option<f64> {
    let tokens = tokenize(expr)?;
    let mut pos = 0usize;
    let v = parse_expr(&tokens, &mut pos)?;
    if pos == tokens.len() {
        Some(v)
    } else {
        None
    }
}

fn tokenize(s: &str) -> Option<Vec<char>> {
    let mut out = Vec::new();
    for c in s.chars() {
        if c.is_whitespace() {
            continue;
        }
        if c.is_ascii_digit() || c == '.' || matches!(c, '+' | '-' | '*' | '/' | '(' | ')') {
            out.push(c);
        } else {
            return None;
        }
    }
    Some(out)
}

fn parse_expr(t: &[char], p: &mut usize) -> Option<f64> {
    let mut v = parse_term(t, p)?;
    while *p < t.len() && (t[*p] == '+' || t[*p] == '-') {
        let op = t[*p];
        *p += 1;
        let r = parse_term(t, p)?;
        v = if op == '+' { v + r } else { v - r };
    }
    Some(v)
}

fn parse_term(t: &[char], p: &mut usize) -> Option<f64> {
    let mut v = parse_factor(t, p)?;
    while *p < t.len() && (t[*p] == '*' || t[*p] == '/') {
        let op = t[*p];
        *p += 1;
        let r = parse_factor(t, p)?;
        v = if op == '*' { v * r } else { v / r };
    }
    Some(v)
}

fn parse_factor(t: &[char], p: &mut usize) -> Option<f64> {
    if *p >= t.len() {
        return None;
    }
    if t[*p] == '(' {
        *p += 1;
        let v = parse_expr(t, p)?;
        if *p < t.len() && t[*p] == ')' {
            *p += 1;
            return Some(v);
        }
        return None;
    }
    let start = *p;
    while *p < t.len() && (t[*p].is_ascii_digit() || t[*p] == '.') {
        *p += 1;
    }
    if start == *p {
        return None;
    }
    let s: String = t[start..*p].iter().collect();
    s.parse::<f64>().ok()
}