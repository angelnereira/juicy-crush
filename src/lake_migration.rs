//! Migración de bibliotecas con audio repartido en subcarpetas a Music Lake.
//!
//! Contrato público (todo `path_rel` es relativo a la raíz de la biblioteca y
//! usa `/`; ningún DTO, mensaje ni archivo escrito expone rutas absolutas,
//! IPs, tokens ni URIs absolutas):
//! - `inventory(library_root, out_dir) -> MigrationPlan`: escaneo recursivo de
//!   audio (`AUDIO_EXTENSIONS`), ignorando `MusicLake/` y `.juicy-crush/`,
//!   SHA-256 en streaming, agrupación por contenido, ruta canónica y captura
//!   del contenido original de índices/sidecars para rollback.
//! - `apply(plan, lake, library_root, out_dir, state_path) -> MigrationReport`:
//!   escribe PRIMERO el journal atómico de rollback, llama a `MusicLake::place`
//!   por contenido único y `add_reference` por Track ID, reescribe índices,
//!   sidecars y `state.json` a la ruta canónica relativa, mueve los originales
//!   a `.juicy-crush/migration-backup/<path_rel>` y guarda el reporte en
//!   `.juicy-crush/lake-migration-report.json`. Idempotente: una segunda
//!   ejecución devuelve `applied: 0` sin tocar el journal.
//! - `rollback(library_root, out_dir)`: restaura originales, índices, sidecars
//!   y estado desde el journal, elimina las entradas del lago añadidas y borra
//!   el journal.
//!
//! El Track ID estable cuando no hay vínculo en `links.json` es
//! `lake:<primeros 16 hex del SHA-256>`. ADR-00Y: aquí nunca se descarga audio
//! de YouTube; sólo se mueven archivos locales del usuario ya existentes.

use anyhow::{bail, Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::fs;
use std::path::{Component, Path, PathBuf};

use crate::acquisition;
use crate::export;
use crate::music_lake::{LakeEntry, MusicLake, LAKE_DIR, LAKE_INDEX_FILE};
use crate::store;

pub const PLAN_VERSION: u8 = 1;
/// Journal de rollback, relativo a la raíz de la biblioteca.
pub const ROLLBACK_JOURNAL_FILE: &str = ".juicy-crush/lake-migration-rollback.json";
/// Reporte de la última ejecución, relativo a la raíz de la biblioteca.
pub const MIGRATION_REPORT_FILE: &str = ".juicy-crush/lake-migration-report.json";
/// Respaldo de los originales (no se borran: son el rollback).
pub const BACKUP_DIR: &str = ".juicy-crush/migration-backup";
pub const AUDIO_EXTENSIONS: [&str; 7] = ["mp3", "wav", "flac", "m4a", "aac", "ogg", "aiff"];

/// Un archivo de audio hallado fuera del lago.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct AudioFile {
    /// Ruta relativa a la raíz de la biblioteca, con `/`.
    pub path_rel: String,
    pub sha256: String,
    pub size: u64,
    pub ext: String,
}

/// Un contenido único (un SHA-256 = una copia física en el lago).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct UniqueContent {
    pub sha256: String,
    pub ext: String,
    pub size: u64,
    /// `MusicLake/<sha256>.<ext>`; relativa a la raíz de la biblioteca.
    pub canonical_rel: String,
    /// Rutas originales que compartían este contenido (duplicados).
    pub sources: Vec<String>,
}

/// Referencia por Track ID que se registrará en el lago.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct TrackRef {
    pub track_id: String,
    pub sha256: String,
    pub canonical_rel: String,
}

/// Cómo se reescribe (o sólo se respalda) un archivo de índice/sidecar.
#[derive(Debug, Clone, Copy, Default, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum FileKind {
    /// JSON portable: se reescriben las rutas de audio y las absolutas.
    #[default]
    Json,
    /// Playlist M3U8: se reescriben las líneas de audio.
    M3u8,
    /// `state.json`: `playlists.*.tracks[*].url` con esquema `file:`.
    State,
    /// Índice del lago: sólo se captura para rollback (`add_reference` lo escribe).
    LakeIndex,
}

/// Captura del contenido original de un archivo para el rollback.
/// `content: None` significa que no existía (rollback lo elimina).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct FileSnapshot {
    /// Relativa a la raíz de la biblioteca; puede usar `..` para estado externo.
    pub path_rel: String,
    pub content: Option<String>,
    #[serde(default)]
    pub kind: FileKind,
}

