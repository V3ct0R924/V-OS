#!/usr/bin/env rust
//! v-corecheck - Módulo dedicado a Vector Core y sus dependencias para V-OS
//! Distrito: Debian 13 stable (trixie)

use clap::{Parser, Subcommand};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::io::{BufRead, BufReader, Write};
use walkdir::WalkDir;
use sha2::{Sha256, Digest};
use anyhow::{Context, Result, bail};
use chrono::Local;

mod config;
mod error;
mod logging;

use config::Config;
use error::VCoreCheckError;
use logging::{log_info, log_warn, log_error, init_logging, record_finding, print_header, print_footer, FINDINGS};

#[derive(Parser)]
#[command(name = "v-corecheck", version, about = "Módulo dedicado a Vector Core y sus dependencias para V-OS (Debian 13)")]
struct Cli {
    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand)]
enum Commands {
    /// Verifica el estado actual de Vector Core y sus dependencias
    Status,
    /// Valida integridad de archivos de Vector Core
    Check,
    /// Verifica dependencias específicas de Vector Core
    Deps,
    /// Prepara y verifica entorno para actualización de Vector Core
    Update,
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    init_logging()?;

    let config = Config::load()?;

    match cli.command {
        Commands::Status => cmd_status(&config)?,
        Commands::Check => cmd_check(&config)?,
        Commands::Deps => cmd_deps(&config)?,
        Commands::Update => cmd_update(&config)?,
    }

    Ok(())
}

fn cmd_status(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.state_dir).join("reports");
    fs::create_dir_all(&report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-corecheck-status-{}.log", timestamp));

    let mut report = fs::File::create(&report_file)?;
    print_header(&mut report, "estado", &config.vector_core_dir)?;

    check_vector_core_service(&mut report, config)?;
    writeln!(report, "----------------------------------------")?;
    check_vector_core_files(&mut report, config)?;
    writeln!(report, "----------------------------------------")?;
    check_vector_core_deps(&mut report, config)?;
    writeln!(report, "----------------------------------------")?;
    check_vector_core_ports(&mut report, config)?;
    writeln!(report, "----------------------------------------")?;
    check_vector_core_space(&mut report, config)?;
    writeln!(report, "----------------------------------------")?;

    print_footer(&mut report)?;

    log_info!("=== V-CoreCheck (estado) finalizado ===");
    log_info!("Reporte: {:?}", report_file);

    let findings = FINDINGS.lock().unwrap();
    if findings.errors > 0 {
        std::process::exit(2);
    } else if findings.warnings > 0 {
        std::process::exit(1);
    }

    Ok(())
}

fn cmd_check(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.state_dir).join("reports");
    fs::create_dir_all(&report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-corecheck-integrity-{}.log", timestamp));

    let mut report = fs::File::create(&report_file)?;
    print_header(&mut report, "integridad", &config.vector_core_dir)?;

    if !Path::new(&config.vector_core_dir).exists() {
        record_finding("error", &format!("Directorio de Vector Core no encontrado: {}", config.vector_core_dir));
        bail!("Directorio de Vector Core no encontrado: {}", config.vector_core_dir);
    }

    check_vector_core_files(&mut report, config)?;

    print_footer(&mut report)?;
    log_info!("=== Verificación de integridad de Vector Core finalizada ===");
    Ok(())
}

fn cmd_deps(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.state_dir).join("reports");
    fs::create_dir_all(&report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-corecheck-deps-{}.log", timestamp));

    let mut report = fs::File::create(&report_file)?;
    print_header(&mut report, "dependencias", &config.vector_core_dir)?;

    check_vector_core_deps(&mut report, config)?;

    print_footer(&mut report)?;
    log_info!("=== Verificación de dependencias de Vector Core finalizada ===");
    Ok(())
}

