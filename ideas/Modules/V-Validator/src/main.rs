#!/usr/bin/env rust
//! v-validator - Módulo de validación de configuraciones para V-OS
//! Distrito: Debian 13 stable (trixie)

use clap::{Parser, Subcommand};
use std::fs;
use std::path::Path;
use std::process::{Command, Stdio};
use std::io::{BufRead, BufReader, Write};
use anyhow::{Context, Result, bail};
use chrono::Local;

mod config;
mod error;
mod logging;

use config::Config;
use error::VValidatorError;
use logging::{log_info, log_warn, log_error, init_logging};

#[derive(Parser)]
#[command(name = "v-validator", version, about = "Módulo de validación de configuraciones para V-OS (Debian 13)")]
struct Cli {
    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand)]
enum Commands {
    /// Ejecuta validación antes de actualizar
    Pre,
    /// Ejecuta validación después de actualizar
    Post,
    /// Ejecuta verificación completa de configuraciones
    Check,
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    init_logging()?;

    let config = Config::load()?;

    match cli.command {
        Commands::Pre => cmd_pre(&config)?,
        Commands::Post => cmd_post(&config)?,
        Commands::Check => cmd_check(&config)?,
    }

    Ok(())
}

fn cmd_pre(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.report_dir);
    fs::create_dir_all(report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-validator-pre-{}.log", timestamp));

    log_info!("=== V-Validator: validación PRE-actualización ===");
    log_info!("Reporte: {:?}", report_file);

    let mut report = fs::File::create(&report_file)?;

    writeln!(report, "=== V-Validator PRE-update report ===")?;
    writeln!(report, "Fecha: {}", Local::now().format("%Y-%m-%d %H:%M:%S"))?;
    writeln!(report)?;

    writeln!(report, "Capturando estado actual de paquetes...")?;
    let dpkg_pre = report_dir.join(format!("dpkg-pre-{}.txt", timestamp));
    let apt_mark_pre = report_dir.join(format!("apt-mark-pre-{}.txt", timestamp));
    fs::write(&dpkg_pre, Command::new("dpkg").args(["-l"]).output()?.stdout)?;
    fs::write(&apt_mark_pre, Command::new("apt-mark").args(["showmanual"]).output()?.stdout)?;

    if config.check_apt {
        validate_apt_repos(&mut report)?;
        writeln!(report, "----------------------------------------")?;
    }

    if config.check_packages {
        validate_packages(&mut report)?;
    }

    writeln!(report, "=== Validación PRE-actualización finalizada ===")?;
    log_info!("=== Validación PRE-actualización finalizada ===");
    Ok(())
}

fn cmd_post(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.report_dir);
    fs::create_dir_all(report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-validator-post-{}.log", timestamp));

    log_info!("=== V-Validator: validación POST-actualización ===");
    log_info!("Reporte: {:?}", report_file);

    let mut report = fs::File::create(&report_file)?;

    writeln!(report, "=== V-Validator POST-update report ===")?;
    writeln!(report, "Fecha: {}", Local::now().format("%Y-%m-%d %H:%M:%S"))?;
    writeln!(report)?;

    writeln!(report, "Capturando estado actualizado de paquetes...")?;
    let dpkg_post = report_dir.join(format!("dpkg-post-{}.txt", timestamp));
    let apt_mark_post = report_dir.join(format!("apt-mark-post-{}.txt", timestamp));
    fs::write(&dpkg_post, Command::new("dpkg").args(["-l"]).output()?.stdout)?;
    fs::write(&apt_mark_post, Command::new("apt-mark").args(["showmanual"]).output()?.stdout)?;

    if config.check_apt {
        validate_apt_repos(&mut report)?;
        writeln!(report, "----------------------------------------")?;
    }

    if config.check_packages {
        validate_packages(&mut report)?;
        writeln!(report, "----------------------------------------")?;
    }

    if config.check_flatpak {
        validate_flatpak(&mut report)?;
        writeln!(report, "----------------------------------------")?;
    }

    if config.check_display {
        validate_display_drivers(&mut report)?;
    }

    writeln!(report, "=== Validación POST-actualización finalizada ===")?;
    log_info!("=== Validación POST-actualización finalizada ===");
    Ok(())
}

fn cmd_check(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.report_dir);
    fs::create_dir_all(report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-validator-full-{}.log", timestamp));

    log_info!("=== Iniciando validación V-Validator (completa) ===");
    log_info!("Reporte guardado en: {:?}", report_file);

    let mut report = fs::File::create(&report_file)?;

    writeln!(report, "=== V-Validator full report ===")?;
    writeln!(report, "Fecha: {}", Local::now().format("%Y-%m-%d %H:%M:%S"))?;
    writeln!(report)?;

    validate_etc_configs(&mut report, config)?;

    if config.check_apt {
        writeln!(report, "----------------------------------------")?;
        validate_apt_repos(&mut report)?;
    }

    if config.check_packages {
        writeln!(report, "----------------------------------------")?;
        validate_packages(&mut report)?;
    }

    if config.check_flatpak {
        writeln!(report, "----------------------------------------")?;
        validate_flatpak(&mut report)?;
    }

    if config.check_display {
        writeln!(report, "----------------------------------------")?;
        validate_display_drivers(&mut report)?;
    }

    writeln!(report, "=== Validación V-Validator finalizada ===")?;
    log_info!("=== Validación V-Validator finalizada ===");
    log_info!("Reporte completo: {:?}", report_file);
    Ok(())
}