/// Inventario completo previo a la migración. Serializable, sin rutas absolutas.
#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct MigrationPlan {
    #[serde(default)]
    pub version: u8,
    #[serde(default)]
    pub audio: Vec<AudioFile>,
    #[serde(default)]
    pub unique: Vec<UniqueContent>,
    #[serde(default)]
    pub duplicates_avoided: usize,
    #[serde(default)]
    pub references: Vec<TrackRef>,
    /// Índices/sidecars a reescribir, con su contenido original capturado.
    #[serde(default)]
    pub files: Vec<FileSnapshot>,
}

/// Conteos de la ejecución; se guarda en `.juicy-crush/lake-migration-report.json`.
#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct MigrationReport {
    #[serde(default)]
    pub version: u8,
    #[serde(default)]
    pub scanned: usize,
    #[serde(default)]
    pub unique: usize,
    #[serde(default)]
    pub duplicates_avoided: usize,
    #[serde(default)]
    pub references: usize,
    #[serde(default)]
    pub rewritten: usize,
    /// Originales movidos al respaldo; 0 en la segunda ejecución.
    #[serde(default)]
    pub applied: usize,
    #[serde(default)]
    pub errors: usize,
    /// Mensajes genéricos, sin rutas absolutas ni datos sensibles.
    #[serde(default)]
    pub error_messages: Vec<String>,
}

/// Diario atómico de rollback, escrito antes de cualquier otra mutación.
#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct RollbackJournal {
    #[serde(default)]
    pub version: u8,
    #[serde(default)]
    pub files: Vec<FileSnapshot>,
    /// Rutas originales de los audio movidos al respaldo.
    #[serde(default)]
    pub moved: Vec<String>,
    /// Entradas canónicas del lago que esta migración añadió.
    #[serde(default)]
    pub lake_entries: Vec<String>,
}

// ---------------------------------------------------------------------------
// Rutas: siempre relativas con `/` en los DTO; absolutos sólo internamente.
// ---------------------------------------------------------------------------

fn lexical_normalize(path: &Path) -> Vec<String> {
    let absolute = path.is_absolute();
    let mut parts: Vec<String> = Vec::new();
    for c in path.components() {
        match c {
            Component::RootDir | Component::Prefix(_) | Component::CurDir => {}
            Component::ParentDir => {
                if parts.last().map(|p| p != "..").unwrap_or(false) {
                    parts.pop();
                } else if !absolute {
                    parts.push("..".into());
                }
            }
            Component::Normal(s) => parts.push(s.to_string_lossy().into_owned()),
        }
    }
    parts
}

fn lexical_absolute(path: &Path, base: &Path) -> Vec<String> {
    let joined = if path.is_absolute() {
        lexical_normalize(path)
    } else {
        let mut parts = lexical_normalize(base);
        parts.extend(lexical_normalize(path));
        parts
    };
    // Segunda pasada para resolver los `..` aportados por el sufijo.
    let mut out: Vec<String> = Vec::new();
    for part in joined {
        if part == ".." {
            if out.last().map(|p| p != "..").unwrap_or(false) {
                out.pop();
            }
        } else {
            out.push(part);
        }
    }
    out
}

fn absolute(path: &Path) -> PathBuf {
    if let Ok(canon) = fs::canonicalize(path) {
        return canon;
    }
    let cwd = std::env::current_dir().unwrap_or_else(|_| PathBuf::from("/"));
    PathBuf::from("/").join(lexical_absolute(path, &cwd).join("/"))
}

/// Ruta portable con `/`, calculada entre dos rutas absolutas lógicas.
fn relative_path(path: &Path, base: &Path) -> String {
    let p = lexical_absolute(path, base);
    let b = lexical_absolute(base, base);
    let mut common = 0;
    while common < p.len() && common < b.len() && p[common] == b[common] {
        common += 1;
    }
    let mut parts = vec!["..".to_string(); b.len() - common];
    parts.extend_from_slice(&p[common..]);
    parts.join("/")
}

fn norm_key(s: &str) -> String {
    let path = Path::new(s);
    let parts = lexical_normalize(path);
    if path.is_absolute() {
        format!("/{}", parts.join("/"))
    } else {
        parts.join("/")
    }
}

fn join_rel(base: &Path, rel: &str) -> Result<PathBuf> {
    if rel.trim().is_empty() || Path::new(rel).is_absolute() {
        bail!("Ruta relativa no válida");
    }
    Ok(base.join(PathBuf::from(rel)))
}

/// Como `join_rel`, pero confinado a `base` (sin componentes `..`).
fn join_confined(base: &Path, rel: &str) -> Result<PathBuf> {
    if Path::new(rel)
        .components()
        .any(|c| matches!(c, Component::ParentDir))
    {
        bail!("La ruta se sale de la biblioteca");
    }
    join_rel(base, rel)
}

