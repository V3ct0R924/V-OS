//! V-Guard: avisa si cambian archivos criticos. No bloquea nada.

use anyhow::{bail, Result};
use clap::{Parser, Subcommand};
use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use v_common::{dir_estado, ejecutar, escribir_estado, sha256_archivo, Conf, Informe, Nivel};

const VIGILADOS: &str = "/usr/bin/vector-core /usr/bin/v-guard /usr/bin/v-validator \
/usr/bin/v-diagnostics /usr/bin/v-corecheck /usr/bin/vos-nvidia /usr/bin/vos-salud \
/usr/bin/vos-avisos /usr/bin/vos-diagnostico /usr/bin/vos-estilo /etc/v-os /etc/fstab \
/etc/hosts /etc/sudoers /etc/sudoers.d /etc/pam.d /etc/ssh/sshd_config \
/etc/apt/sources.list /etc/apt/sources.list.d /etc/apt/apt.conf.d";

#[derive(Parser)]
#[command(version, about = "Integridad de archivos criticos de V-OS")]
struct Cli {
    #[command(subcommand)]
    orden: Option<Orden>,
}

#[derive(Subcommand)]
enum Orden {
    /// Compara contra la referencia guardada (por defecto)
    Check {
        /// Ademas revisa los archivos de todos los paquetes (semanal)
        #[arg(long)]
        profundo: bool,
    },
    /// Toma el estado actual como referencia (despues de un cambio tuyo)
    Init,
}

type Manifiesto = BTreeMap<PathBuf, String>;

/// Los directorios se recorren; asi tambien se detectan archivos nuevos.
fn recorrer(ruta: &Path, manifiesto: &mut Manifiesto) -> Result<()> {
    let Ok(meta) = fs::symlink_metadata(ruta) else {
        return Ok(());
    };
    if meta.is_dir() {
        for entrada in fs::read_dir(ruta)? {
            recorrer(&entrada?.path(), manifiesto)?;
        }
    } else if meta.is_file() {
        manifiesto.insert(ruta.to_path_buf(), sha256_archivo(ruta)?);
    } else if meta.is_symlink() {
        let destino = fs::read_link(ruta)?;
        manifiesto.insert(ruta.to_path_buf(), format!("enlace:{}", destino.display()));
    }
    Ok(())
}

fn actual(vigilados: &[String]) -> Result<Manifiesto> {
    let mut m = Manifiesto::new();
    for ruta in vigilados {
        recorrer(Path::new(ruta), &mut m)?;
    }
    Ok(m)
}

fn escribir(ruta: &Path, m: &Manifiesto) -> Result<()> {
    let texto: String = m
        .iter()
        .map(|(p, h)| format!("{h}\t{}\n", p.display()))
        .collect();
    if let Some(dir) = ruta.parent() {
        fs::create_dir_all(dir)?;
    }
    fs::write(ruta, texto)?;
    Ok(())
}

fn leer(texto: &str) -> Manifiesto {
    texto
        .lines()
        .filter_map(|l| l.split_once('\t'))
        .map(|(h, p)| (PathBuf::from(p), h.to_string()))
        .collect()
}

#[derive(Debug, PartialEq)]
enum Cambio {
    Borrado,
    Modificado,
    Nuevo,
}

fn comparar(antes: &Manifiesto, ahora: &Manifiesto) -> Vec<(Cambio, PathBuf)> {
    let mut cambios = Vec::new();
    for (ruta, hash) in antes {
        match ahora.get(ruta) {
            None => cambios.push((Cambio::Borrado, ruta.clone())),
            Some(h) if h != hash => cambios.push((Cambio::Modificado, ruta.clone())),
            Some(_) => {}
        }
    }
    for ruta in ahora.keys().filter(|r| !antes.contains_key(*r)) {
        cambios.push((Cambio::Nuevo, ruta.clone()));
    }
    cambios
}

