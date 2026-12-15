//! Lo que comparten los modulos de V-OS: informes, configuracion y comandos.

use anyhow::{Context, Result};
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::fs;
use std::io::{IsTerminal, Read, Write};
use std::os::unix::fs::{OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};

/// Lineas de detalle que se muestran por hallazgo.
const MAX_DETALLE: usize = 25;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Nivel {
    Ok,
    Info,
    Aviso,
    Error,
}

impl Nivel {
    fn etiqueta(self) -> (&'static str, &'static str) {
        match self {
            Nivel::Ok => (" OK  ", "32"),
            Nivel::Info => ("INFO ", "36"),
            Nivel::Aviso => ("AVISO", "33"),
            Nivel::Error => ("ERROR", "31"),
        }
    }
}

#[derive(Debug)]
pub struct Hallazgo {
    pub nivel: Nivel,
    pub titulo: String,
    pub detalle: Vec<String>,
}

/// Resultado de un chequeo. El codigo de salida es 0, 1 (avisos) o 2 (errores).
#[derive(Debug)]
pub struct Informe {
    pub modulo: &'static str,
    /// Chequeo semanal: se guarda aparte para que el diario no tape sus hallazgos.
    pub profundo: bool,
    pub hallazgos: Vec<Hallazgo>,
}

impl Informe {
    pub fn nuevo(modulo: &'static str) -> Self {
        Self {
            modulo,
            profundo: false,
            hallazgos: Vec::new(),
        }
    }

    pub fn agregar(&mut self, nivel: Nivel, titulo: impl Into<String>, detalle: Vec<String>) {
        self.hallazgos.push(Hallazgo {
            nivel,
            titulo: titulo.into(),
            detalle,
        });
    }

    pub fn ok(&mut self, titulo: impl Into<String>) {
        self.agregar(Nivel::Ok, titulo, Vec::new());
    }

    pub fn info(&mut self, titulo: impl Into<String>) {
        self.agregar(Nivel::Info, titulo, Vec::new());
    }

    pub fn aviso(&mut self, titulo: impl Into<String>) {
        self.agregar(Nivel::Aviso, titulo, Vec::new());
    }

    pub fn error(&mut self, titulo: impl Into<String>) {
        self.agregar(Nivel::Error, titulo, Vec::new());
    }

    pub fn contar(&self, nivel: Nivel) -> usize {
        self.hallazgos.iter().filter(|h| h.nivel == nivel).count()
    }

    pub fn codigo(&self) -> u8 {
        if self.contar(Nivel::Error) > 0 {
            2
        } else if self.contar(Nivel::Aviso) > 0 {
            1
        } else {
            0
        }
    }

    pub fn texto(&self, color: bool) -> String {
        let mut s = format!("== {} ==\n", self.modulo);
        for h in &self.hallazgos {
            let (nombre, codigo) = h.nivel.etiqueta();
            if color {
                s.push_str(&format!("[\x1b[{codigo}m{nombre}\x1b[0m] {}\n", h.titulo));
            } else {
                s.push_str(&format!("[{nombre}] {}\n", h.titulo));
            }
            for linea in h.detalle.iter().take(MAX_DETALLE) {
                s.push_str(&format!("          {linea}\n"));
            }
            if h.detalle.len() > MAX_DETALLE {
                let resto = h.detalle.len() - MAX_DETALLE;
                s.push_str(&format!("          ... y {resto} mas\n"));
            }
        }
        s.push_str(&format!(
            "Resumen: {} errores, {} avisos\n",
            self.contar(Nivel::Error),
            self.contar(Nivel::Aviso)
        ));
        s
    }

    /// Muestra el informe y, si hay permisos, lo guarda junto con el estado
    /// que lee el aviso del escritorio.
    pub fn publicar(&self, max_informes: usize) -> ExitCode {
        self.mostrar();
        self.intentar_guardar(max_informes, true);
        ExitCode::from(self.codigo())
    }

    /// Para chequeos muy frecuentes: solo dice y guarda algo si hay un problema.
    pub fn publicar_vigilancia(&self, max_informes: usize) -> ExitCode {
        if self.codigo() > 0 {
            self.mostrar();
        }
        self.intentar_guardar(max_informes, self.codigo() > 0);
        ExitCode::from(self.codigo())
    }

