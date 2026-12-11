//! Estado persistente en JSON: playlists conocidas, tags, watch y trabajos.

// El espejo SQLite vive en su propio archivo. Se declara aquí (y se
// re-exporta) porque `src/lib.rs` no está en la propiedad de esta escuadra.
#[cfg(feature = "sqlite")]
#[path = "db.rs"]
pub mod db;
#[cfg(feature = "sqlite")]
pub use db::{
    canonicalize_bpm, cover_for_track, duration_to_ms, effective_priority, effective_value,
    export_metadata_for, find_track_by_mp3_native_id, fts_reindex, fts_search, import_id3_metadata,
    init_db, link_mp3_to_track, mark_mirror_verified, migrate_down, migrate_snapshot,
    migrate_snapshot_from_file, migrate_up, mp3_native_id_from_hash, mp3_native_id_from_path,
    normalize_title, open_db, parse_key, read_mirror, read_mirror_state, record_assertion,
    sanitize_raw_json, schema_version, sources_for_track, upsert_local_cover,
    validate_library_relative_path, verify_counts, write_mirror_state, AssertionInput,
    AssertionView, BpmCanonical, ConflictEvent, CoverSource, EffectiveValue, ExportMetadata,
    FtsHit, Id3ImportReport, Id3Metadata, LinkResult, LocalCover, MigrationCounts, MigrationReport,
    MirrorState, MusicalKey, Origin, SourceLinkView, CURRENT_SCHEMA_VERSION, MIGRATIONS,
};

use anyhow::{Context, Result};
use serde::de::DeserializeOwned;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::{SystemTime, UNIX_EPOCH};
use tokio::sync::RwLock;

use crate::downloader::ProgressEvent;
use crate::model::{Playlist, Track};

pub fn now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs()
}

/// Punto de cue de DJ asociado a un track (slots válidos: 1..=4).
#[derive(Debug, Clone, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct CuePoint {
    pub slot: u8,              // 1..=4
    pub position_secs: f64,    // posición en segundos
    pub label: String,         // etiqueta del punto
    pub hot_cue: bool,         // si es hot cue
    pub color: Option<String>, // color opcional del pad
}

/// Normaliza una lista de cues: descarta los que tienen slot fuera de 1..=4 o
/// repetido, los ordena por slot y conserva como máximo cuatro.
fn normalize_cues(cues: Vec<CuePoint>) -> Vec<CuePoint> {
    let mut seen = HashSet::new();
    let mut normalized: Vec<CuePoint> = cues
        .into_iter()
        .filter(|cue| (1..=4).contains(&cue.slot) && seen.insert(cue.slot))
        .collect();
    normalized.sort_by_key(|cue| cue.slot);
    normalized.truncate(4);
    normalized
}

/// Lee un string anulable del patch: `None` si la clave no está, `Some(None)`
/// si es `null` (limpiar el campo) y `Some(Some(s))` si es un string.
/// `patch_field` no sirve aquí porque `null` se deserializa como el `Option`
/// exterior, es decir, como "campo ausente".
fn patch_nullable_string(patch: &Value, key: &str) -> Result<Option<Option<String>>> {
    match patch.get(key) {
        None => Ok(None),
        Some(Value::Null) => Ok(Some(None)),
        Some(Value::String(s)) => Ok(Some(Some(s.clone()))),
        Some(_) => Err(anyhow::anyhow!("Valor invalido para '{}'", key)),
    }
}

/// Lee `cue_points` de un patch. `null` limpia la lista; las entradas mal
/// formadas se descartan antes de validar/normalizar los slots.
fn patch_cues(patch: &Value) -> Result<Option<Vec<CuePoint>>> {
    match patch.get("cue_points") {
        None => Ok(None),
        Some(Value::Null) => Ok(Some(Vec::new())),
        Some(Value::Array(items)) => {
            let cues = items
                .iter()
                .filter_map(|item| serde_json::from_value::<CuePoint>(item.clone()).ok())
                .collect();
            Ok(Some(normalize_cues(cues)))
        }
        Some(_) => Err(anyhow::anyhow!(
            "Valor invalido para 'cue_points': se esperaba un array"
        )),
    }
}

fn track_from_model(t: &Track) -> StoredTrack {
    StoredTrack {
        id: t.id.clone(),
        title: t.title.clone(),
        url: t.url.clone(),
        channel: t.channel.clone(),
        duration_secs: t.duration_secs,
        // Lote 4: toda pista importada desde una fuente remota se registra como
        // referencia, nunca como archivo adquirido. `deny-by-default` en la
        // politica de adquisicion; aqui solo se documenta el origen.
        provenance: Provenance {
            origin_kind: "youtube_reference".into(),
            ..Default::default()
        },
        bpm: None,
        musical_key: None,
        genre: None,
        notes: None,
        tags: None,
        cue_points: Vec::new(),
        lyrics: None,
        published_at: t.published_at.clone(),
        auto_tags: Vec::new(),
        metrics: None,
        metrics_history: Vec::new(),
    }
}

/// Lee un campo del patch: `None` si no está presente; `Some(v)` si viene
/// (incluido `null`, que se deserializa como `None` cuando `T = Option<_>`).
fn patch_field<T: DeserializeOwned>(patch: &Value, key: &str) -> Result<Option<T>> {
    match patch.get(key) {
        Some(value) => serde_json::from_value(value.clone())
            .with_context(|| format!("Valor invalido para '{}'", key)),
        None => Ok(None),
    }
}

