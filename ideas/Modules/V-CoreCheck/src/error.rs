use thiserror::Error;

#[derive(Error, Debug)]
pub enum VCoreCheckError {
    #[error("Error de E/S: {0}")]
    Io(#[from] std::io::Error),

    #[error("Error de configuración: {0}")]
    Config(String),

    #[error("Error de verificación: {0}")]
    Verification(String),

    #[error("Permisos insuficientes: se requiere root")]
    PermissionDenied,
}

pub type Result<T> = std::result::Result<T, VCoreCheckError>;