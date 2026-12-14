//! Mensajes del registro que se reconocen y que significan.

use v_common::Nivel;

pub struct Regla {
    pub nivel: Nivel,
    pub causa: &'static str,
    pub consejo: &'static str,
    patrones: &'static [&'static str],
}

const REGLAS: &[Regla] = &[
    Regla {
        nivel: Nivel::Error,
        causa: "Se acabo la memoria y el sistema cerro programas",
        consejo: "cerra programas pesados, baja la escena o agrega RAM/swap",
        patrones: &["out of memory", "oom-kill", "oom_reaper"],
    },
    Regla {
        nivel: Nivel::Error,
        causa: "Errores de lectura o escritura en un disco",
        consejo: "hace una copia de tus archivos ya y revisa el disco y su cable",
        patrones: &["i/o error", "ext4-fs error", "btrfs: error", "medium error"],
    },
    Regla {
        nivel: Nivel::Error,
        causa: "La placa de video se colgo",
        consejo: "actualiza el controlador; si es NVIDIA: sudo vos-nvidia",
        patrones: &[
            "gpu hang",
            "ring gfx timeout",
            "gpu has fallen off",
            "nvrm: xid",
        ],
    },
    Regla {
        nivel: Nivel::Aviso,
        causa: "Falta firmware para algun dispositivo",
        consejo: "actualiza el sistema; el ejemplo dice que archivo falta",
        patrones: &[
            "failed to load firmware",
            "firmware: failed to load",
            "firmware load for",
        ],
    },
    Regla {
        nivel: Nivel::Aviso,
        causa: "Un programa se cerro por un fallo",
        consejo: "si es siempre el mismo, actualizalo o reinstalalo",
        patrones: &["segfault at", "dumped core"],
    },
    Regla {
        nivel: Nivel::Aviso,
        causa: "La PC se recalento y bajo su velocidad",
        consejo: "limpia ventiladores y disipador",
        patrones: &[
            "temperature above threshold",
            "cpu clock throttled",
            "thermal throttling",
        ],
    },
    Regla {
        nivel: Nivel::Aviso,
        causa: "La pantalla envia datos de identificacion (EDID) danados",
        consejo: "proba otro cable o puerto, o fija la resolucion a mano",
        patrones: &[
            "edid has corrupt",
            "edid block 0 is all",
            "invalid edid",
            "edid is invalid",
        ],
    },
];

pub struct Coincidencia {
    pub regla: &'static Regla,
    pub veces: usize,
    pub ejemplo: String,
}

pub fn buscar(registro: &str) -> Vec<Coincidencia> {
    REGLAS
        .iter()
        .filter_map(|regla| {
            let mut veces = 0;
            let mut ejemplo = "";
            for linea in registro.lines() {
                let minusculas = linea.to_lowercase();
                if regla.patrones.iter().any(|p| minusculas.contains(p)) {
                    veces += 1;
                    ejemplo = linea;
                }
            }
            (veces > 0).then(|| Coincidencia {
                regla,
                veces,
                ejemplo: ejemplo.chars().take(140).collect(),
            })
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reconoce_causas_y_cuenta() {
        let r = "Out of memory: Killed process 1\nnada\noom-kill:x\nblender[2]: segfault at 0\n";
        let c = buscar(r);
        assert_eq!(c.len(), 2);
        assert_eq!(c[0].veces, 2);
        assert!(buscar("todo bien\n").is_empty());
    }
}
