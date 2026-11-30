use anyhow::{bail, Context, Result};
use serde_json::Value;
use std::collections::HashSet;
use std::path::{Path, PathBuf};

use crate::model::{Playlist, SourceKind, Track};
use crate::pacing::Pacing;
use std::sync::OnceLock;

static PACING: OnceLock<Pacing> = OnceLock::new();

fn pacing() -> &'static Pacing {
    PACING.get_or_init(Pacing::from_env)
}
use crate::util::normalize_url;

/// Opciones comunes de extraccion (yt-dlp).
#[derive(Debug, Clone, Default)]
pub struct ExtractOptions {
    pub cookies: Option<PathBuf>,
    pub cookies_from_browser: Option<String>,
    pub socket_timeout: u64,
    pub verbose: bool,
}

impl ExtractOptions {
    /// Argumentos de yt-dlp relacionados con autenticacion/red.
    pub fn common_args(&self, out: &mut Vec<String>) {
        out.push("--no-warnings".into());
        out.push("--socket-timeout".into());
        out.push(self.socket_timeout.to_string());
        if self.verbose {
            out.push("--verbose".into());
        }
        if let Some(c) = &self.cookies {
            out.push("--cookies".into());
            out.push(c.to_string_lossy().into_owned());
        }
        if let Some(b) = &self.cookies_from_browser {
            out.push("--cookies-from-browser".into());
            out.push(b.clone());
        }
    }
}

/// Extrae la lista de pistas de una URL usando `yt-dlp --flat-playlist`.
/// Es rapido: NO descarga ni resuelve el stream de audio, solo metadata.
pub fn extract(yt_dlp: &Path, raw_url: &str, opts: &ExtractOptions) -> Result<Playlist> {
    let url = normalize_url(raw_url);
    let mut args: Vec<String> = Vec::new();
    opts.common_args(&mut args);
    args.push("--flat-playlist".into());
    args.push("--dump-single-json".into());
    args.push("--user-agent".into());
    args.push(pacing().user_agent().to_string());
    args.push(url.clone());

    pacing().wait_sync();
    let output = std::process::Command::new(yt_dlp)
        .args(&args)
        .output()
        .with_context(|| format!("No se pudo ejecutar {}", yt_dlp.display()))?;

    if !output.status.success() {
        let err = String::from_utf8_lossy(&output.stderr);
        bail!(
            "yt-dlp fallo para {}:\n{}",
            url,
            err.trim()
                .lines()
                .rev()
                .take(8)
                .collect::<Vec<_>>()
                .join("\n")
        );
    }

    let json = String::from_utf8_lossy(&output.stdout);
    if json.trim().is_empty() {
        bail!("yt-dlp no devolvio datos para {}", url);
    }

    let value: Value = serde_json::from_str(&json)
        .with_context(|| format!("Respuesta JSON invalida de yt-dlp para {}", url))?;

    Ok(parse_dump(&value, &url))
}

fn parse_dump(root: &Value, source_url: &str) -> Playlist {
    let entries = root.get("entries").and_then(Value::as_array);

    let (kind, items): (SourceKind, Vec<&Value>) = match entries {
        Some(list) if !list.is_empty() => (SourceKind::Playlist, list.iter().collect()),
        Some(_) => (SourceKind::Playlist, Vec::new()),
        None => (SourceKind::Video, vec![root]),
    };

    let tracks: Vec<Track> = items
        .into_iter()
        .filter_map(|e| parse_track(e, source_url))
        .enumerate()
        .map(|(i, mut t)| {
            t.index = i + 1;
            t
        })
        .collect();

    Playlist {
        source_url: source_url.to_string(),
        kind,
        id: as_string(root.get("id")),
        title: as_string(root.get("title")).or_else(|| as_string(root.get("playlist_title"))),
        channel: as_string(root.get("channel")).or_else(|| as_string(root.get("uploader"))),
        tracks,
    }
}

fn parse_track(e: &Value, source_url: &str) -> Option<Track> {
    if e.is_null() {
        return None; // elemento no disponible
    }
    let id = as_string(e.get("id"))
        .or_else(|| extract_video_id(source_url).map(str::to_string))
        .unwrap_or_default();
    if id.is_empty() {
        return None;
    }

    let url = as_string(e.get("webpage_url"))
        .or_else(|| as_string(e.get("url")))
        .unwrap_or_else(|| format!("https://www.youtube.com/watch?v={}", id));

    let title = as_string(e.get("title"))
        .or_else(|| as_string(e.get("name")))
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| format!("Pista {}", id));

    let channel = as_string(e.get("channel"))
        .or_else(|| as_string(e.get("uploader")))
        .or_else(|| as_string(e.get("artist")));

    let duration_secs = e
        .get("duration")
        .and_then(Value::as_u64)
        .or_else(|| e.get("duration").and_then(Value::as_f64).map(|v| v as u64));

    let thumbnail = e
        .get("thumbnails")
        .and_then(Value::as_array)
        .and_then(|arr| arr.last())
        .and_then(|t| as_string(t.get("url")))
        .or_else(|| as_string(e.get("thumbnail")));

    Some(Track {
        index: 0,
        id,
        title,
        url,
        channel,
        duration_secs,
        thumbnail,
        published_at: parse_published_at(e),
    })
}

