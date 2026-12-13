//! Lectura de CPU, memoria y disco.

use crate::config::{Config, Thresholds};
use crate::lifecycle::Component;
use crate::metrics::Metrics;
use async_trait::async_trait;
use std::path::Path;
use std::time::Duration;
use sysinfo::{Disks, System};
use tokio::task::JoinHandle;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Level {
    Ok,
    Warning,
    Critical,
}

pub fn level(percent: f32, t: Thresholds) -> Level {
    if percent >= t.critical {
        Level::Critical
    } else if percent >= t.warning {
        Level::Warning
    } else {
        Level::Ok
    }
}

#[derive(Debug, Clone)]
pub struct Snapshot {
    pub os: String,
    pub arch: &'static str,
    pub cpu_count: usize,
    pub cpu_percent: f32,
    pub memory_used: u64,
    pub memory_total: u64,
    /// Punto de montaje, usado y total.
    pub disk: Option<(String, u64, u64)>,
}

pub fn percent(used: u64, total: u64) -> f32 {
    if total == 0 {
        0.0
    } else {
        (used as f64 / total as f64 * 100.0) as f32
    }
}

pub async fn snapshot(disk_path: &str) -> Snapshot {
    let mut system = System::new();
    system.refresh_memory();
    // El uso de CPU necesita dos lecturas separadas en el tiempo.
    system.refresh_cpu_usage();
    tokio::time::sleep(sysinfo::MINIMUM_CPU_UPDATE_INTERVAL).await;
    system.refresh_cpu_usage();

    let disks = Disks::new_with_refreshed_list();
    let disk = disks
        .iter()
        .find(|d| d.mount_point() == Path::new(disk_path))
        .or_else(|| disks.iter().next())
        .map(|d| {
            let total = d.total_space();
            (
                d.mount_point().display().to_string(),
                total.saturating_sub(d.available_space()),
                total,
            )
        });

    Snapshot {
        os: System::long_os_version().unwrap_or_else(|| "desconocido".into()),
        arch: std::env::consts::ARCH,
        cpu_count: system.cpus().len(),
        cpu_percent: system.global_cpu_usage(),
        memory_used: system.used_memory(),
        memory_total: system.total_memory(),
        disk,
    }
}

impl Snapshot {
    pub fn report(&self, t: Thresholds) -> String {
        const GIB: f64 = 1024.0 * 1024.0 * 1024.0;
        let line = |label: &str, used: u64, total: u64| {
            let p = percent(used, total);
            format!(
                "{label}: {:.1} / {:.1} GiB ({p:.1}%) [{:?}]\n",
                used as f64 / GIB,
                total as f64 / GIB,
                level(p, t)
            )
        };
        let mut out = format!(
            "Sistema: {} ({})\nCPU: {} nucleos, {:.1}% [{:?}]\n",
            self.os,
            self.arch,
            self.cpu_count,
            self.cpu_percent,
            level(self.cpu_percent, t)
        );
        out += &line("Memoria", self.memory_used, self.memory_total);
        match &self.disk {
            Some((mount, used, total)) => out += &line(&format!("Disco {mount}"), *used, *total),
            None => out += "Disco: no detectado\n",
        }
        out
    }

    pub fn metrics(&self) -> Metrics {
        let mut m = Metrics::default();
        m.set("vos_cpu_percent", self.cpu_percent.into());
        m.set(
            "vos_memory_percent",
            percent(self.memory_used, self.memory_total).into(),
        );
        if let Some((_, used, total)) = &self.disk {
            m.set("vos_disk_percent", percent(*used, *total).into());
        }
        m
    }
}

/// Componente que revisa el sistema cada cierto tiempo y avisa en los logs.
pub struct MonitorComponent {
    config: Config,
    task: Option<JoinHandle<()>>,
}

impl MonitorComponent {
    pub fn new(config: Config) -> Self {
        Self { config, task: None }
    }
}

#[async_trait]
impl Component for MonitorComponent {
    fn name(&self) -> &str {
        "monitor"
    }

    async fn start(&mut self) -> anyhow::Result<()> {
        let config = self.config.clone();
        self.task = Some(tokio::spawn(async move {
            let mut timer =
                tokio::time::interval(Duration::from_secs(config.monitor.interval_secs));
            loop {
                timer.tick().await;
                let s = snapshot(&config.monitor.disk_path).await;
                let memory = percent(s.memory_used, s.memory_total);
                let disk = s.disk.as_ref().map_or(0.0, |d| percent(d.1, d.2));
                let worst = [s.cpu_percent, memory, disk]
                    .into_iter()
                    .fold(0.0, f32::max);
                if level(worst, config.thresholds) == Level::Ok {
                    tracing::info!(cpu = s.cpu_percent, memory, disk, "sistema normal");
                } else {
                    tracing::warn!(cpu = s.cpu_percent, memory, disk, "uso alto");
                }
            }
        }));
        Ok(())
    }

    async fn stop(&mut self) -> anyhow::Result<()> {
        if let Some(task) = self.task.take() {
            task.abort();
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn umbrales_y_porcentajes() {
        let t = Thresholds::default();
        assert_eq!(level(79.9, t), Level::Ok);
        assert_eq!(level(80.0, t), Level::Warning);
        assert_eq!(level(90.0, t), Level::Critical);
        assert_eq!(percent(1, 4), 25.0);
        assert_eq!(percent(1, 0), 0.0);
    }

    #[tokio::test]
    async fn lee_el_sistema_real() {
        let s = snapshot("/").await;
        assert!(s.cpu_count > 0 && s.memory_total > 0);
    }
}