fn cmd_update(config: &Config) -> Result<()> {
    require_root()?;

    let report_dir = Path::new(&config.state_dir).join("reports");
    fs::create_dir_all(&report_dir)?;

    let timestamp = Local::now().format("%Y%m%d-%H%M%S").to_string();
    let report_file = report_dir.join(format!("v-corecheck-update-prep-{}.log", timestamp));

    let mut report = fs::File::create(&report_file)?;
    print_header(&mut report, "preparacion-actualizacion", &config.vector_core_dir)?;

    log_info!("Preparando entorno para actualización de Vector Core...");

    writeln!(report, "Paso 1: Verificando estado actual de Vector Core...")?;
    check_vector_core_service(&mut report, config)?;
    writeln!(report, "----------------------------------------")?;

    writeln!(report, "Paso 2: Generando manifiesto de archivos antes de actualizar...")?;
    let pre_manifest = Path::new(&config.state_dir).join("vector-core.pre-update.sha256");
    fs::write(&pre_manifest, "")?;

    if Path::new(&config.vector_core_dir).exists() {
        let mut manifest_file = fs::File::create(&pre_manifest)?;
        for entry in WalkDir::new(&config.vector_core_dir).into_iter().filter_map(|e| e.ok()) {
            if entry.file_type().is_file() {
                let hash = sha256_file(entry.path().to_str().unwrap_or(""))?;
                writeln!(manifest_file, "{}  {}", hash, entry.path().display())?;
            }
        }
        let entries = fs::read_to_string(&pre_manifest)?.lines().count();
        record_finding("info", &format!("  Manifiesto pre-actualización generado con {} entradas.", entries));
    }
    writeln!(report, "----------------------------------------")?;

    writeln!(report, "Paso 3: Verificando dependencias antes de actualizar...")?;
    check_vector_core_deps(&mut report, config)?;
    writeln!(report, "----------------------------------------")?;

    writeln!(report, "Paso 4: Verificando espacio disponible...")?;
    check_vector_core_space(&mut report, config)?;
    writeln!(report, "----------------------------------------")?;

    print_footer(&mut report)?;

    log_info!("=== Preparación para actualización de Vector Core finalizada ===");
    log_info!("Reporte: {:?}", report_file);
    log_info!("El entorno está aislado: solo se modificará {}", config.vector_core_dir);

    Ok(())
}

fn check_vector_core_service(report: &mut fs::File, config: &Config) -> Result<()> {
    writeln!(report, "Verificando servicio de Vector Core: {}", config.vector_core_service)?;
    log_info!("Verificando servicio de Vector Core: {}", config.vector_core_service);

    let output = Command::new("systemctl")
        .args(["list-unit-files", "--type=service"])
        .output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);

    if stdout.lines().any(|l| l.trim_start().starts_with(&config.vector_core_service)) {
        let output = Command::new("systemctl")
            .args(["is-active", &config.vector_core_service])
            .output()?;
        let service_state = String::from_utf8_lossy(&output.stdout).trim().to_string();

        let output = Command::new("systemctl")
            .args(["is-enabled", &config.vector_core_service])
            .output()?;
        let service_enabled = String::from_utf8_lossy(&output.stdout).trim().to_string();

        writeln!(report, "  Estado: {}", service_state)?;
        writeln!(report, "  Habilitado: {}", service_enabled)?;
        log_info!("  Estado: {}", service_state);
        log_info!("  Habilitado: {}", service_enabled);

        match service_state.as_str() {
            "failed" => record_finding("error", &format!("  Servicio {} está fallido.", config.vector_core_service)),
            "inactive" => record_finding("warn", &format!("  Servicio {} está inactivo.", config.vector_core_service)),
            _ => record_finding("info", &format!("  Servicio {} está activo.", config.vector_core_service)),
        }
    } else {
        record_finding("warn", &format!("  Servicio {} no está instalado en systemd.", config.vector_core_service));
    }

    Ok(())
}

fn check_vector_core_files(report: &mut fs::File, config: &Config) -> Result<()> {
    writeln!(report, "Verificando integridad de archivos de Vector Core...")?;
    log_info!("Verificando integridad de archivos de Vector Core...");

    if !Path::new(&config.vector_core_dir).exists() {
        record_finding("error", &format!("Directorio de Vector Core no encontrado: {}", config.vector_core_dir));
        return Ok(());
    }

    let manifest_file = Path::new(&config.state_dir).join("vector-core.files.sha256");

    if !manifest_file.exists() {
        record_finding("warn", "No existe manifiesto de Vector Core. Generando inicial...");
        let mut manifest = fs::File::create(&manifest_file)?;
        for entry in WalkDir::new(&config.vector_core_dir).into_iter().filter_map(|e| e.ok()) {
            if entry.file_type().is_file() {
                let hash = sha256_file(entry.path().to_str().unwrap_or(""))?;
                writeln!(manifest, "{}  {}", hash, entry.path().display())?;
            }
        }
        let entries = fs::read_to_string(&manifest_file)?.lines().count();
        record_finding("info", &format!("Manifiesto inicial generado con {} entradas.", entries));
    }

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
            record_finding("error", &format!("  Archivo de Vector Core faltante: {}", file_path));
            failed += 1;
            continue;
        }

        let actual_hash = sha256_file(&file_path)?;
        if actual_hash != expected_hash {
            record_finding("error", &format!("  CHECKSUM MODIFICADO: {}", file_path));
            failed += 1;
        }
    }

    record_finding("info", &format!("  Archivos de Vector Core revisados: {}/{}, fallos: {}", total - failed, total, failed));
    Ok(())
}

