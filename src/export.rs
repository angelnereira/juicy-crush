//! Exportación local portable y metadatos ID3 (lectura/escritura) sin red.
//!
//! El M3U8 y todos los sidecars usan rutas **relativas** a la biblioteca para
//! que el paquete se pueda importar en otro equipo. La lectura/escritura de
//! ID3 se hace con `ffprobe`/`ffmpeg` (ya presentes), sin crates nuevos.

use anyhow::{bail, Context, Result};
use sanitize_filename::sanitize;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::fs;
use std::io::Read;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{SystemTime, UNIX_EPOCH};

use crate::model::Playlist;
use crate::store::Store;

/// Nombre del índice persistente de vínculos (dentro del root de biblioteca).
pub const LINK_INDEX_FILE: &str = ".juicy-crush/links.json";
const ID3_ORIGIN: &str = "mp3_file:id3";

fn unix_now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs()
}

/// Asersión de metadata con procedencia y confianza. Nunca sobrescribe la
/// edición del usuario: se conserva junto a los demás valores.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct MetadataAssertion {
    pub field: String,
    pub value: Value,
    pub origin: String,
    pub confidence: f64,
    pub observed_at: u64,
}

/// Referencia a una fuente de la misma pista (sin duplicarla).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct SourceRef {
    /// `youtube`, `mp3_file` u `import`.
    pub kind: String,
    /// Ruta relativa dentro de la biblioteca; nunca una ruta absoluta.
    pub file: Option<String>,
    pub sha256: Option<String>,
    pub size: Option<u64>,
    /// URL pública de procedencia, si la hubo; sin credenciales ni tokens.
    pub url: Option<String>,
    pub added_at: u64,
}

/// Vínculo persistente entre un `track_id` y su archivo local.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct TrackLink {
    pub track_id: String,
    pub file: String,
    pub sha256: String,
    pub size: u64,
    pub source_refs: Vec<SourceRef>,
    pub assertions: Vec<MetadataAssertion>,
    pub linked_at: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct LinkIndex {
    #[serde(default)]
    pub version: u8,
    #[serde(default)]
    pub tracks: HashMap<String, TrackLink>,
}

pub fn link_index_path(out_dir: &Path) -> PathBuf {
    out_dir.join(LINK_INDEX_FILE)
}

pub fn read_link_index(out_dir: &Path) -> LinkIndex {
    fs::read_to_string(link_index_path(out_dir))
        .ok()
        .and_then(|text| serde_json::from_str::<LinkIndex>(&text).ok())
        .unwrap_or_default()
}

/// Escritura atómica del índice: nunca deja un archivo a medias si se corta.
pub fn write_link_index(out_dir: &Path, index: &LinkIndex) -> Result<()> {
    let path = link_index_path(out_dir);
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent).context("No se pudo crear el índice de vínculos")?;
    }
    let tmp = path.with_extension("json.tmp");
    fs::write(&tmp, serde_json::to_string_pretty(index)?)
        .context("No se pudo guardar el índice")?;
    fs::rename(&tmp, &path).context("No se pudo finalizar el índice de vínculos")?;
    Ok(())
}

/// SHA-256 en streaming (archivos grandes no caben en memoria).
pub fn sha256_file(path: &Path) -> Result<String> {
    let mut file = fs::File::open(path).context("No se pudo leer el archivo")?;
    let mut hasher = Sha256::new();
    let mut buffer = [0u8; 64 * 1024];
    loop {
        let read = file
            .read(&mut buffer)
            .context("No se pudo leer el archivo")?;
        if read == 0 {
            break;
        }
        hasher.update(&buffer[..read]);
    }
    Ok(format!("{:x}", hasher.finalize()))
}

/// Copia el archivo a la biblioteca y verifica el SHA-256 de la copia.
/// El original **no** se borra (política de retención D5 sigue pendiente).
pub fn copy_verified(source: &Path, destination: &Path) -> Result<String> {
    if let Some(parent) = destination.parent() {
        fs::create_dir_all(parent).context("No se pudo crear la carpeta de biblioteca")?;
    }
    let expected = sha256_file(source)?;
    fs::copy(source, destination).context("No se pudo copiar el archivo a la biblioteca")?;
    let actual = sha256_file(destination)?;
    if expected != actual {
        bail!("La copia no coincide con el original; vuelve a intentarlo");
    }
    Ok(actual)
}

/// Ruta relativa con separadores `/`, sin rutas absolutas exportadas.
pub fn portable_relative(path: &Path, base: &Path) -> String {
    let relative = path.strip_prefix(base).unwrap_or(path);
    relative
        .components()
        .map(|c| c.as_os_str().to_string_lossy().into_owned())
        .collect::<Vec<_>>()
        .join("/")
}

