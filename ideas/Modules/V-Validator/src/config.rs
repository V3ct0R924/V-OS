use serde::{Deserialize, Serialize};
use std::fs;
use std::path::Path;
use anyhow::{Context, Result};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Config {
    #[serde(default = "default_etc_files")]
    pub etc_files: Vec<String>,

    #[serde(default = "default_true")]
    pub check_apt: bool,

    #[serde(default = "default_true")]
    pub check_packages: bool,

    #[serde(default = "default_true")]
    pub check_flatpak: bool,

    #[serde(default = "default_true")]
    pub check_display: bool,

    #[serde(default = "default_report_dir")]
    pub report_dir: String,

    #[serde(default = "default_max_reports")]
    pub max_reports: usize,
}

fn default_etc_files() -> Vec<String> {
    vec![]
}

fn default_true() -> bool {
    true
}

fn default_report_dir() -> String {
    "/var/lib/v-validator/reports".to_string()
}

fn default_max_reports() -> usize {
    30
}

impl Config {
    pub fn load() -> Result<Self> {
        let config_path = "/etc/v-validator/v-validator.conf";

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
                        "V_VALIDATOR_CHECK_APT" => config.check_apt = value.parse().unwrap_or(true),
                        "V_VALIDATOR_CHECK_PACKAGES" => config.check_packages = value.parse().unwrap_or(true),
                        "V_VALIDATOR_CHECK_FLATPAK" => config.check_flatpak = value.parse().unwrap_or(true),
                        "V_VALIDATOR_CHECK_DISPLAY" => config.check_display = value.parse().unwrap_or(true),
                        "V_VALIDATOR_REPORT_DIR" => config.report_dir = value.to_string(),
                        "V_VALIDATOR_MAX_REPORTS" => config.max_reports = value.parse().unwrap_or(30),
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
            etc_files: default_etc_files(),
            check_apt: true,
            check_packages: true,
            check_flatpak: true,
            check_display: true,
            report_dir: default_report_dir(),
            max_reports: default_max_reports(),
        }
    }
}