/// Convierte `upload_date` (YYYYMMDD) o `timestamp` (Unix) a YYYY-MM-DD.
fn parse_published_at(e: &Value) -> Option<String> {
    if let Some(raw) = as_string(e.get("upload_date")) {
        let digits: String = raw.chars().filter(|c| c.is_ascii_digit()).collect();
        if digits.len() == 8 {
            return Some(format!(
                "{}-{}-{}",
                &digits[0..4],
                &digits[4..6],
                &digits[6..8]
            ));
        }
    }
    let ts = e
        .get("timestamp")
        .and_then(Value::as_u64)
        .or_else(|| e.get("timestamp").and_then(Value::as_i64).map(|v| v as u64))?;
    let secs = std::time::UNIX_EPOCH.checked_add(std::time::Duration::from_secs(ts))?;
    let secs = secs.duration_since(std::time::UNIX_EPOCH).ok()?.as_secs();
    let days = secs / 86_400;
    // Algoritmo civil de Howard Hinnant para convertir días en fecha.
    let z = days + 719_468;
    let era = z / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = (mp as i64 + if mp < 10 { 3 } else { -9 }) as u64;
    let year = if m <= 2 { y + 1 } else { y };
    Some(format!("{:04}-{:02}-{:02}", year, m, d))
}

fn as_string(v: Option<&Value>) -> Option<String> {
    match v {
        Some(Value::String(s)) if !s.is_empty() => Some(s.clone()),
        Some(Value::Number(n)) => Some(n.to_string()),
        _ => None,
    }
}

fn extract_video_id(url: &str) -> Option<&str> {
    let marker = "v=";
    let start = url.find(marker)? + marker.len();
    let rest = &url[start..];
    let end = rest.find(['&', '#', '?', '/']).unwrap_or(rest.len());
    if end == 0 {
        None
    } else {
        Some(&rest[..end])
    }
}

/// Elimina videos repetidos por ID y reindexa.
pub fn dedupe(playlist: &mut Playlist) {
    let mut seen = HashSet::new();
    let mut unique = Vec::with_capacity(playlist.tracks.len());
    for track in playlist.tracks.drain(..) {
        if seen.insert(track.id.clone()) {
            unique.push(track);
        }
    }
    playlist.tracks = unique;
    reindex(&mut playlist.tracks);
}

fn reindex(tracks: &mut [Track]) {
    for (i, t) in tracks.iter_mut().enumerate() {
        t.index = i + 1;
    }
}

/// Combina varias fuentes en una sola lista, deduplicando y reindexando.
pub fn merge(mut playlists: Vec<Playlist>, source_urls: Vec<String>) -> Playlist {
    let mut tracks = Vec::new();
    let mut seen = HashSet::new();
    for p in playlists.drain(..) {
        for track in p.tracks {
            if seen.insert(track.id.clone()) {
                tracks.push(track);
            }
        }
    }
    reindex(&mut tracks);
    let kind = if tracks.len() == 1 {
        SourceKind::Video
    } else {
        SourceKind::Playlist
    };
    Playlist {
        source_url: source_urls.join(" | "),
        kind,
        id: None,
        title: None,
        channel: None,
        tracks,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn parses_single_video_dump() {
        let dump = json!({
            "id": "abc123",
            "title": "Mi cancion",
            "channel": "Artista",
            "duration": 120,
            "webpage_url": "https://music.youtube.com/watch?v=abc123"
        });
        let p = parse_dump(&dump, "https://music.youtube.com/watch?v=abc123");
        assert_eq!(p.kind, SourceKind::Video);
        assert_eq!(p.tracks.len(), 1);
        assert_eq!(p.tracks[0].id, "abc123");
        assert_eq!(p.tracks[0].title, "Mi cancion");
        assert_eq!(p.tracks[0].duration_secs, Some(120));
    }

    #[test]
    fn parses_playlist_and_dedupes() {
        let dump = json!({
            "id": "PL123",
            "title": "Mix",
            "entries": [
                {"id": "a", "title": "Uno", "url": "https://music.youtube.com/watch?v=a"},
                {"id": "b", "title": "Dos", "url": "https://music.youtube.com/watch?v=b"},
                {"id": "a", "title": "Uno repetido", "url": "https://music.youtube.com/watch?v=a"}
            ]
        });
        let mut p = parse_dump(&dump, "https://music.youtube.com/playlist?list=PL123");
        assert_eq!(p.kind, SourceKind::Playlist);
        assert_eq!(p.tracks.len(), 3);
        dedupe(&mut p);
        assert_eq!(p.tracks.len(), 2);
        assert_eq!(p.tracks[1].index, 2);
    }
}
