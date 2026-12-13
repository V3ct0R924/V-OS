use crate::config::Logging;
use std::io::IsTerminal;
use tracing_subscriber::EnvFilter;

/// Inicia los logs. La variable RUST_LOG tiene prioridad sobre el archivo.
pub fn init(config: &Logging) -> anyhow::Result<()> {
    let filter =
        EnvFilter::try_from_default_env().or_else(|_| EnvFilter::try_new(&config.level))?;
    let builder = tracing_subscriber::fmt()
        .with_env_filter(filter)
        .with_ansi(std::io::stderr().is_terminal())
        .with_writer(std::io::stderr);
    let result = if config.json {
        builder.json().try_init()
    } else {
        builder.try_init()
    };
    result.map_err(|e| anyhow::anyhow!("no se pudieron iniciar los logs: {e}"))
}