fn parent_rel(rel: &str) -> String {
    rel.rsplit_once('/')
        .map(|(p, _)| p)
        .unwrap_or("")
        .to_string()
}

fn is_audio(path: &Path) -> bool {
    path.extension()
        .and_then(|e| e.to_str())
        .map(|e| AUDIO_EXTENSIONS.contains(&e.to_ascii_lowercase().as_str()))
        .unwrap_or(false)
}

fn clean_ext(path: &Path) -> String {
    path.extension()
        .and_then(|e| e.to_str())
        .map(|e| e.trim().trim_start_matches('.').to_ascii_lowercase())
        .filter(|e| !e.is_empty() && e.len() <= 8 && e.bytes().all(|b| b.is_ascii_alphanumeric()))
        .unwrap_or_else(|| "mp3".to_string())
}

fn is_index_file(name: &str) -> bool {
    matches!(
        name,
        "links.json" | "playlist.json" | "playlist.m3u8" | "manifest.json" | "integrity.json"
    ) || name.ends_with(".info.json")
}

fn snapshot(path_rel: &str, path: &Path, kind: FileKind) -> FileSnapshot {
    FileSnapshot {
        path_rel: path_rel.to_string(),
        content: fs::read_to_string(path).ok(),
        kind,
    }
}

/// Escritura atómica (temporal + rename), igual que los índices existentes.
fn atomic_write(path: &Path, content: &str) -> Result<()> {
    let parent = path.parent().unwrap_or_else(|| Path::new("."));
    fs::create_dir_all(parent).context("No se pudo crear la carpeta de índices")?;
    let name = path.file_name().unwrap_or_default().to_string_lossy();
    let tmp = parent.join(format!(".{name}.{}.tmp", uuid::Uuid::new_v4()));
    let written = fs::write(&tmp, content).and_then(|_| fs::rename(&tmp, path));
    if written.is_err() {
        let _ = fs::remove_file(&tmp);
    }
    written.context("No se pudo guardar el archivo de índice")
}

fn stable_track_id(sha256: &str) -> String {
    format!("lake:{}", &sha256[..16.min(sha256.len())])
}

// ---------------------------------------------------------------------------
// Inventario
// ---------------------------------------------------------------------------

fn walk(
    dir: &Path,
    rel: &str,
    audio: &mut Vec<AudioFile>,
    sidecars: &mut Vec<String>,
) -> Result<()> {
    let mut entries: Vec<_> = fs::read_dir(dir)
        .context("No se pudo leer la biblioteca")?
        .filter_map(|e| e.ok())
        .collect();
    entries.sort_by_key(|e| e.file_name());
    for entry in entries {
        let name = entry.file_name().to_string_lossy().into_owned();
        let child_rel = if rel.is_empty() {
            name.clone()
        } else {
            format!("{rel}/{name}")
        };
        let kind = entry
            .file_type()
            .context("No se pudo inspeccionar la biblioteca")?;
        if kind.is_dir() {
            // El lago y el estado interno no son audio que migrar; los symlinks
            // a directorios tampoco se siguen (G4).
            if name == LAKE_DIR || name == ".juicy-crush" {
                continue;
            }
            walk(&entry.path(), &child_rel, audio, sidecars)?;
        } else if kind.is_file() {
            let path = entry.path();
            if is_audio(&path) {
                audio.push(AudioFile {
                    sha256: export::sha256_file(&path).context("No se pudo leer el audio")?,
                    size: entry.metadata().map(|m| m.len()).unwrap_or(0),
                    ext: clean_ext(&path),
                    path_rel: child_rel,
                });
            } else if is_index_file(&name) {
                sidecars.push(child_rel);
            }
        }
    }
    Ok(())
}

