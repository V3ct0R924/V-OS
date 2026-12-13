use thiserror::Error;

#[derive(Error, Debug)]
pub enum CoreError {
    #[error("no se pudo leer {path}: {source}")]
    Read {
        path: String,
        source: std::io::Error,
    },
    #[error("configuracion invalida: {0}")]
    Config(String),
    #[error("el componente '{0}' ya esta registrado")]
    Duplicate(String),
    #[error("el componente '{0}' no respondio a tiempo")]
    Timeout(String),
}
