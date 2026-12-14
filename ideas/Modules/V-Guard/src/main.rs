#!/usr/bin/env rust
//! v-guard - Módulo de integridad de archivos críticos para V-OS
//! Distrito: Debian 13 stable (trixie)
//!
//! Verifica hashes y firmas de archivos críticos del sistema, apoyado en
//! debsums / dpkg --verify para paquetes Debian y en manifiestos propios
//! firmados con GPG para archivos no gestionados por el gestor de paquetes.

use clap::{Parser, Subcommand};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::io::{BufRead, BufReader, Write};
use walkdir::WalkDir;
use sha2::{Sha256, Digest};
use anyhow::{Context, Result, bail};

mod config;
mod error;
mod logging;

use config::Config;
use error::VGuardError;
use logging::{log_info, log_warn, log_error, init_logging};
use crate::config::Config as VGuardConfig;

#[derive(Parser)]
#[command(name = "v-guard", version, about = "Módulo de integridad de archivos críticos para V-OS (Debian 13)")]
struct Cli {
    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand)]
enum Commands {
    /// Genera el manifiesto inicial de archivos críticos
    Init,
    /// Ejecuta verificación completa de integridad
    Check,
    /// Valida la firma GPG del manifiesto propio
    Verify,
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    init_logging()?;

    let config = Config::load()?;

    match cli.command {
        Commands::Init => cmd_init(&config)?,
        Commands::Check => cmd_check(&config)?,
        Commands::Verify => cmd_verify(&config)?,
    }

    Ok(())
}

fn cmd_init(config: &Config) -> Result<()> {
    require_root()?;

    let files = if !config.critical_files.is_empty() {
        config.critical_files.clone()
    } else {
        default_critical_files()
    };

    let manifest_dir = Path::new(&config.manifest_dir);
    fs::create_dir_all(manifest_dir)
        .context("No se pudo crear directorio de manifiestos")?;

    let manifest_file = manifest_dir.join("critical.files.sha256");
    log_info!("Generando manifiesto inicial en {:?}", manifest_file);

    let mut entries = 0;
    let mut file = fs::File::create(&manifest_file)?;

    for file_path in &files {
        if Path::new(file_path).exists() {
            let hash = sha256_file(file_path)?;
            writeln!(file, "{}  {}", hash, file_path)?;
            log_info!("Registrado: {} ({})", file_path, hash);
            entries += 1;
        } else {
            log_warn!("Archivo no encontrado, omitido: {}", file_path);
        }
    }

    log_info!("Manifiesto generado con {} entradas.", entries);
    log_info!("Firma el manifiesto con: gpg --detach-sign --armor {:?}", manifest_file);

    Ok(())
}

fn cmd_check(config: &Config) -> Result<()> {
    require_root()?;

    log_info!("=== Iniciando verificación V-Guard ===");

    if config.check_debian_packages {
        check_debian_packages()?;
        println!("----------------------------------------");
    }

    if config.check_own_manifest {
        check_own_manifest(config)?;
        println!("----------------------------------------");
    }

    apply_action(config);

    log_info!("=== Verificación V-Guard finalizada ===");
    Ok(())
}

fn cmd_verify(config: &Config) -> Result<()> {
    let manifest_file = Path::new(&config.manifest_dir).join("critical.files.sha256");
    let sig_file = Path::new(&config.manifest_dir).join("critical.files.sha256.sig");

    if !manifest_file.exists() {
        bail!("No existe manifiesto en {:?}", manifest_file);
    }
    if !sig_file.exists() {
        bail!("No existe firma en {:?}", sig_file);
    }

    let status = Command::new("gpg")
        .args(["--verify", sig_file.to_str().unwrap(), manifest_file.to_str().unwrap()])
        .status()
        .context("Error ejecutando gpg --verify")?;

    if !status.success() {
        bail!("Firma GPG inválida");
    }

    Ok(())
}

fn check_debian_packages() -> Result<()> {
    log_info!("Verificando integridad de paquetes Debian con debsums...");

    let output = Command::new("debsums")
        .arg("-s")
        .output()
        .context("Error ejecutando debsums")?;

    let stdout = String::from_utf8_lossy(&output.stdout);
    if !stdout.trim().is_empty() {
        log_warn!("debsums detectó archivos modificados o faltantes:");
        for line in stdout.lines() {
            log_warn!("  {}", line);
        }
    } else {
        log_info!("debsums: todos los paquetes verificados OK.");
    }

    log_info!("Verificando integridad con dpkg --verify...");
    let output = Command::new("dpkg")
        .args(["--verify"])
        .output()
        .context("Error ejecutando dpkg --verify")?;

    let stdout = String::from_utf8_lossy(&output.stdout);
    let mut changed_count = 0;

    if !stdout.trim().is_empty() {
        for line in stdout.lines() {
            // Formato rpm-like: ??5?????? c /ruta/archivo
            // El 3er carácter ('5') indica que el checksum (digest) falló
            if line.len() >= 3 && line.chars().nth(2) == Some('5') {
                changed_count += 1;
                log_warn!("dpkg --verify: {}", line);
            }
        }
    }

    if changed_count == 0 {
        log_info!("dpkg --verify: no se detectaron cambios de checksum.");
    } else {
        log_warn!("dpkg --verify: {} archivo(s) con checksum modificado.", changed_count);
    }

    Ok(())
}

