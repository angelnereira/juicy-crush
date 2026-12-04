//! Puerto `MusicSource` (ADR-008) y adaptador `YtDlpAdapter`.
//!
//! Superficie estable para que la UI pueda cambiar de proveedor sin tocar
//! sus vistas. Sólo se implementa el adaptador basado en `yt-dlp` sobre
//! contenido **público**: no hay credenciales, OAuth, cookies de usuario ni
//! `OfficialApiAdapter` (D1 diferido, D2 declinado). Todas las operaciones son
//! de lectura; este módulo nunca escribe hacia el proveedor.

use anyhow::{anyhow, bail, Context, Result};
use futures_util::future::BoxFuture;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use crate::downloader::pacing;
use crate::extractor::{extract, ExtractOptions};
use crate::model::{Playlist, SourceKind, Track};
use crate::util::normalize_url;

/// Procedencia de un resultado. `youtube` = consulta remota de sólo lectura;
/// `local` = biblioteca del dispositivo.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Source {
    Local,
    Youtube,
}

/// Pista devuelta por un proveedor. `fetched_at` es marca de tiempo UNIX de
/// cuándo se obtuvo la respuesta (nunca se presenta como dato local).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SourceTrack {
    pub id: String,
    pub title: String,
    pub channel: Option<String>,
    pub url: String,
    pub duration_secs: Option<u64>,
    pub published_at: Option<String>,
    pub source: Source,
    pub fetched_at: u64,
}

/// Lista pública devuelta por un proveedor.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SourcePlaylist {
    pub id: String,
    pub title: String,
    pub url: String,
    pub tracks: Vec<SourceTrack>,
    pub source: Source,
    pub fetched_at: u64,
}

/// Contrato del proveedor de música. Los nombres lógicos del ADR
/// (`search`, `listPlaylist`, `resolveTrack`, `watch`) se expresan en
/// `snake_case` siguiendo el estilo de Rust.
pub trait MusicSource: Send + Sync {
    fn search(&self, query: &str) -> BoxFuture<'_, Result<Vec<SourceTrack>>>;
    fn list_playlist(&self, id: &str) -> BoxFuture<'_, Result<SourcePlaylist>>;
    fn resolve_track(&self, id: &str) -> BoxFuture<'_, Result<Option<SourceTrack>>>;
    fn watch(&self, id: &str) -> BoxFuture<'_, Result<Vec<SourceTrack>>>;
}

/// Adaptador por defecto: envuelve el `yt-dlp` y el extractor existentes.
/// No cambia la UI ni la persistencia; puede sustituirse por otro `MusicSource`
/// sin tocar los handlers.
#[derive(Clone)]
pub struct YtDlpAdapter {
    yt_dlp: PathBuf,
}

impl YtDlpAdapter {
    pub fn new(yt_dlp: PathBuf) -> Self {
        Self { yt_dlp }
    }

    pub fn yt_dlp(&self) -> &Path {
        &self.yt_dlp
    }
}

/// Alias para permitir inyección futura sin cambiar firmas de handler.
pub type SharedMusicSource = Arc<dyn MusicSource>;

impl MusicSource for YtDlpAdapter {
    fn search(&self, query: &str) -> BoxFuture<'_, Result<Vec<SourceTrack>>> {
        let query = query.trim().to_string();
        let yt = self.yt_dlp.clone();
        Box::pin(async move {
            if query.is_empty() {
                bail!("La búsqueda está vacía");
            }
            // `ytsearch12:` es la búsqueda que ya usaba el API; se conserva.
            let search = format!("ytsearch12:{}", query);
            let ua = pacing().user_agent().to_string();
            let yt_clone = yt.clone();
            let output = tokio::task::spawn_blocking(move || {
                pacing().wait_sync();
                std::process::Command::new(&yt_clone)
                    .args([
                        "--flat-playlist",
                        "--dump-single-json",
                        "--no-warnings",
                        "--user-agent",
                        &ua,
                        &search,
                    ])
                    .output()
            })
            .await
            .context("No se pudo iniciar la búsqueda remota")??;
            if !output.status.success() {
                // No devolvemos stderr: puede contener rutas internas.
                bail!("La búsqueda remota no está disponible");
            }
            let value: Value = serde_json::from_slice(&output.stdout)
                .context("La búsqueda remota devolvió una respuesta inesperada")?;
            Ok(tracks_from_entries(&value, Source::Youtube))
        })
    }

    fn list_playlist(&self, id: &str) -> BoxFuture<'_, Result<SourcePlaylist>> {
        let id = id.to_string();
        let yt = self.yt_dlp.clone();
        Box::pin(async move {
            let url = playlist_url(&id);
            let playlist = extract_public(&yt, &url).await?;
            Ok(source_playlist(&playlist, Source::Youtube))
        })
    }

    fn resolve_track(&self, id: &str) -> BoxFuture<'_, Result<Option<SourceTrack>>> {
        let id = id.to_string();
        let yt = self.yt_dlp.clone();
        Box::pin(async move {
            let url = track_url(&id)?;
            let playlist = extract_public(&yt, &url).await?;
            Ok(playlist
                .tracks
                .first()
                .map(|t| source_track(t, Source::Youtube)))
        })
    }

    fn watch(&self, id: &str) -> BoxFuture<'_, Result<Vec<SourceTrack>>> {
        let id = id.to_string();
        let yt = self.yt_dlp.clone();
        Box::pin(async move {
            // Vigilancia = relectura de una lista pública. El llamador compara
            // ids con los que ya conocía; aquí no se borra ni se escribe nada.
            let url = playlist_url(&id);
            let playlist = extract_public(&yt, &url).await?;
            Ok(playlist
                .tracks
                .iter()
                .map(|t| source_track(t, Source::Youtube))
                .collect())
        })
    }
}

