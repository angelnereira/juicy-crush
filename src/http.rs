//! API HTTP para consumir juicy-crush desde curl o desde la app Flutter
//! (Android / Linux). Escucha por defecto solo en localhost.

// Módulos nuevos de la escuadra API/IA. Se declaran aquí con `#[path]` para no
// tocar `src/lib.rs` (propiedad del integrador). Si el integrador los declara
// en `lib.rs`, debe quitar estas tres líneas para no duplicar tipos.
#[path = "analysis.rs"]
pub mod analysis;
#[path = "recommend.rs"]
pub mod recommend;
#[path = "music_source.rs"]
pub mod music_source;

use anyhow::Result;
use axum::body::Body;
use axum::extract::{Path, Query, RawQuery, Request, State};
use axum::http::header::{AUTHORIZATION, CONTENT_DISPOSITION, CONTENT_TYPE};
use axum::http::{Method, StatusCode};
use axum::middleware::{self, Next};
use axum::response::sse::Event;
use axum::response::{IntoResponse, Response, Sse};
use axum::routing::{delete, get, patch, post, put};
use axum::{Json, Router};
#[cfg(feature = "tls")]
use axum_server::tls_rustls::RustlsConfig;
use futures_util::{Stream, StreamExt};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::convert::Infallible;
use std::net::SocketAddr;
use std::path::{Path as FsPath, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use std::time::Instant;
use tokio::sync::{broadcast, mpsc};
use tokio_stream::wrappers::BroadcastStream;
use tower_http::cors::{Any, CorsLayer};

use crate::downloader::{
    download_all, DownloadOptions, ProgressEvent, QualityProfile, Summary,
};
use crate::export;
use crate::extractor::{dedupe, extract, merge, ExtractOptions};
use crate::metrics;
use music_source::MusicSource;
use crate::model::{Playlist, Track};
use crate::store::{self, Job, Store, StoredPlaylist, StoredTrack, WatchEntry};
use crate::util::normalize_url;

// ---------------------------------------------------------------------------
// Estado y trabajos
// ---------------------------------------------------------------------------

#[derive(Clone)]
pub struct AppState {
    pub yt_dlp: PathBuf,
    pub ffmpeg: PathBuf,
    pub default_out_dir: PathBuf,
    pub default_quality: String,
    pub default_jobs: usize,
    pub default_max_retries: u32,
    pub default_playlist_subdir: bool,
    pub token: Option<String>,
    pub store: Arc<Store>,
    pub jobs: Arc<JobManager>,
    pub watch_interval_secs: u64,
    pub charts: Vec<String>,
}

/// Banderas de cancelación compartidas por los jobs de análisis/importación.
/// El job se detiene en el siguiente punto de control, sin hilos colgados.
static CANCEL_FLAGS: OnceLock<Mutex<HashMap<String, Arc<AtomicBool>>>> = OnceLock::new();

fn cancel_flags() -> &'static Mutex<HashMap<String, Arc<AtomicBool>>> {
    CANCEL_FLAGS.get_or_init(|| Mutex::new(HashMap::new()))
}

fn cancel_flag(job_id: &str) -> Arc<AtomicBool> {
    let mut flags = cancel_flags().lock().unwrap_or_else(|e| e.into_inner());
    flags
        .entry(job_id.to_string())
        .or_insert_with(|| Arc::new(AtomicBool::new(false)))
        .clone()
}

/// Caché en memoria de búsquedas online, con TTL. Nunca se escribe en la
/// biblioteca: es un resultado remoto con `fetched_at` y badge de procedencia.
struct CachedSearch {
    fetched_at: u64,
    results: Vec<Value>,
}

static ONLINE_CACHE: OnceLock<Mutex<HashMap<String, CachedSearch>>> = OnceLock::new();
const ONLINE_TTL_SECS: u64 = 600;

fn online_cache() -> &'static Mutex<HashMap<String, CachedSearch>> {
    ONLINE_CACHE.get_or_init(|| Mutex::new(HashMap::new()))
}

#[derive(Clone, Serialize)]
struct JobEvent {
    job_id: String,
    event: ProgressEvent,
}

#[derive(Clone)]
pub struct JobManager {
    store: Arc<Store>,
    tx: broadcast::Sender<JobEvent>,
}

impl JobManager {
    pub fn new(store: Arc<Store>) -> Self {
        let (tx, _) = broadcast::channel(512);
        Self { store, tx }
    }

    async fn create(&self, target: String, request: Value) -> String {
        let id = uuid::Uuid::new_v4().to_string();
        let job = Job {
            id: id.clone(),
            status: "running".into(),
            total: 0,
            completed: 0,
            failed: 0,
            target,
            created_at: store::now(),
            request: Some(request),
            events: Vec::new(),
            result: None,
        };
        let _ = self.store.set_job(job).await;
        id
    }

    async fn set_total(&self, id: &str, total: usize) {
        let _ = self.store.update_job(id, |j| j.total = total).await;
    }

    async fn set_target(&self, id: &str, target: String) {
        let _ = self.store.update_job(id, |j| j.target = target).await;
    }

    async fn apply(&self, ev: JobEvent) {
        let _ = self
            .store
            .update_job(&ev.job_id, |job| {
                match ev.event.status.as_str() {
                    "ok" | "skipped" => job.completed += 1,
                    "failed" => job.failed += 1,
                    _ => {}
                }
                job.events.push(ev.event.clone());
                if job.events.len() > 200 {
                    let excess = job.events.len() - 200;
                    job.events.drain(..excess);
                }
            })
            .await;
        let _ = self.tx.send(ev);
    }

    async fn finish(&self, id: &str, ok: bool, result: Value) {
        self.finish_status(id, if ok { "done" } else { "failed" }, result)
            .await;
    }

    async fn finish_status(&self, id: &str, status: &str, result: Value) {
        let _ = self
            .store
            .update_job(id, |j| {
                j.status = status.to_string();
                j.result = Some(result);
            })
            .await;
    }

    /// Marca el job como cancelado y levanta la bandera que consultan las
    /// tareas de análisis/importación entre etapas.
    async fn cancel(&self, id: &str) {
        cancel_flag(id).store(true, Ordering::Relaxed);
        if let Some(job) = self.store.get_job(id).await {
            if job.status == "running" {
                self.finish_status(id, "cancelled", json!({ "cancelled": true }))
                    .await;
            }
        }
    }

    async fn get(&self, id: &str) -> Option<Job> {
        self.store.get_job(id).await
    }

    async fn all(&self) -> Vec<Job> {
        self.store.all_jobs().await
    }
}

/// Instala el proveedor TLS `ring` una sola vez. Es puro Rust: mantiene HTTPS
/// sin `aws-lc-sys` y permite compilar el motor para Android ARM64.
#[cfg(feature = "tls")]
fn install_tls_provider() {
    let _ = rustls::crypto::ring::default_provider().install_default();
}

pub async fn serve(
    host: &str,
    port: u16,
    state: AppState,
    tls: Option<(PathBuf, PathBuf)>,
) -> Result<()> {
    let state = Arc::new(state);
    let watcher_state = Arc::clone(&state);
    let interval = state.watch_interval_secs;
    tokio::spawn(async move { watch_loop(watcher_state, interval).await });
    let app = router(state);
    let addr: SocketAddr = format!("{}:{}", host, port).parse()?;

    if let Some((cert, key)) = tls {
        #[cfg(feature = "tls")]
        {
            install_tls_provider();
            let config = RustlsConfig::from_pem_file(cert, key).await?;
            println!(
                "juicy-crush API HTTPS en https://{}:{}/  (GET /health, /list, /jobs; POST /download)",
                host, port
            );
            axum_server::bind_rustls(addr, config)
                .serve(app.into_make_service())
                .await?;
        }
        #[cfg(not(feature = "tls"))]
        {
            let _ = (cert, key);
            anyhow::bail!("Esta compilación del motor no incluye TLS");
        }
    } else {
        let listener = tokio::net::TcpListener::bind(addr).await?;
        println!(
            "juicy-crush API en http://{}:{}/  (GET /health, /list, /jobs; POST /download)",
            host, port
        );
        axum::serve(listener, app).await?;
    }
    Ok(())
}

/// Router publico para pruebas de integracion.
pub fn router(state: Arc<AppState>) -> Router {
    let cors = CorsLayer::new()
        .allow_origin(Any)
        .allow_methods([Method::GET, Method::POST, Method::OPTIONS])
        .allow_headers([CONTENT_TYPE, AUTHORIZATION]);

    Router::new()
        .route("/health", get(health))
        .route("/list", get(list_query).post(list_json))
        .route("/download", post(download_json))
        .route("/jobs", get(list_jobs))
        .route("/jobs/{id}", get(get_job))
        .route("/jobs/{id}/events", get(job_events))
        .route("/jobs/{id}/retry", post(retry_job))
        .route("/jobs/{id}/cancel", post(cancel_job))
        .route("/files", get(list_files))
        .route("/file", get(get_file))
        .route("/playlists", get(list_playlists))
        .route("/playlists/import", post(import_playlist))
        .route("/playlists/{id}", get(get_playlist))
        .route("/playlists/{id}/refresh", post(refresh_playlist))
        .route("/playlists/{id}/sync", post(refresh_playlist))
        .route("/playlists/{id}/reorder", post(reorder_playlist))
        .route("/playlists/{id}/restore", post(restore_playlist_order))
        .route("/tracks/{id}", patch(patch_track))
        .route("/tracks/{id}/info", get(track_info))
        .route("/tracks/{id}/analysis", get(track_analysis))
        .route("/tracks/{id}/analyze", post(analyze_track))
        .route("/tracks/{id}/recommendations", get(recommendations))
        .route("/tracks/{id}/metadata", get(track_metadata))
        .route("/tracks/{id}/metadata/export", post(export_track_metadata))
        .route(
            "/playlists/{id}/export",
            get(export_playlist_text).post(export_playlist_files),
        )
        .route("/library/import", post(import_local_file))
        .route("/metrics/refresh", post(refresh_metrics_handler))
        .route("/tracks/{id}/metrics", get(track_metrics))
        .route("/tags/auto", post(auto_tags_handler))
        .route("/charts", get(charts_handler))
        .route("/online/search", get(online_search))
        .route("/tracks/import-url", post(import_url_track))
        .route("/search", get(search))
        .route("/tags", get(list_tags))
        .route("/tags/{tag}", get(tracks_by_tag))
        .route("/tags/{tag}/tracks", get(tracks_by_tag))
        .route("/tracks/{id}/tags", put(set_track_tags))
        .route("/tracks/{id}/tags/{tag}", delete(delete_track_tag))
        .route("/watch", get(list_watch).post(add_watch))
        .route("/watch/check", post(check_watch))
        .route("/watch/{id}", delete(delete_watch))
        .layer(middleware::from_fn_with_state(state.clone(), auth))
        .layer(cors)
        .with_state(state)
}

// ---------------------------------------------------------------------------
// Autenticacion y errores
// ---------------------------------------------------------------------------

async fn auth(State(st): State<Arc<AppState>>, req: Request, next: Next) -> Response {
    if let Some(token) = st.token.as_deref() {
        let provided = req
            .headers()
            .get(AUTHORIZATION)
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.strip_prefix("Bearer "));
        if provided != Some(token) {
            return (
                StatusCode::UNAUTHORIZED,
                Json(json!({ "error": "token invalido o ausente" })),
            )
                .into_response();
        }
    }
    next.run(req).await
}

#[derive(Debug)]
struct ApiError(StatusCode, String);

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        (self.0, Json(json!({ "error": self.1 }))).into_response()
    }
}

impl From<anyhow::Error> for ApiError {
    fn from(e: anyhow::Error) -> Self {
        ApiError(StatusCode::INTERNAL_SERVER_ERROR, e.to_string())
    }
}

impl From<serde_json::Error> for ApiError {
    fn from(e: serde_json::Error) -> Self {
        ApiError(StatusCode::INTERNAL_SERVER_ERROR, e.to_string())
    }
}

impl From<std::io::Error> for ApiError {
    fn from(e: std::io::Error) -> Self {
        ApiError(StatusCode::INTERNAL_SERVER_ERROR, e.to_string())
    }
}

fn bad<T>(msg: impl Into<String>) -> Result<T, ApiError> {
    Err(ApiError(StatusCode::BAD_REQUEST, msg.into()))
}

// ---------------------------------------------------------------------------
// DTOs
// ---------------------------------------------------------------------------

fn default_timeout() -> u64 {
    25
}

fn default_wait() -> bool {
    true
}

fn default_buckets() -> usize {
    analysis::DEFAULT_BUCKETS
}

