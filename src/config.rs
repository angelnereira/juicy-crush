//! Configuración persistente en ~/.config/juicy-crush/config.toml
//! (o en la ruta indicada por JUICE_CONFIG).

use anyhow::{Context, Result};
use serde::Deserialize;
use std::path::PathBuf;

#[derive(Debug, Clone, Deserialize)]
#[serde(default)]
pub struct Config {
    pub host: String,
    pub port: u16,
    pub out_dir: PathBuf,
    pub quality: String,
    pub jobs: usize,
    pub playlist_subdir: bool,
    pub socket_timeout: u64,
    pub max_retries: u32,
    /// Directorio del estado persistente (playlists, tags, jobs, watch).
    pub data_dir: Option<PathBuf>,
    /// Intervalo del vigilante de playlists en segundos.
    pub watch_interval_secs: u64,
    /// Playlists de chart (global/país) usadas para calcular posiciones.
    pub charts: Vec<String>,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            host: "127.0.0.1".into(),
            port: 8080,
            out_dir: PathBuf::from("music"),
            quality: "max".into(),
            jobs: 4,
            playlist_subdir: false,
            socket_timeout: 25,
            max_retries: 3,
            data_dir: None,
            watch_interval_secs: 900,
            charts: Vec::new(),
        }
    }
}

impl Config {
    pub fn load() -> Result<Self> {
        let path = std::env::var_os("JUICE_CONFIG")
            .map(PathBuf::from)
            .unwrap_or_else(|| {
                let home = std::env::var("HOME").unwrap_or_else(|_| ".".to_string());
                PathBuf::from(home).join(".config/juicy-crush/config.toml")
            });

        if !path.exists() {
            return Ok(Self::default());
        }
        let text = std::fs::read_to_string(&path)
            .with_context(|| format!("No se pudo leer {}", path.display()))?;
        // Un config legacy con `token` se ignora: los secretos nunca se leen
        // de un archivo legible (ADR-F1-04 / V3).
        let mut value: toml::Value = toml::from_str(&text)
            .with_context(|| format!("Configuracion invalida en {}", path.display()))?;
        if let Some(table) = value.as_table_mut() {
            table.remove("token");
        }
        value
            .try_into()
            .with_context(|| format!("Configuracion invalida en {}", path.display()))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn defaults_are_sane() {
        let c = Config::default();
        assert_eq!(c.port, 8080);
        assert_eq!(c.jobs, 4);
        assert_eq!(c.max_retries, 3);
    }

    #[test]
    fn parses_partial_toml() {
        let c: Config = toml::from_str("port = 9090\nquality = \"both\"\n").unwrap();
        assert_eq!(c.port, 9090);
        assert_eq!(c.quality, "both");
        assert_eq!(c.jobs, 4); // default
    }
}