    fn mostrar(&self) {
        let color = std::io::stdout().is_terminal();
        // No usar print!: si la salida se corta (por ejemplo con `head`) no es un fallo.
        let _ = write!(std::io::stdout(), "{}", self.texto(color));
    }

    fn intentar_guardar(&self, max_informes: usize, con_informe: bool) {
        if let Err(e) = self.guardar(&dir_estado(), max_informes, con_informe) {
            eprintln!("(No se guardo el informe: {e:#}. Proba con sudo.)");
        }
    }

    fn nombre(&self) -> String {
        if self.profundo {
            format!("{}-semanal", self.modulo)
        } else {
            self.modulo.to_string()
        }
    }

    fn guardar(&self, base: &Path, max_informes: usize, con_informe: bool) -> Result<()> {
        if con_informe {
            self.guardar_informe(base, max_informes)?;
        }
        // Primera linea: cuentas. Despues, los errores que mostrara el aviso.
        let mut estado = format!(
            "{} {}\n",
            self.contar(Nivel::Error),
            self.contar(Nivel::Aviso)
        );
        for h in self.hallazgos.iter().filter(|h| h.nivel == Nivel::Error) {
            estado.push_str(&format!("{}\n", h.titulo));
        }
        escribir_estado(base, &self.nombre(), &estado)?;
        // El profundo revisa todo lo del diario: lo anterior queda superado.
        if self.profundo {
            escribir_estado(base, self.modulo, "0 0\n")?;
        }
        Ok(())
    }

    fn guardar_informe(&self, base: &Path, max_informes: usize) -> Result<()> {
        let dir = base.join(self.nombre()).join("informes");
        fs::create_dir_all(&dir)?;
        let fecha = ejecutar("date", &["+%Y%m%d-%H%M%S"])
            .map(|s| s.stdout.trim().to_string())
            .unwrap_or_else(|| "sin-fecha".into());
        // Los informes pueden incluir lineas del registro: solo root los lee.
        let mut archivo = fs::OpenOptions::new()
            .write(true)
            .create(true)
            .truncate(true)
            .mode(0o600)
            .open(dir.join(format!("{fecha}.txt")))?;
        archivo.write_all(self.texto(false).as_bytes())?;
        rotar(&dir, max_informes)
    }
}

/// Resumen legible por el aviso del escritorio (sin permisos especiales).
pub fn escribir_estado(base: &Path, nombre: &str, texto: &str) -> Result<()> {
    let dir = base.join("estado");
    fs::create_dir_all(&dir)?;
    let ruta = dir.join(nombre);
    fs::write(&ruta, texto)?;
    fs::set_permissions(&ruta, fs::Permissions::from_mode(0o644))?;
    Ok(())
}

/// Deja solo los `max` archivos mas nuevos (los nombres empiezan por la fecha).
pub fn rotar(dir: &Path, max: usize) -> Result<()> {
    let mut archivos: Vec<PathBuf> = fs::read_dir(dir)?
        .filter_map(|e| e.ok().map(|e| e.path()))
        .collect();
    archivos.sort();
    let sobran = archivos.len().saturating_sub(max.max(1));
    for viejo in archivos.into_iter().take(sobran) {
        fs::remove_file(viejo)?;
    }
    Ok(())
}