/// Error en lenguaje humano: problema + acción, sin rutas/IPs/tokens.
fn human_error(status: StatusCode, problem: &str, action: &str) -> ApiError {
    ApiError(status, format!("{problem}. {action}"))
}

/// Resuelve una ruta relativa dentro de `root`, rechazando `..` y rutas
/// absolutas. No expone la ruta canonica del servidor en la respuesta.
async fn resolve_library_path(root: &FsPath, rel: &str) -> Result<PathBuf, ApiError> {
    let candidate = PathBuf::from(rel);
    if candidate.is_absolute()
        || candidate
            .components()
            .any(|c| matches!(c, std::path::Component::ParentDir | std::path::Component::RootDir))
    {
        return Err(human_error(
            StatusCode::BAD_REQUEST,
            "La ruta indicada no es válida",
            "Usa una ruta relativa dentro de la biblioteca.",
        ));
    }
    let root_canon = tokio::fs::canonicalize(root).await.ok();
    let target = root.join(&candidate);
    let target_canon = tokio::fs::canonicalize(&target).await.ok();
    if let (Some(a), Some(b)) = (root_canon, target_canon) {
        if !b.starts_with(a) {
            return Err(human_error(
                StatusCode::FORBIDDEN,
                "El archivo no está dentro de la biblioteca",
                "Importa el archivo desde la carpeta de la app.",
            ));
        }
    }
    Ok(target)
}

fn ffprobe_path(ffmpeg: &FsPath) -> PathBuf {
    let sibling = ffmpeg.with_file_name("ffprobe");
    if sibling.is_file() {
        sibling
    } else {
        PathBuf::from("ffprobe")
    }
}

/// Localiza el sidecar de metadata de una pista y devuelve su contenido.
fn find_info_sidecar(out_dir: &FsPath, track_id: &str) -> Option<Value> {
    fn walk(dir: &FsPath, id: &str, out: &mut Option<Value>) {
        let Ok(entries) = std::fs::read_dir(dir) else {
            return;
        };
        for entry in entries.flatten() {
            if out.is_some() {
                return;
            }
            let path = entry.path();
            if path.is_dir() {
                walk(&path, id, out);
            } else if path
                .file_name()
                .and_then(|n| n.to_str())
                .is_some_and(|n| n.ends_with(".info.json"))
            {
                if let Ok(text) = std::fs::read_to_string(&path) {
                    if let Ok(info) = serde_json::from_str::<Value>(&text) {
                        if info.get("id").and_then(Value::as_str) == Some(id) {
                            *out = Some(info);
                        }
                    }
                }
            }
        }
    }
    let mut found = None;
    walk(out_dir, track_id, &mut found);
    found
}

/// Tras una reimportación de metadata remota, re-aplica los valores locales
/// que el estado pudiera haber perdido. Nunca sobrescribe una edición del DJ:
/// sólo rellena campos vacíos.
async fn rehydrate_local_metadata(st: &Arc<AppState>) {
    let links = export::read_link_index(&st.default_out_dir);
    let data = st.store.snapshot().await;
    let mut current: HashMap<String, (Option<f64>, Option<String>, Option<String>, Vec<store::CuePoint>)> =
        HashMap::new();
    for playlist in data.playlists.values() {
        for track in &playlist.tracks {
            current.insert(
                track.id.clone(),
                (track.bpm, track.musical_key.clone(), track.genre.clone(), track.cue_points.clone()),
            );
        }
    }
    drop(data);
    for (id, link) in links.tracks {
        let Some((bpm, key, genre, cues)) = current.get(&id) else {
            continue;
        };
        let mut patch = serde_json::Map::new();
        let sidecar = find_info_sidecar(&st.default_out_dir, &id);
        if bpm.is_none() {
            if let Some(v) = link
                .assertions
                .iter()
                .find(|a| a.field == "bpm")
                .and_then(|a| a.value.as_f64())
                .or_else(|| sidecar.as_ref().and_then(|s| s.get("bpm")).and_then(Value::as_f64))
            {
                patch.insert("bpm".into(), json!(v));
            }
        }
        if key.is_none() {
            if let Some(v) = link
                .assertions
                .iter()
                .find(|a| a.field == "musical_key")
                .and_then(|a| a.value.as_str())
                .or_else(|| sidecar.as_ref().and_then(|s| s.get("musical_key")).and_then(Value::as_str))
            {
                patch.insert("musical_key".into(), json!(v));
            }
        }
        if genre.is_none() {
            if let Some(v) = sidecar.as_ref().and_then(|s| s.get("genre")).and_then(Value::as_str) {
                patch.insert("genre".into(), json!(v));
            }
        }
        if cues.is_empty() {
            if let Some(v) = sidecar.as_ref().and_then(|s| s.get("cue_points")) {
                patch.insert("cue_points".into(), v.clone());
            }
        }
        if !patch.is_empty() {
            let _ = st.store.update_track_meta(&id, Value::Object(patch)).await;
        }
    }
}

/// Parsea `?url=A&url=B` (y `?url[]=A`) sin depender de serde_urlencoded.
fn parse_query_urls(raw: Option<&str>) -> Vec<String> {
    let Some(raw) = raw else {
        return Vec::new();
    };
    raw.split('&')
        .filter_map(|part| {
            let (key, value) = part.split_once('=')?;
            if key != "url" && key != "url[]" {
                return None;
            }
            let value = value.replace('+', " ");
            let decoded = percent_encoding::percent_decode_str(&value)
                .decode_utf8_lossy()
                .trim()
                .to_string();
            if decoded.is_empty() {
                None
            } else {
                Some(decoded)
            }
        })
        .collect()
}

