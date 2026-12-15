//! Vigilancia frecuente: solo lo grave, y medidas que no pueden romper nada.

use crate::{causas, discos_llenos, registro, temperatura_maxima};
use v_common::{ejecutar, es_root, Informe, Nivel};

/// Con el disco asi de lleno se libera espacio.
const DISCO_CRITICO: u64 = 95;
const TEMPERATURA_CRITICA: i64 = 95;
/// Algo mas que el intervalo del temporizador, para no dejar huecos.
const DESDE: &str = "--since=-11min";

/// Borra solo cosas que se recuperan o sobran: instaladores ya usados y registro viejo.
fn liberar_espacio() {
    ejecutar("apt-get", &["clean"]);
    ejecutar("journalctl", &["--vacuum-size=200M"]);
}

fn disco(informe: &mut Informe) {
    let Some(llenas) = discos_llenos("-P", DISCO_CRITICO) else {
        return;
    };
    if llenas.is_empty() {
        return;
    }
    let mut medida = "no se libero nada (hace falta root)";
    let ahora = if es_root() {
        liberar_espacio();
        medida = "se borraron descargas de apt y registro viejo";
        discos_llenos("-P", DISCO_CRITICO).unwrap_or_default()
    } else {
        llenas.clone()
    };
    for (montaje, pct) in llenas {
        match ahora.iter().find(|(m, _)| *m == montaje) {
            Some((_, resto)) => informe.error(format!(
                "Disco casi lleno: {montaje} al {resto}% ({medida}); borra archivos"
            )),
            None => informe.aviso(format!(
                "{montaje} estaba al {pct}%: {medida} y ya hay lugar"
            )),
        }
    }
}

pub fn vigilar(informe: &mut Informe) {
    disco(informe);
    if let Some(t) = temperatura_maxima().filter(|t| *t >= TEMPERATURA_CRITICA) {
        informe.error(format!(
            "Temperatura peligrosa: {t} C. Cerra programas pesados y revisa la ventilacion"
        ));
    }
    let nucleo = registro(&["-k", DESDE]).unwrap_or_default();
    for c in causas::buscar(&nucleo) {
        if c.regla.nivel == Nivel::Error {
            informe.agregar(
                Nivel::Error,
                format!("{}: {}", c.regla.causa, c.regla.consejo),
                vec![format!("Ejemplo: {}", c.ejemplo)],
            );
        }
    }
}
