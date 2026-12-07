//! Ritmo poco invasivo para las descargas.
//!
//! Este módulo agrupa los retardos y el backoff exponencial para no saturar el
//! proveedor. **No** suplanta la identidad del cliente: se envía un único
//! User-Agent honesto y configurable (D3 / §5 de las decisiones de
//! integración). No se rota entre firmas de navegador ni se oculta el origen
//! del tráfico. Sin dependencias nuevas.

use std::sync::atomic::{AtomicU64, Ordering};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

/// Contador compartido: evita que dos instancias generen la misma secuencia de
/// retardos en el mismo instante.
static PACING_TICK: AtomicU64 = AtomicU64::new(0);

/// Tope superior del backoff (30 segundos).
const MAX_BACKOFF_MS: u64 = 30_000;

/// User-Agent único, explícitamente declarado como cliente no navegador.
/// Se identifica como lo que es; no contiene `Mozilla`, `Chrome`, `Firefox`
/// ni `Safari`.
pub const DEFAULT_USER_AGENT: &str =
    "juicy-crush/0.1.0 (local-first music library; non-browser client)";

/// Configuración de ritmo. Todos los campos son públicos y configurables.
pub struct Pacing {
    /// Retardo mínimo entre peticiones, en milisegundos.
    pub min_delay_ms: u64,
    /// Retardo máximo entre peticiones, en milisegundos.
    pub max_delay_ms: u64,
    /// Variación adicional (jitter) sumada al retardo, en milisegundos.
    pub jitter_ms: u64,
    /// Número máximo de reintentos.
    pub max_retries: u32,
    /// Base del backoff exponencial, en milisegundos.
    pub backoff_base_ms: u64,
    /// User-Agent honesto enviado en cada petición. Configurable con
    /// `JUICE_USER_AGENT`; nunca se rota.
    pub user_agent: String,
}

impl Default for Pacing {
    fn default() -> Self {
        Self {
            min_delay_ms: 1_500,
            max_delay_ms: 4_000,
            jitter_ms: 500,
            max_retries: 2,
            backoff_base_ms: 2_000,
            user_agent: DEFAULT_USER_AGENT.to_string(),
        }
    }
}

/// Ruido determinista sin dependencias: nanosegundos del reloj + contador
/// atómico, mezclados con una permutación tipo splitmix64 para distribuir
/// mejor los bits (los nanosegundos bajos suelen estar correlacionados).
fn noise() -> u64 {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .subsec_nanos() as u64;
    let tick = PACING_TICK.fetch_add(1, Ordering::Relaxed);

    let mut x = nanos.wrapping_add(tick.wrapping_mul(0x9E37_79B9_7F4A_7C15));
    x ^= x >> 30;
    x = x.wrapping_mul(0xBF58_476D_1CE4_E5B9);
    x ^= x >> 27;
    x = x.wrapping_mul(0x94D0_49BB_1331_11EB);
    x ^= x >> 31;
    x
}

impl Pacing {
    /// Espera un tiempo aleatorio entre `min_delay_ms` y `max_delay_ms`,
    /// más un jitter de hasta `jitter_ms`.
    pub async fn wait(&self) {
        tokio::time::sleep(Duration::from_millis(self.random_delay_ms())).await;
    }

    /// Calcula el retardo de la siguiente petición (utilizable sin async).
    fn random_delay_ms(&self) -> u64 {
        let (min, max) = if self.min_delay_ms <= self.max_delay_ms {
            (self.min_delay_ms, self.max_delay_ms)
        } else {
            (self.max_delay_ms, self.min_delay_ms)
        };

        let span = max - min;
        let base = if span > 0 { noise() % span } else { 0 };
        let jitter = if self.jitter_ms > 0 {
            noise() % self.jitter_ms
        } else {
            0
        };

        min.saturating_add(base).saturating_add(jitter)
    }

    /// Versión sincrónica de `wait`, para extractores que ejecutan en bloque.
    pub fn wait_sync(&self) {
        std::thread::sleep(Duration::from_millis(self.random_delay_ms()));
    }

    /// Backoff exponencial con jitter, limitado a 30 segundos.
    pub fn backoff(&self, attempt: u32) -> Duration {
        // Evita desplazamientos excesivos; a partir de cierto intento el
        // resultado de todas formas quedaría saturado por el tope.
        let shift = attempt.min(31);
        let base = self.backoff_base_ms.saturating_mul(1u64 << shift);
        let jitter = if self.jitter_ms > 0 {
            noise() % self.jitter_ms
        } else {
            0
        };

        Duration::from_millis(base.saturating_add(jitter).min(MAX_BACKOFF_MS))
    }