fn check_vector_core_deps(report: &mut fs::File, config: &Config) -> Result<()> {
    writeln!(report, "Verificando dependencias de Vector Core...")?;
    log_info!("Verificando dependencias de Vector Core...");

    if !Path::new(&config.vector_core_dir).exists() {
        record_finding("error", &format!("Directorio de Vector Core no encontrado: {}", config.vector_core_dir));
        return Ok(());
    }

    let mut deps: Vec<String> = config.vector_core_deps
        .split_whitespace()
        .map(|s| s.to_string())
        .collect();

    let deps_file = Path::new(&config.vector_core_dir).join("dependencies.list");
    if deps_file.exists() {
        writeln!(report, "  Cargando dependencias desde {:?}", deps_file)?;
        log_info!("  Cargando dependencias desde {:?}", deps_file);
        let content = fs::read_to_string(&deps_file)?;
        deps = content.lines()
            .filter(|l| !l.trim().is_empty() && !l.trim().starts_with('#'))
            .map(|l| l.trim().to_string())
            .collect();
    }

    let mut missing_deps = 0;
    for dep in &deps {
        let output = Command::new("dpkg").args(["-s", dep]).output()?;
        if output.status.success() {
            let stdout = String::from_utf8_lossy(&output.stdout);
            let version = stdout.lines()
                .find(|l| l.starts_with("Version:"))
                .map(|l| l.split_whitespace().nth(1).unwrap_or("desconocida"))
                .unwrap_or("desconocida");
            writeln!(report, "  Dependencia OK: {} ({})", dep, version)?;
            log_info!("  Dependencia OK: {} ({})", dep, version);
        } else {
            record_finding("error", &format!("  Dependencia faltante: {}", dep));
            missing_deps += 1;
        }
    }

    if missing_deps == 0 {
        record_finding("info", "  Todas las dependencias de Vector Core están instaladas.");
    } else {
        record_finding("error", &format!("  {} dependencia(s) faltante(s).", missing_deps));
    }

    Ok(())
}

fn check_vector_core_ports(report: &mut fs::File, config: &Config) -> Result<()> {
    writeln!(report, "Verificando puertos de Vector Core...")?;
    log_info!("Verificando puertos de Vector Core...");

    let output = Command::new("which").arg("ss").output()?;
    if !output.status.success() {
        record_finding("warn", "  Comando 'ss' no disponible, omitiendo verificación de puertos.");
        return Ok(());
    }

    let output = Command::new("ss").args(["-tlnp"]).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);

    for port in config.vector_core_ports.split_whitespace() {
        if stdout.lines().any(|l| l.contains(&format!(":{} ", port))) {
            writeln!(report, "  Puerto {}: EN USO", port)?;
            log_info!("  Puerto {}: EN USO", port);
        } else {
            record_finding("warn", &format!("  Puerto {}: no está en escucha.", port));
        }
    }

    Ok(())
}

fn check_vector_core_space(report: &mut fs::File, config: &Config) -> Result<()> {
    writeln!(report, "Verificando espacio en directorio de Vector Core...")?;
    log_info!("Verificando espacio en directorio de Vector Core...");

    if !Path::new(&config.vector_core_dir).exists() {
        record_finding("error", &format!("Directorio de Vector Core no encontrado: {}", config.vector_core_dir));
        return Ok(());
    }

    let output = Command::new("df").arg(&config.vector_core_dir).output()?;
    let stdout = String::from_utf8_lossy(&output.stdout);

    for line in stdout.lines().skip(1) {
        let parts: Vec<&str> = line.split_whitespace().collect();
        if parts.len() >= 5 {
            if let Some(pct_str) = parts[4].strip_suffix('%') {
                if let Ok(usage) = pct_str.parse::<u32>() {
                    writeln!(report, "  Uso de disco en {}: {}%", config.vector_core_dir, usage)?;
                    if usage >= 90 {
                        record_finding("error", &format!("  Espacio en disco crítico para Vector Core ({}%).", usage));
                    } else if usage >= 75 {
                        record_finding("warn", &format!("  Espacio en disco alto para Vector Core ({}%).", usage));
                    } else {
                        record_finding("info", "  Espacio en disco adecuado para Vector Core.");
                    }
                }
            }
        }
    }

    Ok(())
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

fn require_root() -> Result<()> {
    #[cfg(unix)]
    {
        if unsafe { libc::getuid() } != 0 {
            bail!("Este programa debe ejecutarse como root (usa sudo).");
        }
    }
    Ok(())
}