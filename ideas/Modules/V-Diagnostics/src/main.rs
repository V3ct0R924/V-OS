#!/usr/bin/env rust
//! v-diagnostics - Módulo de diagnóstico de salud del sistema para V-OS
//! Distrito: Debian 13 stable (trixie)

use clap::{Parser, Subcommand};
use std::fs;
use std::path::Path;
use std::process::{Command, Stdio};
use std::io::{BufRead, BufReader, Write};
use anyhow::{Context, Result, bail};
use chrono::Local;
use sysinfo::{System, SystemExt, CpuExt, DiskExt, DiskUsage, ComponentExt};

mod config;
mod error;
mod logging;

use config::Config;
use error::VDiagnosticsError;
use logging::{log_info, log_warn, log_error, init_logging, record_finding, print_header, print_footer, FINDINGS};

#[derive(Parser)]
#[command(name = "v-diagnostics", version, about = "Módulo de diagnóstico de salud del sistema para V-OS (Debian 13)")]
struct Cli {
    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand)]
enum Commands {
    /// Ejecuta diagnóstico completo de salud del sistema
    Full,
    /// Verifica estado de systemd y unidades fallidas
    Systemd,
    /// Analiza journalctl en busca de errores críticos
    Logs,
    /// Verifica espacio en disco, memoria y CPU
    Resources,
    /// Verifica GPU y dispositivos de hardware
    Hardware,
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    init_logging()?;

    let config = Config::load()?;

    match cli.command {
        Commands::Full => cmd_full(&config)?,
        Commands::Systemd => cmd_systemd(&config)?,
        Commands::Logs => cmd_logs(&config)?,
        Commands::Resources => cmd_resources(&config)?,
        Commands::Hardware => cmd_hardware(&config)?,
    }

    Ok(())
}

fn cmd_full(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.report_dir);
    fs::create_dir_all(report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-diagnostics-full-{}.log", timestamp));

    let mut report = fs::File::create(&report_file)?;
    print_header(&mut report, "completo")?;

    if config.check_systemd {
        check_systemd(&mut report)?;
        writeln!(report, "----------------------------------------")?;
    }

    if config.check_logs {
        check_logs(&mut report, config.log_hours)?;
        writeln!(report, "----------------------------------------")?;
    }

    if config.check_resources {
        check_resources(&mut report, config.disk_threshold, config.mem_threshold)?;
        writeln!(report, "----------------------------------------")?;
    }

    if config.check_hardware {
        check_hardware(&mut report)?;
        writeln!(report, "----------------------------------------")?;
    }

    print_footer(&mut report)?;

    log_info!("=== Diagnóstico V-Diagnostics finalizado ===");
    log_info!("Reporte completo: {:?}", report_file);

    let findings = FINDINGS.lock().unwrap();
    if findings.errors > 0 {
        std::process::exit(2);
    } else if findings.warnings > 0 {
        std::process::exit(1);
    }

    Ok(())
}

fn cmd_systemd(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.report_dir);
    fs::create_dir_all(report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-diagnostics-systemd-{}.log", timestamp));

    let mut report = fs::File::create(&report_file)?;
    print_header(&mut report, "systemd")?;
    check_systemd(&mut report)?;
    print_footer(&mut report)?;
    Ok(())
}

fn cmd_logs(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.report_dir);
    fs::create_dir_all(report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-diagnostics-logs-{}.log", timestamp));

    let mut report = fs::File::create(&report_file)?;
    print_header(&mut report, "logs")?;
    check_logs(&mut report, config.log_hours)?;
    print_footer(&mut report)?;
    Ok(())
}

fn cmd_resources(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.report_dir);
    fs::create_dir_all(report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-diagnostics-resources-{}.log", timestamp));

    let mut report = fs::File::create(&report_file)?;
    print_header(&mut report, "resources")?;
    check_resources(&mut report, config.disk_threshold, config.mem_threshold)?;
    print_footer(&mut report)?;
    Ok(())
}

fn cmd_hardware(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.report_dir);
    fs::create_dir_all(report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-diagnostics-hardware-{}.log", timestamp));

    let mut report = fs::File::create(&report_file)?;
    print_header(&mut report, "hardware")?;
    check_hardware(&mut report)?;
    print_footer(&mut report)?;
    Ok(())
}

