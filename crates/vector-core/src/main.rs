use anyhow::Context;
use clap::{Parser, Subcommand};
use std::path::PathBuf;
use std::time::Duration;
use vector_core::config::Config;
use vector_core::event::EventBus;
use vector_core::lifecycle::Manager;
use vector_core::monitor::{self, MonitorComponent};
use vector_core::{checksum, logging};

/// Programa base de V-OS
#[derive(Parser)]
#[command(version)]
struct Cli {
    /// Archivo de configuracion (sin esto se usan los valores por defecto)
    #[arg(short, long, global = true)]
    config: Option<PathBuf>,
    #[command(subcommand)]
    command: Command,
}

#[derive(Subcommand)]
enum Command {
    /// Muestra CPU, memoria y disco
    Status {
        /// Salida en formato Prometheus
        #[arg(long)]
        prometheus: bool,
    },
    /// Vigila el sistema hasta que se presione Ctrl-C
    Run,
    /// Calcula el SHA-256 de un archivo
    Checksum { file: PathBuf },
}

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    let cli = Cli::parse();
    let config = match &cli.config {
        Some(path) => Config::load(path)?,
        None => Config::default(),
    };
    logging::init(&config.logging)?;

    match cli.command {
        Command::Status { prometheus } => {
            let s = monitor::snapshot(&config.monitor.disk_path).await;
            if prometheus {
                print!("{}", s.metrics().render());
            } else {
                print!("{}", s.report(config.thresholds));
            }
        }
        Command::Run => {
            let bus = EventBus::new(64);
            let mut events = bus.subscribe();
            let logger = tokio::spawn(async move {
                while let Ok(event) = events.recv().await {
                    tracing::info!(?event, "evento");
                }
            });
            let mut manager = Manager::new(bus, Duration::from_secs(10));
            manager.register(Box::new(MonitorComponent::new(config)))?;
            manager.start_all().await?;
            tokio::signal::ctrl_c().await?;
            manager.stop_all().await;
            // Al soltar el manager se cierra el bus y se terminan de escribir los eventos.
            drop(manager);
            logger.await?;
        }
        Command::Checksum { file } => {
            let reader = std::fs::File::open(&file)
                .with_context(|| format!("no se pudo abrir {}", file.display()))?;
            println!("{}", checksum::sha256(reader)?);
        }
    }
    Ok(())
}