/// Metadatos importados de ID3 como aserciones, nunca como verdad local.
#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ImportedMetadata {
    pub assertions: Vec<MetadataAssertion>,
    /// Ruta relativa a la biblioteca de la carátula derivada o placeholder.
    pub cover_file: Option<String>,
    pub cover_is_placeholder: bool,
}

fn assertion(field: &str, value: Value, confidence: f64) -> MetadataAssertion {
    MetadataAssertion {
        field: field.to_string(),
        value,
        origin: ID3_ORIGIN.to_string(),
        confidence,
        observed_at: unix_now(),
    }
}

fn tag_value(tags: Option<&Value>, keys: &[&str]) -> Option<String> {
    let tags = tags?;
    let map = tags.as_object()?;
    for key in keys {
        if let Some(value) = map.iter().find(|(k, _)| k.eq_ignore_ascii_case(key)) {
            let text = match value.1 {
                Value::String(s) => s.trim().to_string(),
                Value::Number(n) => n.to_string(),
                _ => continue,
            };
            if !text.is_empty() {
                return Some(text.chars().take(512).collect());
            }
        }
    }
    None
}

/// Lee ID3 localmente (`ffprobe`) y extrae la carátula con `ffmpeg`. Si no hay
/// carátula, genera un placeholder local: no se hace ningún fetch remoto.
pub fn read_id3(
    ffprobe: &Path,
    ffmpeg: &Path,
    audio: &Path,
    cover_dir: &Path,
    stem: &str,
) -> Result<ImportedMetadata> {
    let output = Command::new(ffprobe)
        .arg("-v")
        .arg("quiet")
        .arg("-print_format")
        .arg("json")
        .arg("-show_format")
        .arg(audio)
        .output()
        .context("No se pudo leer el archivo de audio")?;
    let probe: Value =
        serde_json::from_slice(&output.stdout).context("Respuesta de audio inesperada")?;
    let tags = probe.get("format").and_then(|f| f.get("tags"));

    let mut assertions = Vec::new();
    for (field, keys, confidence) in [
        ("title", &["title", "TIT2"][..], 0.75),
        ("artist", &["artist", "TPE1", "album_artist"][..], 0.75),
        ("album", &["album", "TALB"][..], 0.75),
        ("year", &["date", "year", "TYER", "TDRC"][..], 0.7),
        ("genre", &["genre", "TCON"][..], 0.6),
    ] {
        if let Some(value) = tag_value(tags, keys) {
            assertions.push(assertion(field, Value::String(value), confidence));
        }
    }
    if let Some(raw) = tag_value(tags, &["bpm", "TBPM"]) {
        if let Ok(bpm) = raw.parse::<f64>() {
            if bpm.is_finite() && bpm > 0.0 && bpm <= 400.0 {
                assertions.push(assertion("bpm", json!(bpm), 0.6));
            }
        }
    }
    if let Some(key) = tag_value(tags, &["key", "TKEY", "initialkey"]) {
        assertions.push(assertion(
            "musical_key",
            Value::String(key.to_uppercase()),
            0.6,
        ));
    }

    fs::create_dir_all(cover_dir).context("No se pudo crear la carpeta de portadas")?;
    let cover = cover_dir.join(format!("{}.cover.jpg", sanitize(stem)));
    let extracted = Command::new(ffmpeg)
        .args(["-y", "-v", "error", "-nostdin", "-i"])
        .arg(audio)
        .args([
            "-map",
            "0:v:0",
            "-frames:v",
            "1",
            "-c:v",
            "copy",
            "-f",
            "image2",
        ])
        .arg(&cover)
        .output()
        .map(|o| o.status.success() && cover.is_file())
        .unwrap_or(false);
    let mut cover_is_placeholder = false;
    if !extracted {
        // Placeholder generado localmente; no inventamos una carátula remota.
        let made = Command::new(ffmpeg)
            .args([
                "-y",
                "-v",
                "error",
                "-nostdin",
                "-f",
                "lavfi",
                "-i",
                "color=c=0x303030:s=300x300",
                "-frames:v",
                "1",
                "-q:v",
                "5",
            ])
            .arg(&cover)
            .output()
            .map(|o| o.status.success() && cover.is_file())
            .unwrap_or(false);
        cover_is_placeholder = made;
    }
    let cover_file = if cover.is_file() {
        let base = cover_dir.parent().unwrap_or(cover_dir);
        Some(portable_relative(&cover, base))
    } else {
        None
    };
    if let Some(relative) = &cover_file {
        assertions.push(assertion(
            "cover",
            Value::String(relative.clone()),
            if cover_is_placeholder { 0.3 } else { 0.8 },
        ));
    }

    Ok(ImportedMetadata {
        assertions,
        cover_file,
        cover_is_placeholder,
    })
}

