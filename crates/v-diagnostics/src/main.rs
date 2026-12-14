//! V-Diagnostics: chequeo de salud con causas probables.

use anyhow::Result;
use clap::{Parser, ValueEnum};
use std::fs;
use std::process::ExitCode;
use v_common::{ejecutar, es_root, Conf, Informe, Nivel};

mod causas;

#[derive(Parser)]
#[command(version, about = "Chequeo de salud de V-OS")]
struct Cli {
    /// Que revisar
    #[arg(value_enum, default_value_t = Parte::Todo)]
    parte: Parte,
}

#[derive(Clone, Copy, PartialEq, ValueEnum)]
enum Parte {
    #[value(alias = "check")]
    Todo,
    Servicios,
    Registros,
    Recursos,
    Hardware,
}

fn servicios(informe: &mut Informe) {
    let Some(s) = ejecutar("systemctl", &["--failed", "--no-legend", "--plain"]) else {
        informe.info("systemd no esta disponible");
        return;
    };
    if !s.exito {
        informe.info("No se pudo consultar systemd");
        return;
    }
    let fallidos: Vec<String> = s
        .stdout
        .lines()
        .filter_map(|l| l.split_whitespace().next())
        .map(str::to_string)
        .collect();
    if fallidos.is_empty() {
        informe.ok("Todos los servicios arrancaron bien");
    } else {
        informe.agregar(
            Nivel::Error,
            format!(
                "{} servicios fallaron (detalle: journalctl -u NOMBRE -b)",
                fallidos.len()
            ),
            fallidos,
        );
    }
}

fn registro(argumentos: &[&str]) -> Option<String> {
    let mut todos = vec!["-q", "--no-pager", "-o", "cat"];
    todos.extend_from_slice(argumentos);
    ejecutar("journalctl", &todos)
        .filter(|s| s.exito)
        .map(|s| s.stdout)
}

fn registros(informe: &mut Informe) {
    if !es_root() {
        informe.info("Sin root solo se ve parte del registro");
    }
    let Some(actual) = registro(&["-b", "-p", "warning"]) else {
        informe.info("No se pudo leer el registro del sistema");
        return;
    };
    let mut encontradas = 0;
    for (arranque, texto) in [
        ("", actual),
        (
            " (arranque anterior)",
            registro(&["-b", "-1", "-p", "warning"]).unwrap_or_default(),
        ),
    ] {
        for c in causas::buscar(&texto) {
            encontradas += 1;
            informe.agregar(
                c.regla.nivel,
                format!("{}{arranque}, {} veces", c.regla.causa, c.veces),
                vec![
                    format!("Que hacer: {}", c.regla.consejo),
                    format!("Ejemplo: {}", c.ejemplo),
                ],
            );
        }
    }
    if encontradas == 0 {
        informe.ok("No hay fallos conocidos en el registro");
    }
    let errores = registro(&["-b", "-p", "err"]).unwrap_or_default();
    let lineas: Vec<&str> = errores.lines().collect();
    if !lineas.is_empty() {
        let desde = lineas.len().saturating_sub(8);
        informe.agregar(
            Nivel::Info,
            format!(
                "{} mensajes de error en este arranque (algunos son normales); los ultimos:",
                lineas.len()
            ),
            lineas[desde..].iter().map(|l| recortar(l)).collect(),
        );
    }
}

fn recortar(linea: &str) -> String {
    linea.chars().take(140).collect()
}

/// Particiones de `df -P` que superan el umbral: (montaje, porcentaje).
fn llenas(df: &str, umbral: u64) -> Vec<(String, u64)> {
    df.lines()
        .skip(1)
        .filter_map(|l| {
            let c: Vec<&str> = l.split_whitespace().collect();
            let pct: u64 = c.get(4)?.strip_suffix('%')?.parse().ok()?;
            (pct >= umbral).then(|| (c[5..].join(" "), pct))
        })
        .collect()
}

/// Porcentaje de memoria en uso segun /proc/meminfo.
fn memoria(meminfo: &str) -> Option<u64> {
    let valor = |clave: &str| -> Option<u64> {
        let linea = meminfo.lines().find(|l| l.starts_with(clave))?;
        linea.split_whitespace().nth(1)?.parse().ok()
    };
    let total = valor("MemTotal:")?;
    let libre = valor("MemAvailable:")?;
    (total > 0).then(|| total.saturating_sub(libre) * 100 / total)
}

fn temperatura_maxima() -> Option<i64> {
    let mut maxima = None;
    for equipo in fs::read_dir("/sys/class/hwmon").ok()?.flatten() {
        let Ok(sensores) = fs::read_dir(equipo.path()) else {
            continue;
        };
        for s in sensores.flatten() {
            let nombre = s.file_name().to_string_lossy().into_owned();
            if nombre.starts_with("temp") && nombre.ends_with("_input") {
                let grados = fs::read_to_string(s.path())
                    .ok()
                    .and_then(|t| t.trim().parse::<i64>().ok())
                    .map(|m| m / 1000)
                    // Algunos sensores sin conectar informan valores absurdos.
                    .filter(|g| (0..=125).contains(g));
                maxima = maxima.max(grados);
            }
        }
    }
    maxima
}

