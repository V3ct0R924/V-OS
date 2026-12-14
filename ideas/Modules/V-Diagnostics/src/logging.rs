use std::fs;
use std::io::{BufWriter, Write};
use std::path::Path;
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};
use lazy_static::lazy_static;
use anyhow::Result;
use chrono::Local;
use hostname;

lazy_static! {
    static ref LOG_FILE: Mutex<Option<String>> = Mutex::new(None);
    static ref LOG_WRITER: Mutex<Option<BufWriter<fs::File>>> = Mutex::new(None);
    pub static ref FINDINGS: Mutex<Findings> = Mutex::new(Findings::new());
}

#[derive(Debug, Default)]
pub struct Findings {
    pub info: u32,
    pub warnings: u32,
    pub errors: u32,
}

impl Findings {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn reset(&mut self) {
        self.info = 0;
        self.warnings = 0;
        self.errors = 0;
    }
}

pub fn init_logging() -> Result<()> {
    let log_file = "/var/log/v-diagnostics/v-diagnostics.log";
    if let Some(parent) = Path::new(log_file).parent() {
        fs::create_dir_all(parent).ok();
    }
    let file = fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(log_file)?;
    *LOG_FILE.lock().unwrap() = Some(log_file.to_string());
    *LOG_WRITER.lock().unwrap() = Some(BufWriter::new(file));
    FINDINGS.lock().unwrap().reset();
    Ok(())
}

fn timestamp() -> String {
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs();
    let datetime = chrono::DateTime::from_timestamp(now as i64, 0)
        .unwrap_or_default()
        .format("%Y-%m-%d %H:%M:%S")
        .to_string();
    datetime
}

fn write_log(level: &str, message: &str) {
    let line = format!("[{}] [{}] {}", timestamp(), level, message);
    println!("{}", line);

    if let Some(writer) = LOG_WRITER.lock().unwrap().as_mut() {
        let _ = writeln!(writer, "{}", line);
        let _ = writer.flush();
    }

    #[cfg(target_os = "linux")]
    {
        if let Ok(_logger) = syslog::Logger::new(syslog::Formatter3164 {
            facility: syslog::Facility::USER,
            hostname: None,
            process: "v-diagnostics".into(),
            pid: std::process::id(),
        }).init() {
            match level {
                "info" => log::info!("{}", message),
                "warn" => log::warn!("{}", message),
                "error" => log::error!("{}", message),
                _ => log::info!("{}", message),
            }
        }
    }
}

pub fn record_finding(level: &str, message: &str) {
    write_log(level, message);
    let mut findings = FINDINGS.lock().unwrap();
    match level {
        "info" => findings.info += 1,
        "warn" => findings.warnings += 1,
        "error" => findings.errors += 1,
        _ => findings.info += 1,
    }
}

pub fn print_header(report: &mut fs::File, mode: &str) -> Result<()> {
    let hostname = hostname::get().unwrap_or_default().to_string_lossy().to_string();
    let kernel = std::process::Command::new("uname")
        .arg("-r")
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_else(|_| "desconocido".to_string());

    writeln!(report, "========================================================================")?;
    writeln!(report, "  V-Diagnostics - Informe de diagnóstico de salud del sistema")?;
    writeln!(report, "  Distrito: Debian 13 stable (trixie)")?;
    writeln!(report, "  Fecha: {}", Local::now().format("%Y-%m-%d %H:%M:%S"))?;
    writeln!(report, "  Modo: {}", mode)?;
    writeln!(report, "  Host: {}", hostname)?;
    writeln!(report, "  Kernel: {}", kernel)?;
    writeln!(report, "========================================================================")?;
    writeln!(report)?;
    Ok(())
}

pub fn print_footer(report: &mut fs::File) -> Result<()> {
    let findings = FINDINGS.lock().unwrap();
    writeln!(report)?;
    writeln!(report, "========================================================================")?;
    writeln!(report, "  RESUMEN DE HALLAZGOS")?;
    writeln!(report, "  Informativos:  {}", findings.info)?;
    writeln!(report, "  Advertencias:  {}", findings.warnings)?;
    writeln!(report, "  Errores:       {}", findings.errors)?;
    writeln!(report, "========================================================================")?;
    Ok(())
}

#[macro_export]
macro_rules! log_info {
    ($($arg:tt)*) => {
        write_log("info", &format!($($arg)*))
    };
}

#[macro_export]
macro_rules! log_warn {
    ($($arg:tt)*) => {
        write_log("warn", &format!($($arg)*))
    };
}

#[macro_export]
macro_rules! log_error {
    ($($arg:tt)*) => {
        write_log("error", &format!($($arg)*))
    };
}