struct Dpkg {
    /// Archivos de programas alterados o ausentes.
    programas: Vec<String>,
    /// Configuraciones personalizadas.
    configuraciones: usize,
    /// Toda ruta que ya no coincide con su paquete.
    alteradas: BTreeSet<PathBuf>,
}

/// Lee `dpkg --verify`.
fn leer_dpkg(salida: &str, ignorar: &[String]) -> Dpkg {
    let mut d = Dpkg {
        programas: Vec::new(),
        configuraciones: 0,
        alteradas: BTreeSet::new(),
    };
    for linea in salida.lines() {
        let falta = linea.starts_with("missing");
        if !falta && linea.chars().nth(2) != Some('5') {
            continue;
        }
        let Some(inicio) = linea.find(" /") else {
            continue;
        };
        let ruta = &linea[inicio + 1..];
        // Manuales y traducciones ausentes suelen ser recortes intencionales.
        let documentacion = ["doc", "man", "locale", "info"]
            .iter()
            .any(|c| ruta.starts_with(&format!("/usr/share/{c}/")));
        if falta && documentacion {
            continue;
        }
        d.alteradas.insert(ruta.into());
        if ignorar.iter().any(|i| ruta.contains(i.as_str())) {
            continue;
        }
        if linea[..inicio].split_whitespace().any(|p| p == "c") {
            d.configuraciones += 1;
        } else if falta {
            d.programas.push(format!("falta:      {ruta}"));
        } else {
            d.programas.push(format!("modificado: {ruta}"));
        }
    }
    d
}

/// Un archivo nuevo o cambiado que coincide con el original de su paquete
/// viene de una actualizacion, no de una alteracion.
fn de_paquete(ruta: &Path, completo: Option<&Dpkg>) -> bool {
    let Some(salida) = ruta.to_str().and_then(|r| ejecutar("dpkg", &["-S", r])) else {
        return false;
    };
    let Some(paquete) = dueno(&salida.stdout).filter(|_| salida.exito) else {
        return false;
    };
    match completo {
        Some(d) => !d.alteradas.contains(ruta),
        // Sin la revision completa, se verifica solo el paquete duenio.
        None => ejecutar("dpkg", &["--verify", paquete])
            .is_some_and(|s| !leer_dpkg(&s.stdout, &[]).alteradas.contains(ruta)),
    }
}

/// Primer paquete de una linea de `dpkg -S` ("paq[:arq][, otro]: /ruta").
fn dueno(salida: &str) -> Option<&str> {
    salida.lines().next()?.split(": ").next()?.split(',').next()
}

fn verificar_paquetes(conf: &Conf, informe: &mut Informe) -> Option<Dpkg> {
    if !informe.profundo || conf.texto("V_GUARD_PAQUETES", "si") != "si" {
        return None;
    }
    let Some(salida) = ejecutar("dpkg", &["--verify"]) else {
        informe.aviso("No se pudo ejecutar dpkg --verify");
        return None;
    };
    let dpkg = leer_dpkg(
        &salida.stdout,
        &conf.lista("V_GUARD_IGNORAR", "install-debian"),
    );
    if dpkg.programas.is_empty() {
        informe.ok("Los programas instalados por paquetes coinciden con sus originales");
    } else {
        informe.agregar(
            Nivel::Error,
            format!("{} archivos de paquetes alterados", dpkg.programas.len()),
            dpkg.programas.clone(),
        );
    }
    if dpkg.configuraciones > 0 {
        informe.info(format!(
            "{} configuraciones de paquetes personalizadas (normal)",
            dpkg.configuraciones
        ));
    }
    Some(dpkg)
}

