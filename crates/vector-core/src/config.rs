use crate::error::CoreError;
use serde::Deserialize;
use std::path::Path;

#[derive(Debug, Clone, Default, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    pub logging: Logging,
    pub monitor: Monitor,
    pub thresholds: Thresholds,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Logging {
    pub level: String,
    pub json: bool,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Monitor {
    pub interval_secs: u64,
    pub disk_path: String,
}

#[derive(Debug, Clone, Copy, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Thresholds {
    pub warning: f32,
    pub critical: f32,
}

impl Default for Logging {
    fn default() -> Self {
        Self {
            level: "info".into(),
            json: false,
        }
    }
}

impl Default for Monitor {
    fn default() -> Self {
        Self {
            interval_secs: 10,
            disk_path: "/".into(),
        }
    }
}

impl Default for Thresholds {
    fn default() -> Self {
        Self {
            warning: 80.0,
            critical: 90.0,
        }
    }
}

impl Config {
    pub fn parse(text: &str) -> Result<Self, CoreError> {
        let config: Self = toml::from_str(text).map_err(|e| CoreError::Config(e.to_string()))?;
        config.validate()?;
        Ok(config)
    }

    pub fn load(path: &Path) -> Result<Self, CoreError> {
        let text = std::fs::read_to_string(path).map_err(|source| CoreError::Read {
            path: path.display().to_string(),
            source,
        })?;
        Self::parse(&text)
    }

    fn validate(&self) -> Result<(), CoreError> {
        if self.monitor.interval_secs == 0 {
            return Err(CoreError::Config(
                "monitor.interval_secs debe ser mayor que 0".into(),
            ));
        }
        let t = self.thresholds;
        if !(t.warning > 0.0 && t.warning < t.critical && t.critical <= 100.0) {
            return Err(CoreError::Config(
                "se requiere 0 < warning < critical <= 100".into(),
            ));
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn el_archivo_incluido_carga() {
        Config::parse(include_str!("../../../config/vector-core.toml")).unwrap();
    }

    #[test]
    fn rechaza_valores_y_claves_invalidas() {
        assert!(Config::parse("[monitor]\ninterval_secs = 0").is_err());
        assert!(Config::parse("[thresholds]\nwarning = 95").is_err());
        assert!(Config::parse("[monitor]\nintervalo = 5").is_err());
    }
}