/// Edad máxima de un snapshot de métricas almacenado (30 días, política de
/// YouTube API Services: refrescar o purgar metadatos almacenados).
pub const METRICS_MAX_AGE_SECS: u64 = 30 * 24 * 60 * 60;

/// Métricas de una canción en dos familias que nunca se mezclan
/// (`docs/auditoria-v0.1/METRICAS_Y_CHARTS.md`, D-MET-01): las públicas
/// (`view_count`, `like_count`, `comment_count`, con `source` y
/// `fetched_at` siempre declarados) y las de chart (`chart_title` /
/// `chart_rank` de una lista concreta, con su `chart_frequency` y
/// `chart_metric_kind` cuando la fuente los declara).
/// Un rank jamás se deriva de `view_count`. `trend_score` permanece `None`
/// (H-2: sin serie histórica ni tendencia propia).
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct Metrics {
    pub view_count: Option<u64>,
    pub like_count: Option<u64>,
    pub comment_count: Option<u64>,
    pub chart_title: Option<String>,
    pub chart_rank: Option<u64>,
    /// Frecuencia declarada del chart (`daily`, `weekly`, …); `None` = unknown.
    pub chart_frequency: Option<String>,
    /// Tipo de señal del chart (`recent_velocity`, `summed_version_views`, …).
    pub chart_metric_kind: Option<String>,
    pub trend_score: Option<f64>,
    /// Procedencia declarada del snapshot; nunca un endpoint ni una clave.
    pub source: Option<String>,
    pub fetched_at: u64,
}