fn check_systemd(report: &mut fs::File) -> Result<()> {
    writeln!(report, "Verificando estado de systemd...")?;
    log_info!("Verificando estado de systemd...");

    let output = Command::new("systemctl").args(["is-system-running"]).output()?;
    let systemd_state = String::from_utf8_lossy(&output.stdout).trim().to_string();
    writeln!(report, "  Estado de systemd: {}", systemd_state)?;
    log_info!("  Estado de systemd: {}", systemd_state);

    if matches!(systemd_state.as_str(), "degraded" | "offline" | "maintenance") {
        record_finding("error", &format!("  systemd está en estado: {}", systemd_state));
    } else {
        record_finding("info", &format!("  systemd funciona correctamente ({})", systemd_state));
    }

    writeln!(report, "  Unidades de systemd fallidas:")?;
    let output = Command::new("systemctl").args(["--failed", "--no-legend"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    if !stdout.trim().is_empty() {
        writeln!(report, "{}", stdout)?;
        let failed_count = stdout.lines().count();
        record_finding("error", &format!("  {} unidad(es) de systemd fallida(s).", failed_count));
    } else {
        record_finding("info", "  No hay unidades de systemd fallidas.");
    }

    writeln!(report, "  Unidades enmascaradas:")?;
    let output = Command::new("systemctl").args(["list-unit-files", "--state=masked", "--no-legend"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    if !stdout.trim().is_empty() {
        writeln!(report, "{}", stdout)?;
        record_finding("warn", "  Se detectaron unidades enmascaradas.");
    } else {
        record_finding("info", "  No hay unidades enmascaradas.");
    }

    Ok(())
}

fn check_logs(report: &mut fs::File, hours: u32) -> Result<()> {
    writeln!(report, "Analizando journalctl de las últimas {} horas...", hours)?;
    log_info!("Analizando journalctl de las últimas {} horas...", hours);

    writeln!(report, "  Mensajes de error críticos (prioridad err/crit/alert/emerg):")?;
    let output = Command::new("journalctl")
        .args(["--since", &format!("{} hours ago", hours), "--priority", "err", "--no-pager"])
        .output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let critical_logs: Vec<&str> = stdout.lines().take(50).collect();
    if !critical_logs.is_empty() {
        for line in &critical_logs {
            writeln!(report, "{}", line)?;
        }
        record_finding("error", &format!("  {} mensaje(s) crítico(s) encontrado(s) en journalctl.", critical_logs.len()));
    } else {
        record_finding("info", "  No se encontraron mensajes críticos en journalctl.");
    }

    writeln!(report, "  Mensajes de advertencia (prioridad warning):")?;
    let output = Command::new("journalctl")
        .args(["--since", &format!("{} hours ago", hours), "--priority", "warning", "--no-pager"])
        .output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let warning_logs: Vec<&str> = stdout.lines().take(30).collect();
    if !warning_logs.is_empty() {
        for line in &warning_logs {
            writeln!(report, "{}", line)?;
        }
        record_finding("warn", &format!("  {} mensaje(s) de advertencia encontrado(s).", warning_logs.len()));
    } else {
        record_finding("info", "  No se encontraron mensajes de advertencia.");
    }

    writeln!(report, "  Fallos de arranque anteriores:")?;
    let output = Command::new("journalctl")
        .args(["-b", "-1", "--priority", "err", "--no-pager"])
        .output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let boot_fail: Vec<&str> = stdout.lines().take(20).collect();
    if !boot_fail.is_empty() {
        for line in &boot_fail {
            writeln!(report, "{}", line)?;
        }
        record_finding("warn", "  Se detectaron errores en el arranque anterior.");
    } else {
        record_finding("info", "  No se detectaron errores en el arranque anterior.");
    }

    Ok(())
}

fn check_resources(report: &mut fs::File, disk_threshold: u32, mem_threshold: u32) -> Result<()> {
    writeln!(report, "Verificando recursos del sistema...")?;
    log_info!("Verificando recursos del sistema...");

    writeln!(report, "  Uso de espacio en disco:")?;
    let output = Command::new("df").args(["-h"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    writeln!(report, "{}", stdout)?;

    let output = Command::new("df").args(["-h"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let mut full_parts = Vec::new();
    for line in stdout.lines().skip(1) {
        let parts: Vec<&str> = line.split_whitespace().collect();
        if parts.len() >= 5 {
            if let Some(pct_str) = parts[4].strip_suffix('%') {
                if let Ok(pct) = pct_str.parse::<u32>() {
                    if pct >= disk_threshold {
                        full_parts.push(line.to_string());
                    }
                }
            }
        }
    }

    if !full_parts.is_empty() {
        record_finding("error", &format!("  Particiones con uso >= {}%:", disk_threshold));
        for line in &full_parts {
            writeln!(report, "{}", line)?;
        }
    } else {
        record_finding("info", &format!("  No hay particiones con uso crítico de disco (umbral: {}%).", disk_threshold));
    }

    writeln!(report, "  Uso de inodos:")?;
    let output = Command::new("df").args(["-i"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    writeln!(report, "{}", stdout)?;

    writeln!(report, "  Uso de memoria:")?;
    let output = Command::new("free").args(["-h"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    writeln!(report, "{}", stdout)?;

    let output = Command::new("free").args(["-m"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    for line in stdout.lines() {
        if line.starts_with("Mem:") {
            let parts: Vec<&str> = line.split_whitespace().collect();
            if parts.len() >= 7 {
                let total: u64 = parts[1].parse().unwrap_or(0);
                let available: u64 = parts[6].parse().unwrap_or(0);
                if total > 0 {
                    let used_pct = ((total - available) * 100) / total;
                    writeln!(report, "  Memoria usada: {}% ({} MB disponible de {} MB)", used_pct, available, total)?;
                    if used_pct >= mem_threshold as u64 {
                        record_finding("error", &format!("  Memoria RAM casi agotada ({}% usada, umbral: {}%).", used_pct, mem_threshold));
                    } else if used_pct >= (mem_threshold - 15) as u64 {
                        record_finding("warn", &format!("  Memoria RAM alta ({}% usada, umbral advertencia: {}%).", used_pct, mem_threshold - 15));
                    } else {
                        record_finding("info", "  Memoria RAM dentro de rangos normales.");
                    }
                }
            }
        }
    }

    writeln!(report, "  Carga de CPU (uptime):")?;
    let output = Command::new("uptime").output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    writeln!(report, "{}", stdout.trim())?;

    writeln!(report, "  Temperaturas (sensors):")?;
    let output = Command::new("sensors").output();
    if let Ok(output) = output {
        let stdout = String::from_utf8_lossy(&output.stdout);
        writeln!(report, "{}", stdout)?;
    } else {
        record_finding("warn", "  No se pudieron leer temperaturas (lm-sensors no instalado).");
    }

    Ok(())
}

fn check_hardware(report: &mut fs::File) -> Result<()> {
    writeln!(report, "Verificando hardware (GPU y dispositivos)...")?;
    log_info!("Verificando hardware (GPU y dispositivos)...");

    writeln!(report, "  Dispositivos gráficos detectados:")?;
    let output = Command::new("lspci").output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let gpu_info: Vec<&str> = stdout.lines()
        .filter(|l| l.to_lowercase().contains("vga") || l.to_lowercase().contains("3d") || l.to_lowercase().contains("display"))
        .collect();
    if !gpu_info.is_empty() {
        for line in &gpu_info {
            writeln!(report, "{}", line)?;
        }
        record_finding("info", &format!("  GPU detectada(s): {}", gpu_info.len()));
    } else {
        record_finding("warn", "  No se detectaron dispositivos gráficos mediante lspci.");
    }

    writeln!(report, "  Módulos de kernel gráficos cargados:")?;
    let output = Command::new("lsmod").output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let gpu_modules: Vec<&str> = stdout.lines()
        .filter(|l| {
            let lower = l.to_lowercase();
            lower.contains("nvidia") || lower.contains("amdgpu") || lower.contains("i915")
                || lower.contains("nouveau") || lower.contains("vesa") || lower.contains("fbcon")
        })
        .collect();
    if !gpu_modules.is_empty() {
        for line in &gpu_modules {
            writeln!(report, "{}", line)?;
        }
    } else {
        record_finding("warn", "  No se encontraron módulos de kernel gráficos cargados.");
    }

    writeln!(report, "  Dispositivos de bloques:")?;
    let output = Command::new("lsblk").output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    writeln!(report, "{}", stdout)?;

    writeln!(report, "  Información de CPU:")?;
    let output = Command::new("lscpu").output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    for line in stdout.lines().take(20) {
        writeln!(report, "{}", line)?;
    }

    writeln!(report, "  Interfaces de red:")?;
    let output = Command::new("ip").args(["addr"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    writeln!(report, "{}", stdout)?;

    Ok(())
}

fn require_root() -> Result<()> {
    #[cfg(unix)]
    {
        if unsafe { libc::getuid() } != 0 {
            bail!("Este programa debe ejecutarse como root (usa sudo).");
        }
    }
    Ok(())
}