/// Escaneo recursivo, SHA-256 en streaming y agrupación de duplicados.
pub fn inventory(library_root: &Path, out_dir: &Path) -> Result<MigrationPlan> {
    let root = absolute(library_root);
    if !root.is_dir() {
        bail!("La biblioteca no está disponible");
    }
    let out = absolute(out_dir);
    let mut audio = Vec::new();
    let mut sidecars = Vec::new();
    walk(&root, "", &mut audio, &mut sidecars)?;
    audio.sort_by(|a, b| a.path_rel.cmp(&b.path_rel));
    sidecars.sort();

    let mut grouped: BTreeMap<String, UniqueContent> = BTreeMap::new();
    for file in &audio {
        grouped
            .entry(file.sha256.clone())
            .or_insert_with(|| UniqueContent {
                sha256: file.sha256.clone(),
                ext: file.ext.clone(),
                size: file.size,
                canonical_rel: format!("{LAKE_DIR}/{}.{}", file.sha256, file.ext),
                sources: Vec::new(),
            })
            .sources
            .push(file.path_rel.clone());
    }
    let unique: Vec<UniqueContent> = grouped.into_values().collect();
    let duplicates_avoided = audio.len().saturating_sub(unique.len());

    let resolver = Resolver::new(&audio, &unique, &root, &out);
    let out_rel = relative_path(&out, &root);
    let links_path = export::link_index_path(&out);
    let links_rel = relative_path(&links_path, &root);

    // `links.json` vive en `.juicy-crush/` (fuera del escaneo de audio), pero
    // se captura igual que los sidecars para poder reescribirlo y revertirlo.
    let mut files = vec![snapshot(&links_rel, &links_path, FileKind::Json)];
    for rel in &sidecars {
        let kind = if rel.ends_with(".m3u8") {
            FileKind::M3u8
        } else {
            FileKind::Json
        };
        files.push(snapshot(rel, &join_rel(&root, rel)?, kind));
    }
    files.sort_by(|a, b| a.path_rel.cmp(&b.path_rel));

    let links = export::read_link_index(&out);
    let references = references_from(&unique, &links, &resolver, &out_rel);
    Ok(MigrationPlan {
        version: PLAN_VERSION,
        audio,
        unique,
        duplicates_avoided,
        references,
        files,
    })
}

// ---------------------------------------------------------------------------
// Resolución de rutas de los índices/sidecars a la ruta canónica
// ---------------------------------------------------------------------------

struct Resolver {
    root: PathBuf,
    by_rel: HashMap<String, String>,
    by_abs: HashMap<String, String>,
    by_hash: HashMap<String, String>,
    basenames: HashMap<String, Vec<String>>,
}

impl Resolver {
    fn new(audio: &[AudioFile], unique: &[UniqueContent], root: &Path, out: &Path) -> Self {
        let by_hash: HashMap<String, String> = unique
            .iter()
            .map(|u| (u.sha256.clone(), u.canonical_rel.clone()))
            .collect();
        let mut by_rel = HashMap::new();
        let mut by_abs = HashMap::new();
        let mut basenames: HashMap<String, Vec<(String, String)>> = HashMap::new();
        let canonical_of = |hash: &str| by_hash.get(hash).cloned();
        for file in audio {
            let Some(canonical) = canonical_of(&file.sha256) else {
                continue;
            };
            by_rel.insert(norm_key(&file.path_rel), canonical.clone());
            for abs in [root.join(&file.path_rel), out.join(&file.path_rel)] {
                by_abs.insert(norm_key(&abs.to_string_lossy()), canonical.clone());
            }
            let name = Path::new(&file.path_rel)
                .file_name()
                .unwrap_or_default()
                .to_string_lossy()
                .into_owned();
            basenames
                .entry(name)
                .or_default()
                .push((file.path_rel.clone(), canonical));
        }
        for u in unique {
            by_rel.insert(norm_key(&u.canonical_rel), u.canonical_rel.clone());
            by_abs.insert(
                norm_key(&root.join(&u.canonical_rel).to_string_lossy()),
                u.canonical_rel.clone(),
            );
        }
        // Preferencia determinista: `max/` antes que otras variantes de calidad
        // cuando un sidecar sólo guarda el nombre del archivo.
        let quality = |rel: &str| u8::from(!rel.contains("/max/"));
        let basenames: HashMap<String, Vec<String>> = basenames
            .into_iter()
            .map(|(name, mut list)| {
                list.sort_by(|a, b| {
                    quality(&a.0)
                        .cmp(&quality(&b.0))
                        .then_with(|| a.0.cmp(&b.0))
                });
                let mut canonical = Vec::new();
                for (_, entry) in list {
                    if !canonical.contains(&entry) {
                        canonical.push(entry);
                    }
                }
                (name, canonical)
            })
            .collect();
        Self {
            root: root.to_path_buf(),
            by_rel,
            by_abs,
            by_hash,
            basenames,
        }
    }

    fn looks_like_path(s: &str) -> bool {
        s.starts_with('/') || s.starts_with("file:") || s.contains('/') || is_audio(Path::new(s))
    }