impl Metrics {
    /// Caducado según la retención de 30 días: no debe servirse como actual.
    pub fn is_expired(&self, now: u64) -> bool {
        self.fetched_at > 0 && now.saturating_sub(self.fetched_at) > METRICS_MAX_AGE_SECS
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct StoredTrack {
    pub id: String,
    pub title: String,
    pub url: String,
    pub channel: Option<String>,
    pub duration_secs: Option<u64>,
    /// Campos de DJ: ausentes en estados antiguos, por eso `default`.
    #[serde(default)]
    pub bpm: Option<f64>,
    #[serde(default)]
    pub musical_key: Option<String>,
    #[serde(default)]
    pub genre: Option<String>,
    #[serde(default)]
    pub notes: Option<String>,
    /// Espejo de `StoreData.tags` para comodidad al editar metadata.
    #[serde(default)]
    pub tags: Option<Vec<String>>,
    /// Cues de DJ (máximo 4, ordenados por slot). Ausentes en estados antiguos.
    #[serde(default)]
    pub cue_points: Vec<CuePoint>,
    /// Letra de la canción; `null` si no se conoce o se ha limpiado.
    #[serde(default)]
    pub lyrics: Option<String>,
    /// Fecha de publicación original en YouTube (inmutable, YYYY-MM-DD).
    #[serde(default)]
    pub published_at: Option<String>,
    /// Etiquetas generadas automáticamente a partir de metadata y métricas.
    #[serde(default)]
    pub auto_tags: Vec<String>,
    /// Última métrica conocida.
    #[serde(default)]
    pub metrics: Option<Metrics>,
    /// Historial acotado de métricas para calcular tendencias.
    #[serde(default)]
    pub metrics_history: Vec<Metrics>,
    /// Procedencia y derechos de la copia local (FR-002). `deny-by-default`:
    /// `unknown` + `license: None` impide tratar la pista como adquirida.
    #[serde(default)]
    pub provenance: Provenance,
}

/// Procedencia del archivo local. No es un permiso: una fuente sin licencia
/// conocida queda como `unknown` y el servicio de adquisición la rechaza.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct Provenance {
    /// `user_file`, `authorized_source`, `youtube_reference` o `unknown`.
    pub origin_kind: String,
    pub license: Option<String>,
    pub authorization_ref: Option<String>,
    pub acquired_at: Option<u64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StoredPlaylist {
    pub id: String,
    pub url: String,
    pub title: String,
    pub tracks: Vec<StoredTrack>,
    pub updated_at: u64,
    /// Orden original de la fuente; nunca lo modifica el reordenado del DJ.
    #[serde(default)]
    pub original_ids: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WatchEntry {
    pub id: String,
    pub url: String,
    pub title: String,
    pub known_ids: Vec<String>,
    pub last_check: u64,
    pub enabled: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Job {
    pub id: String,
    pub status: String,
    pub total: usize,
    pub completed: usize,
    pub failed: usize,
    pub target: String,
    pub created_at: u64,
    pub request: Option<Value>,
    pub events: Vec<ProgressEvent>,
    pub result: Option<Value>,
}

/// Entrada de un snapshot de chart: posición y movimiento contra el ciclo
/// anterior (`rank_delta` positivo = subió posiciones).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChartEntry {
    pub rank: u64,
    #[serde(default)]
    pub rank_delta: Option<i64>,
    pub entity_id: String,
    pub title: String,
    #[serde(default)]
    pub artist_or_channel: Option<String>,
    #[serde(default)]
    pub thumbnail_url: Option<String>,
}

/// Snapshot fechado de una lista de popularidad. Es una señal declarada por
/// la fuente configurada, nunca una posición derivada de `view_count`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChartSnapshot {
    pub id: String,
    pub chart_type: String,
    pub region_code: String,
    #[serde(default)]
    pub category_id: Option<String>,
    pub fetched_at: u64,
    #[serde(default)]
    pub etag: Option<String>,
    pub entries: Vec<ChartEntry>,
}

/// Máximo de snapshots retenidos en el estado (los caducados se purgan).
pub const CHART_SNAPSHOTS_MAX: usize = 50;

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct StoreData {
    #[serde(default)]
    pub playlists: HashMap<String, StoredPlaylist>,
    #[serde(default)]
    pub tags: HashMap<String, Vec<String>>,
    #[serde(default)]
    pub watch: HashMap<String, WatchEntry>,
    #[serde(default)]
    pub jobs: HashMap<String, Job>,
    #[serde(default)]
    pub chart_snapshots: Vec<ChartSnapshot>,
}

#[derive(Clone)]
pub struct Store {
    path: PathBuf,
    pub data: Arc<RwLock<StoreData>>,
}

impl Store {
    pub async fn open(path: PathBuf) -> Result<Self> {
        let data = if path.exists() {
            let text = tokio::fs::read_to_string(&path)
                .await
                .with_context(|| format!("No se pudo leer {}", path.display()))?;
            let mut data: StoreData = serde_json::from_str(&text)
                .with_context(|| format!("Estado invalido en {}", path.display()))?;
            // Los trabajos que corrian al apagarse quedan marcados como interrumpidos.
            for job in data.jobs.values_mut() {
                if job.status == "running" {
                    job.status = "interrupted".into();
                }
            }
            data
        } else {
            StoreData::default()
        };
        Ok(Self {
            path,
            data: Arc::new(RwLock::new(data)),
        })
    }

    pub async fn save(&self) -> Result<()> {
        if let Some(parent) = self.path.parent() {
            tokio::fs::create_dir_all(parent).await?;
        }
        let data = self.data.read().await;
        let json = serde_json::to_string_pretty(&*data)?;
        tokio::fs::write(&self.path, json).await?;
        Ok(())
    }

    /// Registra un snapshot de chart: calcula `rank_delta` contra el ciclo
    /// anterior del mismo chart/región, purga los caducados (30 días) y
    /// acota la retención. Idempotente por `id`.
    pub async fn record_chart_snapshot(
        &self,
        mut snapshot: ChartSnapshot,
    ) -> Result<ChartSnapshot> {
        if snapshot.id.trim().is_empty() {
            snapshot.id = format!(
                "{}:{}:{}",
                snapshot.chart_type, snapshot.region_code, snapshot.fetched_at
            );
        }
        let now = now();
        {
            let mut data = self.data.write().await;
            if data.chart_snapshots.iter().any(|s| s.id == snapshot.id) {
                return Ok(snapshot);
            }
            let previous: std::collections::HashMap<String, u64> = data
                .chart_snapshots
                .iter()
                .filter(|s| {
                    s.chart_type == snapshot.chart_type && s.region_code == snapshot.region_code
                })
                .max_by_key(|s| s.fetched_at)
                .map(|prev| {
                    prev.entries
                        .iter()
                        .map(|e| (e.entity_id.clone(), e.rank))
                        .collect()
                })
                .unwrap_or_default();
            for entry in &mut snapshot.entries {
                entry.rank_delta = previous
                    .get(&entry.entity_id)
                    .map(|prev_rank| *prev_rank as i64 - entry.rank as i64);
            }
            let cutoff = now.saturating_sub(METRICS_MAX_AGE_SECS);
            data.chart_snapshots
                .retain(|s| s.fetched_at == 0 || s.fetched_at >= cutoff);
            data.chart_snapshots.push(snapshot.clone());
            let excess = data
                .chart_snapshots
                .len()
                .saturating_sub(CHART_SNAPSHOTS_MAX);
            if excess > 0 {
                data.chart_snapshots.drain(..excess);
            }
        }
        self.save().await?;
        Ok(snapshot)
    }

    /// Snapshots de una región posteriores al cursor (delta para la app).
    pub async fn chart_snapshots_since(&self, region_code: &str, since: u64) -> Vec<ChartSnapshot> {
        let data = self.data.read().await;
        let mut out: Vec<ChartSnapshot> = data
            .chart_snapshots
            .iter()
            .filter(|s| s.region_code == region_code && s.fetched_at > since)
            .cloned()
            .collect();
        out.sort_by_key(|s| s.fetched_at);
        out
    }

    pub async fn upsert_playlist(&self, playlist: &Playlist) -> Result<()> {
        let key = playlist
            .id
            .clone()
            .unwrap_or_else(|| playlist.source_url.clone());
        let stored = StoredPlaylist {
            id: key.clone(),
            url: playlist.source_url.clone(),
            title: playlist.title.clone().unwrap_or_else(|| key.clone()),
            tracks: playlist.tracks.iter().map(track_from_model).collect(),
            updated_at: now(),
            original_ids: playlist.tracks.iter().map(|t| t.id.clone()).collect(),
        };
        self.data.write().await.playlists.insert(key, stored);
        self.save().await
    }

    /// Reordena las canciones según `ids`. Los ids no incluidos se conservan
    /// al final en su orden previo.
    /// Registra procedencia de una copia local sin tocar metadatos ni audio.
    pub async fn set_provenance(&self, track_id: &str, provenance: Provenance) -> Result<()> {
        let mut changed = false;
        {
            let mut data = self.data.write().await;
            for playlist in data.playlists.values_mut() {
                for track in playlist.tracks.iter_mut() {
                    if track.id == track_id {
                        track.provenance = provenance.clone();
                        changed = true;
                    }
                }
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(())
    }

    pub async fn reorder_tracks(&self, playlist_id: &str, ids: Vec<String>) -> Result<()> {
        let mut changed = false;
        {
            let mut data = self.data.write().await;
            if let Some(playlist) = data.playlists.get_mut(playlist_id) {
                let old = std::mem::take(&mut playlist.tracks);
                let mut used = vec![false; old.len()];
                let mut ordered = Vec::with_capacity(old.len());

                for id in &ids {
                    if let Some((index, _)) = old
                        .iter()
                        .enumerate()
                        .find(|(index, track)| !used[*index] && track.id.as_str() == id.as_str())
                    {
                        used[index] = true;
                        ordered.push(old[index].clone());
                    }
                }
                for (index, track) in old.into_iter().enumerate() {
                    if !used[index] {
                        ordered.push(track);
                    }
                }

                playlist.tracks = ordered;
                playlist.updated_at = now();
                changed = true;
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(())
    }

    /// Añade una referencia a una playlist sin duplicar por id. Devuelve
    /// `false` si la pista ya estaba (idempotente). Nunca copia audio.
    pub async fn add_track_to_playlist(
        &self,
        playlist_id: &str,
        track: StoredTrack,
    ) -> Result<bool> {
        let mut changed = false;
        let mut added = false;
        {
            let mut data = self.data.write().await;
            let playlist = data
                .playlists
                .get_mut(playlist_id)
                .ok_or_else(|| anyhow::anyhow!("playlist no encontrada"))?;
            if !playlist.tracks.iter().any(|t| t.id == track.id) {
                if !playlist.original_ids.contains(&track.id) {
                    playlist.original_ids.push(track.id.clone());
                }
                playlist.tracks.push(track);
                playlist.updated_at = now();
                changed = true;
                added = true;
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(added)
    }

    /// Crea una playlist vacía del usuario (referencias, sin audio).
    pub async fn create_playlist(&self, title: &str) -> Result<StoredPlaylist> {
        let title = title.trim();
        if title.is_empty() {
            anyhow::bail!("El nombre de la playlist está vacío");
        }
        let id = format!("mine:{}", uuid::Uuid::new_v4());
        let playlist = StoredPlaylist {
            id: id.clone(),
            url: format!("local://{id}"),
            title: title.to_string(),
            tracks: Vec::new(),
            updated_at: now(),
            original_ids: Vec::new(),
        };
        {
            let mut data = self.data.write().await;
            data.playlists.insert(id, playlist.clone());
        }
        self.save().await?;
        Ok(playlist)
    }

    /// Quita una referencia de una playlist sin tocar el archivo ni otras
    /// playlists. Devuelve `false` si la pista no estaba.
    pub async fn remove_track_from_playlist(
        &self,
        playlist_id: &str,
        track_id: &str,
    ) -> Result<bool> {
        let changed: bool;
        {
            let mut data = self.data.write().await;
            let playlist = data
                .playlists
                .get_mut(playlist_id)
                .ok_or_else(|| anyhow::anyhow!("playlist no encontrada"))?;
            let before = playlist.tracks.len();
            playlist.tracks.retain(|t| t.id != track_id);
            playlist.original_ids.retain(|id| id != track_id);
            changed = playlist.tracks.len() != before;
            if changed {
                playlist.updated_at = now();
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(changed)
    }

    /// Actualiza los metadatos de un track en todas las playlists donde aparece.
    /// Sólo se modifican los campos presentes en `patch` (`null` los limpia).
    pub async fn update_track_meta(&self, track_id: &str, patch: Value) -> Result<()> {
        // Validamos todo el patch antes de tocar el estado para no dejar cambios a medias.
        let title = patch_field::<Option<String>>(&patch, "title")?;
        let bpm = patch_field::<Option<f64>>(&patch, "bpm")?;
        let musical_key = patch_field::<Option<String>>(&patch, "musical_key")?;
        let channel = patch_field::<Option<String>>(&patch, "channel")?;
        let genre = patch_field::<Option<String>>(&patch, "genre")?;
        let notes = patch_field::<Option<String>>(&patch, "notes")?;
        let tags = patch_field::<Option<Vec<String>>>(&patch, "tags")?;
        let lyrics = patch_nullable_string(&patch, "lyrics")?;
        let cue_points = patch_cues(&patch)?;

        let mut changed = false;
        {
            let mut data = self.data.write().await;
            let StoreData {
                playlists,
                tags: tag_map,
                ..
            } = &mut *data;
            for playlist in playlists.values_mut() {
                for track in playlist.tracks.iter_mut() {
                    if track.id != track_id {
                        continue;
                    }
                    changed = true;
                    if let Some(Some(value)) = &title {
                        track.title = value.clone();
                    }
                    if let Some(value) = &bpm {
                        track.bpm = *value;
                    }
                    if let Some(value) = &musical_key {
                        track.musical_key = value.clone();
                    }
                    if let Some(value) = &channel {
                        track.channel = value.clone();
                    }
                    if let Some(value) = &genre {
                        track.genre = value.clone();
                    }
                    if let Some(value) = &notes {
                        track.notes = value.clone();
                    }
                    if let Some(value) = &tags {
                        // Misma normalización que PUT /tracks/{id}/tags:
                        // trim + minúsculas + sin vacíos, en ambos espejos.
                        let normalized = value.as_ref().map(|list| {
                            list.iter()
                                .map(|t| t.trim().to_lowercase())
                                .filter(|t| !t.is_empty())
                                .collect::<Vec<String>>()
                        });
                        track.tags = normalized.clone();
                        if let Some(list) = &normalized {
                            tag_map.insert(track_id.to_string(), list.clone());
                        } else {
                            tag_map.remove(track_id);
                        }
                    }
                    if let Some(value) = &lyrics {
                        track.lyrics = value.clone();
                    }
                    if let Some(value) = &cue_points {
                        track.cue_points = value.clone();
                    }
                    playlist.updated_at = now();
                }
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(())
    }

    /// Reemplaza los cues de un track en todas las playlists donde aparece.
    /// Los cues se validan y normalizan igual que en `update_track_meta`.
    pub async fn set_cues(&self, track_id: &str, cues: Vec<CuePoint>) -> Result<()> {
        let cues = normalize_cues(cues);
        let mut changed = false;
        {
            let mut data = self.data.write().await;
            for playlist in data.playlists.values_mut() {
                for track in playlist.tracks.iter_mut() {
                    if track.id == track_id {
                        track.cue_points = cues.clone();
                        playlist.updated_at = now();
                        changed = true;
                    }
                }
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(())
    }

    /// Devuelve los ids de una playlist en el orden guardado (tras reordenar).
    /// Restaura el orden original de la fuente sin borrar metadata del DJ.
    pub async fn restore_order(&self, playlist_id: &str) -> Result<()> {
        let mut changed = false;
        {
            let mut data = self.data.write().await;
            if let Some(playlist) = data.playlists.get_mut(playlist_id) {
                let original = playlist.original_ids.clone();
                if !original.is_empty() {
                    let mut by_id: HashMap<String, StoredTrack> = playlist
                        .tracks
                        .drain(..)
                        .map(|t| (t.id.clone(), t))
                        .collect();
                    let mut ordered = Vec::with_capacity(by_id.len());
                    for id in original {
                        if let Some(track) = by_id.remove(&id) {
                            ordered.push(track);
                        }
                    }
                    ordered.extend(by_id.into_values());
                    playlist.tracks = ordered;
                    playlist.updated_at = now();
                    changed = true;
                }
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(())
    }

    pub async fn ordered_track_ids(&self, playlist_id: &str) -> Vec<String> {
        self.data
            .read()
            .await
            .playlists
            .get(playlist_id)
            .map(|playlist| playlist.tracks.iter().map(|t| t.id.clone()).collect())
            .unwrap_or_default()
    }

    /// Cambia el título de una playlist conocida.
    pub async fn rename_playlist(&self, id: &str, title: String) -> Result<()> {
        let mut changed = false;
        {
            let mut data = self.data.write().await;
            if let Some(playlist) = data.playlists.get_mut(id) {
                playlist.title = title;
                playlist.updated_at = now();
                changed = true;
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(())
    }

    /// Importa una playlist permitiendo renombrarla. Los tracks ya conocidos
    /// conservan su metadata DJ y su posición; los nuevos se añaden al final.
    pub async fn import_playlist(
        &self,
        playlist: &Playlist,
        title_override: Option<String>,
    ) -> Result<()> {
        let key = playlist
            .id
            .clone()
            .unwrap_or_else(|| playlist.source_url.clone());
        let title = title_override
            .or_else(|| playlist.title.clone())
            .unwrap_or_else(|| key.clone());

        let tracks = {
            let data = self.data.read().await;
            match data.playlists.get(&key) {
                None => playlist.tracks.iter().map(track_from_model).collect(),
                Some(stored) => {
                    let incoming: HashMap<&str, &Track> =
                        playlist.tracks.iter().map(|t| (t.id.as_str(), t)).collect();
                    let mut known: HashSet<String> = HashSet::new();
                    let mut tracks: Vec<StoredTrack> = Vec::with_capacity(stored.tracks.len());

                    for old in &stored.tracks {
                        let mut track = old.clone();
                        if let Some(new) = incoming.get(track.id.as_str()) {
                            known.insert(track.id.clone());
                            // Refrescamos sólo datos de la fuente: bpm/key/genre/notes/tags intactos.
                            track.title = new.title.clone();
                            track.url = new.url.clone();
                            track.channel = new.channel.clone();
                            track.duration_secs = new.duration_secs;
                        }
                        tracks.push(track);
                    }
                    for new in &playlist.tracks {
                        if known.insert(new.id.clone()) {
                            tracks.push(track_from_model(new));
                        }
                    }
                    tracks
                }
            }
        };

        let original_ids = {
            let data = self.data.read().await;
            let mut ids = data
                .playlists
                .get(&key)
                .map(|p| p.original_ids.clone())
                .unwrap_or_default();
            for track in &playlist.tracks {
                if !ids.contains(&track.id) {
                    ids.push(track.id.clone());
                }
            }
            ids
        };

        let stored = StoredPlaylist {
            id: key.clone(),
            url: playlist.source_url.clone(),
            title,
            tracks,
            updated_at: now(),
            original_ids,
        };
        self.data.write().await.playlists.insert(key, stored);
        self.save().await
    }

    pub async fn snapshot(&self) -> StoreData {
        self.data.read().await.clone()
    }

    pub async fn set_job(&self, job: Job) -> Result<()> {
        self.data.write().await.jobs.insert(job.id.clone(), job);
        self.save().await
    }

    pub async fn update_job<F>(&self, id: &str, f: F) -> Result<()>
    where
        F: FnOnce(&mut Job),
    {
        let mut changed = false;
        {
            let mut data = self.data.write().await;
            if let Some(job) = data.jobs.get_mut(id) {
                f(job);
                changed = true;
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(())
    }

    pub async fn get_job(&self, id: &str) -> Option<Job> {
        self.data.read().await.jobs.get(id).cloned()
    }

    pub async fn all_jobs(&self) -> Vec<Job> {
        let mut jobs: Vec<Job> = self.data.read().await.jobs.values().cloned().collect();
        jobs.sort_by_key(|j| std::cmp::Reverse(j.created_at));
        jobs
    }

    pub async fn update_watch(&self, id: &str, known_ids: Vec<String>) -> Result<()> {
        let mut changed = false;
        {
            let mut data = self.data.write().await;
            if let Some(entry) = data.watch.get_mut(id) {
                entry.known_ids = known_ids;
                entry.last_check = now();
                changed = true;
            }
        }
        if changed {
            self.save().await?;
        }
        Ok(())
    }
}

/// Ruta por defecto del archivo de estado.
pub fn default_state_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| ".".to_string());
    Path::new(&home).join(".local/share/juicy-crush/state.json")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn set_provenance_solo_toca_la_pista_indicada() {
        let dir = std::env::temp_dir().join(format!("prov-{}", uuid::Uuid::new_v4()));
        std::fs::create_dir_all(&dir).unwrap();
        let store = Store::open(dir.join("state.json")).await.unwrap();
        let playlist = crate::model::Playlist {
            source_url: "file:///tmp/a.mp3".into(),
            kind: crate::model::SourceKind::Video,
            id: Some("pl".into()),
            title: Some("Importados".into()),
            channel: None,
            tracks: vec![sample_track("a", "A"), sample_track("b", "B")],
        };
        store.upsert_playlist(&playlist).await.unwrap();
        store
            .set_provenance(
                "a",
                Provenance {
                    origin_kind: "user_file".into(),
                    license: Some("user-provided".into()),
                    authorization_ref: Some("g1".into()),
                    acquired_at: Some(9),
                },
            )
            .await
            .unwrap();
        let snapshot = store.snapshot().await;
        let a = &snapshot.playlists["pl"].tracks[0];
        let b = &snapshot.playlists["pl"].tracks[1];
        assert_eq!(a.provenance.origin_kind, "user_file");
        // La otra pista conserva la marca que le dio la importación.
        assert_eq!(b.provenance.origin_kind, "youtube_reference");
        let _ = tokio::fs::remove_dir_all(dir).await;
    }

    #[test]
    fn provenance_es_default_en_estados_antiguos() {
        // Un state.json anterior a esta version no tiene la clave "provenance".
        let json = r#"{"playlists":{},"watch":{},"tags":{}}"#;
        let data: StoreData = serde_json::from_str(json).unwrap();
        assert!(data.playlists.is_empty());
        let track = StoredTrack {
            id: "t1".into(),
            ..Default::default()
        };
        assert_eq!(track.provenance.origin_kind, "");
        assert_eq!(track.provenance.license, None);
    }

    #[test]
    fn provenance_sobrevive_a_roundtrip() {
        let mut track = StoredTrack {
            id: "t1".into(),
            ..Default::default()
        };
        track.provenance = Provenance {
            origin_kind: "user_file".into(),
            license: Some("propietario".into()),
            authorization_ref: Some("grant-123".into()),
            acquired_at: Some(1234),
        };
        let json = serde_json::to_string(&track).unwrap();
        let restored: StoredTrack = serde_json::from_str(&json).unwrap();
        assert_eq!(restored.provenance.origin_kind, "user_file");
        assert_eq!(restored.provenance.license.as_deref(), Some("propietario"));
        assert_eq!(restored.provenance.acquired_at, Some(1234));
    }

    use crate::model::SourceKind;
    use serde_json::json;
    use std::sync::atomic::{AtomicU64, Ordering};

    async fn temp_store() -> (Store, PathBuf) {
        static NEXT: AtomicU64 = AtomicU64::new(0);
        let n = NEXT.fetch_add(1, Ordering::Relaxed);
        let dir = std::env::temp_dir().join(format!(
            "juicy-store-test-{}-{}-{}",
            std::process::id(),
            now(),
            n
        ));
        let path = dir.join("state.json");
        let store = Store::open(path).await.unwrap();
        (store, dir)
    }

    fn sample_track(id: &str, title: &str) -> Track {
        Track {
            index: 0,
            id: id.into(),
            title: title.into(),
            url: format!("https://example.com/watch?v={}", id),
            channel: Some("Canal".into()),
            duration_secs: Some(180),
            thumbnail: None,
            published_at: None,
        }
    }

    fn sample_playlist(id: &str, title: &str, tracks: Vec<Track>) -> Playlist {
        Playlist {
            source_url: format!("https://example.com/playlist?list={}", id),
            kind: SourceKind::Playlist,
            id: Some(id.into()),
            title: Some(title.into()),
            channel: None,
            tracks,
        }
    }

    fn track_ids(playlist: &StoredPlaylist) -> Vec<&str> {
        playlist.tracks.iter().map(|t| t.id.as_str()).collect()
    }

    #[tokio::test]
    async fn store_creates_and_reloads_state() {
        let (store, dir) = temp_store().await;
        let path = dir.join("state.json");
        let job = Job {
            id: "j1".into(),
            status: "running".into(),
            total: 1,
            completed: 0,
            failed: 0,
            target: "/tmp".into(),
            created_at: 1,
            request: None,
            events: vec![],
            result: None,
        };
        store.set_job(job).await.unwrap();

        let reloaded = Store::open(path).await.unwrap();
        let job = reloaded.get_job("j1").await.unwrap();
        assert_eq!(job.status, "interrupted");
        let _ = tokio::fs::remove_dir_all(dir).await;
    }

    #[tokio::test]
    async fn reorder_tracks_applies_ids_and_keeps_unknown_tracks() {
        let (store, dir) = temp_store().await;
        let playlist = sample_playlist(
            "pl",
            "Demo",
            vec![
                sample_track("a", "A"),
                sample_track("b", "B"),
                sample_track("c", "C"),
            ],
        );
        store.upsert_playlist(&playlist).await.unwrap();

        store
            .reorder_tracks("pl", vec!["c".into(), "a".into()])
            .await
            .unwrap();

        let snap = store.snapshot().await;
        assert_eq!(track_ids(&snap.playlists["pl"]), vec!["c", "a", "b"]);

        // También se comprueba que el orden se persistió en disco.
        let reloaded = Store::open(dir.join("state.json")).await.unwrap();
        let reloaded = reloaded.snapshot().await;
        assert_eq!(track_ids(&reloaded.playlists["pl"]), vec!["c", "a", "b"]);
        let _ = tokio::fs::remove_dir_all(dir).await;
    }

    #[tokio::test]
    async fn update_track_meta_updates_bpm_and_tags() {
        let (store, dir) = temp_store().await;
        let playlist = sample_playlist(
            "pl",
            "Demo",
            vec![sample_track("a", "A"), sample_track("b", "B")],
        );
        store.upsert_playlist(&playlist).await.unwrap();

        store
            .update_track_meta("a", json!({ "bpm": 128.5, "tags": ["house", "dj"] }))
            .await
            .unwrap();

        let snap = store.snapshot().await;
        let a = &snap.playlists["pl"].tracks[0];
        assert_eq!(a.bpm, Some(128.5));
        assert_eq!(a.tags, Some(vec!["house".to_string(), "dj".to_string()]));
        assert_eq!(
            snap.tags.get("a"),
            Some(&vec!["house".to_string(), "dj".to_string()])
        );
        assert_eq!(snap.playlists["pl"].tracks[1].bpm, None);
        let _ = tokio::fs::remove_dir_all(dir).await;
    }

    #[tokio::test]
    async fn import_playlist_preserves_existing_metadata() {
        let (store, dir) = temp_store().await;
        let playlist = sample_playlist(
            "pl",
            "Vieja",
            vec![sample_track("a", "A"), sample_track("b", "B")],
        );
        store.upsert_playlist(&playlist).await.unwrap();
        store
            .reorder_tracks("pl", vec!["b".into(), "a".into()])
            .await
            .unwrap();
        store
            .update_track_meta(
                "a",
                json!({
                    "bpm": 120.0,
                    "musical_key": "Am",
                    "genre": "house",
                    "notes": "mejor mix",
                    "tags": ["favorito"]
                }),
            )
            .await
            .unwrap();

        let imported = sample_playlist(
            "pl",
            "Nueva",
            vec![sample_track("a", "A remasterizada"), sample_track("c", "C")],
        );
        store
            .import_playlist(&imported, Some("DJ Set".into()))
            .await
            .unwrap();

        let snap = store.snapshot().await;
        let stored = &snap.playlists["pl"];
        assert_eq!(stored.title, "DJ Set");
        assert_eq!(track_ids(stored), vec!["b", "a", "c"]);

        let a = stored.tracks.iter().find(|t| t.id == "a").unwrap();
        assert_eq!(a.title, "A remasterizada");
        assert_eq!(a.bpm, Some(120.0));
        assert_eq!(a.musical_key.as_deref(), Some("Am"));
        assert_eq!(a.genre.as_deref(), Some("house"));
        assert_eq!(a.notes.as_deref(), Some("mejor mix"));
        assert_eq!(a.tags, Some(vec!["favorito".to_string()]));

        let c = stored.tracks.iter().find(|t| t.id == "c").unwrap();
        assert_eq!(c.bpm, None);
        let _ = tokio::fs::remove_dir_all(dir).await;
    }

    #[tokio::test]
    async fn old_state_without_dj_fields_still_loads() {
        let (_, dir) = temp_store().await;
        let path = dir.join("state.json");
        tokio::fs::create_dir_all(&dir).await.unwrap();
        tokio::fs::write(
            &path,
            json!({
                "playlists": {
                    "pl": {
                        "id": "pl",
                        "url": "https://example.com/pl",
                        "title": " Vieja ",
                        "tracks": [{
                            "id": "a",
                            "title": "A",
                            "url": "https://example.com/a",
                            "channel": null,
                            "duration_secs": null
                        }],
                        "updated_at": 1
                    }
                }
            })
            .to_string(),
        )
        .await
        .unwrap();

        let store = Store::open(path).await.unwrap();
        let snap = store.snapshot().await;
        let track = &snap.playlists["pl"].tracks[0];
        assert_eq!(track.bpm, None);
        assert_eq!(track.musical_key, None);
        assert_eq!(track.genre, None);
        assert_eq!(track.notes, None);
        assert_eq!(track.tags, None);
        assert!(track.cue_points.is_empty());
        assert_eq!(track.lyrics, None);
        let _ = tokio::fs::remove_dir_all(dir).await;
    }

    fn cue(slot: u8, label: &str) -> Value {
        json!({
            "slot": slot,
            "position_secs": f64::from(slot) * 10.0,
            "label": label,
            "hot_cue": true,
            "color": null
        })
    }

    #[tokio::test]
    async fn cue_points_are_validated_sorted_and_limited() {
        let (store, dir) = temp_store().await;
        let playlist = sample_playlist("pl", "Demo", vec![sample_track("a", "A")]);
        store.upsert_playlist(&playlist).await.unwrap();

        store
            .update_track_meta(
                "a",
                json!({
                    "cue_points": [
                        cue(3, "C"),
                        cue(0, "slot-cero"),
                        cue(1, "A"),
                        cue(5, "slot-5"),
                        cue(4, "D"),
                        cue(2, "B"),
                        cue(2, "duplicado")
                    ]
                }),
            )
            .await
            .unwrap();

        let snap = store.snapshot().await;
        let cues = &snap.playlists["pl"].tracks[0].cue_points;
        assert_eq!(
            cues.iter().map(|c| c.slot).collect::<Vec<_>>(),
            vec![1, 2, 3, 4]
        );
        assert_eq!(cues[0].label, "A");
        assert_eq!(cues[1].label, "B"); // el duplicado se descarta
        assert_eq!(cues.len(), 4);

        // El orden y el filtrado sobreviven a un reinicio.
        let reloaded = Store::open(dir.join("state.json")).await.unwrap();
        let reloaded = reloaded.snapshot().await;
        let reloaded_cues = &reloaded.playlists["pl"].tracks[0].cue_points;
        assert_eq!(
            reloaded_cues.iter().map(|c| c.slot).collect::<Vec<_>>(),
            vec![1, 2, 3, 4]
        );
        let _ = tokio::fs::remove_dir_all(dir).await;
    }

    #[tokio::test]
    async fn set_cues_validates_orders_and_saves() {
        let (store, dir) = temp_store().await;
        let playlist = sample_playlist(
            "pl",
            "Demo",
            vec![sample_track("a", "A"), sample_track("b", "B")],
        );
        store.upsert_playlist(&playlist).await.unwrap();

        store
            .set_cues(
                "a",
                vec![
                    CuePoint {
                        slot: 4,
                        label: "D".into(),
                        ..Default::default()
                    },
                    CuePoint {
                        slot: 0,
                        label: "invalido".into(),
                        ..Default::default()
                    },
                    CuePoint {
                        slot: 2,
                        label: "B".into(),
                        ..Default::default()
                    },
                    CuePoint {
                        slot: 9,
                        label: "invalido".into(),
                        ..Default::default()
                    },
                    CuePoint {
                        slot: 1,
                        label: "A".into(),
                        ..Default::default()
                    },
                ],
            )
            .await
            .unwrap();

        let snap = store.snapshot().await;
        let cues = &snap.playlists["pl"].tracks[0].cue_points;
        assert_eq!(
            cues.iter().map(|c| c.slot).collect::<Vec<_>>(),
            vec![1, 2, 4]
        );
        assert_eq!(cues[0].label, "A");
        assert!(snap.playlists["pl"].tracks[1].cue_points.is_empty());

        let reloaded = Store::open(dir.join("state.json")).await.unwrap();
        let reloaded = reloaded.snapshot().await;
        assert_eq!(reloaded.playlists["pl"].tracks[0].cue_points.len(), 3);
        let _ = tokio::fs::remove_dir_all(dir).await;
    }

    #[tokio::test]
    async fn lyrics_are_saved_and_cleared_with_null() {
        let (store, dir) = temp_store().await;
        let playlist = sample_playlist("pl", "Demo", vec![sample_track("a", "A")]);
        store.upsert_playlist(&playlist).await.unwrap();

        store
            .update_track_meta("a", json!({ "lyrics": "la la la" }))
            .await
            .unwrap();
        let snap = store.snapshot().await;
        assert_eq!(
            snap.playlists["pl"].tracks[0].lyrics.as_deref(),
            Some("la la la")
        );
        assert_eq!(snap.playlists["pl"].tracks[0].bpm, None);

        store
            .update_track_meta("a", json!({ "lyrics": null }))
            .await
            .unwrap();
        let snap = store.snapshot().await;
        assert_eq!(snap.playlists["pl"].tracks[0].lyrics, None);

        let reloaded = Store::open(dir.join("state.json")).await.unwrap();
        let reloaded = reloaded.snapshot().await;
        assert_eq!(reloaded.playlists["pl"].tracks[0].lyrics, None);
        let _ = tokio::fs::remove_dir_all(dir).await;
    }

    #[tokio::test]
    async fn ordered_track_ids_respects_previous_reorder() {
        let (store, dir) = temp_store().await;
        let playlist = sample_playlist(
            "pl",
            "Demo",
            vec![
                sample_track("a", "A"),
                sample_track("b", "B"),
                sample_track("c", "C"),
            ],
        );
        store.upsert_playlist(&playlist).await.unwrap();
        assert_eq!(store.ordered_track_ids("pl").await, vec!["a", "b", "c"]);

        store
            .reorder_tracks("pl", vec!["c".into(), "a".into()])
            .await
            .unwrap();
        assert_eq!(store.ordered_track_ids("pl").await, vec!["c", "a", "b"]);

        // Tras recargar desde disco se mantiene el orden guardado.
        let reloaded = Store::open(dir.join("state.json")).await.unwrap();
        assert_eq!(reloaded.ordered_track_ids("pl").await, vec!["c", "a", "b"]);
        assert!(reloaded.ordered_track_ids("inexistente").await.is_empty());
        let _ = tokio::fs::remove_dir_all(dir).await;
    }
}