fn validate_etc_configs(report: &mut fs::File, config: &Config) -> Result<()> {
    let etc_files = if !config.etc_files.is_empty() {
        config.etc_files.clone()
    } else {
        default_etc_files()
    };

    writeln!(report, "Validando archivos críticos en /etc...")?;
    log_info!("Validando archivos críticos en /etc...");

    let mut missing = 0;
    for file in &etc_files {
        if Path::new(file).exists() {
            writeln!(report, "  OK: {}", file)?;
            log_info!("  OK: {}", file);
        } else {
            writeln!(report, "  FALTANTE: {}", file)?;
            log_warn!("  FALTANTE: {}", file);
            missing += 1;
        }
    }

    writeln!(report, "  Archivos críticos revisados: {}/{}", etc_files.len() - missing, etc_files.len())?;
    log_info!("  Archivos críticos revisados: {}/{}", etc_files.len() - missing, etc_files.len());
    Ok(())
}

fn validate_apt_repos(report: &mut fs::File) -> Result<()> {
    writeln!(report, "Validando repositorios APT...")?;
    log_info!("Validando repositorios APT...");

    let sources_list = Path::new("/etc/apt/sources.list");
    let sources_list_d = Path::new("/etc/apt/sources.list.d");

    if !sources_list.exists() && !sources_list_d.exists() {
        writeln!(report, "No se encontraron archivos de fuentes APT.")?;
        log_warn!("No se encontraron archivos de fuentes APT.");
        return Ok(());
    }

    if sources_list.exists() {
        let content = fs::read_to_string(sources_list)?;
        if content.lines().any(|l| l.trim().starts_with("deb ")) {
            writeln!(report, "  /etc/apt/sources.list: OK (contiene repositorios deb)")?;
            log_info!("  /etc/apt/sources.list: OK (contiene repositorios deb)");
        } else {
            writeln!(report, "  /etc/apt/sources.list: sin entradas 'deb' activas")?;
            log_warn!("  /etc/apt/sources.list: sin entradas 'deb' activas");
        }
    }

    if sources_list_d.exists() {
        let list_count = fs::read_dir(sources_list_d)?
            .filter_map(|e| e.ok())
            .filter(|e| e.path().extension().map_or(false, |ext| ext == "list"))
            .count();
        writeln!(report, "  Archivos .list en sources.list.d: {}", list_count)?;
        log_info!("  Archivos .list en sources.list.d: {}", list_count);
    }

    let trusted_gpg_d = Path::new("/etc/apt/trusted.gpg.d");
    if trusted_gpg_d.exists() {
        let key_count = fs::read_dir(trusted_gpg_d)?
            .filter_map(|e| e.ok())
            .count();
        writeln!(report, "  Claves GPG encontradas: {}", key_count)?;
        log_info!("  Claves GPG encontradas: {}", key_count);
    }

    writeln!(report, "  Ejecutando apt-get update para verificar firmas de repositorios...")?;
    log_info!("  Ejecutando apt-get update para verificar firmas de repositorios...");

    let output = Command::new("apt-get")
        .args(["update"])
        .output()?;

    let stdout = String::from_utf8_lossy(&output.stdout);
    let stderr = String::from_utf8_lossy(&output.stderr);
    writeln!(report, "{}", stdout)?;
    writeln!(report, "{}", stderr)?;

    if stdout.to_lowercase().contains("error")
        || stderr.to_lowercase().contains("error")
        || stdout.to_lowercase().contains("fail")
        || stderr.to_lowercase().contains("fail")
        || stdout.to_lowercase().contains("no public key")
        || stderr.to_lowercase().contains("no public key") {
        writeln!(report, "  apt-get update reportó errores o claves faltantes. Revisar el reporte.")?;
        log_warn!("  apt-get update reportó errores o claves faltantes. Revisar el reporte.");
    } else {
        writeln!(report, "  apt-get update completado sin errores críticos.")?;
        log_info!("  apt-get update completado sin errores críticos.");
    }

    Ok(())
}

