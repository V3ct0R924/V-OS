//! Valores medidos, exportables en formato de texto de Prometheus.

use std::collections::BTreeMap;

#[derive(Debug, Default)]
pub struct Metrics {
    gauges: BTreeMap<&'static str, f64>,
}

impl Metrics {
    pub fn set(&mut self, name: &'static str, value: f64) {
        self.gauges.insert(name, value);
    }

    pub fn render(&self) -> String {
        self.gauges
            .iter()
            .map(|(name, value)| format!("# TYPE {name} gauge\n{name} {value}\n"))
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn exporta_el_ultimo_valor() {
        let mut m = Metrics::default();
        m.set("x", 1.0);
        m.set("x", 2.5);
        assert_eq!(m.render(), "# TYPE x gauge\nx 2.5\n");
    }
}
