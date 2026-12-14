use std::fs;
use std::io::{BufWriter, Write};
use std::path::Path;
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};
use lazy_static::lazy_static;
use anyhow::Result;

lazy_static! {
    static ref LOG_FILE: Mutex<Option<String>> = Mutex::new(None);
    static ref LOG_WRITER: Mutex<Option<BufWriter<fs::File>>> = Mutex::new(None);
}

pub fn init_logging() -> Result<()> {
    let log_file = "/var/log/v-guard/v-guard.log";
    if let Some(parent) = Path::new(log_file).parent() {
        fs::create_dir_all(parent).ok();
    }
    let file = fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(log_file)?;
    *LOG_FILE.lock().unwrap() = Some(log_file.to_string());
    *LOG_WRITER.lock().unwrap() = Some(BufWriter::new(file));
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

    // También enviar a syslog si está disponible
    #[cfg(target_os = "linux")]
    {
        use syslog::{Facility, Formatter3164, Logger, LoggerBackend};
        if let Ok(logger) = Logger::new(Formatter3164 {
            facility: Facility::USER,
            hostname: None,
            process: "v-guard".into(),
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