use serde::{Deserialize, Serialize};
use std::fs;
use std::path::Path;
use anyhow::{Context, Result};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Config {
    #[serde(default = "default_vector_core_dir")]
    pub vector_core_dir: String,

    #[serde(default = "default_vector_core_service")]
    pub vector_core_service: String,

    #[serde(default = "default_vector_core_deps")]
    pub vector_core_deps: String,

    #[serde(default = "default_vector_core_ports")]
    pub vector_core_ports: String,

    #[serde(default = "default_state_dir")]
    pub state_dir: String,

    #[serde(default = "default_max_reports")]
    pub max_reports: usize,
}

fn default_vector_core_dir() -> String { "/opt/vector-core".to_string() }
fn default_vector_core_service() -> String { "vector-core.service".to_string() }
fn default_vector_core_deps() -> String { "libssl3 libsystemd0".to_string() }
fn default_vector_core_ports() -> String { "8080 9090".to_string() }
fn default_state_dir() -> String { "/var/lib/v-corecheck".to_string() }
fn default_max_reports() -> usize { 30 }

impl Config {
    pub fn load() -> Result<Self> {
        let config_path = "/etc/v-corecheck/v-corecheck.conf";

        if Path::new(config_path).exists() {
            let content = fs::read_to_string(config_path)
                .context("No se pudo leer archivo de configuración")?;
            let mut config = Config::default();
            for line in content.lines() {
                let line = line.trim();
                if line.is_empty() || line.starts_with('#') {
                    continue;
                }
                if let Some((key, value)) = line.split_once('=') {
                    let key = key.trim();
                    let value = value.trim().trim_matches('"');
                    match key {
                        "VECTOR_CORE_DIR" => config.vector_core_dir = value.to_string(),
                        "VECTOR_CORE_SERVICE" => config.vector_core_service = value.to_string(),
                        "VECTOR_CORE_DEPS" => config.vector_core_deps = value.to_string(),
                        "VECTOR_CORE_PORTS" => config.vector_core_ports = value.to_string(),
                        "VECTOR_CORE_STATE_DIR" => config.state_dir = value.to_string(),
                        "VECTOR_CORE_MAX_REPORTS" => config.max_reports = value.parse().unwrap_or(30),
                        _ => {}
                    }
                }
            }
            Ok(config)
        } else {
            Ok(Config::default())
        }
    }
}

impl Default for Config {
    fn default() -> Self {
        Self {
            vector_core_dir: default_vector_core_dir(),
            vector_core_service: default_vector_core_service(),
            vector_core_deps: default_vector_core_deps(),
            vector_core_ports: default_vector_core_ports(),
            state_dir: default_state_dir(),
            max_reports: default_max_reports(),
        }
    }
}