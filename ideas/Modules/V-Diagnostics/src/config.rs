use serde::{Deserialize, Serialize};
use std::fs;
use std::path::Path;
use anyhow::{Context, Result};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Config {
    #[serde(default = "default_log_hours")]
    pub log_hours: u32,

    #[serde(default = "default_disk_threshold")]
    pub disk_threshold: u32,

    #[serde(default = "default_mem_threshold")]
    pub mem_threshold: u32,

    #[serde(default = "default_true")]
    pub check_systemd: bool,

    #[serde(default = "default_true")]
    pub check_logs: bool,

    #[serde(default = "default_true")]
    pub check_resources: bool,

    #[serde(default = "default_true")]
    pub check_hardware: bool,

    #[serde(default = "default_report_dir")]
    pub report_dir: String,

    #[serde(default = "default_max_reports")]
    pub max_reports: usize,
}

fn default_log_hours() -> u32 { 24 }
fn default_disk_threshold() -> u32 { 90 }
fn default_mem_threshold() -> u32 { 90 }
fn default_true() -> bool { true }
fn default_report_dir() -> String { "/var/lib/v-diagnostics/reports".to_string() }
fn default_max_reports() -> usize { 30 }

impl Config {
    pub fn load() -> Result<Self> {
        let config_path = "/etc/v-diagnostics/v-diagnostics.conf";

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
                        "V_DIAGNOSTICS_LOG_HOURS" => config.log_hours = value.parse().unwrap_or(24),
                        "V_DIAGNOSTICS_DISK_THRESHOLD" => config.disk_threshold = value.parse().unwrap_or(90),
                        "V_DIAGNOSTICS_MEM_THRESHOLD" => config.mem_threshold = value.parse().unwrap_or(90),
                        "V_DIAGNOSTICS_CHECK_SYSTEMD" => config.check_systemd = value.parse().unwrap_or(true),
                        "V_DIAGNOSTICS_CHECK_LOGS" => config.check_logs = value.parse().unwrap_or(true),
                        "V_DIAGNOSTICS_CHECK_RESOURCES" => config.check_resources = value.parse().unwrap_or(true),
                        "V_DIAGNOSTICS_CHECK_HARDWARE" => config.check_hardware = value.parse().unwrap_or(true),
                        "V_DIAGNOSTICS_REPORT_DIR" => config.report_dir = value.to_string(),
                        "V_DIAGNOSTICS_MAX_REPORTS" => config.max_reports = value.parse().unwrap_or(30),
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
            log_hours: default_log_hours(),
            disk_threshold: default_disk_threshold(),
            mem_threshold: default_mem_threshold(),
            check_systemd: true,
            check_logs: true,
            check_resources: true,
            check_hardware: true,
            report_dir: default_report_dir(),
            max_reports: default_max_reports(),
        }
    }
}