/// Datos que se escriben en el MP3. `None` = no tocar esa etiqueta.
#[derive(Debug, Clone, Default)]
pub struct Id3WriteTags {
    pub title: Option<String>,
    pub artist: Option<String>,
    pub album: Option<String>,
    pub year: Option<String>,
    pub genre: Option<String>,
    pub bpm: Option<String>,
    pub musical_key: Option<String>,
    pub comment: Option<String>,
}

/// Escribe ID3v2.3 en un archivo **local**, sin red. Se graba en un temporal
/// junto al destino y se renombra de forma atómica; el original se conserva.
pub fn write_id3(
    ffmpeg: &Path,
    source: &Path,
    cover: Option<&Path>,
    tags: &Id3WriteTags,
    destination: &Path,
) -> Result<()> {
    let mut args: Vec<String> = vec![
        "-y".into(),
        "-v".into(),
        "error".into(),
        "-nostdin".into(),
        "-i".into(),
        source.to_string_lossy().into_owned(),
    ];
    if let Some(cover) = cover.filter(|p| p.is_file()) {
        args.push("-i".into());
        args.push(cover.to_string_lossy().into_owned());
        args.push("-map".into());
        args.push("0:a:0".into());
        args.push("-map".into());
        args.push("1:v:0".into());
        args.push("-c:v".into());
        args.push("copy".into());
        args.push("-disposition:v:0".into());
        args.push("attached_pic".into());
        args.push("-id3v2_version".into());
        args.push("3".into());
    } else {
        args.push("-map".into());
        args.push("0:a:0".into());
        args.push("-id3v2_version".into());
        args.push("3".into());
    }
    args.push("-c:a".into());
    args.push("copy".into());

    for (key, value) in [
        ("title", &tags.title),
        ("artist", &tags.artist),
        ("album", &tags.album),
        ("date", &tags.year),
        ("genre", &tags.genre),
        ("TBPM", &tags.bpm),
        ("TKEY", &tags.musical_key),
        ("comment", &tags.comment),
    ] {
        if let Some(value) = value.as_ref().filter(|v| !v.trim().is_empty()) {
            args.push("-metadata".into());
            args.push(format!(
                "{key}={}",
                value.trim().chars().take(512).collect::<String>()
            ));
        }
    }
    let parent = destination.parent().unwrap_or_else(|| Path::new("."));
    let tmp = parent.join(format!(
        ".{}.juicy-write.mp3",
        destination
            .file_name()
            .unwrap_or_default()
            .to_string_lossy()
    ));
    args.push("-f".into());
    args.push("mp3".into());
    args.push(tmp.to_string_lossy().into_owned());
    let output = Command::new(ffmpeg)
        .args(&args)
        .output()
        .context("No se pudo iniciar la escritura de metadatos")?;
    if !output.status.success() {
        let _ = fs::remove_file(&tmp);
        bail!("No se pudieron escribir los metadatos en el MP3");
    }
    fs::rename(&tmp, destination).context("No se pudo finalizar la escritura de metadatos")?;
    Ok(())
}