fn check_own_manifest(config: &Config) -> Result<()> {
    let manifest_file = Path::new(&config.manifest_dir).join("critical.files.sha256");
    let sig_file = Path::new(&config.manifest_dir).join("critical.files.sha256.sig");

    if !manifest_file.exists() {
        log_warn!("No existe manifiesto propio en {:?}. Ejecuta --init primero.", manifest_file);
        return Ok(());
    }

    log_info!("Verificando manifiesto propio de archivos críticos...");

    let content = fs::read_to_string(&manifest_file)?;
    let mut failed = 0;
    let mut total = 0;

    for line in content.lines() {
        let line = line.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }

        let parts: Vec<&str> = line.split_whitespace().collect();
        if parts.len() < 2 {
            continue;
        }

        let expected_hash = parts[0];
        let file_path = parts[1..].join(" ");
        total += 1;

        if !Path::new(&file_path).exists() {
            log_error!("MANIFIESTO: archivo faltante: {}", file_path);
            failed += 1;
            continue;
        }

        let actual_hash = sha256_file(&file_path)?;
        if actual_hash != expected_hash {
            log_error!("MANIFIESTO: CHECKSUM MODIFICADO: {}", file_path);
            log_error!("  Esperado: {}", expected_hash);
            log_error!("  Actual:   {}", actual_hash);
            failed += 1;
        }
    }

    log_info!("Manifiesto propio: {} archivos revisados, {} fallos.", total, failed);

    // Verificar firma GPG
    if sig_file.exists() {
        log_info!("Verificando firma GPG del manifiesto...");
        let status = Command::new("gpg")
            .args(["--verify", sig_file.to_str().unwrap(), manifest_file.to_str().unwrap()])
            .status()
            .context("Error ejecutando gpg --verify")?;

        if status.success() {
            log_info!("Firma GPG: VÁLIDA.");
        } else {
            log_error!("Firma GPG: INVÁLIDA o no se pudo verificar.");
        }
    } else {
        log_warn!("No se encontró firma GPG en {:?}", sig_file);
    }

    if failed > 0 {
        bail!("{} archivos con errores en manifiesto", failed);
    }

    Ok(())
}

fn apply_action(config: &Config) {
    match config.action.as_str() {
        "alert" => log_warn!("Acción configurada: alerta solamente."),
        "block" => {
            log_warn!("Acción configurada: bloqueo. Deteniendo servicios críticos afectados...");
            log_info!("Bloqueo simulado (configura servicios específicos en v-guard.conf).");
        }
        _ => log_warn!("Acción desconocida '{}', usando 'alert'.", config.action),
    }
}

fn sha256_file(path: &str) -> Result<String> {
    let mut file = fs::File::open(path)?;
    let mut hasher = Sha256::new();
    let mut buffer = [0; 8192];

    loop {
        let n = std::io::Read::read(&mut file, &mut buffer)?;
        if n == 0 {
            break;
        }
        hasher.update(&buffer[..n]);
    }

    Ok(format!("{:x}", hasher.finalize()))
}

fn default_critical_files() -> Vec<String> {
    vec![
        "/usr/bin/bash".to_string(),
        "/usr/bin/sha256sum".to_string(),
        "/usr/bin/systemctl".to_string(),
        "/usr/bin/dpkg".to_string(),
        "/usr/bin/apt".to_string(),
        "/usr/sbin/sshd".to_string(),
        "/etc/passwd".to_string(),
        "/etc/shadow".to_string(),
        "/etc/group".to_string(),
        "/etc/hosts".to_string(),
        "/etc/resolv.conf".to_string(),
        "/etc/fstab".to_string(),
        "/lib/systemd/system/systemd-journald.service".to_string(),
        "/lib/systemd/system/dbus.service".to_string(),
    ]
}

fn require_root() -> Result<()> {
    if !is_root() {
        bail!("Este programa debe ejecutarse como root (usa sudo).");
    }
    Ok(())
}

fn is_root() -> bool {
    // En Unix, UID 0 es root
    #[cfg(unix)]
    {
        unsafe { libc::getuid() == 0 }
    }
    #[cfg(not(unix))]
    {
        false
    }
}