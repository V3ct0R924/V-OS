//! V-Validator: revisa la configuracion y anota que cambia en cada actualizacion.

use anyhow::{Context, Result};
use clap::{Parser, Subcommand};
use std::collections::BTreeMap;
use std::fs;
use std::io::Write;
use std::path::Path;
use std::process::ExitCode;
use v_common::{dir_estado, ejecutar, es_root, Conf, Informe, Nivel};

#[derive(Parser)]
#[command(version, about = "Validacion de configuraciones de V-OS")]
struct Cli {
    #[command(subcommand)]
    orden: Option<Orden>,
}

#[derive(Subcommand)]
enum Orden {
    /// Revisa la configuracion actual (por defecto)
    Check {
        /// Ademas revisa dependencias, sudo, SSH, Flatpak y video (semanal)
        #[arg(long)]
        profundo: bool,
    },
    /// Guarda la lista de paquetes antes de actualizar (apt lo hace solo)
    Pre {
        #[arg(long)]
        silencioso: bool,
    },
    /// Compara con lo guardado por `pre` (apt lo hace solo)
    Post {
        #[arg(long)]
        silencioso: bool,
    },
}

type Paquetes = BTreeMap<String, String>;

fn leer_paquetes(texto: &str) -> Paquetes {
    texto
        .lines()
        .filter_map(|l| {
            let mut c = l.split('\t');
            let (nombre, version, estado) = (c.next()?, c.next()?, c.next()?);
            estado
                .starts_with("ii")
                .then(|| (nombre.to_string(), version.to_string()))
        })
        .collect()
}

fn instalados() -> Result<String> {
    let formato = "-f=${binary:Package}\t${Version}\t${db:Status-Abbrev}\n";
    let salida = ejecutar("dpkg-query", &["-W", formato]).context("falta dpkg-query")?;
    Ok(salida.stdout)
}

fn diferencias(antes: &Paquetes, ahora: &Paquetes) -> Vec<String> {
    let mut d = Vec::new();
    for (nombre, version) in ahora {
        match antes.get(nombre) {
            None => d.push(format!("instalado:   {nombre} {version}")),
            Some(v) if v != version => d.push(format!("actualizado: {nombre} {v} -> {version}")),
            Some(_) => {}
        }
    }
    for nombre in antes.keys().filter(|n| !ahora.contains_key(*n)) {
        d.push(format!("quitado:     {nombre}"));
    }
    d
}

/// Cuenta repositorios activos en formato clasico (.list) o deb822 (.sources).
fn contar_repos(texto: &str, deb822: bool) -> usize {
    if !deb822 {
        return texto
            .lines()
            .filter(|l| l.trim_start().starts_with("deb "))
            .count();
    }
    texto
        .split("\n\n")
        .filter(|bloque| {
            let lineas: Vec<String> = bloque
                .lines()
                .filter(|l| !l.starts_with('#'))
                .map(str::to_lowercase)
                .collect();
            lineas.iter().any(|l| l.starts_with("types:"))
                && !lineas
                    .iter()
                    .any(|l| l.starts_with("enabled:") && l.ends_with("no"))
        })
        .count()
}

fn repositorios() -> usize {
    let mut rutas = vec![Path::new("/etc/apt/sources.list").to_path_buf()];
    if let Ok(dir) = fs::read_dir("/etc/apt/sources.list.d") {
        rutas.extend(dir.filter_map(|e| e.ok().map(|e| e.path())));
    }
    rutas
        .iter()
        .filter_map(|r| {
            let deb822 = r.extension().is_some_and(|e| e == "sources");
            let valido = deb822 || r.extension().is_some_and(|e| e == "list");
            let texto = valido.then(|| fs::read_to_string(r).ok()).flatten()?;
            Some(contar_repos(&texto, deb822))
        })
        .sum()
}

fn primeras(texto: &str, n: usize) -> Vec<String> {
    texto
        .lines()
        .filter(|l| !l.trim().is_empty())
        .take(n)
        .map(str::to_string)
        .collect()
}

/// Valida un archivo con la herramienta propia del programa que lo usa.
fn validar(informe: &mut Informe, nombre: &str, programa: &str, argumentos: &[&str]) {
    match ejecutar(programa, argumentos) {
        Some(s) if s.exito => informe.ok(format!("{nombre}: correcto")),
        Some(s) => {
            let detalle = primeras(&format!("{}{}", s.stdout, s.stderr), 6);
            informe.agregar(Nivel::Error, format!("{nombre}: con errores"), detalle);
        }
        None => informe.info(format!("{nombre}: no se revisa (falta {programa})")),
    }
}