/// Escribe `playlist.json`, `playlist.m3u8` y sidecars con metadata portable.
pub async fn write_playlist_files(
    store: &Store,
    playlist: &Playlist,
    out_dir: &Path,
    playlist_subdir: bool,
) -> Result<Vec<PathBuf>> {
    let base = if playlist_subdir {
        match playlist.title.as_ref() {
            Some(t) => out_dir.join(sanitize(t.trim())),
            None => out_dir.to_path_buf(),
        }
    } else {
        out_dir.to_path_buf()
    };
    tokio::fs::create_dir_all(&base).await?;

    let data = store.snapshot().await;
    let links = read_link_index(out_dir);
    let analyses = crate::http::analysis::read_sidecars(out_dir);
    let mut analysis_by_id: HashMap<String, &crate::http::analysis::AnalysisResult> =
        HashMap::new();
    for analysis in &analyses {
        analysis_by_id.insert(analysis.track_id.clone(), analysis);
    }
    let mut written = Vec::new();

    let mut entries = Vec::new();
    for track in &playlist.tracks {
        let stored = data
            .playlists
            .values()
            .flat_map(|p| p.tracks.iter())
            .find(|t| t.id == track.id);

        let stem = track.file_stem();
        let mp3 = ["max", "optimized"]
            .iter()
            .map(|sub| base.join(sub).join(format!("{stem}.mp3")))
            .find(|p| p.exists())
            .unwrap_or_else(|| base.join(format!("{stem}.mp3")));
        let file = portable_relative(&mp3, &base);
        let link = links.tracks.get(&track.id);
        let analysis = analysis_by_id.get(&track.id).copied();

        let info = json!({
            "index": track.index,
            "id": track.id,
            "title": track.title,
            "channel": track.channel,
            "url": track.url,
            "duration_secs": track.duration_secs,
            "file": file,
            "sha256": link.map(|l| l.sha256.clone()),
            "bpm": stored.and_then(|s| s.bpm),
            "musical_key": stored.and_then(|s| s.musical_key.clone()),
            "analysis": analysis.map(|a| json!({
                "analyzer_version": a.analyzer_version,
                "bpm": a.bpm,
                "musical_key": a.musical_key,
                "scale": a.scale,
                "confidence": a.confidence,
            })),
            "analysis_version": analysis.map(|a| a.analyzer_version.clone()),
            "genre": stored.and_then(|s| s.genre.clone()),
            "notes": stored.and_then(|s| s.notes.clone()),
            "published_at": stored.and_then(|s| s.published_at.clone()),
            "auto_tags": stored.map(|s| s.auto_tags.clone()).unwrap_or_default(),
            "metrics": stored.and_then(|s| s.metrics.clone()),
            "tags": stored.and_then(|s| s.tags.clone())
                .or_else(|| data.tags.get(&track.id).cloned())
                .unwrap_or_default(),
            "cue_points": stored.map(|s| s.cue_points.clone()).unwrap_or_default(),
            "lyrics": stored.and_then(|s| s.lyrics.clone()),
            "source_refs": link.map(|l| l.source_refs.clone()).unwrap_or_default(),
            "metadata_assertions": link.map(|l| l.assertions.clone()).unwrap_or_default(),
        });

        let info_path = base.join(format!("{stem}.info.json"));
        tokio::fs::write(
            &info_path,
            serde_json::to_string_pretty(&info).context("info JSON")?,
        )
        .await?;
        written.push(info_path);

        if let Some(lyrics) = stored.and_then(|s| s.lyrics.clone()) {
            let lyrics_path = base.join(format!("{stem}.lyrics.txt"));
            tokio::fs::write(&lyrics_path, lyrics).await?;
            written.push(lyrics_path);
        }

        entries.push(json!({
            "index": track.index,
            "id": track.id,
            "title": track.title,
            "file": file,
            "duration_secs": track.duration_secs,
            "bpm": stored.and_then(|s| s.bpm),
            "musical_key": stored.and_then(|s| s.musical_key.clone()),
            "analysis_version": analysis.map(|a| a.analyzer_version.clone()),
            "sha256": link.map(|l| l.sha256.clone()),
            "tags": stored.and_then(|s| s.tags.clone()).unwrap_or_default(),
        }));
    }

    let manifest = json!({
        "id": playlist.id,
        "title": playlist.title,
        "source_url": playlist.source_url,
        "kind": playlist.kind,
        "track_count": playlist.tracks.len(),
        "format": "juicy-crush-portable-v1",
        "tracks": entries,
    });
    let json_path = base.join("playlist.json");
    tokio::fs::write(
        &json_path,
        serde_json::to_string_pretty(&manifest).context("playlist JSON")?,
    )
    .await?;
    written.push(json_path);

    let mut m3u = String::from("#EXTM3U\n");
    for track in &playlist.tracks {
        let stem = track.file_stem();
        let mp3 = ["max", "optimized"]
            .iter()
            .map(|sub| base.join(sub).join(format!("{stem}.mp3")))
            .find(|p| p.exists())
            .unwrap_or_else(|| base.join(format!("{stem}.mp3")));
        let file = portable_relative(&mp3, &base);
        m3u.push_str(&format!(
            "#EXTINF:{},{}\n{}\n",
            track.duration_secs.map(|d| d as i64).unwrap_or(-1),
            track.title,
            file
        ));
    }
    let m3u_path = base.join("playlist.m3u8");
    tokio::fs::write(&m3u_path, m3u).await?;
    written.push(m3u_path);

    Ok(written)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{SourceKind, Track};

    fn sample_mp3() -> Option<PathBuf> {
        let ffmpeg = PathBuf::from("/usr/bin/ffmpeg");
        if !ffmpeg.is_file() {
            return None;
        }
        let dir = std::env::temp_dir().join(format!("juicy-id3-test-{}", std::process::id()));
        let file = dir.join("sample.mp3");
        if file.is_file() {
            return Some(file);
        }
        fs::create_dir_all(&dir).ok()?;
        let ok = Command::new(&ffmpeg)
            .args([
                "-y",
                "-v",
                "error",
                "-f",
                "lavfi",
                "-i",
                "sine=frequency=440:duration=1",
                "-c:a",
                "libmp3lame",
                "-q:a",
                "9",
            ])
            .arg(&file)
            .output()
            .map(|o| o.status.success())
            .unwrap_or(false);
        if ok {
            Some(file)
        } else {
            None
        }
    }

    #[test]
    fn sha256_and_link_index_roundtrip() {
        let dir = std::env::temp_dir().join(format!("juicy-links-test-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let file = dir.join("a.mp3");
        fs::write(&file, b"contenido").unwrap();
        let hash = sha256_file(&file).unwrap();
        assert_eq!(hash.len(), 64);
        let link = TrackLink {
            track_id: "t1".into(),
            file: "a.mp3".into(),
            sha256: hash.clone(),
            size: 9,
            source_refs: vec![SourceRef {
                kind: "mp3_file".into(),
                file: Some("a.mp3".into()),
                sha256: Some(hash.clone()),
                size: Some(9),
                url: None,
                added_at: 1,
            }],
            assertions: vec![],
            linked_at: 1,
        };
        let mut index = LinkIndex::default();
        index.tracks.insert("t1".into(), link.clone());
        write_link_index(&dir, &index).unwrap();
        assert_eq!(read_link_index(&dir).tracks.get("t1"), Some(&link));
        fs::remove_dir_all(dir).ok();
    }

    #[test]
    fn id3_write_then_read_is_local() {
        let Some(source) = sample_mp3() else {
            return; // ffmpeg sin codificador mp3: se omita sin inventar resultados.
        };
        let ffmpeg = PathBuf::from("/usr/bin/ffmpeg");
        let ffprobe = PathBuf::from("/usr/bin/ffprobe");
        let dir = source.parent().unwrap().to_path_buf();
        let destination = dir.join("tagged.mp3");
        write_id3(
            &ffmpeg,
            &source,
            None,
            &Id3WriteTags {
                title: Some("Título de prueba".into()),
                artist: Some("Artista".into()),
                bpm: Some("126".into()),
                musical_key: Some("8A".into()),
                ..Default::default()
            },
            &destination,
        )
        .unwrap();
        let imported = read_id3(&ffprobe, &ffmpeg, &destination, &dir, "tagged").unwrap();
        assert!(imported.assertions.iter().any(|a| {
            a.field == "title"
                && a.value.as_str() == Some("Título de prueba")
                && a.origin == ID3_ORIGIN
        }));
        assert!(imported
            .assertions
            .iter()
            .any(|a| a.field == "bpm" && a.value.as_f64() == Some(126.0)));
        assert!(imported.assertions.iter().any(|a| a.field == "musical_key"));
        fs::remove_dir_all(dir).ok();
    }

    #[tokio::test]
    async fn exported_paths_are_relative() {
        let dir = std::env::temp_dir().join(format!("juicy-export-test-{}", std::process::id()));
        fs::create_dir_all(dir.join("max")).unwrap();
        let mp3 = dir.join("max").join("01 - Canción.mp3");
        fs::write(&mp3, b"x").unwrap();
        let store = Store::open(dir.join("state.json")).await.unwrap();
        let playlist = Playlist {
            source_url: "https://example.invalid/playlist".into(),
            kind: SourceKind::Playlist,
            id: Some("p1".into()),
            title: Some("Lista".into()),
            channel: None,
            tracks: vec![Track {
                index: 1,
                id: "t1".into(),
                title: "Canción".into(),
                url: "https://example.invalid/watch?v=1".into(),
                channel: None,
                duration_secs: Some(3),
                thumbnail: None,
                published_at: None,
            }],
        };
        let files = write_playlist_files(&store, &playlist, &dir, false)
            .await
            .unwrap();
        assert_eq!(files.len(), 3);
        let m3u = fs::read_to_string(dir.join("playlist.m3u8")).unwrap();
        assert!(m3u.contains("max/01 - Canción.mp3"));
        assert!(!m3u.contains(dir.to_string_lossy().as_ref()));
        let info: Value =
            serde_json::from_str(&fs::read_to_string(dir.join("01 - Canción.info.json")).unwrap())
                .unwrap();
        assert_eq!(info["file"], "max/01 - Canción.mp3");
        assert!(info.get("analysis_version").is_some());
        assert!(info.get("cue_points").is_some());
        fs::remove_dir_all(dir).ok();
    }
}