#[derive(Debug, Deserialize)]
pub struct ListBody {
    pub urls: Vec<String>,
    #[serde(default)]
    pub cookies: Option<PathBuf>,
    #[serde(default)]
    pub cookies_from_browser: Option<String>,
    #[serde(default = "default_timeout")]
    pub socket_timeout: u64,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct DownloadBody {
    pub urls: Vec<String>,
    #[serde(default)]
    pub out_dir: Option<PathBuf>,
    #[serde(default)]
    pub quality: Option<String>,
    #[serde(default)]
    pub jobs: Option<usize>,
    #[serde(default)]
    pub playlist_subdir: Option<bool>,
    #[serde(default)]
    pub max_retries: Option<u32>,
    #[serde(default)]
    pub overwrite: bool,
    #[serde(default)]
    pub dry_run: bool,
    #[serde(default)]
    pub no_thumbnail: bool,
    /// true = esperar y devolver el resumen; false = crear un job (default).
    #[serde(default)]
    pub wait: bool,
    #[serde(default)]
    pub cookies: Option<PathBuf>,
    #[serde(default)]
    pub cookies_from_browser: Option<String>,
    #[serde(default = "default_timeout")]
    pub socket_timeout: u64,
}

#[derive(Debug, Serialize)]
pub struct DownloadResponse {
    pub ok: bool,
    pub tracks: usize,
    pub target: String,
    pub summary: Summary,
    pub elapsed_ms: u128,
}

#[derive(Debug, Deserialize)]
struct FilesQuery {
    #[serde(default)]
    dir: Option<PathBuf>,
    #[serde(default)]
    path: Option<String>,
}

// ---------------------------------------------------------------------------
// Handlers
// ---------------------------------------------------------------------------

async fn health(State(st): State<Arc<AppState>>) -> Json<Value> {
    Json(json!({
        "status": "ok",
        "service": "juicy-crush",
        "version": env!("CARGO_PKG_VERSION"),
        "auth": st.token.is_some(),
        "yt_dlp": st.yt_dlp.to_string_lossy(),
        "ffmpeg": st.ffmpeg.to_string_lossy(),
        "default_out_dir": st.default_out_dir.to_string_lossy(),
        "defaults": {
            "quality": st.default_quality,
            "jobs": st.default_jobs,
            "max_retries": st.default_max_retries,
            "playlist_subdir": st.default_playlist_subdir
        }
    }))
}

async fn list_query(
    State(st): State<Arc<AppState>>,
    RawQuery(q): RawQuery,
) -> Result<Json<Playlist>, ApiError> {
    do_list(
        &st,
        parse_query_urls(q.as_deref()),
        ExtractOptions {
            cookies: None,
            cookies_from_browser: None,
            socket_timeout: default_timeout(),
            verbose: false,
        },
    )
    .await
}

async fn list_json(
    State(st): State<Arc<AppState>>,
    Json(body): Json<ListBody>,
) -> Result<Json<Playlist>, ApiError> {
    do_list(
        &st,
        body.urls,
        ExtractOptions {
            cookies: body.cookies,
            cookies_from_browser: body.cookies_from_browser,
            socket_timeout: body.socket_timeout,
            verbose: false,
        },
    )
    .await
}

async fn do_list(
    st: &Arc<AppState>,
    urls: Vec<String>,
    opts: ExtractOptions,
) -> Result<Json<Playlist>, ApiError> {
    if urls.is_empty() {
        return bad("Debes enviar al menos una URL en 'urls' (o ?url=...).");
    }
    let mut playlists = Vec::with_capacity(urls.len());
    for raw in &urls {
        let yt = st.yt_dlp.clone();
        let u = normalize_url(raw);
        let o = opts.clone();
        let p = tokio::task::spawn_blocking(move || extract(&yt, &u, &o))
            .await
            .map_err(|e| ApiError(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?
            .map_err(ApiError::from)?;
        playlists.push(p);
    }
    let mut result = if playlists.len() == 1 {
        playlists.remove(0)
    } else {
        merge(playlists, urls)
    };
    dedupe(&mut result);
    apply_stored_order(st, &mut result).await;
    let _ = st.store.upsert_playlist(&result).await;
    rehydrate_local_metadata(st).await;
    Ok(Json(result))
}

async fn download_json(
    State(st): State<Arc<AppState>>,
    Json(body): Json<DownloadBody>,
) -> Result<Json<Value>, ApiError> {
    if body.urls.is_empty() {
        return bad("Debes enviar al menos una URL en 'urls'.");
    }

    let out_dir = body
        .out_dir
        .clone()
        .unwrap_or_else(|| st.default_out_dir.clone());
    let subdir = body.playlist_subdir.unwrap_or(st.default_playlist_subdir);
    let quality = QualityProfile::parse(body.quality.as_deref().unwrap_or(&st.default_quality));
    let jobs = body.jobs.unwrap_or(st.default_jobs).max(1);
    let max_retries = body.max_retries.unwrap_or(st.default_max_retries);

    if body.wait {
        let started = Instant::now();
        let playlist = extract_all(&st, &body).await?;
        let target = resolve_target(&out_dir, subdir, &playlist);
        let dl_opts = build_download_options(
            out_dir.clone(),
            jobs,
            quality,
            max_retries,
            subdir,
            &body,
            None,
        );
        let summary = download_all(&st.yt_dlp, &st.ffmpeg, &playlist, &dl_opts)
            .await
            .map_err(ApiError::from)?;
        let _ = export::write_playlist_files(&st.store, &playlist, &out_dir, subdir).await;
        return Ok(Json(serde_json::to_value(DownloadResponse {
            ok: summary.failed.is_empty(),
            tracks: playlist.tracks.len(),
            target,
            summary,
            elapsed_ms: started.elapsed().as_millis(),
        })?));
    }

    let job_id = st
        .jobs
        .create(out_dir.display().to_string(), serde_json::to_value(&body)?)
        .await;

    let task_state = Arc::clone(&st);
    let task_body = body.clone();
    let task_job = job_id.clone();
    tokio::spawn(async move {
        let (ptx, mut prx) = mpsc::unbounded_channel::<ProgressEvent>();
        let forwarder = {
            let manager = task_state.jobs.clone();
            let id = task_job.clone();
            tokio::spawn(async move {
                while let Some(event) = prx.recv().await {
                    manager
                        .apply(JobEvent {
                            job_id: id.clone(),
                            event,
                        })
                        .await;
                }
            })
        };

        let outcome = async {
            let playlist = extract_all(&task_state, &task_body).await?;
            let target = resolve_target(&out_dir, subdir, &playlist);
            task_state.jobs.set_target(&task_job, target.clone()).await;
            task_state
                .jobs
                .set_total(&task_job, playlist.tracks.len())
                .await;

            let dl_opts = build_download_options(
                out_dir.clone(),
                jobs,
                quality,
                max_retries,
                subdir,
                &task_body,
                Some(ptx.clone()),
            );
            let summary =
                download_all(&task_state.yt_dlp, &task_state.ffmpeg, &playlist, &dl_opts).await?;
            let _ =
                export::write_playlist_files(&task_state.store, &playlist, &out_dir, subdir).await;
            Ok::<_, ApiError>(serde_json::to_value(DownloadResponse {
                ok: summary.failed.is_empty(),
                tracks: playlist.tracks.len(),
                target,
                summary,
                elapsed_ms: 0,
            })?)
        }
        .await;

        drop(ptx);
        forwarder.await.ok();

        match outcome {
            Ok(value) => {
                let ok = value.get("ok").and_then(Value::as_bool).unwrap_or(false);
                task_state.jobs.finish(&task_job, ok, value).await;
            }
            Err(e) => {
                task_state
                    .jobs
                    .finish(&task_job, false, json!({ "error": e.1 }))
                    .await;
            }
        }
    });

    Ok(Json(json!({
        "job_id": job_id,
        "status": "running",
        "poll": format!("/jobs/{}", job_id),
        "stream": format!("/jobs/{}/events", job_id)
    })))
}

async fn extract_all(st: &Arc<AppState>, body: &DownloadBody) -> Result<Playlist, ApiError> {
    let opts = ExtractOptions {
        cookies: body.cookies.clone(),
        cookies_from_browser: body.cookies_from_browser.clone(),
        socket_timeout: body.socket_timeout,
        verbose: false,
    };
    let mut playlists = Vec::with_capacity(body.urls.len());
    for raw in &body.urls {
        let yt = st.yt_dlp.clone();
        let u = normalize_url(raw);
        let o = opts.clone();
        let p = tokio::task::spawn_blocking(move || extract(&yt, &u, &o))
            .await
            .map_err(|e| ApiError(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?
            .map_err(ApiError::from)?;
        playlists.push(p);
    }
    let mut result = if playlists.len() == 1 {
        playlists.remove(0)
    } else {
        merge(playlists, body.urls.clone())
    };
    dedupe(&mut result);
    apply_stored_order(st, &mut result).await;
    let _ = st.store.upsert_playlist(&result).await;
    Ok(result)
}

/// Si la playlist ya existe en la biblioteca, conserva el orden elegido por el DJ.
async fn apply_stored_order(st: &Arc<AppState>, playlist: &mut Playlist) {
    let key = playlist
        .id
        .clone()
        .unwrap_or_else(|| playlist.source_url.clone());
    let ids = st.store.ordered_track_ids(&key).await;
    if ids.is_empty() {
        return;
    }
    let mut by_id: HashMap<String, Track> = playlist
        .tracks
        .drain(..)
        .map(|t| (t.id.clone(), t))
        .collect();
    let mut ordered = Vec::with_capacity(by_id.len());
    for id in ids {
        if let Some(track) = by_id.remove(&id) {
            ordered.push(track);
        }
    }
    ordered.extend(by_id.into_values());
    for (i, track) in ordered.iter_mut().enumerate() {
        track.index = i + 1;
    }
    playlist.tracks = ordered;
}

fn resolve_target(out_dir: &FsPath, subdir: bool, playlist: &Playlist) -> String {
    if subdir {
        match playlist.title.as_ref() {
            Some(t) => format!("{}/{}", out_dir.display(), t.trim()),
            None => out_dir.display().to_string(),
        }
    } else {
        out_dir.display().to_string()
    }
}

#[allow(clippy::too_many_arguments)]
fn build_download_options(
    out_dir: PathBuf,
    jobs: usize,
    quality: QualityProfile,
    max_retries: u32,
    playlist_subdir: bool,
    body: &DownloadBody,
    progress: Option<mpsc::UnboundedSender<ProgressEvent>>,
) -> DownloadOptions {
    DownloadOptions {
        out_dir,
        jobs,
        quality,
        max_retries,
        progress,
        overwrite: body.overwrite,
        dry_run: body.dry_run,
        playlist_subdir,
        embed_thumbnail: !body.no_thumbnail,
        cookies: body.cookies.clone(),
        cookies_from_browser: body.cookies_from_browser.clone(),
        verbose: false,
    }
}

async fn list_jobs(State(st): State<Arc<AppState>>) -> Json<Value> {
    Json(json!({ "jobs": st.jobs.all().await }))
}

async fn get_job(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Job>, ApiError> {
    st.jobs
        .get(&id)
        .await
        .map(Json)
        .ok_or(ApiError(StatusCode::NOT_FOUND, "job no encontrado".into()))
}

async fn job_events(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Sse<impl Stream<Item = Result<Event, Infallible>>>, ApiError> {
    if st.jobs.get(&id).await.is_none() {
        return Err(ApiError(StatusCode::NOT_FOUND, "job no encontrado".into()));
    }
    let rx = st.jobs.tx.subscribe();
    let wanted = id;
    let stream = BroadcastStream::new(rx).filter_map(move |item| {
        let id = wanted.clone();
        async move {
            match item {
                Ok(ev) if ev.job_id == id => {
                    let status = ev.event.status.clone();
                    Event::default()
                        .event(status)
                        .json_data(ev.event)
                        .ok()
                        .map(Ok)
                }
                _ => None,
            }
        }
    });
    Ok(Sse::new(stream))
}

fn collect_mp3(dir: &FsPath, base: &FsPath, out: &mut Vec<Value>) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let path = entry.path();
        if path.is_dir() {
            collect_mp3(&path, base, out);
        } else if path.extension().and_then(|e| e.to_str()) == Some("mp3") {
            let rel = path
                .strip_prefix(base)
                .unwrap_or(&path)
                .to_string_lossy()
                .into_owned();
            let size = entry.metadata().map(|m| m.len()).unwrap_or(0);
            out.push(json!({ "path": rel, "size": size }));
        }
    }
}

async fn list_files(State(st): State<Arc<AppState>>, Query(q): Query<FilesQuery>) -> Json<Value> {
    let root = q.dir.unwrap_or_else(|| st.default_out_dir.clone());
    let mut files = Vec::new();
    collect_mp3(&root, &root, &mut files);
    files.sort_by(|a, b| {
        a.get("path")
            .and_then(Value::as_str)
            .cmp(&b.get("path").and_then(Value::as_str))
    });
    Json(json!({
        "dir": root.to_string_lossy(),
        "count": files.len(),
        "files": files
    }))
}

async fn get_file(
    State(st): State<Arc<AppState>>,
    Query(q): Query<FilesQuery>,
) -> Result<Response, ApiError> {
    let Some(rel) = q.path.as_deref() else {
        return bad("Falta 'path' (ruta relativa dentro de out_dir).");
    };
    let root = q.dir.unwrap_or_else(|| st.default_out_dir.clone());
    let root_canon = tokio::fs::canonicalize(&root)
        .await
        .map_err(|_| ApiError(StatusCode::NOT_FOUND, "directorio no encontrado".into()))?;
    let candidate = root.join(rel);
    let target = tokio::fs::canonicalize(&candidate)
        .await
        .map_err(|_| ApiError(StatusCode::NOT_FOUND, "archivo no encontrado".into()))?;
    if !target.starts_with(&root_canon) {
        return Err(ApiError(
            StatusCode::FORBIDDEN,
            "ruta fuera de out_dir".into(),
        ));
    }
    let bytes = tokio::fs::read(&target).await.map_err(ApiError::from)?;
    let name = target
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_else(|| "audio.mp3".into());
    let mut response = Response::new(Body::from(bytes));
    response.headers_mut().insert(
        CONTENT_TYPE,
        "audio/mpeg".parse().expect("content-type valido"),
    );
    response.headers_mut().insert(
        CONTENT_DISPOSITION,
        format!("attachment; filename=\"{}\"", name.replace('"', ""))
            .parse()
            .expect("content-disposition valido"),
    );
    Ok(response)
}

// ---------------------------------------------------------------------------
// Playlists, búsqueda, tags, watch y reintentos
// ---------------------------------------------------------------------------

#[derive(Debug, Deserialize)]
struct SearchQuery {
    #[serde(default)]
    q: Option<String>,
    /// `1`/`true` añade resultados online en caché con badge de procedencia.
    #[serde(default)]
    online: Option<bool>,
    #[serde(default)]
    ttl_secs: Option<u64>,
}

#[derive(Debug, Deserialize)]
struct TagsBody {
    #[serde(default)]
    tags: Vec<String>,
}

#[derive(Debug, Deserialize)]
struct WatchBody {
    url: String,
}

#[derive(Debug, Deserialize)]
struct ImportBody {
    url: String,
    #[serde(default)]
    title: Option<String>,
}

#[derive(Debug, Deserialize)]
struct ReorderBody {
    #[serde(default)]
    ids: Vec<String>,
}

fn default_export_format() -> String {
    "json".into()
}

#[derive(Debug, Deserialize)]
struct ExportQuery {
    #[serde(default = "default_export_format")]
    format: String,
}

#[derive(Debug, Deserialize)]
struct OnlineQuery {
    q: String,
}

#[derive(Debug, Deserialize)]
struct ImportUrlBody {
    url: String,
    #[serde(default)]
    title: Option<String>,
}

#[derive(Debug, Deserialize)]
struct MetricsBody {
    #[serde(default)]
    ids: Option<Vec<String>>,
}

#[derive(Debug, Deserialize)]
struct AutoTagsBody {
    #[serde(default)]
    playlist_id: Option<String>,
}

#[derive(Debug, Deserialize)]
struct RecommendQuery {
    #[serde(default)]
    limit: Option<usize>,
}

#[derive(Debug, Deserialize)]
struct AnalyzeBody {
    /// Ruta relativa al out_dir; si falta se busca el MP3 vinculado.
    #[serde(default)]
    path: Option<String>,
    #[serde(default = "default_buckets")]
    buckets: usize,
    /// `false` (por defecto) crea un job cancelable con progreso.
    #[serde(default)]
    wait: bool,
}

#[derive(Debug, Deserialize)]
struct MetadataExportBody {
    #[serde(default)]
    path: Option<String>,
    #[serde(default)]
    cover: Option<String>,
}

#[derive(Debug, Deserialize, Serialize)]
struct LocalImportBody {
    path: String,
    /// Si se indica, el MP3 se vincula a esta pista existente (sin duplicarla).
    #[serde(default)]
    track_id: Option<String>,
    /// `false` crea un job con progreso y cancelación. Por defecto responde
    /// inline para conservar el contrato anterior.
    #[serde(default = "default_wait")]
    wait: bool,
    #[serde(default)]
    title: Option<String>,
    #[serde(default)]
    bpm: Option<f64>,
    #[serde(default)]
    musical_key: Option<String>,
    #[serde(default)]
    genre: Option<String>,
    #[serde(default)]
    notes: Option<String>,
    #[serde(default)]
    tags: Option<Vec<String>>,
}

fn track_value(
    data: &store::StoreData,
    playlist: &store::StoredPlaylist,
    track: &store::StoredTrack,
) -> Value {
    json!({
        "id": track.id,
        "title": track.title,
        "url": track.url,
        "channel": track.channel,
        "duration_secs": track.duration_secs,
        "playlist_id": playlist.id,
        "playlist_title": playlist.title,
        "tags": data.tags.get(&track.id).cloned().unwrap_or_default(),
        "bpm": track.bpm,
        "musical_key": track.musical_key,
        "genre": track.genre,
        "notes": track.notes,
        "published_at": track.published_at,
        "auto_tags": track.auto_tags,
        "metrics": track.metrics,
    })
}

async fn list_playlists(
    State(st): State<Arc<AppState>>,
    Query(q): Query<SearchQuery>,
) -> Json<Value> {
    let needle = q.q.unwrap_or_default().to_lowercase();
    let data = st.store.snapshot().await;
    let mut items: Vec<Value> = data
        .playlists
        .values()
        .filter(|p| {
            needle.is_empty()
                || p.title.to_lowercase().contains(&needle)
                || p.url.to_lowercase().contains(&needle)
        })
        .map(|p| {
            json!({
                "id": p.id,
                "title": p.title,
                "url": p.url,
                "track_count": p.tracks.len(),
                "updated_at": p.updated_at,
                "is_mix": p.title.to_lowercase().contains("mix")
                    || p.id.to_lowercase().contains("mix"),
            })
        })
        .collect();
    items.sort_by(|a, b| {
        b.get("updated_at")
            .and_then(Value::as_u64)
            .cmp(&a.get("updated_at").and_then(Value::as_u64))
    });
    Json(json!({ "count": items.len(), "playlists": items }))
}

async fn get_playlist(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    let data = st.store.snapshot().await;
    let playlist = data.playlists.get(&id).ok_or(ApiError(
        StatusCode::NOT_FOUND,
        "playlist no encontrada".into(),
    ))?;
    let tracks: Vec<Value> = playlist
        .tracks
        .iter()
        .map(|t| track_value(&data, playlist, t))
        .collect();
    Ok(Json(json!({
        "id": playlist.id,
        "title": playlist.title,
        "url": playlist.url,
        "updated_at": playlist.updated_at,
        "tracks": tracks
    })))
}

/// Actualiza una playlist/mix: descarga sólo las canciones nuevas y actualiza el estado.
async fn refresh_playlist(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    let stored = st
        .store
        .snapshot()
        .await
        .playlists
        .get(&id)
        .cloned()
        .ok_or(ApiError(
            StatusCode::NOT_FOUND,
            "playlist no encontrada".into(),
        ))?;

    let yt = st.yt_dlp.clone();
    let url = stored.url.clone();
    let opts = ExtractOptions {
        cookies: None,
        cookies_from_browser: None,
        socket_timeout: 25,
        verbose: false,
    };
    let fresh = tokio::task::spawn_blocking(move || extract(&yt, &url, &opts))
        .await
        .map_err(|e| ApiError(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?
        .map_err(ApiError::from)?;

    let known: std::collections::HashSet<String> =
        stored.tracks.iter().map(|t| t.id.clone()).collect();
    let new_tracks: Vec<Track> = fresh
        .tracks
        .iter()
        .filter(|t| !known.contains(&t.id))
        .cloned()
        .collect();

    if !new_tracks.is_empty() {
        let mut playlist = fresh.clone();
        playlist.tracks = new_tracks.clone();
        let dl_opts = DownloadOptions {
            out_dir: st.default_out_dir.clone(),
            jobs: st.default_jobs,
            quality: QualityProfile::parse(&st.default_quality),
            max_retries: st.default_max_retries,
            progress: None,
            overwrite: false,
            dry_run: false,
            playlist_subdir: st.default_playlist_subdir,
            embed_thumbnail: true,
            cookies: None,
            cookies_from_browser: None,
            verbose: false,
        };
        let _ = download_all(&st.yt_dlp, &st.ffmpeg, &playlist, &dl_opts).await;
    }

    let mut merged = stored;
    for t in &new_tracks {
        merged.tracks.push(StoredTrack {
            id: t.id.clone(),
            title: t.title.clone(),
            url: t.url.clone(),
            channel: t.channel.clone(),
            duration_secs: t.duration_secs,
            ..Default::default()
        });
    }
    merged.updated_at = store::now();
    {
        st.store
            .data
            .write()
            .await
            .playlists
            .insert(id.clone(), merged.clone());
    }
    let _ = st.store.save().await;
    rehydrate_local_metadata(&st).await;

    Ok(Json(json!({
        "id": id,
        "added": new_tracks.len(),
        "total": merged.tracks.len(),
        "title": merged.title
    })))
}

/// Importa una playlist de YouTube Music al estado local (metadata + orden).
async fn import_playlist(
    State(st): State<Arc<AppState>>,
    Json(body): Json<ImportBody>,
) -> Result<Json<Value>, ApiError> {
    let url = normalize_url(&body.url);
    let yt = st.yt_dlp.clone();
    let extract_url = url.clone();
    let opts = ExtractOptions {
        cookies: None,
        cookies_from_browser: None,
        socket_timeout: 25,
        verbose: false,
    };
    let playlist = tokio::task::spawn_blocking(move || extract(&yt, &extract_url, &opts))
        .await
        .map_err(|e| ApiError(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?
        .map_err(ApiError::from)?;
    let title = body
        .title
        .map(|t| t.trim().to_string())
        .filter(|t| !t.is_empty());
    st.store
        .import_playlist(&playlist, title)
        .await
        .map_err(ApiError::from)?;
    rehydrate_local_metadata(&st).await;
    let id = playlist.id.clone().unwrap_or_else(|| url.clone());
    get_playlist(State(st), Path(id)).await
}

/// Reordena las canciones de un mix/playlist según la lista de IDs recibida.
async fn reorder_playlist(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
    Json(body): Json<ReorderBody>,
) -> Result<Json<Value>, ApiError> {
    if !st.store.snapshot().await.playlists.contains_key(&id) {
        return Err(ApiError(
            StatusCode::NOT_FOUND,
            "playlist no encontrada".into(),
        ));
    }
    st.store
        .reorder_tracks(&id, body.ids.clone())
        .await
        .map_err(ApiError::from)?;
    Ok(Json(json!({ "ok": true, "order": body.ids })))
}

/// Restaura el orden original de la playlist/mix.
async fn restore_playlist_order(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    if !st.store.snapshot().await.playlists.contains_key(&id) {
        return Err(ApiError(
            StatusCode::NOT_FOUND,
            "playlist no encontrada".into(),
        ));
    }
    st.store.restore_order(&id).await.map_err(ApiError::from)?;
    Ok(Json(json!({ "ok": true, "id": id })))
}

/// Actualiza metadata de una canción (BPM, key, género, notas, etiquetas...).
async fn patch_track(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
    Json(patch): Json<Value>,
) -> Result<Json<Value>, ApiError> {
    if !patch.is_object() {
        return Err(ApiError(
            StatusCode::BAD_REQUEST,
            "Se espera un objeto JSON".into(),
        ));
    }
    st.store
        .update_track_meta(&id, patch)
        .await
        .map_err(ApiError::from)?;
    let data = st.store.snapshot().await;
    for playlist in data.playlists.values() {
        if let Some(track) = playlist.tracks.iter().find(|t| t.id == id) {
            return Ok(Json(track_value(&data, playlist, track)));
        }
    }
    Err(ApiError(
        StatusCode::NOT_FOUND,
        "canción no encontrada".into(),
    ))
}

/// Metadata completa de una pista, incluyendo cues, letra y ficheros.
async fn track_info(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    let data = st.store.snapshot().await;
    for playlist in data.playlists.values() {
        if let Some((pos, track)) = playlist.tracks.iter().enumerate().find(|(_, t)| t.id == id) {
            let _ = pos;
            let mut files = Vec::new();
            // Busca por ID leyendo los sidecars: el orden del DJ puede diferir
            // del nombre de archivo original.
            for dir in [
                st.default_out_dir.clone(),
                st.default_out_dir.join("max"),
                st.default_out_dir.join("optimized"),
            ] {
                let Ok(entries) = std::fs::read_dir(&dir) else {
                    continue;
                };
                for entry in entries.flatten() {
                    let name = entry.file_name().to_string_lossy().into_owned();
                    if !name.ends_with(".info.json") {
                        continue;
                    }
                    let Ok(text) = std::fs::read_to_string(entry.path()) else {
                        continue;
                    };
                    let Ok(info) = serde_json::from_str::<Value>(&text) else {
                        continue;
                    };
                    if info.get("id").and_then(Value::as_str) != Some(id.as_str()) {
                        continue;
                    }
                    let file = info
                        .get("file")
                        .and_then(Value::as_str)
                        .map(PathBuf::from)
                        .unwrap_or_else(|| {
                            dir.join(name.trim_end_matches(".info.json"))
                                .with_extension("mp3")
                        });
                    if file.exists() {
                        let kind = if file.components().any(|c| c.as_os_str() == "optimized") {
                            "optimized"
                        } else {
                            "max"
                        };
                        files.push(json!({
                            "kind": kind,
                            "path": file.to_string_lossy(),
                            "size": std::fs::metadata(&file).map(|m| m.len()).unwrap_or(0)
                        }));
                    }
                }
            }
            let links = export::read_link_index(&st.default_out_dir);
            let link = links.tracks.get(&id);
            let analysis = analysis::read_sidecars(&st.default_out_dir)
                .into_iter()
                .find(|a| a.track_id == id);
            return Ok(Json(json!({
                "id": track.id,
                "title": track.title,
                "url": track.url,
                "channel": track.channel,
                "duration_secs": track.duration_secs,
                "bpm": track.bpm,
                "musical_key": track.musical_key,
                "genre": track.genre,
                "notes": track.notes,
                "published_at": track.published_at,
                "auto_tags": track.auto_tags,
                "metrics": track.metrics,
                "tags": track.tags.clone().or_else(|| data.tags.get(&id).cloned()).unwrap_or_default(),
                "cue_points": track.cue_points,
                "lyrics": track.lyrics,
                "analysis": analysis,
                "source_refs": link.map(|l| l.source_refs.clone()).unwrap_or_default(),
                "metadata_assertions": link.map(|l| l.assertions.clone()).unwrap_or_default(),
                "files": files
            })));
        }
    }
    Err(ApiError(
        StatusCode::NOT_FOUND,
        "pista no encontrada".into(),
    ))
}

/// Exporta la playlist como JSON o M3U en texto.
async fn export_playlist_text(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
    Query(q): Query<ExportQuery>,
) -> Result<Response, ApiError> {
    let data = st.store.snapshot().await;
    let playlist = data.playlists.get(&id).ok_or(ApiError(
        StatusCode::NOT_FOUND,
        "playlist no encontrada".into(),
    ))?;
    let text = if q.format.eq_ignore_ascii_case("m3u") {
        let mut out = String::from("#EXTM3U\n#PLAYLIST:".to_string() + &playlist.title + "\n");
        for (i, t) in playlist.tracks.iter().enumerate() {
            out.push_str(&format!(
                "#EXTINF:{},{}\n{:02} - {}.mp3\n",
                t.duration_secs.map(|d| d as i64).unwrap_or(-1),
                t.title,
                i + 1,
                t.title
            ));
        }
        out
    } else {
        let tracks: Vec<Value> = playlist
            .tracks
            .iter()
            .enumerate()
            .map(|(i, t)| {
                json!({
                    "position": i + 1,
                    "id": t.id,
                    "title": t.title,
                    "url": t.url,
                    "duration_secs": t.duration_secs,
                    "bpm": t.bpm,
                    "musical_key": t.musical_key,
                    "genre": t.genre,
                    "notes": t.notes,
                    "tags": t.tags,
                    "cue_points": t.cue_points,
                    "lyrics": t.lyrics,
                })
            })
            .collect();
        serde_json::to_string_pretty(&json!({
            "id": playlist.id,
            "title": playlist.title,
            "source_url": playlist.url,
            "updated_at": playlist.updated_at,
            "tracks": tracks
        }))
        .map_err(ApiError::from)?
    };
    let content_type = if q.format.eq_ignore_ascii_case("m3u") {
        "audio/mpegurl"
    } else {
        "application/json"
    };
    Ok(([(CONTENT_TYPE, content_type)], text).into_response())
}

/// Escribe playlist.json, playlist.m3u8 y sidecars en el directorio de salida.
async fn export_playlist_files(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    let data = st.store.snapshot().await;
    let stored = data.playlists.get(&id).ok_or(ApiError(
        StatusCode::NOT_FOUND,
        "playlist no encontrada".into(),
    ))?;
    let mut playlist = Playlist {
        source_url: stored.url.clone(),
        kind: crate::model::SourceKind::Playlist,
        id: Some(stored.id.clone()),
        title: Some(stored.title.clone()),
        channel: None,
        tracks: stored
            .tracks
            .iter()
            .enumerate()
            .map(|(i, t)| crate::model::Track {
                index: i + 1,
                id: t.id.clone(),
                title: t.title.clone(),
                url: t.url.clone(),
                channel: t.channel.clone(),
                duration_secs: t.duration_secs,
                thumbnail: None,
                published_at: t.published_at.clone(),
            })
            .collect(),
    };
    drop(data);
    apply_stored_order(&st, &mut playlist).await;
    let files = export::write_playlist_files(
        &st.store,
        &playlist,
        &st.default_out_dir,
        st.default_playlist_subdir,
    )
    .await
    .map_err(ApiError::from)?;
    Ok(Json(json!({
        "ok": true,
        "files": files.iter().map(|p| export::portable_relative(p, &st.default_out_dir)).collect::<Vec<_>>()
    })))
}

/// Importa o vincula un MP3 local. El archivo se **copia** a la biblioteca con
/// SHA-256 verificado; si se da `track_id`, se vincula a esa pista sin
/// duplicarla y los metadatos ID3 entran como aserciones (nunca sobreescriben
/// BPM/key/cues del DJ).
async fn import_local_core(
    st: &Arc<AppState>,
    body: LocalImportBody,
    progress: Option<&(dyn Fn(u8, &str) + Send + Sync)>,
    cancel: &AtomicBool,
) -> Result<Value, ApiError> {
    let report = |pct: u8, stage: &str| {
        if let Some(callback) = progress {
            callback(pct, stage);
        }
    };
    let stopped = || cancel.load(Ordering::Relaxed);
    let LocalImportBody {
        path,
        track_id,
        wait: _,
        title,
        bpm,
        musical_key,
        genre,
        notes,
        tags,
    } = body;

    if stopped() {
        return Err(human_error(
            StatusCode::BAD_REQUEST,
            "La importación se canceló",
            "Vuelve a iniciarla cuando quieras.",
        ));
    }
    if path.trim().is_empty() {
        return Err(human_error(
            StatusCode::BAD_REQUEST,
            "No se indicó ningún archivo",
            "Selecciona un archivo MP3 de tu dispositivo.",
        ));
    }
    let source = PathBuf::from(&path);
    if !source.is_file() {
        return Err(human_error(
            StatusCode::BAD_REQUEST,
            "No pudimos leer el archivo seleccionado",
            "Comprueba que el archivo existe y vuelve a intentarlo.",
        ));
    }
    report(10, "leyendo archivo");
    let source_hash = export::sha256_file(&source).map_err(|_| {
        human_error(
            StatusCode::BAD_REQUEST,
            "No pudimos leer el archivo seleccionado",
            "Comprueba que el archivo existe y vuelve a intentarlo.",
        )
    })?;
    let size = std::fs::metadata(&source).map(|m| m.len()).unwrap_or(0);
    let data = st.store.snapshot().await;
    let existing = match track_id.as_deref() {
        Some(id) => {
            let mut found = None;
            for (playlist_id, playlist) in &data.playlists {
                if let Some(track) = playlist.tracks.iter().find(|t| t.id == id) {
                    found = Some((track.clone(), playlist_id.clone(), playlist.title.clone()));
                    break;
                }
            }
            Some(found.ok_or_else(|| {
                human_error(
                    StatusCode::NOT_FOUND,
                    "No encontramos la canción a la que quieres vincular el archivo",
                    "Abre la canción desde tu biblioteca y vuelve a intentarlo.",
                )
            })?)
        }
        None => None,
    };
    drop(data);

    let (id, title, playlist_title, old_track) = match &existing {
        Some((track, _, ptitle)) => (
            track.id.clone(),
            track.title.clone(),
            Some(ptitle.clone()),
            Some(track.clone()),
        ),
        None => {
            let id = format!("local:{}", uuid::Uuid::new_v4());
            let title = title
                .filter(|t| !t.trim().is_empty())
                .unwrap_or_else(|| {
                    source
                        .file_stem()
                        .map(|s| s.to_string_lossy().into_owned())
                        .unwrap_or_else(|| id.clone())
                });
            (id, title, None, None)
        }
    };

    let mut stem = sanitize_filename::sanitize(&format!("{id} - {title}"));
    if stem.len() > 120 {
        stem.truncate(120);
        stem = stem.trim_end().to_string();
    }
    let base = if st.default_playlist_subdir {
        playlist_title
            .as_ref()
            .map(|t| st.default_out_dir.join(sanitize_filename::sanitize(t.trim())))
            .unwrap_or_else(|| st.default_out_dir.clone())
    } else {
        st.default_out_dir.clone()
    };
    let mut destination = base.join(format!("{stem}.mp3"));
    let same_hash = |p: &PathBuf| export::sha256_file(p).ok().as_deref() == Some(source_hash.as_str());
    if destination.exists() && !same_hash(&destination) {
        destination = base.join(format!("{stem}-{}.mp3", &source_hash[..8]));
    }
    if !destination.exists() || !same_hash(&destination) {
        if stopped() {
            return Err(human_error(
                StatusCode::BAD_REQUEST,
                "La importación se canceló",
                "Vuelve a iniciarla cuando quieras.",
            ));
        }
        report(35, "copiando archivo");
        let verified = export::copy_verified(&source, &destination).map_err(|_| {
            human_error(
                StatusCode::INTERNAL_SERVER_ERROR,
                "No pudimos guardar el archivo en tu biblioteca",
                "Comprueba que haya espacio libre y vuelve a intentarlo.",
            )
        })?;
        if verified != source_hash {
            return Err(human_error(
                StatusCode::INTERNAL_SERVER_ERROR,
                "La copia no coincide con el archivo original",
                "Vuelve a importarlo; no se ha modificado tu biblioteca.",
            ));
        }
    }
    if stopped() {
        return Err(human_error(
            StatusCode::BAD_REQUEST,
            "La importación se canceló",
            "Vuelve a iniciarla cuando quieras.",
        ));
    }
    report(55, "leyendo metadatos del archivo");
    let imported = export::read_id3(
        &ffprobe_path(&st.ffmpeg),
        &st.ffmpeg,
        &destination,
        &base.join("covers"),
        &stem,
    )
    .unwrap_or_default();

    report(75, "guardando vínculo");
    let file_rel = export::portable_relative(&destination, &st.default_out_dir);
    let mut index = export::read_link_index(&st.default_out_dir);
    let previous = index.tracks.get(&id);
    let mut refs: Vec<export::SourceRef> = previous
        .map(|link| link.source_refs.clone())
        .unwrap_or_default();
    let mut push_ref = |reference: export::SourceRef| {
        let duplicate = refs.iter().any(|r| {
            r.kind == reference.kind && r.file == reference.file && r.url == reference.url
        });
        if !duplicate {
            refs.push(reference);
        }
    };
    if let Some(track) = &old_track {
        if track.url.starts_with("http://") || track.url.starts_with("https://") {
            push_ref(export::SourceRef {
                kind: "youtube".into(),
                file: None,
                sha256: None,
                size: None,
                url: Some(track.url.clone()),
                added_at: store::now(),
            });
        }
    }
    push_ref(export::SourceRef {
        kind: "mp3_file".into(),
        file: Some(file_rel.clone()),
        sha256: Some(source_hash.clone()),
        size: Some(size),
        url: None,
        added_at: store::now(),
    });
    let mut assertions: Vec<export::MetadataAssertion> = previous
        .map(|link| link.assertions.clone())
        .unwrap_or_default();
    for assertion in imported.assertions {
        if !assertions.iter().any(|a| {
            a.field == assertion.field
                && a.origin == assertion.origin
                && a.value == assertion.value
        }) {
            assertions.push(assertion);
        }
    }
    let link = export::TrackLink {
        track_id: id.clone(),
        file: file_rel.clone(),
        sha256: source_hash.clone(),
        size,
        source_refs: refs.clone(),
        assertions: assertions.clone(),
        linked_at: previous.map(|l| l.linked_at).unwrap_or_else(store::now),
    };
    index.tracks.insert(id.clone(), link);
    export::write_link_index(&st.default_out_dir, &index).map_err(|_| {
        human_error(
            StatusCode::INTERNAL_SERVER_ERROR,
            "No pudimos guardar el vínculo del archivo",
            "Vuelve a intentarlo; tu biblioteca no se ha borrado.",
        )
    })?;

    let info_path = base.join(format!("{stem}.info.json"));
    let mut info = find_info_sidecar(&st.default_out_dir, &id).unwrap_or_else(|| json!({}));
    info["id"] = json!(id);
    info["title"] = json!(title);
    info["file"] = json!(export::portable_relative(&destination, &base));
    info["sha256"] = json!(source_hash);
    info["source_refs"] = json!(refs);
    info["metadata_assertions"] = json!(assertions);
    if info.get("analysis_version").is_none() {
        info["analysis_version"] = Value::Null;
    }
    if let Ok(text) = serde_json::to_string_pretty(&info) {
        let _ = tokio::fs::write(&info_path, text).await;
    }

    // Precedencia §3: el DJ gana. Sólo se rellenan campos vacíos; los cues
    // nunca se tocan desde un archivo importado.
    let assertion_value = |field: &str| -> Option<Value> {
        assertions
            .iter()
            .find(|a| a.field == field)
            .map(|a| a.value.clone())
    };
    if let Some(old) = &old_track {
        let mut patch = serde_json::Map::new();
        if old.bpm.is_none() {
            if let Some(v) = bpm.or_else(|| assertion_value("bpm").and_then(|v| v.as_f64())) {
                patch.insert("bpm".into(), json!(v));
            }
        }
        if old.musical_key.is_none() {
            if let Some(v) = musical_key.or_else(|| {
                assertion_value("musical_key")
                    .and_then(|v| v.as_str().map(str::to_string))
            }) {
                patch.insert("musical_key".into(), json!(v));
            }
        }
        if old.genre.is_none() {
            if let Some(v) = genre.or_else(|| {
                assertion_value("genre")
                    .and_then(|v| v.as_str().map(str::to_string))
            }) {
                patch.insert("genre".into(), json!(v));
            }
        }
        if !patch.is_empty() {
            let _ = st.store.update_track_meta(&id, Value::Object(patch)).await;
        }
    } else {
        let track = StoredTrack {
            id: id.clone(),
            title: title.clone(),
            url: format!("file://{file_rel}"),
            channel: assertion_value("artist")
                .and_then(|v| v.as_str().map(str::to_string)),
            duration_secs: None,
            bpm: bpm.or_else(|| assertion_value("bpm").and_then(|v| v.as_f64())),
            musical_key: musical_key.or_else(|| {
                assertion_value("musical_key")
                    .and_then(|v| v.as_str().map(str::to_string))
            }),
            genre: genre.or_else(|| assertion_value("genre").and_then(|v| v.as_str().map(str::to_string))),
            notes,
            tags,
            cue_points: Vec::new(),
            lyrics: None,
            ..Default::default()
        };
        let playlist = StoredPlaylist {
            id: id.clone(),
            url: format!("file://{file_rel}"),
            title: title.clone(),
            tracks: vec![track],
            updated_at: store::now(),
            original_ids: vec![id.clone()],
        };
        st.store
            .data
            .write()
            .await
            .playlists
            .insert(id.clone(), playlist);
        let _ = st.store.save().await;
    }
    report(100, "listo");
    Ok(json!({
        "ok": true,
        "id": id,
        "linked": old_track.is_some(),
        "title": title,
        "path": file_rel,
        "sha256": source_hash,
        "size": size,
        "source_refs": refs,
        "metadata_assertions": assertions,
        "cover_file": imported.cover_file,
        "cover_is_placeholder": imported.cover_is_placeholder,
        "message": if old_track.is_some() {
            "El MP3 queda vinculado a esta canción; tus ajustes se han conservado."
        } else {
            "El MP3 se ha copiado a tu biblioteca y sus metadatos se han importado."
        },
    }))
}

/// Endpoint retrocompatible: `path` sigue siendo suficiente; `track_id`
/// vincula a una pista existente. `wait=false` devuelve un job cancelable.
async fn import_local_file(
    State(st): State<Arc<AppState>>,
    Json(body): Json<LocalImportBody>,
) -> Result<Json<Value>, ApiError> {
    if body.wait {
        let flag = AtomicBool::new(false);
        return import_local_core(&st, body, None, &flag)
            .await
            .map(Json);
    }
    let job_id = st
        .jobs
        .create("Importar MP3".into(), serde_json::to_value(&body)?)
        .await;
    let task_state = Arc::clone(&st);
    let task_job = job_id.clone();
    tokio::spawn(async move {
        let (tx, mut rx) = mpsc::unbounded_channel::<ProgressEvent>();
        let manager = task_state.jobs.clone();
        let forward_id = task_job.clone();
        let forwarder = tokio::spawn(async move {
            while let Some(event) = rx.recv().await {
                manager
                    .apply(JobEvent {
                        job_id: forward_id.clone(),
                        event,
                    })
                    .await;
            }
        });
        let progress = |pct: u8, stage: &str| {
            let _ = tx.send(ProgressEvent {
                index: pct as usize,
                total: 100,
                id: String::new(),
                title: stage.to_string(),
                status: "progress".into(),
                message: Some(format!("{pct}%")),
            });
        };
        let flag = cancel_flag(&task_job);
        let outcome = import_local_core(&task_state, body, Some(&progress), &flag).await;
        drop(tx);
        forwarder.await.ok();
        match outcome {
            Ok(value) => {
                task_state.jobs.finish(&task_job, true, value).await;
            }
            Err(error) => {
                let status = if flag.load(Ordering::Relaxed) {
                    "cancelled"
                } else {
                    "failed"
                };
                task_state
                    .jobs
                    .finish_status(&task_job, status, json!({ "error": error.1 }))
                    .await;
            }
        }
    });
    Ok(Json(json!({
        "job_id": job_id,
        "status": "running",
        "poll": format!("/jobs/{job_id}"),
        "stream": format!("/jobs/{job_id}/events"),
    })))
}

/// Actualiza visualizaciones/likes/fecha y posiciones en charts.
async fn refresh_metrics_handler(
    State(st): State<Arc<AppState>>,
    Json(body): Json<MetricsBody>,
) -> Result<Json<Value>, ApiError> {
    let updated = metrics::refresh_metrics(&st.yt_dlp, &st.store, &st.charts, body.ids.as_deref())
        .await
        .map_err(ApiError::from)?;
    Ok(Json(json!({ "ok": true, "updated": updated })))
}

async fn track_metrics(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    let data = st.store.snapshot().await;
    for playlist in data.playlists.values() {
        if let Some(track) = playlist.tracks.iter().find(|t| t.id == id) {
            return Ok(Json(json!({
                "id": id,
                "published_at": track.published_at,
                "current": track.metrics,
                "history": track.metrics_history,
                "auto_tags": track.auto_tags
            })));
        }
    }
    Err(ApiError(
        StatusCode::NOT_FOUND,
        "pista no encontrada".into(),
    ))
}

async fn auto_tags_handler(
    State(st): State<Arc<AppState>>,
    Json(body): Json<AutoTagsBody>,
) -> Result<Json<Value>, ApiError> {
    let (tagged, tags) = metrics::generate_auto_tags(&st.store, body.playlist_id.as_deref())
        .await
        .map_err(ApiError::from)?;
    Ok(Json(json!({ "ok": true, "tagged": tagged, "tags": tags })))
}

async fn charts_handler(State(st): State<Arc<AppState>>) -> Json<Value> {
    let data = st.store.snapshot().await;
    let charts: Vec<Value> = st
        .charts
        .iter()
        .map(|url| {
            let fetched_at = data
                .playlists
                .values()
                .flat_map(|p| p.tracks.iter())
                .filter_map(|t| t.metrics.as_ref())
                .filter(|m| {
                    m.chart_title
                        .as_deref()
                        .is_some_and(|title| !title.is_empty())
                })
                .map(|m| m.fetched_at)
                .max();
            json!({
                "id": url,
                "url": url,
                "title": "Lista configurada",
                // Etiqueta obligatoria: nunca "YouTube Charts" (§0.5).
                "label": "Posición en lista configurada",
                "position_label": "posición en lista configurada",
                "fetched_at": fetched_at,
            })
        })
        .collect();
    Json(json!({ "count": charts.len(), "charts": charts }))
}

/// Búsqueda online de sólo metadata (sin descargar ni escribir en la
/// biblioteca). Con caché TTL; si falla, degrada a resultados locales con un
/// mensaje humano. Sin UA rotado ni firma de navegador (D3).
async fn online_search(
    State(st): State<Arc<AppState>>,
    Query(q): Query<OnlineQuery>,
) -> Result<Json<Value>, ApiError> {
    let needle = q.q.trim();
    if needle.is_empty() {
        return Err(human_error(
            StatusCode::BAD_REQUEST,
            "La búsqueda está vacía",
            "Escribe el nombre de una canción o artista.",
        ));
    }
    let key = needle.to_lowercase();
    if let Some(cached) = cache_lookup(&key, ONLINE_TTL_SECS) {
        let fetched_at = cached
            .first()
            .and_then(|v| v.get("fetched_at"))
            .and_then(Value::as_u64)
            .unwrap_or_else(store::now);
        return Ok(Json(json!({
            "query": q.q,
            "source": "youtube",
            "fetched_at": fetched_at,
            "cache": "hit",
            "degraded": false,
            "count": cached.len(),
            "results": cached,
        })));
    }

    let adapter = music_source::YtDlpAdapter::new(st.yt_dlp.clone());
    match adapter.search(needle).await {
        Ok(found) => {
            let results: Vec<Value> = found.iter().map(source_track_value).collect();
            let fetched_at = cache_store(&key, results.clone());
            Ok(Json(json!({
                "query": q.q,
                "source": "youtube",
                "fetched_at": fetched_at,
                "cache": "miss",
                "degraded": false,
                "count": results.len(),
                "results": results,
            })))
        }
        Err(_) => {
            // Degradación honesta: resultados locales con su fecha de captura.
            let data = st.store.snapshot().await;
            let lowered = key.as_str();
            let mut local: Vec<Value> = Vec::new();
            for playlist in data.playlists.values() {
                for track in &playlist.tracks {
                    if track.title.to_lowercase().contains(lowered)
                        || track
                            .channel
                            .as_deref()
                            .unwrap_or("")
                            .to_lowercase()
                            .contains(lowered)
                    {
                        let mut value = track_value(&data, playlist, track);
                        value["source"] = json!("local");
                        value["captured_at"] = json!(playlist.updated_at);
                        value["fetched_at"] = Value::Null;
                        local.push(value);
                    }
                }
            }
            Ok(Json(json!({
                "query": q.q,
                "source": "local",
                "fetched_at": null,
                "cache": "none",
                "degraded": true,
                "message": "La búsqueda online no está disponible ahora; se muestran sólo resultados de tu biblioteca. Puedes volver a intentarlo en unos minutos.",
                "count": local.len(),
                "results": local,
            })))
        }
    }
}

/// Importa una canción encontrada online a la biblioteca local.
async fn import_url_track(
    State(st): State<Arc<AppState>>,
    Json(body): Json<ImportUrlBody>,
) -> Result<Json<Value>, ApiError> {
    let url = normalize_url(&body.url);
    let yt = st.yt_dlp.clone();
    let u = url.clone();
    let opts = ExtractOptions {
        cookies: None,
        cookies_from_browser: None,
        socket_timeout: 25,
        verbose: false,
    };
    let mut found = tokio::task::spawn_blocking(move || extract(&yt, &u, &opts))
        .await
        .map_err(|e| ApiError(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?
        .map_err(ApiError::from)?;
    if let Some(title) = body.title.filter(|t| !t.trim().is_empty()) {
        if let Some(track) = found.tracks.first_mut() {
            track.title = title;
        }
    }
    found.id = Some("online:finds".into());
    found.title = Some("Hallados online".into());
    st.store
        .upsert_playlist(&found)
        .await
        .map_err(ApiError::from)?;
    rehydrate_local_metadata(&st).await;
    Ok(Json(json!({
        "ok": true,
        "id": found.tracks.first().map(|t| t.id.clone()).unwrap_or_default(),
        "title": found.tracks.first().map(|t| t.title.clone()).unwrap_or_default()
    })))
}

fn cache_lookup(query: &str, ttl_secs: u64) -> Option<Vec<Value>> {
    let cache = online_cache().lock().unwrap_or_else(|e| e.into_inner());
    let entry = cache.get(query)?;
    if store::now().saturating_sub(entry.fetched_at) <= ttl_secs {
        Some(entry.results.clone())
    } else {
        None
    }
}

fn cache_store(query: &str, results: Vec<Value>) -> u64 {
    let fetched_at = store::now();
    let mut cache = online_cache().lock().unwrap_or_else(|e| e.into_inner());
    cache.insert(
        query.to_string(),
        CachedSearch {
            fetched_at,
            results,
        },
    );
    fetched_at
}

fn source_track_value(track: &music_source::SourceTrack) -> Value {
    serde_json::to_value(track).unwrap_or_else(|_| json!({}))
}

/// Búsqueda federada: FTS/local primero y, si se pide `online=1`, resultados
/// remotos con `source: youtube` y `fetched_at`. Los resultados online nunca
/// se escriben en la biblioteca hasta una importación explícita.
async fn search(State(st): State<Arc<AppState>>, Query(q): Query<SearchQuery>) -> Json<Value> {
    let needle = q.q.unwrap_or_default().trim().to_lowercase();
    let data = st.store.snapshot().await;
    if needle.is_empty() {
        return Json(json!({
            "source": "local", "sources": ["local"],
            "playlists": [], "tracks": [], "count": 0
        }));
    }
    let playlists: Vec<Value> = data
        .playlists
        .values()
        .filter(|p| {
            p.title.to_lowercase().contains(&needle)
                || p.id.to_lowercase().contains(&needle)
                || p.url.to_lowercase().contains(&needle)
        })
        .map(|p| {
            json!({
                "id": p.id,
                "title": p.title,
                "url": p.url,
                "track_count": p.tracks.len(),
                "is_mix": p.title.to_lowercase().contains("mix"),
                "source": "local",
                "captured_at": p.updated_at,
                "fetched_at": null,
            })
        })
        .collect();
    let mut tracks = Vec::new();
    for playlist in data.playlists.values() {
        for track in &playlist.tracks {
            let tags = data.tags.get(&track.id).cloned().unwrap_or_default();
            if track.title.to_lowercase().contains(&needle)
                || track
                    .channel
                    .as_deref()
                    .unwrap_or("")
                    .to_lowercase()
                    .contains(&needle)
                || tags.iter().any(|t| t.to_lowercase().contains(&needle))
            {
                let mut value = track_value(&data, playlist, track);
                value["source"] = json!("local");
                value["captured_at"] = json!(playlist.updated_at);
                value["fetched_at"] = Value::Null;
                tracks.push(value);
            }
        }
    }
    drop(data);

    let mut sources = vec!["local".to_string()];
    let mut online = Vec::new();
    if q.online.unwrap_or(false) {
        let ttl = q.ttl_secs.unwrap_or(ONLINE_TTL_SECS).min(86_400);
        online = cache_lookup(&needle, ttl).unwrap_or_default();
        let fetched_at: Option<u64>;
        if online.is_empty() {
            let adapter = music_source::YtDlpAdapter::new(st.yt_dlp.clone());
            match adapter.search(&needle).await {
                Ok(found) => {
                    online = found.iter().map(source_track_value).collect();
                    fetched_at = Some(cache_store(&needle, online.clone()));
                }
                Err(_) => {
                    // Sin ocultación: se informa de la degradación en la respuesta.
                    return Json(json!({
                        "query": needle,
                        "source": "local",
                        "sources": sources,
                        "playlists": playlists,
                        "tracks": tracks,
                        "count": playlists.len() + tracks.len(),
                        "degraded": true,
                        "message": "La búsqueda online no está disponible ahora; se muestran sólo resultados de tu biblioteca. Puedes volver a intentarlo en unos minutos.",
                    }));
                }
            }
        } else {
            fetched_at = online
                .first()
                .and_then(|v| v.get("fetched_at"))
                .and_then(Value::as_u64);
        }
        let known: std::collections::HashSet<String> = tracks
            .iter()
            .filter_map(|v| v.get("title").and_then(Value::as_str))
            .map(|t| t.trim().to_lowercase())
            .collect();
        online.retain(|v| {
            !v.get("title")
                .and_then(Value::as_str)
                .is_some_and(|t| known.contains(&t.trim().to_lowercase()))
        });
        if !online.is_empty() {
            sources.push("youtube".into());
        }
        if let Some(at) = fetched_at {
            for value in &mut online {
                value["fetched_at"] = json!(at);
            }
        }
    }

    let count = playlists.len() + tracks.len() + online.len();
    Json(json!({
        "query": needle,
        "source": "local",
        "sources": sources,
        "playlists": playlists,
        "tracks": tracks,
        "online": online,
        "count": count,
    }))
}

async fn list_tags(State(st): State<Arc<AppState>>) -> Json<Value> {
    let data = st.store.snapshot().await;
    let mut tags: Vec<(String, usize)> = Vec::new();
    for (track_id, track_tags) in &data.tags {
        let _ = track_id;
        for tag in track_tags {
            if let Some(entry) = tags.iter_mut().find(|(t, _)| t == tag) {
                entry.1 += 1;
            } else {
                tags.push((tag.clone(), 1));
            }
        }
    }
    tags.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
    Json(json!({
        "tags": tags.into_iter().map(|(tag, count)| json!({"tag": tag, "count": count})).collect::<Vec<_>>()
    }))
}

async fn set_track_tags(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
    Json(body): Json<TagsBody>,
) -> Json<Value> {
    let tags: Vec<String> = body
        .tags
        .into_iter()
        .map(|t| t.trim().to_lowercase())
        .filter(|t| !t.is_empty())
        .collect();
    {
        let mut data = st.store.data.write().await;
        if tags.is_empty() {
            data.tags.remove(&id);
        } else {
            data.tags.insert(id.clone(), tags.clone());
        }
    }
    let _ = st.store.save().await;
    Json(json!({ "id": id, "tags": tags }))
}

async fn delete_track_tag(
    State(st): State<Arc<AppState>>,
    Path((id, tag)): Path<(String, String)>,
) -> Json<Value> {
    let mut tags = Vec::new();
    {
        let mut data = st.store.data.write().await;
        if let Some(current) = data.tags.get_mut(&id) {
            current.retain(|t| t != &tag);
            tags = current.clone();
            if tags.is_empty() {
                data.tags.remove(&id);
            }
        }
    }
    let _ = st.store.save().await;
    Json(json!({ "id": id, "tags": tags }))
}

async fn tracks_by_tag(State(st): State<Arc<AppState>>, Path(tag): Path<String>) -> Json<Value> {
    let data = st.store.snapshot().await;
    let mut tracks = Vec::new();
    for playlist in data.playlists.values() {
        for track in &playlist.tracks {
            if data
                .tags
                .get(&track.id)
                .map(|tags| tags.iter().any(|t| t.eq_ignore_ascii_case(&tag)))
                .unwrap_or(false)
            {
                tracks.push(track_value(&data, playlist, track));
            }
        }
    }
    Json(json!({ "tag": tag, "tracks": tracks, "count": tracks.len() }))
}

async fn list_watch(State(st): State<Arc<AppState>>) -> Json<Value> {
    let data = st.store.snapshot().await;
    let entries: Vec<Value> = data
        .watch
        .values()
        .map(|w| {
            json!({
                "id": w.id,
                "url": w.url,
                "title": w.title,
                "known": w.known_ids.len(),
                "last_check": w.last_check,
                "enabled": w.enabled
            })
        })
        .collect();
    Json(json!({ "count": entries.len(), "watch": entries }))
}

async fn add_watch(
    State(st): State<Arc<AppState>>,
    Json(body): Json<WatchBody>,
) -> Result<Json<Value>, ApiError> {
    let url = normalize_url(&body.url);
    let yt = st.yt_dlp.clone();
    let opts = ExtractOptions {
        cookies: None,
        cookies_from_browser: None,
        socket_timeout: 25,
        verbose: false,
    };
    let extract_url = url.clone();
    let playlist = tokio::task::spawn_blocking(move || extract(&yt, &extract_url, &opts))
        .await
        .map_err(|e| ApiError(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?
        .map_err(ApiError::from)?;
    let id = playlist.id.clone().unwrap_or_else(|| url.clone());
    let entry = WatchEntry {
        id: id.clone(),
        url: url.clone(),
        title: playlist.title.clone().unwrap_or_else(|| id.clone()),
        known_ids: playlist.tracks.iter().map(|t| t.id.clone()).collect(),
        last_check: store::now(),
        enabled: true,
    };
    let value = json!({
        "id": entry.id,
        "url": entry.url,
        "title": entry.title,
        "known": entry.known_ids.len()
    });
    let _ = st.store.upsert_playlist(&playlist).await;
    {
        st.store.data.write().await.watch.insert(id, entry);
    }
    let _ = st.store.save().await;
    Ok(Json(value))
}

async fn delete_watch(State(st): State<Arc<AppState>>, Path(id): Path<String>) -> Json<Value> {
    let removed = {
        let mut data = st.store.data.write().await;
        data.watch.remove(&id).is_some()
    };
    let _ = st.store.save().await;
    Json(json!({ "removed": removed, "id": id }))
}

async fn check_watch(State(st): State<Arc<AppState>>) -> Json<Value> {
    let new_tracks = run_watch_check(&st).await;
    Json(json!({ "new_tracks": new_tracks }))
}

async fn retry_job(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    let job = st
        .jobs
        .get(&id)
        .await
        .ok_or(ApiError(StatusCode::NOT_FOUND, "job no encontrado".into()))?;
    let request = job.request.ok_or(ApiError(
        StatusCode::BAD_REQUEST,
        "job sin solicitud guardada".into(),
    ))?;
    let body: DownloadBody = serde_json::from_value(request)
        .map_err(|e| ApiError(StatusCode::BAD_REQUEST, e.to_string()))?;
    download_json(State(st), Json(body)).await
}

/// Cancela un job en curso (análisis/importación/descarga cuando coopere).
async fn cancel_job(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    if st.jobs.get(&id).await.is_none() {
        return Err(human_error(
            StatusCode::NOT_FOUND,
            "No encontramos ese trabajo",
            "Comprueba la lista de trabajos y vuelve a intentarlo.",
        ));
    }
    st.jobs.cancel(&id).await;
    Ok(Json(json!({ "ok": true, "id": id, "status": "cancelled" })))
}

/// Ejecuta el análisis real de un MP3 local y guarda un sidecar portable.
async fn run_analysis(
    st: &Arc<AppState>,
    id: &str,
    audio: PathBuf,
    buckets: usize,
    progress: Option<Arc<dyn Fn(u8, &str) + Send + Sync>>,
    cancel: Arc<AtomicBool>,
) -> Result<analysis::AnalysisResult, ApiError> {
    let ffmpeg = st.ffmpeg.clone();
    let track_id = id.to_string();
    let cancelled_now = cancel.load(Ordering::Relaxed);
    if let Some(callback) = &progress {
        callback(5, "preparando análisis");
    }
    let task_audio = audio.clone();
    let task_progress = progress.clone();
    let task_cancel = Arc::clone(&cancel);
    let outcome = tokio::task::spawn_blocking(move || {
        let inner = |pct: u8, stage: &str| {
            if let Some(callback) = &task_progress {
                callback(5 + pct * 9 / 10, stage);
            }
        };
        let stopped = || task_cancel.load(Ordering::Relaxed);
        analysis::analyze_file(
            &ffmpeg,
            &task_audio,
            &track_id,
            buckets,
            Some(&inner),
            Some(&stopped),
        )
    })
    .await;
    let result = match outcome {
        Ok(Ok(result)) => result,
        Ok(Err(error)) => {
            if analysis::is_cancelled(&error) || cancelled_now || cancel.load(Ordering::Relaxed) {
                return Err(human_error(
                    StatusCode::BAD_REQUEST,
                    "El análisis se canceló",
                    "Puedes volver a analizar la canción cuando quieras.",
                ));
            }
            return Err(human_error(
                StatusCode::BAD_REQUEST,
                "No pudimos analizar el archivo de audio",
                "Comprueba que el MP3 esté completo y vuelve a intentarlo.",
            ));
        }
        Err(_) => {
            return Err(human_error(
                StatusCode::INTERNAL_SERVER_ERROR,
                "No pudimos iniciar el análisis",
                "Vuelve a intentarlo en unos momentos.",
            ));
        }
    };
    let stem = result.track_id.clone().replace(['/', '\\'], "_");
    let dir = audio.parent().unwrap_or(&st.default_out_dir);
    let _ = analysis::write_sidecar(&result, dir, &stem);
    if let Some(callback) = &progress {
        callback(100, "análisis guardado");
    }
    Ok(result)
}

async fn analyze_track(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
    Json(body): Json<AnalyzeBody>,
) -> Result<Json<Value>, ApiError> {
    let data = st.store.snapshot().await;
    let exists = data
        .playlists
        .values()
        .any(|p| p.tracks.iter().any(|t| t.id == id));
    drop(data);
    if !exists {
        return Err(human_error(
            StatusCode::NOT_FOUND,
            "No encontramos esa canción en tu biblioteca",
            "Abre la canción desde la biblioteca y vuelve a intentarlo.",
        ));
    }
    let audio = match body.path.as_deref() {
        Some(rel) => resolve_library_path(&st.default_out_dir, rel).await?,
        None => analysis::find_local_audio(&st.default_out_dir, &id).ok_or_else(|| {
            human_error(
                StatusCode::BAD_REQUEST,
                "Esta canción todavía no tiene un MP3 local",
                "Usa «Importar archivo» o «Vincular MP3» desde la vista de la canción.",
            )
        })?,
    };

    if body.wait {
        let flag = Arc::new(AtomicBool::new(false));
        let result = run_analysis(&st, &id, audio, body.buckets, None, flag).await?;
        return Ok(Json(serde_json::to_value(result)?));
    }
    let job_id = st.jobs.create(format!("Analizar {id}"), json!({ "id": id })).await;
    let task_state = Arc::clone(&st);
    let task_job = job_id.clone();
    let task_audio = audio;
    let task_buckets = body.buckets;
    tokio::spawn(async move {
        let (tx, mut rx) = mpsc::unbounded_channel::<ProgressEvent>();
        let manager = task_state.jobs.clone();
        let forward_id = task_job.clone();
        let forwarder = tokio::spawn(async move {
            while let Some(event) = rx.recv().await {
                manager
                    .apply(JobEvent {
                        job_id: forward_id.clone(),
                        event,
                    })
                    .await;
            }
        });
        let event_id = id.clone();
        let progress = {
            let progress_tx = tx.clone();
            move |pct: u8, stage: &str| {
                let _ = progress_tx.send(ProgressEvent {
                    index: pct as usize,
                    total: 100,
                    id: event_id.clone(),
                    title: stage.to_string(),
                    status: "progress".into(),
                    message: Some(format!("{pct}%")),
                });
            }
        };
        let flag = cancel_flag(&task_job);
        let outcome = run_analysis(
            &task_state,
            &id,
            task_audio,
            task_buckets,
            Some(Arc::new(progress)),
            Arc::clone(&flag),
        )
        .await;
        drop(tx);
        forwarder.await.ok();
        match outcome {
            Ok(value) => {
                task_state
                    .jobs
                    .finish(&task_job, true, serde_json::to_value(value).unwrap_or(json!({})))
                    .await;
            }
            Err(error) => {
                let status = if flag.load(Ordering::Relaxed) {
                    "cancelled"
                } else {
                    "failed"
                };
                task_state
                    .jobs
                    .finish_status(&task_job, status, json!({ "error": error.1 }))
                    .await;
            }
        }
    });
    Ok(Json(json!({
        "job_id": job_id,
        "status": "running",
        "poll": format!("/jobs/{job_id}"),
        "stream": format!("/jobs/{job_id}/events"),
    })))
}

async fn track_analysis(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    let found = analysis::read_sidecars(&st.default_out_dir)
        .into_iter()
        .find(|a| a.track_id == id);
    Ok(Json(json!({
        "track_id": id,
        "source": "local",
        "analysis": found,
    })))
}

async fn recommendations(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
    Query(q): Query<RecommendQuery>,
) -> Result<Json<Value>, ApiError> {
    let data = st.store.snapshot().await;
    let exists = data
        .playlists
        .values()
        .any(|p| p.tracks.iter().any(|t| t.id == id));
    if !exists {
        return Err(human_error(
            StatusCode::NOT_FOUND,
            "No encontramos esa canción en tu biblioteca",
            "Abre la canción desde la biblioteca y vuelve a intentarlo.",
        ));
    }
    let analyses = analysis::read_sidecars(&st.default_out_dir);
    let items = recommend::recommend(
        &data,
        &analyses,
        &id,
        q.limit.unwrap_or(10).min(100),
        &[],
    );
    Ok(Json(json!({
        "track_id": id,
        "model_version": recommend::MODEL_VERSION,
        "count": items.len(),
        "recommendations": items,
    })))
}

async fn track_metadata(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    let links = export::read_link_index(&st.default_out_dir);
    let link = links.tracks.get(&id);
    Ok(Json(json!({
        "track_id": id,
        "source_refs": link.map(|l| l.source_refs.clone()).unwrap_or_default(),
        "metadata_assertions": link.map(|l| l.assertions.clone()).unwrap_or_default(),
        "sha256": link.map(|l| l.sha256.clone()),
        "file": link.map(|l| l.file.clone()),
    })))
}

/// Escribe la metadata local conocida en el MP3 (ID3v2.3), sin red.
async fn export_track_metadata(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
    Json(body): Json<MetadataExportBody>,
) -> Result<Json<Value>, ApiError> {
    let data = st.store.snapshot().await;
    let mut found = None;
    for playlist in data.playlists.values() {
        if let Some(track) = playlist.tracks.iter().find(|t| t.id == id) {
            found = Some(track.clone());
            break;
        }
    }
    let Some(track) = found else {
        return Err(human_error(
            StatusCode::NOT_FOUND,
            "No encontramos esa canción en tu biblioteca",
            "Abre la canción desde la biblioteca y vuelve a intentarlo.",
        ));
    };
    drop(data);
    let audio = match body.path.as_deref() {
        Some(rel) => resolve_library_path(&st.default_out_dir, rel).await?,
        None => analysis::find_local_audio(&st.default_out_dir, &id).ok_or_else(|| {
            human_error(
                StatusCode::BAD_REQUEST,
                "Esta canción todavía no tiene un MP3 local",
                "Importa o vincula el archivo antes de escribir sus metadatos.",
            )
        })?,
    };
    let links = export::read_link_index(&st.default_out_dir);
    let link = links.tracks.get(&id);
    let cover_base = link
        .and_then(|l| PathBuf::from(&l.file).parent().map(PathBuf::from))
        .map(|rel| st.default_out_dir.join(rel))
        .unwrap_or_else(|| st.default_out_dir.clone());
    let cover = match body.cover.as_deref() {
        Some(rel) => resolve_library_path(&st.default_out_dir, rel).await.ok(),
        None => link.and_then(|l| {
            l.assertions
                .iter()
                .find(|a| a.field == "cover")
                .and_then(|a| a.value.as_str())
                .map(|rel| cover_base.join(rel))
                .filter(|p| p.is_file())
        }),
    };

    let tags = export::Id3WriteTags {
        title: Some(track.title.clone()),
        artist: track.channel.clone(),
        album: None,
        year: track.published_at.as_ref().and_then(|raw| {
            let digits: String = raw.chars().filter(|c| c.is_ascii_digit()).take(4).collect();
            if digits.len() == 4 { Some(digits) } else { None }
        }),
        genre: track.genre.clone(),
        bpm: track.bpm.map(|b| b.to_string()),
        musical_key: track.musical_key.clone(),
        comment: track.notes.clone(),
    };
    let before = export::sha256_file(&audio).ok();
    let result = tokio::task::spawn_blocking({
        let ffmpeg = st.ffmpeg.clone();
        let audio = audio.clone();
        move || export::write_id3(&ffmpeg, &audio, cover.as_deref(), &tags, &audio)
    })
    .await;
    match result {
        Ok(Ok(())) => {}
        _ => {
            return Err(human_error(
                StatusCode::BAD_REQUEST,
                "No pudimos escribir los metadatos en el MP3",
                "Comprueba que el archivo se pueda modificar y vuelve a intentarlo.",
            ));
        }
    }
    let after = export::sha256_file(&audio).ok();
    if let (Some(before), Some(after)) = (&before, &after) {
        if before != after {
            let mut index = export::read_link_index(&st.default_out_dir);
            if let Some(link) = index.tracks.get_mut(&id) {
                link.sha256 = after.clone();
                link.size = std::fs::metadata(&audio).map(|m| m.len()).unwrap_or(link.size);
                for reference in &mut link.source_refs {
                    if reference.kind == "mp3_file" {
                        reference.sha256 = Some(after.clone());
                    }
                }
            }
            let _ = export::write_link_index(&st.default_out_dir, &index);
        }
    }
    Ok(Json(json!({
        "ok": true,
        "id": id,
        "sha256": after,
        "message": "Los metadatos disponibles se han escrito en el MP3 de tu biblioteca.",
    })))
}

async fn run_watch_check(st: &Arc<AppState>) -> usize {
    let entries: Vec<WatchEntry> = st.store.snapshot().await.watch.values().cloned().collect();
    let mut total_new = 0usize;

    for entry in entries {
        if !entry.enabled {
            continue;
        }
        let yt = st.yt_dlp.clone();
        let url = entry.url.clone();
        let opts = ExtractOptions {
            cookies: None,
            cookies_from_browser: None,
            socket_timeout: 25,
            verbose: false,
        };
        let fresh = match tokio::task::spawn_blocking(move || extract(&yt, &url, &opts)).await {
            Ok(Ok(p)) => p,
            _ => continue,
        };
        let known: std::collections::HashSet<String> = entry.known_ids.iter().cloned().collect();
        let new_tracks: Vec<Track> = fresh
            .tracks
            .iter()
            .filter(|t| !known.contains(&t.id))
            .cloned()
            .collect();
        if !new_tracks.is_empty() {
            let mut playlist = fresh.clone();
            playlist.tracks = new_tracks.clone();
            let dl_opts = DownloadOptions {
                out_dir: st.default_out_dir.clone(),
                jobs: st.default_jobs,
                quality: QualityProfile::parse(&st.default_quality),
                max_retries: st.default_max_retries,
                progress: None,
                overwrite: false,
                dry_run: false,
                playlist_subdir: st.default_playlist_subdir,
                embed_thumbnail: true,
                cookies: None,
                cookies_from_browser: None,
                verbose: false,
            };
            let _ = download_all(&st.yt_dlp, &st.ffmpeg, &playlist, &dl_opts).await;
            total_new += new_tracks.len();
        }
        let ids: Vec<String> = fresh.tracks.iter().map(|t| t.id.clone()).collect();
        let _ = st.store.update_watch(&entry.id, ids).await;
        let _ = st.store.upsert_playlist(&fresh).await;
    }
    total_new
}

async fn watch_loop(st: Arc<AppState>, interval_secs: u64) {
    let mut ticker = tokio::time::interval(std::time::Duration::from_secs(interval_secs.max(30)));
    ticker.tick().await;
    loop {
        ticker.tick().await;
        let count = st.store.snapshot().await.watch.len();
        if count > 0 {
            let new_tracks = run_watch_check(&st).await;
            if new_tracks > 0 {
                eprintln!("# watch: {} pista(s) nueva(s) descargadas", new_tracks);
            }
        }
        if !st.charts.is_empty() || count > 0 {
            let _ = metrics::refresh_metrics(&st.yt_dlp, &st.store, &st.charts, None).await;
            let _ = metrics::generate_auto_tags(&st.store, None).await;
        }
    }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::AtomicU64;
    use tower::ServiceExt;

    #[test]
    fn query_urls_are_parsed() {
        let urls = parse_query_urls(Some(
            "url=https%3A%2F%2Fa.com%2Fwatch%3Fv%3D1&url=https%3A%2F%2Fb.com",
        ));
        assert_eq!(urls, vec!["https://a.com/watch?v=1", "https://b.com"]);
        assert!(parse_query_urls(Some("foo=bar")).is_empty());
        assert!(parse_query_urls(None).is_empty());
    }

    async fn api_state() -> Arc<AppState> {
        static NEXT: AtomicU64 = std::sync::atomic::AtomicU64::new(0);
        let dir = std::env::temp_dir().join(format!(
            "juicy-api-extra-{}-{}",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::Relaxed)
        ));
        api_state_in(dir).await
    }

    async fn api_state_in(dir: PathBuf) -> Arc<AppState> {
        let store = Arc::new(Store::open(dir.join("state.json")).await.unwrap());
        store
            .upsert_playlist(&Playlist {
                source_url: "https://example.invalid/list".into(),
                kind: crate::model::SourceKind::Playlist,
                id: Some("p1".into()),
                title: Some("Lista de prueba".into()),
                channel: None,
                tracks: vec![Track {
                    index: 1,
                    id: "t1".into(),
                    title: "Canción de prueba".into(),
                    url: "https://example.invalid/watch?v=t1".into(),
                    channel: Some("Artista".into()),
                    duration_secs: Some(10),
                    thumbnail: None,
                    published_at: None,
                }],
            })
            .await
            .unwrap();
        Arc::new(AppState {
            yt_dlp: PathBuf::from("/bin/true"),
            ffmpeg: PathBuf::from("/usr/bin/ffmpeg"),
            default_out_dir: dir,
            default_quality: "max".into(),
            default_jobs: 1,
            default_max_retries: 0,
            default_playlist_subdir: false,
            token: None,
            store: Arc::clone(&store),
            jobs: Arc::new(JobManager::new(store)),
            watch_interval_secs: 3600,
            charts: vec!["https://example.invalid/chart".into()],
        })
    }

    async fn body_for(app: &Router, uri: &str) -> Value {
        let response = app
            .clone()
            .oneshot(Request::builder().uri(uri).body(Body::empty()).unwrap())
            .await
            .unwrap();
        assert_eq!(response.status(), StatusCode::OK, "GET {uri}");
        let bytes = axum::body::to_bytes(response.into_body(), usize::MAX)
            .await
            .unwrap();
        serde_json::from_slice(&bytes).unwrap()
    }

    #[tokio::test]
    async fn federated_search_marks_local_provenance() {
        let app = router(api_state().await);
        let value = body_for(&app, "/search?q=canci%C3%B3n").await;
        assert_eq!(value["source"], "local");
        let track = &value["tracks"][0];
        assert_eq!(track["source"], "local");
        assert!(track["captured_at"].as_u64().is_some());
        assert!(track["fetched_at"].is_null());
    }

    #[tokio::test]
    async fn charts_are_labelled_as_configured_list() {
        let app = router(api_state().await);
        let value = body_for(&app, "/charts").await;
        let label = value["charts"][0]["label"].as_str().unwrap();
        assert_eq!(label, "Posición en lista configurada");
        let text = value.to_string().to_lowercase();
        assert!(!text.contains("youtube charts"));
    }

    #[tokio::test]
    async fn recommendations_and_metadata_are_exposed() {
        let app = router(api_state().await);
        let value = body_for(&app, "/tracks/t1/recommendations").await;
        assert_eq!(value["model_version"], recommend::MODEL_VERSION);
        assert_eq!(value["count"], 0);
        let metadata = body_for(&app, "/tracks/t1/metadata").await;
        assert_eq!(metadata["track_id"], "t1");
        assert!(metadata["source_refs"].as_array().is_some());
    }

    #[tokio::test]
    async fn linking_errors_are_human_and_do_not_write_library() {
        let app = router(api_state().await);
        for (payload, expected) in [
            (r#"{"path":"/no/existe.mp3","track_id":"t1"}"#, StatusCode::BAD_REQUEST),
            (r#"{"path":"/bin/true","track_id":"desconocido"}"#, StatusCode::NOT_FOUND),
        ] {
            let response = app
                .clone()
                .oneshot(
                    Request::builder()
                        .method("POST")
                        .uri("/library/import")
                        .header("content-type", "application/json")
                        .body(Body::from(payload))
                        .unwrap(),
                )
                .await
                .unwrap();
            assert_eq!(response.status(), expected);
            let bytes = axum::body::to_bytes(response.into_body(), usize::MAX)
                .await
                .unwrap();
            let value: Value = serde_json::from_slice(&bytes).unwrap();
            let message = value["error"].as_str().unwrap();
            assert!(message.contains('.'), "el error debe incluir una acción");
            assert!(!message.contains('/'), "no exponer rutas: {message}");
        }
    }

    #[tokio::test]
    async fn linking_an_mp3_is_portable_and_survives_reopen() {
        let ffmpeg = PathBuf::from("/usr/bin/ffmpeg");
        if !ffmpeg.is_file() {
            return;
        }
        let dir = std::env::temp_dir().join(format!("juicy-link-api-{}", std::process::id()));
        let _ = std::fs::create_dir_all(&dir);
        let source = dir.join("origen.mp3");
        let generated = std::process::Command::new(&ffmpeg)
            .args([
                "-y", "-v", "error", "-f", "lavfi", "-i", "sine=frequency=440:duration=1",
                "-c:a", "libmp3lame", "-q:a", "9",
            ])
            .arg(&source)
            .output()
            .map(|o| o.status.success())
            .unwrap_or(false);
        if !generated {
            return;
        }
        let state = api_state_in(dir.clone()).await;
        let app = router(Arc::clone(&state));
        let payload = json!({ "path": source.to_string_lossy(), "track_id": "t1" }).to_string();
        let response = app
            .clone()
            .oneshot(
                Request::builder()
                    .method("POST")
                    .uri("/library/import")
                    .header("content-type", "application/json")
                    .body(Body::from(payload))
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(response.status(), StatusCode::OK);
        let bytes = axum::body::to_bytes(response.into_body(), usize::MAX)
            .await
            .unwrap();
        let linked: Value = serde_json::from_slice(&bytes).unwrap();
        assert_eq!(linked["linked"], true);
        assert_eq!(linked["id"], "t1");
        assert_eq!(linked["sha256"].as_str().unwrap().len(), 64);
        let rel = linked["path"].as_str().unwrap();
        assert!(!PathBuf::from(rel).is_absolute());
        assert!(dir.join(rel).is_file(), "el MP3 debe copiarse a la biblioteca");
        let refs = linked["source_refs"].as_array().unwrap();
        assert!(refs.iter().any(|r| r["kind"] == "mp3_file"));
        assert!(refs.iter().any(|r| r["kind"] == "youtube"));

        // Reabrir estado: el vínculo sigue ahí aunque se reinicie la app.
        let reopened = api_state_in(dir.clone()).await;
        let app2 = router(reopened);
        let metadata = body_for(&app2, "/tracks/t1/metadata").await;
        assert_eq!(metadata["sha256"], linked["sha256"]);
        assert!(metadata["source_refs"]
            .as_array()
            .unwrap()
            .iter()
            .any(|r| r["kind"] == "mp3_file"));
        std::fs::remove_dir_all(dir).ok();
    }
}