    /// Devuelve la ruta canónica (o `file://<canónica>` si había esquema).
    fn resolve(&self, raw: &str, dir_rel: &str, hash_hint: Option<&str>) -> Option<String> {
        let s = raw.trim();
        if s.is_empty() {
            return None;
        }
        let (scheme, rest) = if let Some(r) = s.strip_prefix("file://") {
            (true, r)
        } else if let Some(r) = s.strip_prefix("file:") {
            (true, r)
        } else {
            (false, s)
        };
        if rest.starts_with("http://") || rest.starts_with("https://") {
            return None;
        }
        if let Some(hash) = hash_hint.filter(|_| Self::looks_like_path(rest)) {
            if let Some(canonical) = self.by_hash.get(hash) {
                return Some(format_canonical(scheme, canonical));
            }
        }
        let key = norm_key(rest);
        let candidate = if Path::new(rest).is_absolute() {
            self.by_abs.get(&key)
        } else {
            self.by_rel.get(&key).or_else(|| {
                let joined = if dir_rel.is_empty() {
                    key.clone()
                } else {
                    norm_key(&format!("{dir_rel}/{key}"))
                };
                self.by_rel.get(&joined)
            })
        };
        let canonical = candidate.cloned().or_else(|| {
            if !is_audio(Path::new(rest)) {
                return None;
            }
            let name = Path::new(rest)
                .file_name()
                .unwrap_or_default()
                .to_string_lossy()
                .into_owned();
            self.basenames.get(&name).and_then(|v| v.first().cloned())
        });
        canonical.map(|c| format_canonical(scheme, &c))
    }

    /// Reescribe una cadena de un JSON/M3U8 si apunta a audio migrado o si es
    /// una ruta absoluta residual (los JSON nunca quedan con rutas absolutas).
    fn rewrite_string(&self, s: &str, dir_rel: &str, hash_hint: Option<&str>) -> Option<String> {
        if s.starts_with("http://") || s.starts_with("https://") {
            return None;
        }
        if let Some(canonical) = self.resolve(s, dir_rel, hash_hint) {
            return Some(canonical);
        }
        if Path::new(s).is_absolute() {
            let rel = relative_path(Path::new(s), &self.root);
            if rel != s {
                return Some(rel);
            }
        }
        if let Some(rest) = s
            .strip_prefix("file://")
            .filter(|r| Path::new(r).is_absolute())
        {
            let rel = relative_path(Path::new(rest), &self.root);
            return Some(format!("file://{rel}"));
        }
        None
    }
}

fn format_canonical(scheme: bool, canonical: &str) -> String {
    if scheme {
        format!("file://{canonical}")
    } else {
        canonical.to_string()
    }
}

fn references_from(
    unique: &[UniqueContent],
    links: &export::LinkIndex,
    resolver: &Resolver,
    out_rel: &str,
) -> Vec<TrackRef> {
    let mut ids: BTreeMap<String, BTreeSet<String>> = BTreeMap::new();
    let mut keys: Vec<_> = links.tracks.keys().cloned().collect();
    keys.sort();
    for track_id in keys {
        let link = &links.tracks[&track_id];
        let canonical = resolver
            .by_hash
            .get(&link.sha256)
            .cloned()
            .or_else(|| resolver.resolve(&link.file, out_rel, None))
            .or_else(|| {
                link.source_refs.iter().find_map(|source| {
                    source
                        .file
                        .as_deref()
                        .and_then(|file| resolver.resolve(file, out_rel, source.sha256.as_deref()))
                })
            });
        if let Some(canonical) = canonical {
            if let Some(content) = unique.iter().find(|u| u.canonical_rel == canonical) {
                ids.entry(content.sha256.clone())
                    .or_default()
                    .insert(track_id);
            }
        }
    }
    let mut out = Vec::new();
    for content in unique {
        match ids.get(&content.sha256) {
            Some(set) if !set.is_empty() => {
                for track_id in set {
                    out.push(TrackRef {
                        track_id: track_id.clone(),
                        sha256: content.sha256.clone(),
                        canonical_rel: content.canonical_rel.clone(),
                    });
                }
            }
            _ => out.push(TrackRef {
                track_id: stable_track_id(&content.sha256),
                sha256: content.sha256.clone(),
                canonical_rel: content.canonical_rel.clone(),
            }),
        }
    }
    out
}

// ---------------------------------------------------------------------------
// Reescritura de índices, sidecars y estado
// ---------------------------------------------------------------------------

fn rewrite_value(value: &mut Value, resolver: &Resolver, dir_rel: &str, changed: &mut bool) {
    match value {
        Value::String(s) => {
            if let Some(new) = resolver.rewrite_string(s, dir_rel, None) {
                if new != *s {
                    *s = new;
                    *changed = true;
                }
            }
        }
        Value::Array(items) => {
            for item in items {
                rewrite_value(item, resolver, dir_rel, changed);
            }
        }
        Value::Object(map) => {
            let hint = map
                .get("sha256")
                .and_then(Value::as_str)
                .map(str::to_string);
            for (_, entry) in map.iter_mut() {
                if let Value::String(s) = entry {
                    if let Some(new) = resolver.rewrite_string(s, dir_rel, hint.as_deref()) {
                        if new != *s {
                            *s = new;
                            *changed = true;
                        }
                    }
                } else {
                    rewrite_value(entry, resolver, dir_rel, changed);
                }
            }
        }
        _ => {}
    }
}