fn validate_packages(report: &mut fs::File) -> Result<()> {
    writeln!(report, "Validando paquetes instalados y dependencias...")?;
    log_info!("Validando paquetes instalados y dependencias...");

    let output = Command::new("dpkg").args(["-l"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);

    let broken: Vec<&str> = stdout.lines()
        .filter(|l| l.starts_with("iU") || l.starts_with("iH") || l.starts_with("rH") || l.starts_with("rU"))
        .collect();

    writeln!(report, "  Paquetes con estado irregular (iU, iH, rH, rU): {}", broken.len())?;
    log_info!("  Paquetes con estado irregular (iU, iH, rH, rU): {}", broken.len());

    if !broken.is_empty() {
        writeln!(report, "  Se detectaron paquetes con estado irregular.")?;
        log_warn!("  Se detectaron paquetes con estado irregular.");
        for line in broken {
            writeln!(report, "  {}", line)?;
        }
    }

    writeln!(report, "  Verificando dependencias con apt-get check...")?;
    log_info!("  Verificando dependencias con apt-get check...");

    let output = Command::new("apt-get").args(["check"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let stderr = String::from_utf8_lossy(&output.stderr);
    writeln!(report, "{}", stdout)?;
    writeln!(report, "{}", stderr)?;

    let combined = format!("{}{}", stdout, stderr).to_lowercase();
    if combined.contains("error") || combined.contains("unmet") || combined.contains("broken") {
        writeln!(report, "  apt-get detectó problemas de dependencias.")?;
        log_warn!("  apt-get detectó problemas de dependencias.");
    } else {
        writeln!(report, "  apt-get check: dependencias OK.")?;
        log_info!("  apt-get check: dependencias OK.");
    }

    let installed_count = stdout.lines().filter(|l| l.starts_with("ii")).count();
    writeln!(report, "  Paquetes instalados correctamente: {}", installed_count)?;
    log_info!("  Paquetes instalados correctamente: {}", installed_count);

    Ok(())
}

fn validate_flatpak(report: &mut fs::File) -> Result<()> {
    writeln!(report, "Validando configuraciones Flatpak...")?;
    log_info!("Validando configuraciones Flatpak...");

    let flatpak_check = Command::new("which").arg("flatpak").output()?;
    if !flatpak_check.status.success() {
        writeln!(report, "  Flatpak no está instalado. Omitiendo.")?;
        log_info!("  Flatpak no está instalado. Omitiendo.");
        return Ok(());
    }

    writeln!(report, "  Remotos Flatpak configurados:")?;
    let output = Command::new("flatpak").args(["remotes"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    writeln!(report, "{}", stdout)?;

    let output = Command::new("flatpak").args(["list"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let app_count = stdout.lines().filter(|l| l.contains("Application")).count();
    writeln!(report, "  Aplicaciones Flatpak instaladas: {}", app_count)?;
    log_info!("  Aplicaciones Flatpak instaladas: {}", app_count);

    writeln!(report, "  Verificando actualizaciones pendientes de Flatpak...")?;
    let output = Command::new("flatpak").args(["update", "--dry-run"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    writeln!(report, "{}", stdout)?;

    Ok(())
}

fn validate_display_drivers(report: &mut fs::File) -> Result<()> {
    writeln!(report, "Validando configuración de pantalla y drivers...")?;
    log_info!("Validando configuración de pantalla y drivers...");

    let output = Command::new("lspci").output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let gpu_lines: Vec<&str> = stdout.lines()
        .filter(|l| l.to_lowercase().contains("vga") || l.to_lowercase().contains("3d") || l.to_lowercase().contains("display"))
        .collect();

    if !gpu_lines.is_empty() {
        writeln!(report, "  Dispositivos gráficos detectados:")?;
        for line in gpu_lines {
            writeln!(report, "  {}", line)?;
        }
    } else {
        writeln!(report, "  No se detectaron dispositivos gráficos.")?;
        log_warn!("  No se detectaron dispositivos gráficos.");
    }

    writeln!(report, "  Módulos de kernel relacionados con gráficos:")?;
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
        for line in gpu_modules {
            writeln!(report, "  {}", line)?;
        }
    } else {
        writeln!(report, "  No se encontraron módulos gráficos cargados.")?;
        log_info!("  No se encontraron módulos gráficos cargados.");
    }

    if Path::new("/etc/X11").exists() {
        writeln!(report, "  Configuración X11 presente en /etc/X11")?;
        if Path::new("/etc/X11/xorg.conf").exists() {
            writeln!(report, "    /etc/X11/xorg.conf existe")?;
        }
    }

    let output = Command::new("loginctl").args(["list-sessions"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    writeln!(report, "  Sesiones gráficas activas:")?;
    writeln!(report, "{}", stdout)?;

    Ok(())
}

fn default_etc_files() -> Vec<String> {
    vec![
        "/etc/fstab".to_string(),
        "/etc/hosts".to_string(),
        "/etc/resolv.conf".to_string(),
        "/etc/passwd".to_string(),
        "/etc/group".to_string(),
        "/etc/shadow".to_string(),
        "/etc/ssh/sshd_config".to_string(),
        "/etc/systemd/system.conf".to_string(),
        "/etc/apt/sources.list".to_string(),
    ]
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