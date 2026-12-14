//! V-CoreCheck: revisa Vector Core y lo actualiza sin tocar el resto del sistema.

use anyhow::{bail, Context, Result};
use clap::{Parser, Subcommand};
use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::thread::sleep;
use std::time::Duration;
use v_common::{dir_config, dir_estado, ejecutar, Conf, Informe, Nivel};

#[derive(Parser)]
#[command(version, about = "Chequeo y actualizacion de Vector Core")]
struct Cli {
    #[command(subcommand)]
    orden: Option<Orden>,
}

#[derive(Subcommand)]
enum Orden {
    /// Revisa programa, configuracion, bibliotecas y servicio (por defecto)
    Check,
    /// Instala un Vector Core nuevo y vuelve atras si no funciona
    Update { nuevo: PathBuf },
    /// Recupera la version anterior
    Restore,
}

struct Nucleo {
    programa: PathBuf,
    servicio: String,
    anterior: PathBuf,
}

/// Comprueba que un ejecutable sea Vector Core y acepte la configuracion actual.
fn probar(programa: &Path) -> Result<String> {
    let ruta = programa.to_str().context("ruta no valida")?;
    let version = ejecutar(ruta, &["--version"])
        .filter(|s| s.exito && s.stdout.starts_with("vector-core "))
        .with_context(|| format!("{ruta} no responde como vector-core"))?;
    let config = dir_config().join("vector-core.toml");
    let mut args = Vec::new();
    if config.exists() {
        args.extend(["-c", config.to_str().context("ruta no valida")?]);
    }
    args.push("status");
    match ejecutar(ruta, &args) {
        Some(s) if s.exito => Ok(version.stdout.trim().to_string()),
        Some(s) => bail!(
            "{ruta} fallo con la configuracion actual: {}",
            s.stderr.trim()
        ),
        None => bail!("no se pudo ejecutar {ruta}"),
    }
}

fn systemctl(argumentos: &[&str]) -> String {
    ejecutar("systemctl", argumentos).map_or_else(String::new, |s| s.stdout.trim().to_string())
}

fn revisar(n: &Nucleo, informe: &mut Informe) {
    match probar(&n.programa) {
        Ok(version) => informe.ok(format!("{version} funciona con su configuracion")),
        Err(e) => informe.error(format!("{e:#}")),
    }
    if let Some(s) = n.programa.to_str().and_then(|p| ejecutar("ldd", &[p])) {
        let faltan: Vec<String> = s
            .stdout
            .lines()
            .filter(|l| l.contains("not found"))
            .map(|l| l.trim().to_string())
            .collect();
        if faltan.is_empty() {
            informe.ok("Todas las bibliotecas que usa estan instaladas");
        } else {
            informe.agregar(Nivel::Error, "Faltan bibliotecas", faltan);
        }
    }
    let habilitado = systemctl(&["is-enabled", &n.servicio]);
    if habilitado.is_empty() {
        informe.info("No se pudo consultar el servicio");
        return;
    }
    if habilitado != "enabled" {
        informe.aviso(format!("{} no arranca solo ({habilitado})", n.servicio));
    }
    match systemctl(&["is-active", &n.servicio]).as_str() {
        "active" => informe.ok(format!("{} esta activo", n.servicio)),
        estado => informe.error(format!("{} no esta activo ({estado})", n.servicio)),
    }
    let reinicios = systemctl(&["show", &n.servicio, "-p", "NRestarts", "--value"]);
    if reinicios.parse::<u32>().is_ok_and(|r| r > 3) {
        informe.aviso(format!("El servicio se reinicio {reinicios} veces"));
    }
}

/// Reemplaza el programa de una sola vez: nunca queda a medio copiar.
fn colocar(origen: &Path, destino: &Path) -> Result<()> {
    let temporal = destino.with_extension("nuevo");
    fs::copy(origen, &temporal)
        .with_context(|| format!("no se pudo copiar a {} (usa sudo)", temporal.display()))?;
    fs::set_permissions(&temporal, fs::Permissions::from_mode(0o755))?;
    fs::rename(&temporal, destino)?;
    Ok(())
}

fn reiniciar(n: &Nucleo) -> bool {
    // Sin el servicio habilitado (o sin systemd) no hay nada que reiniciar.
    if systemctl(&["is-enabled", &n.servicio]) != "enabled" {
        return true;
    }
    let reiniciado = ejecutar("systemctl", &["restart", &n.servicio]).is_some_and(|s| s.exito);
    sleep(Duration::from_secs(3));
    reiniciado && systemctl(&["is-active", &n.servicio]) == "active"
}

fn actualizar(n: &Nucleo, nuevo: &Path) -> Result<()> {
    // Una ruta relativa sin "./" se buscaria en el PATH y probaria otro programa.
    let nuevo =
        fs::canonicalize(nuevo).with_context(|| format!("no existe {}", nuevo.display()))?;
    let version = probar(&nuevo)?;
    if let Some(dir) = n.anterior.parent() {
        fs::create_dir_all(dir).context("no se pudo crear el respaldo (usa sudo)")?;
    }
    fs::copy(&n.programa, &n.anterior).context("no se pudo respaldar la version actual")?;
    colocar(&nuevo, &n.programa)?;
    if !reiniciar(n) {
        colocar(&n.anterior, &n.programa)?;
        reiniciar(n);
        bail!("el servicio no arranco con la version nueva: se restauro la anterior");
    }
    println!("Instalado {version}. Para volver atras: sudo v-corecheck restore");
    println!("Como cambiaste el programa a proposito: sudo v-guard init");
    Ok(())
}

fn main() -> Result<ExitCode> {
    let conf = Conf::cargar("corecheck.conf")?;
    let n = Nucleo {
        programa: conf.texto("V_CORE_PROGRAMA", "/usr/bin/vector-core").into(),
        servicio: conf.texto("V_CORE_SERVICIO", "vector-core.service").into(),
        anterior: dir_estado().join("v-corecheck/vector-core.anterior"),
    };
    match Cli::parse().orden.unwrap_or(Orden::Check) {
        Orden::Check => {
            let mut informe = Informe::nuevo("v-corecheck");
            revisar(&n, &mut informe);
            Ok(informe.publicar(conf.numero("V_CORE_MAX_INFORMES", 30) as usize))
        }
        Orden::Update { nuevo } => {
            actualizar(&n, &nuevo)?;
            Ok(ExitCode::SUCCESS)
        }
        Orden::Restore => {
            if !n.anterior.exists() {
                bail!("no hay una version anterior guardada");
            }
            probar(&n.anterior)?;
            colocar(&n.anterior, &n.programa)?;
            if !reiniciar(&n) {
                bail!("se restauro el programa pero el servicio no arranca");
            }
            println!("Version anterior restaurada");
            Ok(ExitCode::SUCCESS)
        }
    }
}