async fn extract_public(yt: &Path, url: &str) -> Result<Playlist> {
    let opts = ExtractOptions {
        cookies: None,
        cookies_from_browser: None,
        socket_timeout: 25,
        verbose: false,
    };
    let yt = yt.to_path_buf();
    let url = normalize_url(url);
    tokio::task::spawn_blocking(move || extract(&yt, &url, &opts))
        .await
        .context("No se pudo iniciar la lectura del proveedor")?
}

/// Acepta ids de vídeo (11 caracteres de YouTube) o URLs; nunca interpola un
/// id arbitrario en una URL para evitar parámetros inyectados.
fn track_url(id: &str) -> Result<String> {
    let id = id.trim();
    if id.starts_with("http://") || id.starts_with("https://") {
        return Ok(normalize_url(id));
    }
    if !id.is_empty()
        && id.len() <= 64
        && id
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_')
    {
        return Ok(format!("https://www.youtube.com/watch?v={id}"));
    }
    Err(anyhow!("Id de pista no válido"))
}

fn playlist_url(id: &str) -> String {
    let id = id.trim();
    if id.starts_with("http://") || id.starts_with("https://") {
        return normalize_url(id);
    }
    let safe: String = id
        .chars()
        .filter(|c| c.is_ascii_alphanumeric() || *c == '-' || *c == '_')
        .collect();
    if safe.is_empty() {
        id.to_string()
    } else {
        format!("https://www.youtube.com/playlist?list={safe}")
    }
}

pub(crate) fn source_track(track: &Track, source: Source) -> SourceTrack {
    SourceTrack {
        id: track.id.clone(),
        title: track.title.clone(),
        channel: track.channel.clone(),
        url: track.url.clone(),
        duration_secs: track.duration_secs,
        published_at: track.published_at.clone(),
        source,
        fetched_at: crate::store::now(),
    }
}

pub(crate) fn source_playlist(playlist: &Playlist, source: Source) -> SourcePlaylist {
    SourcePlaylist {
        id: playlist.id.clone().unwrap_or_default(),
        title: playlist.title.clone().unwrap_or_default(),
        url: playlist.source_url.clone(),
        tracks: playlist
            .tracks
            .iter()
            .map(|t| source_track(t, source))
            .collect(),
        source,
        fetched_at: crate::store::now(),
    }
}

/// Convierte `entries` de `--dump-single-json` sin inventar valores ausentes.
pub(crate) fn tracks_from_entries(value: &Value, source: Source) -> Vec<SourceTrack> {
    let Some(entries) = value.get("entries").and_then(Value::as_array) else {
        return Vec::new();
    };
    let fetched_at = crate::store::now();
    entries
        .iter()
        .filter_map(|entry| {
            let id = entry.get("id").and_then(Value::as_str)?;
            if id.is_empty() {
                return None;
            }
            let url = entry
                .get("url")
                .and_then(Value::as_str)
                .filter(|s| !s.is_empty())
                .map(str::to_string)
                .unwrap_or_else(|| format!("https://www.youtube.com/watch?v={id}"));
            Some(SourceTrack {
                id: id.to_string(),
                title: entry
                    .get("title")
                    .and_then(Value::as_str)
                    .unwrap_or(id)
                    .to_string(),
                channel: entry
                    .get("channel")
                    .or_else(|| entry.get("uploader"))
                    .and_then(Value::as_str)
                    .map(str::to_string),
                url,
                duration_secs: entry.get("duration").and_then(Value::as_u64),
                published_at: entry
                    .get("upload_date")
                    .and_then(Value::as_str)
                    .and_then(|raw| {
                        let digits: String = raw.chars().filter(|c| c.is_ascii_digit()).collect();
                        if digits.len() == 8 {
                            Some(format!(
                                "{}-{}-{}",
                                &digits[0..4],
                                &digits[4..6],
                                &digits[6..8]
                            ))
                        } else {
                            None
                        }
                    }),
                source,
                fetched_at,
            })
        })
        .collect()
}

/// Tipo auxiliar para transformar resultados en la capa HTTP sin perder la
/// procedencia. `SourceKind` se reexporta para que el adaptador no dependa de
/// detalles de la UI.
pub fn source_kind(source: Source) -> SourceKind {
    match source {
        Source::Local => SourceKind::Unknown,
        Source::Youtube => SourceKind::Video,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn video_id_is_not_interpolated() {
        assert_eq!(
            track_url("dQw4w9WgXcQ").unwrap(),
            "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
        );
        assert!(track_url("abc&x=1").is_err());
        assert_eq!(
            playlist_url("PL123-_abc"),
            "https://www.youtube.com/playlist?list=PL123-_abc"
        );
    }

    #[test]
    fn entries_keep_provenance_and_missing_fields() {
        let value: Value = serde_json::from_str(
            r#"{"entries":[{"id":"abc","title":"Canción","duration":12,"upload_date":"20240102"},{"title":"sin id"}]}"#,
        )
        .unwrap();
        let tracks = tracks_from_entries(&value, Source::Youtube);
        assert_eq!(tracks.len(), 1);
        assert_eq!(tracks[0].id, "abc");
        assert_eq!(tracks[0].published_at.as_deref(), Some("2024-01-02"));
        assert_eq!(tracks[0].source, Source::Youtube);
        assert!(tracks[0].channel.is_none());
        assert!(tracks[0].fetched_at > 0);
    }
}