pub fn dir_estado() -> PathBuf {
    std::env::var_os("VOS_STATE_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| "/var/lib/v-os".into())
}

pub fn dir_config() -> PathBuf {
    std::env::var_os("VOS_CONF_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| "/etc/v-os".into())
}

pub fn es_root() -> bool {
    ejecutar("id", &["-u"]).is_some_and(|s| s.stdout.trim() == "0")
}

pub struct Salida {
    pub exito: bool,
    pub stdout: String,
    pub stderr: String,
}

/// Ejecuta un comando en ingles (salida estable). `None` si no esta instalado.
pub fn ejecutar(programa: &str, argumentos: &[&str]) -> Option<Salida> {
    let salida = Command::new(programa)
        .args(argumentos)
        .env("LC_ALL", "C")
        .output()
        .ok()?;
    Some(Salida {
        exito: salida.status.success(),
        stdout: String::from_utf8_lossy(&salida.stdout).into_owned(),
        stderr: String::from_utf8_lossy(&salida.stderr).into_owned(),
    })
}

/// Archivo `CLAVE="valor"`; las listas se separan con espacios o lineas.
#[derive(Debug, Default)]
pub struct Conf(HashMap<String, String>);

impl Conf {
    pub fn cargar(nombre: &str) -> Result<Self> {
        let ruta = dir_config().join(nombre);
        match fs::read_to_string(&ruta) {
            Ok(texto) => Ok(Self::leer(&texto)),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(Self::default()),
            Err(e) => Err(e).with_context(|| format!("no se pudo leer {}", ruta.display())),
        }
    }

    pub fn leer(texto: &str) -> Self {
        let mut valores = HashMap::new();
        let mut lineas = texto.lines();
        while let Some(linea) = lineas.next() {
            let linea = linea.trim();
            if linea.starts_with('#') {
                continue;
            }
            let Some((clave, resto)) = linea.split_once('=') else {
                continue;
            };
            let mut valor = resto.trim().to_string();
            // Un valor entre comillas puede ocupar varias lineas.
            if valor.starts_with('"') {
                while valor.len() < 2 || !valor.ends_with('"') {
                    let Some(otra) = lineas.next() else { break };
                    valor.push(' ');
                    valor.push_str(otra.trim());
                }
            }
            valores.insert(
                clave.trim().to_string(),
                valor.trim_matches('"').trim().to_string(),
            );
        }
        Self(valores)
    }

    pub fn texto<'a>(&'a self, clave: &str, defecto: &'a str) -> &'a str {
        self.0.get(clave).map_or(defecto, String::as_str)
    }

    pub fn lista(&self, clave: &str, defecto: &str) -> Vec<String> {
        self.texto(clave, defecto)
            .split_whitespace()
            .map(str::to_string)
            .collect()
    }

    pub fn numero(&self, clave: &str, defecto: u64) -> u64 {
        self.0
            .get(clave)
            .and_then(|v| v.parse().ok())
            .unwrap_or(defecto)
    }
}

pub fn sha256_archivo(ruta: &Path) -> Result<String> {
    let mut archivo =
        fs::File::open(ruta).with_context(|| format!("no se pudo abrir {}", ruta.display()))?;
    let mut hash = Sha256::new();
    let mut bloque = [0u8; 16 * 1024];
    loop {
        let n = archivo.read(&mut bloque)?;
        if n == 0 {
            break;
        }
        hash.update(&bloque[..n]);
    }
    Ok(hash.finalize().iter().map(|b| format!("{b:02x}")).collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn conf_con_listas_y_comentarios() {
        let c = Conf::leer("# x\nA=\"uno\n  dos\"\nB=7\nVACIO=\"\"\n");
        assert_eq!(c.lista("A", ""), ["uno", "dos"]);
        assert_eq!(c.numero("B", 1), 7);
        assert_eq!(c.numero("NO", 1), 1);
        assert!(c.lista("VACIO", "x").is_empty());
    }

    #[test]
    fn codigo_segun_el_peor_hallazgo() {
        let mut i = Informe::nuevo("prueba");
        assert_eq!(i.codigo(), 0);
        i.aviso("a");
        assert_eq!(i.codigo(), 1);
        i.error("e");
        assert_eq!(i.codigo(), 2);
    }

    #[test]
    fn el_semanal_no_lo_tapa_el_diario() {
        let base = std::env::temp_dir().join(format!("vestado-{}", std::process::id()));
        let leer = |n: &str| fs::read_to_string(base.join("estado").join(n)).unwrap();
        let mut diario = Informe::nuevo("m");
        diario.error("viejo");
        diario.guardar(&base, 5, false).unwrap();
        let mut semanal = Informe::nuevo("m");
        semanal.profundo = true;
        semanal.error("disco fallando");
        semanal.guardar(&base, 5, false).unwrap();
        assert_eq!(leer("m"), "0 0\n");
        Informe::nuevo("m").guardar(&base, 5, false).unwrap();
        assert_eq!(leer("m-semanal"), "1 0\ndisco fallando\n");
        fs::remove_dir_all(base).unwrap();
    }

    #[test]
    fn sha256_conocido() {
        let ruta = std::env::temp_dir().join(format!("vcommon-{}", std::process::id()));
        fs::write(&ruta, "abc").unwrap();
        let hash = sha256_archivo(&ruta).unwrap();
        fs::remove_file(ruta).unwrap();
        assert_eq!(
            hash,
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }
}