fn revisar(conf: &Conf, referencia: &Path, informe: &mut Informe) -> Result<()> {
    let ahora = actual(&conf.lista("V_GUARD_ARCHIVOS", VIGILADOS))?;
    let dpkg = verificar_paquetes(conf, informe);
    if !referencia.exists() {
        escribir(referencia, &ahora)?;
        informe.info(format!(
            "Primera vez: {} archivos guardados como referencia (se asume que hoy estan bien)",
            ahora.len()
        ));
        return Ok(());
    }
    let firma = referencia.with_extension("sha256.asc");
    if firma.exists() {
        let args = [
            "--verify",
            firma.to_str().unwrap_or_default(),
            referencia.to_str().unwrap_or_default(),
        ];
        if ejecutar("gpg", &args).is_some_and(|s| s.exito) {
            informe.ok("La firma de la referencia es valida");
        } else {
            informe.error("La firma de la referencia NO es valida");
        }
    }
    let mut propios = Vec::new();
    let mut paquetes = Vec::new();
    for (tipo, ruta) in comparar(&leer(&fs::read_to_string(referencia)?), &ahora) {
        let linea = format!("{tipo:?}: {}", ruta.display());
        let actualizado = tipo != Cambio::Borrado && de_paquete(&ruta, dpkg.as_ref());
        if actualizado {
            paquetes.push(linea);
        } else {
            propios.push(linea);
        }
    }
    if !paquetes.is_empty() {
        informe.agregar(
            Nivel::Info,
            format!("{} cambios que vienen de paquetes", paquetes.len()),
            paquetes,
        );
    }
    if propios.is_empty() {
        informe.ok(format!("{} archivos vigilados revisados", ahora.len()));
    } else {
        informe.agregar(
            Nivel::Error,
            format!(
                "{} cambios en archivos vigilados (si fuiste vos: sudo v-guard init)",
                propios.len()
            ),
            propios,
        );
    }
    Ok(())
}

fn main() -> Result<ExitCode> {
    let orden = Cli::parse()
        .orden
        .unwrap_or(Orden::Check { profundo: false });
    let conf = Conf::cargar("guard.conf")?;
    let referencia = dir_estado().join("v-guard/referencia.sha256");
    match orden {
        Orden::Init => {
            let m = actual(&conf.lista("V_GUARD_ARCHIVOS", VIGILADOS))?;
            if m.is_empty() {
                bail!("no hay ningun archivo para vigilar");
            }
            escribir(&referencia, &m)?;
            // Una firma anterior ya no corresponde a la referencia nueva.
            let _ = fs::remove_file(referencia.with_extension("sha256.asc"));
            // Los avisos anteriores ya no corresponden.
            for nombre in ["v-guard", "v-guard-semanal"] {
                escribir_estado(&dir_estado(), nombre, "0 0\n")?;
            }
            println!(
                "Referencia guardada: {} archivos en {}",
                m.len(),
                referencia.display()
            );
            Ok(ExitCode::SUCCESS)
        }
        Orden::Check { profundo } => {
            let mut informe = Informe::nuevo("v-guard");
            informe.profundo = profundo;
            revisar(&conf, &referencia, &mut informe)?;
            Ok(informe.publicar(conf.numero("V_GUARD_MAX_INFORMES", 30) as usize))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn detecta_modificado_borrado_y_nuevo() {
        let antes = leer("1\t/a\n2\t/b\n");
        let ahora = leer("9\t/a\n3\t/c\n");
        assert_eq!(comparar(&antes, &ahora).len(), 3);
        assert!(comparar(&antes, &antes).is_empty());
    }

    #[test]
    fn duenio_de_un_archivo() {
        assert_eq!(dueno("libc6:amd64: /x\n"), Some("libc6:amd64"));
        assert_eq!(dueno("a, b: /x\n"), Some("a"));
        assert_eq!(dueno(""), None);
    }

    #[test]
    fn lee_dpkg_verify() {
        let salida = "??5??????   /usr/bin/ls\n??5?????? c /etc/x\nmissing     /usr/lib/y\n\
??5??????   /usr/share/applications/calamares-install-debian.desktop\n\
missing     /usr/share/doc/x/README\n";
        let d = leer_dpkg(salida, &["install-debian".into()]);
        assert_eq!(d.programas.len(), 2);
        assert_eq!(d.configuraciones, 1);
        assert_eq!(d.alteradas.len(), 4);
    }
}
