use anyhow::{bail, Result};
use std::path::{Path, PathBuf};

/// Resuelve la ruta de un binario: valor explicito -> PATH -> error accionable.
pub fn resolve_binary(explicit: Option<&Path>, name: &str, env_hint: &str) -> Result<PathBuf> {
    if let Some(p) = explicit {
        if !p.exists() {
            bail!(
                "El binario indicado no existe: {}\nRevisa el argumento correspondiente o {}.",
                p.display(),
                env_hint
            );
        }
        return Ok(p.to_path_buf());
    }

    if let Ok(p) = std::env::var(env_hint) {
        let p = PathBuf::from(p);
        if p.exists() {
            return Ok(p);
        }
    }

    match which::which(name) {
        Ok(p) => Ok(p),
        Err(_) => bail!(
            "No se encontro '{}' en PATH.\nInstalalo o indica su ruta con {} (o el flag correspondiente).",
            name,
            env_hint
        ),
    }
}

/// Como [`resolve_binary`] pero sin fallar: `None` si el binario no está.
/// Lo usa `serve` para arrancar degradado (la API local funciona y cada
/// extracción reporta su limitación) en vez de morir al arrancar.
pub fn resolve_binary_optional(
    explicit: Option<&Path>,
    name: &str,
    env_hint: &str,
) -> Option<PathBuf> {
    if let Some(p) = explicit {
        if p.exists() {
            return Some(p.to_path_buf());
        }
        return None;
    }
    if let Ok(p) = std::env::var(env_hint) {
        if !p.trim().is_empty() {
            let candidate = PathBuf::from(p);
            if candidate.exists() {
                return Some(candidate);
            }
            return None;
        }
    }
    which::which(name).ok()
}

/// Lee una lista de URLs desde un archivo: ignora vacias y comentarios `#`.
/// Acepta tambien archivos .m3u / .m3u8 (lineas que empiezan con `#EXT`).
pub fn read_url_file(path: &Path) -> Result<Vec<String>> {
    let text = std::fs::read_to_string(path)
        .map_err(|e| anyhow::anyhow!("No se pudo leer {}: {}", path.display(), e))?;

    let urls: Vec<String> = text
        .lines()
        .map(str::trim)
        .filter(|line| !line.is_empty() && !line.starts_with('#'))
        .map(str::to_string)
        .collect();

    if urls.is_empty() {
        bail!(
            "El archivo {} no contiene ninguna URL util.",
            path.display()
        );
    }
    Ok(urls)
}

/// Normaliza una entrada: si parece una lista de reproduccion de YouTube Music
/// con parametros de sesion, se deja intacta (yt-dlp la entiende).
pub fn normalize_url(raw: &str) -> String {
    raw.trim()
        .trim_matches(|c| c == '\'' || c == '"')
        .to_string()
}

/// Segundos a `HH:MM:SS` o `MM:SS`.
pub fn format_duration(secs: Option<u64>) -> String {
    match secs {
        None => "--:--".to_string(),
        Some(s) => {
            let h = s / 3600;
            let m = (s % 3600) / 60;
            let sec = s % 60;
            if h > 0 {
                format!("{:02}:{:02}:{:02}", h, m, sec)
            } else {
                format!("{:02}:{:02}", m, sec)
            }
        }
    }
}