fn revisar(informe: &mut Informe) {
    let repos = repositorios();
    if repos == 0 {
        informe.error("No hay repositorios APT activos: el sistema no puede actualizarse");
    } else {
        informe.ok(format!("{repos} repositorios APT activos"));
    }
    match ejecutar("dpkg", &["--audit"]) {
        Some(s) if s.stdout.trim().is_empty() => informe.ok("No hay paquetes a medio instalar"),
        Some(s) => informe.agregar(
            Nivel::Error,
            "Hay paquetes a medio instalar (sudo dpkg --configure -a)",
            primeras(&s.stdout, 8),
        ),
        None => informe.info("No se pudo revisar dpkg"),
    }

    validar(informe, "/etc/fstab", "findmnt", &["--verify"]);
    let hosts = fs::read_to_string("/etc/hosts").unwrap_or_default();
    if !hosts.contains("localhost") {
        informe.error("/etc/hosts no define localhost");
    }
    if !informe.profundo {
        return;
    }

    validar(
        informe,
        "El arbol de dependencias",
        "apt-get",
        &["check", "-qq", "-o", "Debug::NoLocking=1"],
    );
    if es_root() {
        validar(informe, "La configuracion de sudo", "visudo", &["-c", "-q"]);
        if Path::new("/usr/sbin/sshd").exists() && Path::new("/run/sshd").exists() {
            validar(
                informe,
                "La configuracion de SSH",
                "/usr/sbin/sshd",
                &["-t"],
            );
        }
    } else {
        informe.info("Sin root no se revisan sudo ni SSH");
    }

    if let Some(s) = ejecutar("flatpak", &["remotes", "--columns=name"]) {
        if s.stdout.lines().any(|l| l.trim() == "flathub") {
            informe.ok("Flathub esta configurado");
        } else {
            informe.aviso("Flathub no esta configurado en Flatpak");
        }
    }

    if let Some(s) = ejecutar("lspci", &[]) {
        let nvidia = s
            .stdout
            .lines()
            .any(|l| (l.contains("VGA") || l.contains("3D controller")) && l.contains("NVIDIA"));
        let modulos = fs::read_to_string("/proc/modules").unwrap_or_default();
        if nvidia && !modulos.lines().any(|l| l.starts_with("nvidia ")) {
            informe.aviso("Placa NVIDIA sin el controlador oficial (sudo vos-nvidia)");
        }
    }
}

fn anotar(silencioso: bool, cambios: &[String]) -> Result<()> {
    if !cambios.is_empty() {
        let fecha = ejecutar("date", &["+%F %R"]).map_or_else(String::new, |s| s.stdout);
        let mut registro = fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(dir_estado().join("v-validator/cambios.log"))?;
        writeln!(registro, "== {} ==", fecha.trim())?;
        for c in cambios {
            writeln!(registro, "{c}")?;
        }
    }
    if !silencioso {
        println!("{} cambios de paquetes", cambios.len());
        for c in cambios {
            println!("  {c}");
        }
    }
    Ok(())
}

fn main() -> Result<ExitCode> {
    let dir = dir_estado().join("v-validator");
    let antes = dir.join("antes.tsv");
    match Cli::parse()
        .orden
        .unwrap_or(Orden::Check { profundo: false })
    {
        Orden::Check { profundo } => {
            let conf = Conf::cargar("validator.conf")?;
            let mut informe = Informe::nuevo("v-validator");
            informe.profundo = profundo;
            revisar(&mut informe);
            Ok(informe.publicar(conf.numero("V_VALIDATOR_MAX_INFORMES", 30) as usize))
        }
        Orden::Pre { silencioso } => {
            fs::create_dir_all(&dir).context("no se pudo crear el estado (usa sudo)")?;
            let lista = instalados()?;
            fs::write(&antes, &lista)?;
            if !silencioso {
                println!("{} paquetes anotados", leer_paquetes(&lista).len());
            }
            Ok(ExitCode::SUCCESS)
        }
        Orden::Post { silencioso } => {
            // Algunas actualizaciones llaman dos veces: la segunda no tiene nada que comparar.
            if silencioso && !antes.exists() {
                return Ok(ExitCode::SUCCESS);
            }
            let viejo = fs::read_to_string(&antes)
                .context("no hay nada guardado; primero `v-validator pre`")?;
            let cambios = diferencias(&leer_paquetes(&viejo), &leer_paquetes(&instalados()?));
            anotar(silencioso, &cambios)?;
            fs::remove_file(&antes)?;
            Ok(ExitCode::SUCCESS)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn compara_paquetes() {
        let antes = leer_paquetes("a\t1\tii \nb\t1\tii \nc\t1\trc \n");
        let ahora = leer_paquetes("a\t2\tii \nd\t1\tii \n");
        assert_eq!(diferencias(&antes, &ahora).len(), 3);
    }

    #[test]
    fn cuenta_repositorios_en_ambos_formatos() {
        assert_eq!(
            contar_repos("# deb x\ndeb http://a trixie main\n", false),
            1
        );
        let deb822 = "Types: deb\nURIs: a\n\nTypes: deb\nEnabled: no\n\n# nada\n";
        assert_eq!(contar_repos(deb822, true), 1);
    }
}