fn rewrite_json(text: &str, resolver: &Resolver, dir_rel: &str) -> Result<String> {
    let Ok(mut value) = serde_json::from_str::<Value>(text) else {
        return Ok(text.to_string());
    };
    let mut changed = false;
    rewrite_value(&mut value, resolver, dir_rel, &mut changed);
    if !changed {
        return Ok(text.to_string());
    }
    Ok(serde_json::to_string_pretty(&value)?)
}

fn rewrite_m3u(text: &str, resolver: &Resolver, dir_rel: &str) -> String {
    let trailing = text.ends_with('\n');
    let mut changed = false;
    let mut lines: Vec<String> = Vec::new();
    for line in text.lines() {
        if line.starts_with('#') || line.trim().is_empty() {
            lines.push(line.to_string());
            continue;
        }
        let new = resolver
            .rewrite_string(line, dir_rel, None)
            .unwrap_or_else(|| line.to_string());
        if new != line {
            changed = true;
        }
        lines.push(new);
    }
    if !changed {
        return text.to_string();
    }
    let mut out = lines.join("\n");
    if trailing {
        out.push('\n');
    }
    out
}

/// `TrackLink.file` y `SourceRef.file` a la ruta canónica; los contenidos sin
/// vínculo reciben un Track ID estable derivado del hash.
fn rewrite_links(
    index: &mut export::LinkIndex,
    plan: &MigrationPlan,
    resolver: &Resolver,
    out_rel: &str,
) -> bool {
    let mut changed = false;
    let mut keys: Vec<_> = index.tracks.keys().cloned().collect();
    keys.sort();
    for track_id in keys {
        let link = index.tracks.get_mut(&track_id).expect("clave ordenada");
        let canonical = resolver
            .by_hash
            .get(&link.sha256)
            .cloned()
            .or_else(|| resolver.resolve(&link.file, out_rel, None))
            .or_else(|| {
                link.source_refs.iter().find_map(|source| {
                    source
                        .file
                        .as_deref()
                        .and_then(|file| resolver.resolve(file, out_rel, source.sha256.as_deref()))
                })
            });
        let Some(canonical) = canonical else { continue };
        if link.file != canonical {
            link.file = canonical.clone();
            changed = true;
        }
        for source in &mut link.source_refs {
            let matches = source.sha256.as_deref().map(|h| canonical.contains(h)) == Some(true)
                || source
                    .file
                    .as_deref()
                    .and_then(|file| resolver.resolve(file, out_rel, source.sha256.as_deref()))
                    .as_deref()
                    == Some(canonical.as_str());
            if matches && source.file.as_deref() != Some(canonical.as_str()) {
                source.file = Some(canonical.clone());
                changed = true;
            }
        }
    }
    // Sólo los contenidos sin vínculo previo reciben el ID estable derivado
    // del hash: coincide con las referencias registradas por `add_reference`.
    let contents: HashMap<&str, &UniqueContent> =
        plan.unique.iter().map(|u| (u.sha256.as_str(), u)).collect();
    for reference in &plan.references {
        let Some(content) = contents.get(reference.sha256.as_str()) else {
            continue;
        };
        let id = stable_track_id(&content.sha256);
        if reference.track_id != id
            || index.tracks.contains_key(&id)
            || index
                .tracks
                .values()
                .any(|link| link.file == content.canonical_rel)
        {
            continue;
        }
        let now = store::now();
        index.tracks.insert(
            id.clone(),
            export::TrackLink {
                track_id: id,
                file: content.canonical_rel.clone(),
                sha256: content.sha256.clone(),
                size: content.size,
                source_refs: vec![export::SourceRef {
                    kind: "mp3_file".into(),
                    file: Some(content.canonical_rel.clone()),
                    sha256: Some(content.sha256.clone()),
                    size: Some(content.size),
                    url: None,
                    added_at: now,
                }],
                assertions: Vec::new(),
                linked_at: now,
            },
        );
        changed = true;
    }
    changed
}

fn write_report(root: &Path, report: &MigrationReport) -> Result<()> {
    atomic_write(
        &join_confined(root, MIGRATION_REPORT_FILE)?,
        &serde_json::to_string_pretty(report)?,
    )
}