fn recursos(informe: &mut Informe, conf: &Conf) {
    let umbral_disco = conf.numero("V_DIAGNOSTICS_DISCO", 90);
    // Las imagenes de solo lectura (pendrive live, DVD) siempre estan al 100%.
    let excluir: Vec<&str> = [
        "tmpfs", "devtmpfs", "squashfs", "overlay", "iso9660", "udf", "efivarfs",
    ]
    .iter()
    .flat_map(|tipo| ["-x", *tipo])
    .collect();
    for (bandera, que) in [("-P", "espacio"), ("-Pi", "inodos")] {
        let mut args = vec![bandera];
        args.extend_from_slice(&excluir);
        let Some(s) = ejecutar("df", &args) else {
            continue;
        };
        let llenas = llenas(&s.stdout, umbral_disco);
        for (montaje, pct) in &llenas {
            informe.error(format!("Disco sin {que}: {montaje} al {pct}%"));
        }
        if llenas.is_empty() {
            informe.ok(format!("Disco con {que} suficiente"));
        }
    }
    let umbral_memoria = conf.numero("V_DIAGNOSTICS_MEMORIA", 90);
    if let Some(pct) = fs::read_to_string("/proc/meminfo")
        .ok()
        .and_then(|t| memoria(&t))
    {
        if pct >= umbral_memoria {
            informe.aviso(format!("Memoria casi llena: {pct}% en uso"));
        } else {
            informe.ok(format!("Memoria: {pct}% en uso"));
        }
    }
    match temperatura_maxima() {
        Some(t) if t >= 90 => informe.aviso(format!("Temperatura alta: {t} C")),
        Some(t) => informe.ok(format!("Temperatura maxima: {t} C")),
        None => informe.info("No hay sensores de temperatura"),
    }
}

/// De `lspci -k`: cada placa de video con su controlador, si tiene.
fn placas(lspci: &str) -> Vec<(String, Option<String>)> {
    let mut lista: Vec<(String, Option<String>)> = Vec::new();
    let mut dentro = false;
    for linea in lspci.lines() {
        if !linea.starts_with(char::is_whitespace) {
            dentro = ["VGA compatible", "3D controller", "Display controller"]
                .iter()
                .any(|t| linea.contains(t));
            if dentro {
                let nombre = linea.split_once(": ").map_or(linea, |(_, n)| n);
                lista.push((nombre.to_string(), None));
            }
        } else if dentro {
            if let Some(d) = linea.trim().strip_prefix("Kernel driver in use: ") {
                if let Some(ultima) = lista.last_mut() {
                    ultima.1 = Some(d.to_string());
                }
            }
        }
    }
    lista
}

fn hardware(informe: &mut Informe) {
    let Some(s) = ejecutar("lspci", &["-k"]) else {
        informe.info("Falta lspci: no se revisa la placa de video");
        return;
    };
    for (nombre, driver) in placas(&s.stdout) {
        match driver {
            Some(d) => informe.ok(format!("Video: {nombre} (controlador {d})")),
            None => informe.aviso(format!("Video sin controlador: {nombre}")),
        }
    }
}

fn main() -> Result<ExitCode> {
    let parte = Cli::parse().parte;
    let conf = Conf::cargar("diagnostics.conf")?;
    let mut informe = Informe::nuevo("v-diagnostics");
    let toca = |p: Parte| parte == Parte::Todo || parte == p;
    if toca(Parte::Servicios) {
        servicios(&mut informe);
    }
    if toca(Parte::Registros) {
        registros(&mut informe);
    }
    if toca(Parte::Recursos) {
        recursos(&mut informe, &conf);
    }
    if toca(Parte::Hardware) {
        hardware(&mut informe);
    }
    Ok(informe.publicar(conf.numero("V_DIAGNOSTICS_MAX_INFORMES", 30) as usize))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn discos_y_memoria() {
        let df = "Filesystem 1024-blocks Used Available Capacity Mounted on\n\
/dev/a 100 95 5 95% /\n/dev/b 100 10 90 10% /home\n/dev/c - - - - /x\n";
        assert_eq!(llenas(df, 90), [("/".to_string(), 95)]);
        let mem = "MemTotal: 1000 kB\nMemFree: 1 kB\nMemAvailable: 250 kB\n";
        assert_eq!(memoria(mem), Some(75));
    }

    #[test]
    fn placas_con_y_sin_controlador() {
        let lspci = "00:02.0 VGA compatible controller: Intel X\n\tKernel driver in use: i915\n\
00:03.0 Audio device: Y\n\tKernel driver in use: snd\n01:00.0 3D controller: NVIDIA Z\n";
        let p = placas(lspci);
        assert_eq!(p.len(), 2);
        assert_eq!(p[0].1.as_deref(), Some("i915"));
        assert_eq!(p[1].1, None);
    }
}
