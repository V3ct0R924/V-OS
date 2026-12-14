use serde::{Deserialize, Serialize};
use std::fs;
use std::path::Path;
use anyhow::{Context, Result};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Config {
    #[serde(default = "default_critical_files")]
    pub critical_files: Vec<String>,

    #[serde(default = "default_action")]
    pub action: String,

    #[serde(default = "default_true")]
    pub check_debian_packages: bool,

    #[serde(default = "default_true")]
    pub check_own_manifest: bool,

    #[serde(default = "default_manifest_dir")]
    pub manifest_dir: String,

    #[serde(default = "default_log_file")]
    pub log_file: String,
}

fn default_critical_files() -> Vec<String> {
    vec![]
}

fn default_action() -> String {
    "alert".to_string()
}

fn default_true() -> bool {
    true
}

fn default_manifest_dir() -> String {
    "/var/lib/v-guard/manifests".to_string()
}

fn default_log_file() -> String {
    "/var/log/v-guard/v-guard.log".to_string()
}

impl Config {
    pub fn load() -> Result<Self> {
        let config_path = "/etc/v-guard/v-guard.conf";

        if Path::new(config_path).exists() {
            let content = fs::read_to_string(config_path)
                .context("No se pudo leer archivo de configuración")?;
            // Parsear formato simple key=value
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
                        "V_GUARD_ACTION" => config.action = value.to_string(),
                        "V_GUARD_CHECK_DEBIAN_PACKAGES" => config.check_debian_packages = value.parse().unwrap_or(true),
                        "V_GUARD_CHECK_OWN_MANIFEST" => config.check_own_manifest = value.parse().unwrap_or(true),
                        "V_GUARD_MANIFEST_DIR" => config.manifest_dir = value.to_string(),
                        "V_GUARD_LOG_FILE" => config.log_file = value.to_string(),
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
            critical_files: default_critical_files(),
            action: default_action(),
            check_debian_packages: true,
            check_own_manifest: true,
            manifest_dir: default_manifest_dir(),
            log_file: default_log_file(),
        }
    }
}