fn move_verified(source: &Path, destination: &Path, sha256: &str) -> Result<()> {
    if let Some(parent) = destination.parent() {
        fs::create_dir_all(parent).context("No se pudo crear el respaldo")?;
    }
    if fs::rename(source, destination).is_ok() {
        return Ok(());
    }
    export::copy_verified(source, destination)?;
    if export::sha256_file(destination)? != sha256 {
        bail!("El respaldo no coincide con el contenido inventariado");
    }
    fs::remove_file(source).context("No se pudo retirar el original verificado")?;
    Ok(())
}

// ---------------------------------------------------------------------------
// Aplicación
// ---------------------------------------------------------------------------

/// Aplica el plan con journal de rollback previo, verificación e idempotencia.
/// Acepta `MigrationPlan` o `&MigrationPlan` (`Borrow`) para integrarse con el
/// CLI y la API sin copiar el inventario.
pub fn apply(
    plan: impl std::borrow::Borrow<MigrationPlan>,
    lake: &MusicLake,
    library_root: &Path,
    out_dir: &Path,
    state_path: Option<&Path>,
) -> Result<MigrationReport> {
    let plan = plan.borrow();
    let root = absolute(library_root);
    let out = absolute(out_dir);
    let mut report = MigrationReport {
        version: PLAN_VERSION,
        scanned: plan.audio.len(),
        unique: plan.unique.len(),
        duplicates_avoided: plan.duplicates_avoided,
        references: plan.references.len(),
        ..Default::default()
    };
    // Idempotencia: sin audio que migrar no se toca el journal, los índices,
    // el lago ni el estado; sólo se refresca el reporte (`applied: 0`).
    if plan.audio.is_empty() && plan.unique.is_empty() && plan.references.is_empty() {
        write_report(&root, &report)?;
        return Ok(report);
    }
    let resolver = Resolver::new(&plan.audio, &plan.unique, &root, &out);
    let out_rel = relative_path(&out, &root);
    let links_rel = relative_path(&export::link_index_path(&out), &root);

    // 1. Journal atómico PRIMERO: contenido original de índices, sidecars,
    //    estado e índice de referencias del lago, más rutas originales y
    //    entradas del lago que esta migración añadirá.
    let mut files: Vec<FileSnapshot> = Vec::new();
    for file in &plan.files {
        files.push(snapshot(
            &file.path_rel,
            &join_rel(&root, &file.path_rel)?,
            file.kind,
        ));
    }
    files.push(snapshot(
        LAKE_INDEX_FILE,
        &join_confined(&root, LAKE_INDEX_FILE)?,
        FileKind::LakeIndex,
    ));
    if let Some(state) = state_path {
        let state_abs = absolute(state);
        let rel = relative_path(&state_abs, &root);
        files.push(snapshot(&rel, &state_abs, FileKind::State));
    }
    let mut lake_entries = Vec::new();
    for content in &plan.unique {
        if !lake
            .canonical_path(&content.sha256, &content.ext)?
            .is_file()
        {
            lake_entries.push(content.canonical_rel.clone());
        }
    }
    let journal = RollbackJournal {
        version: PLAN_VERSION,
        files,
        moved: plan.audio.iter().map(|a| a.path_rel.clone()).collect(),
        lake_entries,
    };
    atomic_write(
        &join_confined(&root, ROLLBACK_JOURNAL_FILE)?,
        &serde_json::to_string_pretty(&journal)?,
    )?;

    // 2. `place()` por contenido único y `add_reference()` por Track ID.
    let mut placed: HashMap<String, LakeEntry> = HashMap::new();
    for content in &plan.unique {
        let Some(source_rel) = content.sources.first() else {
            report.errors += 1;
            report
                .error_messages
                .push("Contenido sin archivo de origen".into());
            continue;
        };
        let source = join_confined(&root, source_rel)?;
        match lake.place(&source) {
            Ok(entry)
                if entry.sha256 == content.sha256 && entry.path_rel == content.canonical_rel =>
            {
                placed.insert(content.sha256.clone(), entry);
            }
            _ => {
                report.errors += 1;
                report
                    .error_messages
                    .push("No se pudo colocar el audio en la carpeta común".into());
            }
        }
    }
    for reference in &plan.references {
        let entry = placed
            .get(&reference.sha256)
            .cloned()
            .unwrap_or_else(|| LakeEntry {
                sha256: reference.sha256.clone(),
                path_rel: reference.canonical_rel.clone(),
                size: 0,
                kind: acquisition::ORIGIN_USER_FILE.into(),
            });
        if lake.add_reference(&reference.track_id, &entry).is_err() {
            report.errors += 1;
            report
                .error_messages
                .push("No se pudo registrar una referencia del lago".into());
        }
    }
    // Con errores no se reescribe ni se mueve nada: el journal permite revertir.
    if report.errors > 0 {
        write_report(&root, &report)?;
        return Ok(report);
    }

    // 3. Reescritura atómica de índices, sidecars y estado (nunca absolutos).
    for file in &journal.files {
        if file.kind == FileKind::LakeIndex {
            continue;
        }
        if file.path_rel == links_rel {
            let mut index = export::read_link_index(&out);
            if rewrite_links(&mut index, plan, &resolver, &out_rel) {
                export::write_link_index(&out, &index)?;
                report.rewritten += 1;
            }
            continue;
        }
        let Some(text) = file.content.as_deref() else {
            continue;
        };
        let dir_rel = parent_rel(&file.path_rel);
        let rewritten = match file.kind {
            FileKind::M3u8 => rewrite_m3u(text, &resolver, &dir_rel),
            _ => rewrite_json(text, &resolver, &dir_rel)?,
        };
        if rewritten != text {
            atomic_write(&join_rel(&root, &file.path_rel)?, &rewritten)
                .map_err(|_| anyhow::anyhow!("No se pudo reescribir {}", file.path_rel))?;
            report.rewritten += 1;
        }
    }

    // 4. Los originales se mueven al respaldo: no se borran y no queda audio
    //    duplicado en las carpetas de playlist.
    let backup_root = join_confined(&root, BACKUP_DIR)?;
    for audio in &plan.audio {
        let source = join_confined(&root, &audio.path_rel)?;
        let destination = join_confined(&backup_root, &audio.path_rel)?;
        if !source.is_file() {
            if destination.is_file() {
                continue; // ya movido por una ejecución anterior
            }
            report.errors += 1;
            report
                .error_messages
                .push("No se encontró un original inventariado".into());
            continue;
        }
        match move_verified(&source, &destination, &audio.sha256) {
            Ok(()) => report.applied += 1,
            Err(_) => {
                report.errors += 1;
                report
                    .error_messages
                    .push("No se pudo respaldar un original".into());
            }
        }
    }

    // 5. Reporte con conteos.
    write_report(&root, &report)?;
    Ok(report)
}