    /// Devuelve siempre el mismo User-Agent; no hay rotación ni firma de
    /// navegador (D3). El valor puede sustituirse con `JUICE_USER_AGENT` o
    /// directamente en el campo `user_agent`.
    pub fn user_agent(&self) -> &str {
        &self.user_agent
    }

    /// Construye la configuración por defecto y sobreescribe los retardos y el
    /// User-Agent desde variables de entorno (valores inválidos se ignoran).
    pub fn from_env() -> Self {
        let mut pacing = Self::default();

        if let Some(v) = env_u64("JUICE_MIN_DELAY_MS") {
            pacing.min_delay_ms = v;
        }
        if let Some(v) = env_u64("JUICE_MAX_DELAY_MS") {
            pacing.max_delay_ms = v;
        }
        if let Some(v) = env_u64("JUICE_JITTER_MS") {
            pacing.jitter_ms = v;
        }
        if let Some(ua) = valid_user_agent(std::env::var("JUICE_USER_AGENT").ok().as_deref()) {
            pacing.user_agent = ua;
        }

        pacing
    }
}

/// Acepta un User-Agent configurable pero nunca uno vacío ni con saltos de
/// línea (evita inyección de cabeceras al pasarle el valor a yt-dlp).
fn valid_user_agent(raw: Option<&str>) -> Option<String> {
    let value = raw?.trim();
    if value.is_empty() || value.chars().any(|c| c == '\r' || c == '\n') {
        None
    } else {
        Some(value.to_string())
    }
}

fn env_u64(name: &str) -> Option<u64> {
    std::env::var(name)
        .ok()
        .and_then(|raw| raw.trim().parse::<u64>().ok())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn default_is_sensible_and_honest() {
        let pacing = Pacing::default();
        assert_eq!(pacing.min_delay_ms, 1_500);
        assert_eq!(pacing.max_delay_ms, 4_000);
        assert_eq!(pacing.jitter_ms, 500);
        assert_eq!(pacing.max_retries, 2);
        assert_eq!(pacing.backoff_base_ms, 2_000);
        assert_eq!(pacing.user_agent(), DEFAULT_USER_AGENT);
        let lower = pacing.user_agent().to_ascii_lowercase();
        for impersonation in ["mozilla", "chrome", "firefox", "safari", "applewebkit"] {
            assert!(
                !lower.contains(impersonation),
                "UA suplanta {impersonation}"
            );
        }
    }

    #[test]
    fn user_agent_is_stable_and_configurable() {
        let pacing = Pacing::default();
        for _ in 0..5 {
            assert_eq!(pacing.user_agent(), DEFAULT_USER_AGENT);
        }
        let custom = Pacing {
            user_agent: "MiCliente/2.0 (búsqueda local)".into(),
            ..Pacing::default()
        };
        assert_eq!(custom.user_agent(), "MiCliente/2.0 (búsqueda local)");
    }

    #[test]
    fn invalid_user_agents_are_rejected() {
        assert_eq!(valid_user_agent(None), None);
        assert_eq!(valid_user_agent(Some("   ")), None);
        assert_eq!(valid_user_agent(Some("bueno\r\nmalo")), None);
        assert_eq!(
            valid_user_agent(Some("  Cliente/1.0  ")),
            Some("Cliente/1.0".to_string())
        );
    }

    #[test]
    fn backoff_grows_and_is_capped() {
        let pacing = Pacing::default();
        let first = pacing.backoff(0);
        let second = pacing.backoff(1);
        let third = pacing.backoff(2);

        assert!(first >= Duration::from_millis(2_000));
        assert!(first < Duration::from_millis(2_500));
        assert!(second > first);
        assert!(third > second);
        assert!(third >= Duration::from_millis(8_000));

        for attempt in [3, 10, 100, u32::MAX] {
            let d = pacing.backoff(attempt);
            assert!(
                d <= Duration::from_secs(30),
                "attempt {attempt} excede el tope"
            );
        }
        assert_eq!(pacing.backoff(u32::MAX), Duration::from_secs(30));
    }

    #[test]
    fn delay_stays_within_bounds() {
        let pacing = Pacing::default();
        for _ in 0..500 {
            let delay = pacing.random_delay_ms();
            assert!(delay >= pacing.min_delay_ms);
            assert!(delay <= pacing.max_delay_ms + pacing.jitter_ms);
        }
    }
}
