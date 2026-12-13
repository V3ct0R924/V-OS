//! Arranque y apagado de componentes, con tiempo limite.

use crate::error::CoreError;
use crate::event::{Event, EventBus};
use async_trait::async_trait;
use std::time::Duration;
use tokio::time::timeout;

#[async_trait]
pub trait Component: Send {
    fn name(&self) -> &str;
    async fn start(&mut self) -> anyhow::Result<()>;
    async fn stop(&mut self) -> anyhow::Result<()>;
}

pub struct Manager {
    bus: EventBus,
    limit: Duration,
    components: Vec<Box<dyn Component>>,
    running: usize,
}

impl Manager {
    pub fn new(bus: EventBus, limit: Duration) -> Self {
        Self {
            bus,
            limit,
            components: Vec::new(),
            running: 0,
        }
    }

    /// Los componentes arrancan en el orden en que se registran.
    pub fn register(&mut self, component: Box<dyn Component>) -> Result<(), CoreError> {
        if self.components.iter().any(|c| c.name() == component.name()) {
            return Err(CoreError::Duplicate(component.name().into()));
        }
        self.components.push(component);
        Ok(())
    }

    /// Si uno falla, apaga los que ya habian arrancado y devuelve el error.
    pub async fn start_all(&mut self) -> anyhow::Result<()> {
        while self.running < self.components.len() {
            let component = &mut self.components[self.running];
            let name = component.name().to_string();
            let result = match timeout(self.limit, component.start()).await {
                Ok(result) => result,
                Err(_) => Err(CoreError::Timeout(name.clone()).into()),
            };
            if let Err(error) = result {
                self.bus.publish(Event::Failed {
                    component: name,
                    error: error.to_string(),
                });
                self.stop_all().await;
                return Err(error);
            }
            self.running += 1;
            self.bus.publish(Event::Started(name));
        }
        Ok(())
    }

    /// Apaga en orden inverso. Un fallo no impide apagar el resto.
    pub async fn stop_all(&mut self) {
        while self.running > 0 {
            self.running -= 1;
            let component = &mut self.components[self.running];
            let name = component.name().to_string();
            let error = match timeout(self.limit, component.stop()).await {
                Ok(Ok(())) => None,
                Ok(Err(e)) => Some(e.to_string()),
                Err(_) => Some(CoreError::Timeout(name.clone()).to_string()),
            };
            self.bus.publish(match error {
                None => Event::Stopped(name),
                Some(error) => Event::Failed {
                    component: name,
                    error,
                },
            });
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Fake {
        name: &'static str,
        fail: bool,
        hang: bool,
    }

    #[async_trait]
    impl Component for Fake {
        fn name(&self) -> &str {
            self.name
        }
        async fn start(&mut self) -> anyhow::Result<()> {
            if self.hang {
                std::future::pending::<()>().await;
            }
            anyhow::ensure!(!self.fail, "fallo simulado");
            Ok(())
        }
        async fn stop(&mut self) -> anyhow::Result<()> {
            Ok(())
        }
    }

    fn fake(name: &'static str, fail: bool, hang: bool) -> Box<Fake> {
        Box::new(Fake { name, fail, hang })
    }

    fn setup() -> (Manager, tokio::sync::broadcast::Receiver<Event>) {
        let bus = EventBus::new(16);
        let events = bus.subscribe();
        (Manager::new(bus, Duration::from_millis(20)), events)
    }

    #[tokio::test]
    async fn arranca_en_orden_y_apaga_al_reves() {
        let (mut m, mut events) = setup();
        m.register(fake("a", false, false)).unwrap();
        m.register(fake("b", false, false)).unwrap();
        assert!(m.register(fake("a", false, false)).is_err());
        m.start_all().await.unwrap();
        m.stop_all().await;
        for expected in [
            Event::Started("a".into()),
            Event::Started("b".into()),
            Event::Stopped("b".into()),
            Event::Stopped("a".into()),
        ] {
            assert_eq!(events.try_recv().unwrap(), expected);
        }
    }

    #[tokio::test]
    async fn un_fallo_o_cuelgue_apaga_lo_ya_arrancado() {
        for (fail, hang) in [(true, false), (false, true)] {
            let (mut m, mut events) = setup();
            m.register(fake("a", false, false)).unwrap();
            m.register(fake("b", fail, hang)).unwrap();
            assert!(m.start_all().await.is_err());
            assert_eq!(events.try_recv().unwrap(), Event::Started("a".into()));
            assert!(matches!(events.try_recv().unwrap(), Event::Failed { .. }));
            assert_eq!(events.try_recv().unwrap(), Event::Stopped("a".into()));
        }
    }
}