fn cleanup_empty_dirs(dir: &Path) {
    if let Ok(read) = fs::read_dir(dir) {
        for entry in read.flatten() {
            if entry.path().is_dir() {
                cleanup_empty_dirs(&entry.path());
            }
        }
    }
    let _ = fs::remove_dir(dir);
}

/// Revierte la migración usando exclusivamente el journal (sin rutas absolutas).
pub fn rollback(library_root: &Path, _out_dir: &Path) -> Result<()> {
    let root = absolute(library_root);
    let journal_path = join_confined(&root, ROLLBACK_JOURNAL_FILE)?;
    let Ok(text) = fs::read_to_string(&journal_path) else {
        return Ok(()); // nada que revertir; rollback idempotente
    };
    let journal: RollbackJournal =
        serde_json::from_str(&text).context("Diario de rollback no válido")?;

    // 1. Contenido original de índices, sidecars, estado e índice del lago.
    for file in &journal.files {
        let path = join_rel(&root, &file.path_rel)?;
        match &file.content {
            Some(content) => atomic_write(&path, content)?,
            None => {
                if path.is_file() {
                    fs::remove_file(&path)?;
                }
            }
        }
    }
    // 2. Originales desde `.juicy-crush/migration-backup/`.
    let backup_root = join_confined(&root, BACKUP_DIR)?;
    for rel in &journal.moved {
        let source = join_confined(&backup_root, rel)?;
        let destination = join_confined(&root, rel)?;
        if !source.is_file() || destination.exists() {
            continue;
        }
        if let Some(parent) = destination.parent() {
            fs::create_dir_all(parent)?;
        }
        if fs::rename(&source, &destination).is_err() {
            export::copy_verified(&source, &destination)?;
            fs::remove_file(&source)?;
        }
    }
    cleanup_empty_dirs(&backup_root);
    // 3. Entradas canónicas que añadió esta migración (confinadas al lago).
    let lake_dir = root.join(LAKE_DIR);
    for rel in &journal.lake_entries {
        let path = join_confined(&root, rel)?;
        if path.parent() == Some(lake_dir.as_path()) && path.is_file() {
            fs::remove_file(&path)?;
        }
    }
    // 4. Journal consumido.
    fs::remove_file(&journal_path).context("No se pudo cerrar el rollback")?;
    Ok(())
}
