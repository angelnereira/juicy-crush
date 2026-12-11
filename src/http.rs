//! API HTTP para consumir juicy-crush desde curl o desde la app Flutter
//! (Android / Linux). Escucha por defecto solo en localhost.

// Módulos nuevos de la escuadra API/IA. Se declaran aquí con `#[path]` para no
// tocar `src/lib.rs` (propiedad del integrador). Si el integrador los declara
// en `lib.rs`, debe quitar estas líneas para no duplicar tipos.
#[path = "analysis.rs"]
pub mod analysis;
#[path = "auth.rs"]
pub mod auth;
#[path = "music_source.rs"]
pub mod music_source;
#[path = "paths.rs"]
pub mod paths;
#[path = "recommend.rs"]
pub mod recommend;

use anyhow::Result;
use axum::body::Body;
use axum::extract::{Path, Query, RawQuery, Request, State};
use axum::http::header::{
    ACCEPT_RANGES, CONTENT_DISPOSITION, CONTENT_LENGTH, CONTENT_RANGE, CONTENT_TYPE, RANGE,
};
use axum::http::{HeaderMap, StatusCode};
use axum::middleware::{self, Next};
use axum::response::sse::Event;
use axum::response::{IntoResponse, Response, Sse};
use axum::routing::{delete, get, patch, post, put};
use axum::{Json, Router};
#[cfg(feature = "tls")]
use axum_server::tls_rustls::RustlsConfig;
use futures_util::StreamExt;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::{HashMap, HashSet};
use std::convert::Infallible;
use std::net::SocketAddr;
use std::path::{Path as FsPath, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use std::time::Duration;
use tokio::sync::{broadcast, mpsc};
use tokio_stream::wrappers::{BroadcastStream, UnboundedReceiverStream};

use self::paths::LibraryRoot;
use crate::acquisition::{self, Authorization, UserFileAdapter};
use crate::downloader::{
    classify_failure, DownloadOptions, ProgressEvent, QualityProfile, Summary,
};
use crate::export;
use crate::extractor::{dedupe, extract, merge, ExtractOptions};
use crate::metrics;
use crate::model::{Playlist, Track};
use crate::music_lake;
use crate::store::{self, Job, Provenance, Store, StoredPlaylist, StoredTrack, WatchEntry};
use crate::util::normalize_url;
use music_source::MusicSource;

/// Callback de progreso de importaciones locales (extraído para legibilidad).
type ProgressCallback<'a> = dyn Fn(u8, &str) + Send + Sync + 'a;
/// Callback de progreso compartido para el análisis en segundo plano.
type SharedProgressCallback = Arc<dyn Fn(u8, &str) + Send + Sync>;
/// Metadata local por pista rehidratada tras una reimportación remota.
type LocalMetaByTrack = HashMap<
    String,
    (
        Option<f64>,
        Option<String>,
        Option<String>,
        Vec<store::CuePoint>,
    ),
>;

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
    /// Nunca se serializa: sólo se compara en tiempo constante.
    pub token: Option<String>,
    /// Raíz canonicalizada al arrancar (G4). Toda ruta del cliente se confina.
    pub library_root: LibraryRoot,
    /// Grants de un solo uso para importaciones de archivos locales.
    pub grants: Arc<paths::GrantStore>,
    /// Sólo depuración: loopback sin token. Nunca en release.
    pub allow_anonymous_loopback: bool,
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

/// Señal publicada en el bus SSE. `seq` se asigna en `apply`/`finish_status`,
/// de modo que el cliente puede deduplicar por `(job_id, seq)`.
#[derive(Clone)]
enum JobSignal {
    Progress(ProgressEvent),
    Terminal { status: String, result: Value },
}

#[derive(Clone)]
struct JobEvent {
    job_id: String,
    /// Secuencia asignada por el JobManager al persistir el evento.
    seq: Option<usize>,
    signal: JobSignal,
}

fn is_terminal(status: &str) -> bool {
    matches!(status, "partial" | "done" | "failed" | "cancelled")
}

/// Transición final monótona derivada de los contadores del job (no de SSE).
pub fn derive_job_status(
    completed: usize,
    failed: usize,
    total: usize,
    cancelled: bool,
) -> &'static str {
    if cancelled {
        "cancelled"
    } else if failed > 0 && completed > 0 {
        "partial"
    } else if failed > 0 {
        "failed"
    } else if total > 0 && completed >= total {
        "done"
    } else {
        "running"
    }
}

fn sse_event(seq: usize, job_id: &str, signal: &JobSignal) -> Event {
    let (name, data) = match signal {
        JobSignal::Progress(e) => (
            "progress".to_string(),
            json!({
                "job_id": job_id, "seq": seq, "index": e.index, "total": e.total,
                "id": e.id, "title": e.title, "status": e.status, "message": e.message
            }),
        ),
        JobSignal::Terminal { status, result } => (
            "terminal".to_string(),
            json!({ "job_id": job_id, "seq": seq, "status": status, "result": result }),
        ),
    };
    Event::default()
        .event(name)
        .id(seq.to_string())
        .retry(Duration::from_millis(3000))
        .json_data(data)
        .unwrap_or_else(|_| Event::default().event("heartbeat"))
}

fn snapshot_event(job: &Job) -> Event {
    Event::default()
        .event("snapshot")
        .id("0")
        .retry(Duration::from_millis(3000))
        .json_data(json!({
            "job_id": job.id, "seq": 0, "status": job.status,
            "total": job.total, "completed": job.completed, "failed": job.failed,
            "result": job.result
        }))
        .unwrap_or_else(|_| Event::default().event("heartbeat"))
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

    /// La máquina arranca en `queued`; `running` lo pone el primer evento
    /// `downloading` (§1 del contrato).
    async fn create(&self, target: String, request: Value) -> String {
        let id = uuid::Uuid::new_v4().to_string();
        let job = Job {
            id: id.clone(),
            status: "queued".into(),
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

    #[allow(dead_code)] // RETIRADO (ADR-00Y): sólo compatibilidad, sin ruta activa.
    async fn set_total(&self, id: &str, total: usize) {
        let _ = self.store.update_job(id, |j| j.total = total).await;
    }

    #[allow(dead_code)] // RETIRADO (ADR-00Y): sólo compatibilidad, sin ruta activa.
    async fn set_target(&self, id: &str, target: String) {
        let _ = self.store.update_job(id, |j| j.target = target).await;
    }

    async fn apply(&self, ev: JobEvent) {
        let mut seq = 0usize;
        let _ = self
            .store
            .update_job(&ev.job_id, |job| {
                if let JobSignal::Progress(e) = &ev.signal {
                    if job.status == "queued"
                        && (e.status == "downloading" || e.status == "progress")
                    {
                        job.status = "running".into();
                    }
                    match e.status.as_str() {
                        "ok" | "skipped" => job.completed += 1,
                        "failed" => job.failed += 1,
                        _ => {}
                    }
                    job.events.push(e.clone());
                    if job.events.len() > 200 {
                        let excess = job.events.len() - 200;
                        job.events.drain(..excess);
                    }
                    seq = job.events.len();
                }
            })
            .await;
        let _ = self.tx.send(JobEvent {
            job_id: ev.job_id,
            seq: Some(seq),
            signal: ev.signal,
        });
    }

    /// Estado final derivado del job (contadores), nunca del cierre del SSE.
    async fn finish_status(&self, id: &str, status: &str, result: Value) {
        let mut emit = false;
        let _ = self
            .store
            .update_job(id, |j| {
                j.result = Some(result.clone());
                if !is_terminal(&j.status) {
                    j.status = status.to_string();
                    emit = true;
                }
            })
            .await;
        if emit {
            let seq = self.get(id).await.map(|j| j.events.len() + 1).unwrap_or(1);
            let _ = self.tx.send(JobEvent {
                job_id: id.to_string(),
                seq: Some(seq),
                signal: JobSignal::Terminal {
                    status: status.to_string(),
                    result,
                },
            });
        }
    }

    #[allow(dead_code)] // RETIRADO (ADR-00Y): sólo compatibilidad, sin ruta activa.
    async fn finish_download(&self, id: &str, summary: &Summary, target: &str, tracks: usize) {
        let completed = summary.downloaded + summary.skipped;
        let cancelled = summary.cancelled || cancel_flag(id).load(Ordering::Relaxed);
        let partial = !summary.failed.is_empty() && completed > 0;
        let status = derive_job_status(
            completed,
            summary.failed.len(),
            tracks.max(completed),
            cancelled,
        );
        let message = match status {
            "cancelled" => "Importación cancelada".to_string(),
            "partial" => format!(
                "{} de {} importadas, {} fallaron",
                completed,
                tracks.max(completed),
                summary.failed.len()
            ),
            "failed" => "No se pudo completar la importación".to_string(),
            _ => format!("{completed} de {tracks} importadas"),
        };
        let result = json!({
            "ok": summary.failed.is_empty() && !cancelled,
            "partial": partial,
            "total": tracks,
            "completed": completed,
            "failed": summary.failed,
            "failed_count": summary.failed.len(),
            "target": target,
            "message": message
        });
        self.finish_status(id, status, result).await;
    }

    async fn finish_value(&self, id: &str, ok: bool, result: Value) {
        let status = if cancel_flag(id).load(Ordering::Relaxed) {
            "cancelled"
        } else if ok {
            "done"
        } else {
            "failed"
        };
        self.finish_status(id, status, result).await;
    }

    async fn finish_error(&self, id: &str, error: &ApiError) {
        let status = if cancel_flag(id).load(Ordering::Relaxed) {
            "cancelled"
        } else {
            "failed"
        };
        let failure = classify_failure(&error.1, "job", 0, 0, None, None);
        let result = json!({
            "ok": false, "partial": false, "failed": [failure], "message": error.1
        });
        self.finish_status(id, status, result).await;
    }

    /// Idempotente: si ya es terminal no cambia el estado. Levanta la bandera
    /// que consultan `download_all`, la importación y el análisis.
    async fn cancel(&self, id: &str) {
        cancel_flag(id).store(true, Ordering::Relaxed);
        if let Some(job) = self.store.get_job(id).await {
            if !is_terminal(&job.status) {
                self.finish_status(
                    id,
                    "cancelled",
                    json!({
                        "ok": false, "partial": false, "cancelled": true,
                        "completed": job.completed, "failed": job.failed,
                        "message": "Importación cancelada"
                    }),
                )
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
    // G2: se valida antes de abrir el socket; falla el arranque si falta token
    // o si una dirección no loopback no tiene TLS.
    auth::validate_listen(
        host,
        state.token.is_some(),
        tls.is_some(),
        state.allow_anonymous_loopback,
    )?;
    auth::register_token(state.token.as_deref().unwrap_or(""));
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
            eprintln!(
                "juicy-crush API HTTPS en https://{}:{}/  (token obligatorio; GET /health público)",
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
        eprintln!(
            "juicy-crush API en http://{}:{}/  (token obligatorio; GET /health público)",
            host, port
        );
        axum::serve(listener, app).await?;
    }
    Ok(())
}

/// Router publico para pruebas de integracion. Sin `CorsLayer` global: la UI
/// nativa no necesita CORS y una UI web only obtiene cabeceras de una allowlist.
pub fn router(state: Arc<AppState>) -> Router {
    Router::new()
        .route("/health", get(health))
        .route("/list", get(list_query).post(list_json))
        .route("/download", post(download_json))
        .route("/jobs", get(list_jobs))
        .route("/jobs/{id}", get(get_job))
        .route("/jobs/{id}/events", get(job_events))
        .route("/jobs/{id}/retry", post(retry_job))
        .route("/jobs/{id}/resume", post(resume_job))
        .route("/jobs/{id}/cancel", post(cancel_job))
        .route("/files", get(list_files))
        .route("/file", get(get_file))
        .route("/playlists", get(list_playlists))
        .route("/playlists/import", post(import_playlist))
        .route("/playlists/{id}", get(get_playlist))
        .route("/playlists/{id}/refresh", post(refresh_playlist))
        .route("/playlists/{id}/sync", post(refresh_playlist))
        .route("/playlists", post(create_playlist))
        .route("/playlists/{id}/reorder", post(reorder_playlist))
        .route("/playlists/{id}/tracks", post(add_track_to_playlist))
        .route(
            "/playlists/{id}/tracks/{track_id}",
            delete(remove_track_from_playlist),
        )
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
        .route("/library/grants", post(issue_import_grant))
        .route("/library/stage", post(stage_import_file))
        .route("/library/lake", get(library_lake))
        .route("/library/lake/migrate", post(library_lake_migrate))
        .route("/library/lake/rollback", post(library_lake_rollback))
        .route("/library/import", post(import_local_file))
        .route("/metrics/refresh", post(refresh_metrics_handler))
        .route("/tracks/{id}/metrics", get(track_metrics))
        .route("/tags/auto", post(auto_tags_handler))
        .route("/charts", get(charts_handler))
        .route("/charts/sync", get(charts_sync))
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
        .layer(middleware::from_fn(verify_host_origin))
        .with_state(state)
}

// ---------------------------------------------------------------------------
// Autenticacion y errores
// ---------------------------------------------------------------------------

/// G1: `Authorization: Bearer` en TODAS las rutas salvo `/health`.
/// G3: el token nunca se escribe en la respuesta ni en logs.
async fn auth(State(st): State<Arc<AppState>>, req: Request, next: Next) -> Response {
    if req.uri().path() == "/health" {
        return next.run(req).await;
    }
    if !auth::bearer_ok(req.headers(), st.token.as_deref()) {
        return (
            StatusCode::UNAUTHORIZED,
            Json(json!({
                "code": "E_AUTH",
                "error": "Conexión local no autorizada",
                "action": "Comprueba la conexión con la app y vuelve a intentarlo."
            })),
        )
            .into_response();
    }
    next.run(req).await
}

/// G1/G2: Host y Origin se verifican en cada petición contra una allowlist
/// exacta; nunca se emite `Access-Control-Allow-Origin: *`.
async fn verify_host_origin(req: Request, next: Next) -> Response {
    let allowed = auth::allowed_origins();
    if !auth::origin_ok(req.headers(), &allowed) || !auth::host_ok(req.headers()) {
        return (
            StatusCode::FORBIDDEN,
            Json(json!({
                "code": "E_FORBIDDEN_PATH",
                "error": "Origen no permitido",
                "action": "Usa la aplicación o un origen configurado."
            })),
        )
            .into_response();
    }
    let origin = req
        .headers()
        .get("origin")
        .and_then(|v| v.to_str().ok())
        .map(str::to_string);
    if req.method() == axum::http::Method::OPTIONS {
        let mut res = StatusCode::NO_CONTENT.into_response();
        if let Some(o) = origin.filter(|o| allowed.iter().any(|a| a == o)) {
            res.headers_mut().insert(
                "access-control-allow-origin",
                o.parse().expect("origen válido"),
            );
            res.headers_mut()
                .insert("vary", "Origin".parse().expect("válido"));
        }
        return res;
    }
    let mut res = next.run(req).await;
    // `Json` de axum responde 422 ante un DTO inválido; el contrato exige 400.
    if res.status() == StatusCode::UNPROCESSABLE_ENTITY {
        *res.status_mut() = StatusCode::BAD_REQUEST;
    }
    if let Some(o) = origin.filter(|o| allowed.iter().any(|a| a == o)) {
        res.headers_mut().insert(
            "access-control-allow-origin",
            o.parse().expect("origen válido"),
        );
        res.headers_mut()
            .insert("vary", "Origin".parse().expect("válido"));
    }
    res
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
        ApiError(
            StatusCode::INTERNAL_SERVER_ERROR,
            auth::redact(&e.to_string()),
        )
    }
}

impl From<serde_json::Error> for ApiError {
    fn from(e: serde_json::Error) -> Self {
        ApiError(
            StatusCode::INTERNAL_SERVER_ERROR,
            auth::redact(&e.to_string()),
        )
    }
}

impl From<std::io::Error> for ApiError {
    fn from(e: std::io::Error) -> Self {
        ApiError(
            StatusCode::INTERNAL_SERVER_ERROR,
            auth::redact(&e.to_string()),
        )
    }
}

fn bad<T>(msg: impl Into<String>) -> Result<T, ApiError> {
    Err(ApiError(StatusCode::BAD_REQUEST, msg.into()))
}

/// Un rechazo del servicio de adquisición se traduce a un mensaje humano.
/// Nunca incluye la ruta del grant ni datos del archivo del usuario.
fn acquisition_error(error: acquisition::AcquisitionError) -> ApiError {
    let _ = error;
    human_error(
        StatusCode::BAD_REQUEST,
        "Fuente no autorizada",
        "Importa sólo archivos que puedas usar legítimamente.",
    )
}

fn path_error(error: paths::PathError) -> ApiError {
    let status = match error {
        paths::PathError::Invalid | paths::PathError::Expired => StatusCode::BAD_REQUEST,
        paths::PathError::OutsideLibrary => StatusCode::FORBIDDEN,
        paths::PathError::NotFound => StatusCode::NOT_FOUND,
    };
    human_error(
        status,
        error.message(),
        "Usa una ruta relativa dentro de tu biblioteca.",
    )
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
    let root = LibraryRoot::new(root).map_err(|_| {
        human_error(
            StatusCode::NOT_FOUND,
            "No encontramos tu biblioteca",
            "Comprueba la carpeta de la app y vuelve a intentarlo.",
        )
    })?;
    root.safe(rel, false).map_err(path_error)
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
    let mut current: LocalMetaByTrack = HashMap::new();
    for playlist in data.playlists.values() {
        for track in &playlist.tracks {
            current.insert(
                track.id.clone(),
                (
                    track.bpm,
                    track.musical_key.clone(),
                    track.genre.clone(),
                    track.cue_points.clone(),
                ),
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
                .or_else(|| {
                    sidecar
                        .as_ref()
                        .and_then(|s| s.get("bpm"))
                        .and_then(Value::as_f64)
                })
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
                .or_else(|| {
                    sidecar
                        .as_ref()
                        .and_then(|s| s.get("musical_key"))
                        .and_then(Value::as_str)
                })
            {
                patch.insert("musical_key".into(), json!(v));
            }
        }
        if genre.is_none() {
            if let Some(v) = sidecar
                .as_ref()
                .and_then(|s| s.get("genre"))
                .and_then(Value::as_str)
            {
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
#[serde(deny_unknown_fields)]
pub struct ListBody {
    pub urls: Vec<String>,
    #[serde(default = "default_timeout")]
    pub socket_timeout: u64,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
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
    /// Subruta relativa bajo `library_root`; nunca una raíz arbitraria.
    #[serde(default)]
    dir: Option<String>,
    #[serde(default)]
    path: Option<String>,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct GrantBody {
    /// Ruta absoluta elegida por el usuario en el selector local.
    path: String,
}

/// Sólo campos allowlist se guardan en `job.request` (V3.e).
pub fn sanitize_download_request(body: &DownloadBody) -> Value {
    json!({
        "kind": "download",
        "urls": body.urls,
        "out_dir": body.out_dir,
        "quality": body.quality,
        "jobs": body.jobs,
        "wait": false,
        "playlist_subdir": body.playlist_subdir,
        "max_retries": body.max_retries,
        "overwrite": body.overwrite,
        "dry_run": body.dry_run,
        "no_thumbnail": body.no_thumbnail,
        "socket_timeout": body.socket_timeout
    })
}

// ---------------------------------------------------------------------------
// Handlers
// ---------------------------------------------------------------------------

async fn health(State(st): State<Arc<AppState>>) -> Json<Value> {
    // V2: /health no revela rutas absolutas ni binaries del servidor.
    Json(json!({
        "status": "ok",
        "service": "juicy-crush",
        "version": env!("CARGO_PKG_VERSION"),
        "auth": st.token.is_some() || !st.allow_anonymous_loopback,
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
            cookies: None,
            cookies_from_browser: None,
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

/// RETIRADO (ADR-00Y, H-1): la ruta se mantiene sólo para responder con un
/// error explícito a clientes antiguos. No extrae, no descarga y no crea jobs.
async fn download_json(
    _st: State<Arc<AppState>>,
    _body: Json<DownloadBody>,
) -> Result<Response, ApiError> {
    Err(ApiError(
        StatusCode::GONE,
        "La descarga de audio desde YouTube fue retirada (ADR-00Y). Importa archivos autorizados con /library/import.".into(),
    ))
}

#[allow(dead_code)] // RETIRADO (ADR-00Y): sólo compatibilidad, sin ruta activa.
async fn extract_all(st: &Arc<AppState>, body: &DownloadBody) -> Result<Playlist, ApiError> {
    let opts = ExtractOptions {
        cookies: None,
        cookies_from_browser: None,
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

#[allow(dead_code)] // RETIRADO (ADR-00Y): sólo compatibilidad, sin ruta activa.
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
#[allow(dead_code)] // RETIRADO (ADR-00Y): sólo compatibilidad, sin ruta activa.
fn build_download_options(
    out_dir: PathBuf,
    jobs: usize,
    quality: QualityProfile,
    max_retries: u32,
    playlist_subdir: bool,
    body: &DownloadBody,
    progress: Option<mpsc::UnboundedSender<ProgressEvent>>,
    cancel: Option<Arc<AtomicBool>>,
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
        verbose: false,
        cancel,
    }
}

async fn list_jobs(State(st): State<Arc<AppState>>) -> Json<Value> {
    Json(json!({ "jobs": st.jobs.all().await }))
}

/// Respaldo a polling (T3): el cliente obtiene el estado final del job, nunca
/// del cierre del stream. Incluye backoff sugerido 2→4→8→10 s y tope de 3
/// reconexiones antes de abandonar SSE.
async fn get_job(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    let job = st
        .jobs
        .get(&id)
        .await
        .ok_or(ApiError(StatusCode::NOT_FOUND, "job no encontrado".into()))?;
    let mut value = serde_json::to_value(job).map_err(ApiError::from)?;
    value["poll"] = json!({
        "url": format!("/jobs/{id}"),
        "backoff_ms": [2000, 4000, 8000, 10000],
        "max_reconnect": 3,
        "timeout_ms": 45000
    });
    value["stream"] = json!(format!("/jobs/{id}/events"));
    Ok(Json(value))
}

/// SSE con snapshot inicial, `Last-Event-ID`, heartbeat ≤15 s y evento
/// `terminal`. Cada evento lleva `id: <seq>` y `retry: 3000`.
async fn job_events(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
    headers: HeaderMap,
) -> Result<Sse<UnboundedReceiverStream<Result<Event, Infallible>>>, ApiError> {
    let live_rx = st.jobs.tx.subscribe();
    let job = st
        .jobs
        .get(&id)
        .await
        .ok_or(ApiError(StatusCode::NOT_FOUND, "job no encontrado".into()))?;
    let last = headers
        .get("last-event-id")
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.parse::<usize>().ok())
        .unwrap_or(0);
    let (tx, rx) = mpsc::unbounded_channel::<Result<Event, Infallible>>();
    let wanted = id.clone();
    tokio::spawn(async move {
        if tx.send(Ok(snapshot_event(&job))).is_err() {
            return;
        }
        for (idx, ev) in job.events.iter().enumerate() {
            let seq = idx + 1;
            if seq > last
                && tx
                    .send(Ok(sse_event(
                        seq,
                        &wanted,
                        &JobSignal::Progress(ev.clone()),
                    )))
                    .is_err()
            {
                return;
            }
        }
        let max_seq = job.events.len() + usize::from(job.result.is_some());
        if last > max_seq {
            let _ = tx.send(Ok(snapshot_event(&job))); // hueco: snapshot nuevo
        }
        if let Some(result) = &job.result {
            let seq = job.events.len() + 1;
            if seq > last {
                let _ = tx.send(Ok(sse_event(
                    seq,
                    &wanted,
                    &JobSignal::Terminal {
                        status: job.status.clone(),
                        result: result.clone(),
                    },
                )));
            }
        }

        let mut live = BroadcastStream::new(live_rx);
        let mut ticker = tokio::time::interval(Duration::from_secs(15));
        ticker.tick().await; // el primer tick es inmediato; lo consumimos
        let mut seen: HashSet<usize> = (0..=max_seq).collect();
        loop {
            tokio::select! {
                item = live.next() => {
                    match item {
                        Some(Ok(ev)) if ev.job_id == wanted => {
                            let Some(seq) = ev.seq else { continue };
                            if seq > last
                                && seen.insert(seq)
                                && tx.send(Ok(sse_event(seq, &wanted, &ev.signal))).is_err()
                            {
                                return;
                            }
                        }
                        Some(Err(_)) => continue,
                        None => return,
                        _ => {}
                    }
                }
                _ = ticker.tick() => {
                    let heartbeat = Event::default()
                        .event("heartbeat")
                        .json_data(json!({ "job_id": wanted, "at": store::now() }));
                    if let Ok(ev) = heartbeat {
                        if tx.send(Ok(ev)).is_err() {
                            return;
                        }
                    }
                }
            }
        }
    });
    Ok(Sse::new(UnboundedReceiverStream::new(rx)))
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

async fn list_files(
    State(st): State<Arc<AppState>>,
    Query(q): Query<FilesQuery>,
) -> Result<Json<Value>, ApiError> {
    // `dir` es una subruta relativa bajo library_root; nunca una raíz libre.
    let dir = q.dir.as_deref().unwrap_or("");
    let root = st.library_root.safe(dir, false).map_err(path_error)?;
    let mut files = Vec::new();
    collect_mp3(&root, st.library_root.path(), &mut files);
    files.sort_by(|a, b| {
        a.get("path")
            .and_then(Value::as_str)
            .cmp(&b.get("path").and_then(Value::as_str))
    });
    Ok(Json(json!({
        "dir": dir,
        "count": files.len(),
        "files": files
    })))
}

async fn get_file(
    State(st): State<Arc<AppState>>,
    Query(q): Query<FilesQuery>,
    headers: HeaderMap,
) -> Result<Response, ApiError> {
    let Some(rel) = q.path.as_deref() else {
        return bad("Falta 'path' (ruta relativa dentro de la biblioteca).");
    };
    // La raíz sale del estado, jamás de `Query.dir`.
    let target = st.library_root.safe(rel, false).map_err(path_error)?;
    let target = st.library_root.revalidate(&target).map_err(path_error)?;
    let total = tokio::fs::metadata(&target)
        .await
        .map_err(ApiError::from)?
        .len();
    let name = target
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_else(|| "audio.mp3".into());

    // Range de un solo intervalo (lo que pide el spool/descarga progresiva):
    // sin Range se sirve entero; con Range inválido, 416 con el total.
    let mut start = 0u64;
    let mut end_excl = total;
    let mut partial = false;
    if let Some(spec) = headers.get(RANGE).and_then(|v| v.to_str().ok()) {
        match parse_single_range(spec, total) {
            Some((s, e)) => {
                start = s;
                end_excl = e;
                partial = true;
            }
            None => {
                let mut resp = Response::new(Body::from(Vec::<u8>::new()));
                *resp.status_mut() = StatusCode::RANGE_NOT_SATISFIABLE;
                resp.headers_mut().insert(
                    ACCEPT_RANGES,
                    "bytes".parse().expect("accept-ranges valido"),
                );
                resp.headers_mut().insert(
                    CONTENT_RANGE,
                    format!("bytes */{total}")
                        .parse()
                        .expect("content-range valido"),
                );
                return Ok(resp);
            }
        }
    }

    let slice_len = (end_excl - start) as usize;
    let mut bytes = vec![0u8; slice_len];
    if slice_len > 0 {
        use tokio::io::{AsyncReadExt, AsyncSeekExt, SeekFrom};
        let mut file = tokio::fs::File::open(&target)
            .await
            .map_err(ApiError::from)?;
        if start > 0 {
            file.seek(SeekFrom::Start(start))
                .await
                .map_err(ApiError::from)?;
        }
        file.read_exact(&mut bytes).await.map_err(ApiError::from)?;
    }

    let mut response = Response::new(Body::from(bytes.clone()));
    if partial {
        *response.status_mut() = StatusCode::PARTIAL_CONTENT;
        response.headers_mut().insert(
            CONTENT_RANGE,
            format!("bytes {start}-{} /{total}", end_excl - 1)
                .replace(" /", "/")
                .parse()
                .expect("content-range valido"),
        );
    }
    response.headers_mut().insert(
        ACCEPT_RANGES,
        "bytes".parse().expect("accept-ranges valido"),
    );
    response.headers_mut().insert(
        CONTENT_LENGTH,
        bytes
            .len()
            .to_string()
            .parse()
            .expect("content-length valido"),
    );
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

/// Parsea un único rango `bytes=` (cerrado, abierto o sufijo) contra `total`.
/// Devuelve `(inicio, fin_exclusivo)`; multi-rango o inválido -> `None` (416).
fn parse_single_range(spec: &str, total: u64) -> Option<(u64, u64)> {
    let spec = spec.trim().strip_prefix("bytes=")?;
    if spec.contains(',') || total == 0 {
        return None;
    }
    let (first, last) = spec.split_once('-')?;
    let first = first.trim();
    let last = last.trim();
    if first.is_empty() {
        // Sufijo: últimos N bytes.
        let suffix: u64 = last.parse().ok()?;
        if suffix == 0 {
            return None;
        }
        return Some((total.saturating_sub(suffix), total));
    }
    let start: u64 = first.parse().ok()?;
    if start >= total {
        return None;
    }
    let end_incl: u64 = if last.is_empty() {
        total - 1
    } else {
        last.parse().ok()?
    };
    if end_incl < start {
        return None;
    }
    Some((start, end_incl.min(total - 1) + 1))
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

#[derive(Deserialize, Default)]
struct CreatePlaylistBody {
    #[serde(default)]
    title: String,
}

#[derive(Deserialize, Default)]
struct AddTrackBody {
    #[serde(default)]
    track: AddTrackInput,
}

#[derive(Deserialize, Default)]
struct AddTrackInput {
    #[serde(default)]
    id: String,
    #[serde(default)]
    title: String,
    #[serde(default)]
    url: String,
    #[serde(default)]
    channel: Option<String>,
    #[serde(default)]
    duration_secs: Option<u64>,
    #[serde(default)]
    published_at: Option<String>,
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
#[serde(deny_unknown_fields)]
struct LocalImportBody {
    /// Grant efímero emitido por el selector; la ruta nunca viaja por HTTP.
    grant_id: String,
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
        "cue_points": track.cue_points,
        "lyrics": track.lyrics,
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
/// Fusiona el orden remoto fresco con lo guardado: manda la lista remota
/// (altas, bajas y reorden incluidos) y se conservan intactos los campos
/// locales del DJ (BPM, key, tags, cues, letra, procedencia, métricas y el
/// punto de estado deriva de ellos). Devuelve (playlist, added, removed,
/// reordered). Nunca descarga audio (ADR-00Y).
fn merge_fresh_playlist(
    stored: store::StoredPlaylist,
    fresh: &Playlist,
) -> (store::StoredPlaylist, usize, usize, bool) {
    use std::collections::HashMap;
    let by_id: HashMap<String, store::StoredTrack> = stored
        .tracks
        .iter()
        .cloned()
        .map(|t| (t.id.clone(), t))
        .collect();
    let known_ids: Vec<String> = stored.tracks.iter().map(|t| t.id.clone()).collect();
    let fresh_ids: Vec<String> = fresh.tracks.iter().map(|t| t.id.clone()).collect();
    let known_set: std::collections::HashSet<&str> = known_ids.iter().map(|s| s.as_str()).collect();
    let fresh_set: std::collections::HashSet<&str> = fresh_ids.iter().map(|s| s.as_str()).collect();
    let added = fresh_ids
        .iter()
        .filter(|id| !known_set.contains(id.as_str()))
        .count();
    let removed = known_ids
        .iter()
        .filter(|id| !fresh_set.contains(id.as_str()))
        .count();
    let common_before: Vec<&String> = known_ids
        .iter()
        .filter(|id| fresh_set.contains(id.as_str()))
        .collect();
    let common_after: Vec<&String> = fresh_ids
        .iter()
        .filter(|id| known_set.contains(id.as_str()))
        .collect();
    let reordered = common_before != common_after;

    let mut merged_tracks: Vec<store::StoredTrack> = Vec::with_capacity(fresh.tracks.len());
    for t in &fresh.tracks {
        match by_id.get(&t.id) {
            Some(existing) => {
                let mut track = existing.clone();
                track.title = t.title.clone();
                track.url = t.url.clone();
                if t.channel.is_some() {
                    track.channel = t.channel.clone();
                }
                if t.duration_secs.is_some() {
                    track.duration_secs = t.duration_secs;
                }
                if t.published_at.is_some() {
                    track.published_at = t.published_at.clone();
                }
                merged_tracks.push(track);
            }
            None => merged_tracks.push(store::StoredTrack {
                id: t.id.clone(),
                title: t.title.clone(),
                url: t.url.clone(),
                channel: t.channel.clone(),
                duration_secs: t.duration_secs,
                published_at: t.published_at.clone(),
                ..Default::default()
            }),
        }
    }
    let mut original_ids: Vec<String> = stored
        .original_ids
        .into_iter()
        .filter(|id| fresh_set.contains(id.as_str()))
        .collect();
    for id in &fresh_ids {
        if !original_ids.contains(id) {
            original_ids.push(id.clone());
        }
    }
    (
        store::StoredPlaylist {
            id: stored.id,
            url: if fresh.source_url.is_empty() {
                stored.url
            } else {
                fresh.source_url.clone()
            },
            title: fresh.title.clone().unwrap_or(stored.title),
            tracks: merged_tracks,
            updated_at: store::now(),
            original_ids,
        },
        added,
        removed,
        reordered,
    )
}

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

    // Sync honesto: manda el orden remoto (altas/bajas/reorden) y se
    // conservan las ediciones locales. Sin descarga de audio (ADR-00Y):
    // las canciones nuevas entran como referencias reproducibles en buffer.
    let (merged, added, removed, reordered) = merge_fresh_playlist(stored, &fresh);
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
        "added": added,
        "removed": removed,
        "reordered": reordered,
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
/// Añade una referencia (sin audio) a una playlist de forma idempotente.
async fn add_track_to_playlist(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
    Json(body): Json<AddTrackBody>,
) -> Result<Json<Value>, ApiError> {
    let input = body.track;
    if input.id.trim().is_empty() || input.title.trim().is_empty() {
        return Err(human_error(
            StatusCode::BAD_REQUEST,
            "No se pudo añadir la canción",
            "Elige una canción de la lista e inténtalo de nuevo.",
        ));
    }
    if !st.store.snapshot().await.playlists.contains_key(&id) {
        return Err(ApiError(
            StatusCode::NOT_FOUND,
            "playlist no encontrada".into(),
        ));
    }
    let url = if input.url.trim().is_empty() && !input.id.contains(':') && !input.id.contains('/') {
        format!("https://www.youtube.com/watch?v={}", input.id)
    } else {
        input.url
    };
    let added = st
        .store
        .add_track_to_playlist(
            &id,
            StoredTrack {
                id: input.id,
                title: input.title,
                url,
                channel: input.channel,
                duration_secs: input.duration_secs,
                published_at: input.published_at,
                ..Default::default()
            },
        )
        .await
        .map_err(ApiError::from)?;
    Ok(Json(json!({ "ok": true, "added": added, "id": id })))
}

/// Crea una playlist vacía del usuario (sólo referencias, sin audio).
async fn create_playlist(
    State(st): State<Arc<AppState>>,
    Json(body): Json<CreatePlaylistBody>,
) -> Result<Json<Value>, ApiError> {
    if body.title.trim().is_empty() {
        return Err(human_error(
            StatusCode::BAD_REQUEST,
            "No se pudo crear la playlist",
            "Escribe un nombre para la playlist e inténtalo de nuevo.",
        ));
    }
    let playlist = st
        .store
        .create_playlist(&body.title)
        .await
        .map_err(ApiError::from)?;
    Ok(Json(json!({
        "ok": true,
        "id": playlist.id,
        "title": playlist.title,
        "tracks": [],
    })))
}

/// Quita una referencia de una playlist sin tocar el archivo de audio.
async fn remove_track_from_playlist(
    State(st): State<Arc<AppState>>,
    Path((id, track_id)): Path<(String, String)>,
) -> Result<Json<Value>, ApiError> {
    if !st.store.snapshot().await.playlists.contains_key(&id) {
        return Err(ApiError(
            StatusCode::NOT_FOUND,
            "playlist no encontrada".into(),
        ));
    }
    let removed = st
        .store
        .remove_track_from_playlist(&id, &track_id)
        .await
        .map_err(ApiError::from)?;
    Ok(Json(json!({
        "ok": true,
        "removed": removed,
        "id": id,
        "track_id": track_id,
    })))
}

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
            let mut seen_files = std::collections::HashSet::new();
            // Busca por ID leyendo los sidecars: el orden del DJ puede diferir
            // del nombre de archivo original. Solo se publican ficheros que
            // viven bajo `library_root`, como rutas relativas portables: es
            // exactamente lo que acepta `GET /file?path=...`.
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
                    let raw_file = info
                        .get("file")
                        .and_then(Value::as_str)
                        .map(PathBuf::from)
                        .unwrap_or_else(|| {
                            dir.join(name.trim_end_matches(".info.json"))
                                .with_extension("mp3")
                        });
                    // La sidecar puede guardar ruta absoluta (legado) o
                    // portable relativa a la biblioteca: se resuelve contra
                    // ambas bases y solo sobrevive lo que exista dentro.
                    let candidates: Vec<PathBuf> = if raw_file.is_absolute() {
                        vec![raw_file.clone()]
                    } else {
                        vec![st.default_out_dir.join(&raw_file), dir.join(&raw_file)]
                    };
                    let Some(resolved) = candidates.into_iter().find(|c| c.is_file()) else {
                        continue;
                    };
                    let Ok(canon) = std::fs::canonicalize(&resolved) else {
                        continue;
                    };
                    let Ok(rel) = canon.strip_prefix(st.library_root.path()) else {
                        continue;
                    };
                    let portable = export::portable_relative(&canon, st.library_root.path());
                    if !seen_files.insert(portable.clone()) {
                        continue;
                    }
                    let first = rel
                        .components()
                        .next()
                        .map(|c| c.as_os_str() == "optimized")
                        .unwrap_or(false);
                    files.push(json!({
                        "kind": if first { "optimized" } else { "max" },
                        "path": portable,
                        "size": std::fs::metadata(&canon).map(|m| m.len()).unwrap_or(0)
                    }));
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
        let mut out = format!("#EXTM3U\n#PLAYLIST:{}\n", playlist.title);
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
    source: PathBuf,
    progress: Option<&ProgressCallback<'_>>,
    cancel: &AtomicBool,
) -> Result<Value, ApiError> {
    let report = |pct: u8, stage: &str| {
        if let Some(callback) = progress {
            callback(pct, stage);
        }
    };
    let stopped = || cancel.load(Ordering::Relaxed);
    let LocalImportBody {
        grant_id,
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
            let title = title.filter(|t| !t.trim().is_empty()).unwrap_or_else(|| {
                source
                    .file_stem()
                    .map(|s| s.to_string_lossy().into_owned())
                    .unwrap_or_else(|| id.clone())
            });
            (id, title, None, None)
        }
    };

    let mut stem = sanitize_filename::sanitize(format!("{id} - {title}"));
    if stem.len() > 120 {
        stem.truncate(120);
        stem = stem.trim_end().to_string();
    }
    let base = if st.default_playlist_subdir {
        playlist_title
            .as_ref()
            .map(|t| {
                st.default_out_dir
                    .join(sanitize_filename::sanitize(t.trim()))
            })
            .unwrap_or_else(|| st.default_out_dir.clone())
    } else {
        st.default_out_dir.clone()
    };
    // Music Lake: el destino es la ruta canónica por contenido, no la carpeta
    // de la playlist. El lago deduplica por SHA-256 y no copia dos veces.
    if stopped() {
        return Err(human_error(
            StatusCode::BAD_REQUEST,
            "La importación se canceló",
            "Vuelve a iniciarla cuando quieras.",
        ));
    }
    report(35, "copiando archivo");
    let lake = music_lake::MusicLake::new(&st.default_out_dir);
    let expected = lake
        .canonical_path(
            &source_hash,
            source.extension().and_then(|e| e.to_str()).unwrap_or("mp3"),
        )
        .map_err(|_| path_error(paths::PathError::Invalid))?;
    // Revalidación justo antes de escribir (cierra la ventana TOCTOU).
    paths::ensure_writable(&st.library_root, &expected)
        .map_err(|_| path_error(paths::PathError::OutsideLibrary))?;
    let entry = lake.place(&source).map_err(|_| {
        human_error(
            StatusCode::INTERNAL_SERVER_ERROR,
            "No pudimos guardar el archivo en tu biblioteca",
            "Comprueba que haya espacio libre y vuelve a intentarlo.",
        )
    })?;
    if entry.sha256 != source_hash {
        return Err(human_error(
            StatusCode::INTERNAL_SERVER_ERROR,
            "La copia no coincide con el archivo original",
            "Vuelve a importarlo; no se ha modificado tu biblioteca.",
        ));
    }
    let destination = st.default_out_dir.join(&entry.path_rel);
    let destination = st
        .library_root
        .revalidate(&destination)
        .map_err(path_error)?;
    // La playlist referencia por Track ID; el audio sigue en la carpeta común.
    lake.add_reference(&id, &entry).map_err(|_| {
        human_error(
            StatusCode::INTERNAL_SERVER_ERROR,
            "No pudimos guardar la referencia a la canción",
            "Vuelve a intentarlo; tu biblioteca no se ha borrado.",
        )
    })?;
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
            a.field == assertion.field && a.origin == assertion.origin && a.value == assertion.value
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
    // Ruta portable relativa a la raíz de la biblioteca: el lake no depende
    // de la carpeta de la playlist y nunca se exporta una ruta absoluta.
    info["file"] = json!(export::portable_relative(&destination, &st.default_out_dir));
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
                assertion_value("musical_key").and_then(|v| v.as_str().map(str::to_string))
            }) {
                patch.insert("musical_key".into(), json!(v));
            }
        }
        if old.genre.is_none() {
            if let Some(v) = genre
                .or_else(|| assertion_value("genre").and_then(|v| v.as_str().map(str::to_string)))
            {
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
            channel: assertion_value("artist").and_then(|v| v.as_str().map(str::to_string)),
            duration_secs: None,
            bpm: bpm.or_else(|| assertion_value("bpm").and_then(|v| v.as_f64())),
            musical_key: musical_key.or_else(|| {
                assertion_value("musical_key").and_then(|v| v.as_str().map(str::to_string))
            }),
            genre: genre
                .or_else(|| assertion_value("genre").and_then(|v| v.as_str().map(str::to_string))),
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
    // FR-002: la copia queda registrada como archivo del usuario, con la
    // referencia del grant que autorizó la importación.
    let _ = st
        .store
        .set_provenance(
            &id,
            Provenance {
                origin_kind: acquisition::ORIGIN_USER_FILE.into(),
                license: Some(acquisition::LICENSE_USER_PROVIDED.into()),
                authorization_ref: Some(grant_id),
                acquired_at: Some(store::now()),
            },
        )
        .await;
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

/// Sólo lectura: informa de la carpeta común, sus copias únicas y los hashes
/// canónicos. No expone rutas absolutas, IPs, tokens ni datos del usuario.
async fn library_lake(State(st): State<Arc<AppState>>) -> Result<Json<Value>, ApiError> {
    let lake = music_lake::MusicLake::new(&st.default_out_dir);
    let entries = lake.entries().unwrap_or_default();
    let mut hashes: Vec<String> = entries.iter().map(|e| e.sha256.clone()).collect();
    hashes.sort();
    Ok(Json(json!({
        "ok": true,
        "folder": music_lake::LAKE_DIR,
        "unique_files": entries.len(),
        "references": lake.references().len(),
        "canonical_hashes": hashes,
        "dedup": "sha256",
        "kind": acquisition::ORIGIN_USER_FILE,
        "youtube_download": false,
    })))
}

/// POST /library/lake/migrate: inventario + apply sobre la biblioteca por
/// defecto. Devuelve el `MigrationReport` portable, sin rutas absolutas.
async fn library_lake_migrate(State(st): State<Arc<AppState>>) -> Result<Json<Value>, ApiError> {
    // `library_root` es la raíz canonicalizada al arrancar (G4); `out_dir` es
    // la misma carpeta que usan `GET /library/lake` y el importador. El estado
    // por defecto coincide con el `--state` de la CLI.
    let out_dir = st.default_out_dir.clone();
    let library_root = st.library_root.path().to_path_buf();
    let state_path = store::default_state_path();
    let value = run_lake_job(move || {
        let lake = music_lake::MusicLake::new(&library_root);
        let plan = crate::lake_migration::inventory(&library_root, &out_dir)?;
        let report = crate::lake_migration::apply(
            &plan,
            &lake,
            &library_root,
            &out_dir,
            Some(state_path.as_path()),
        )?;
        Ok(redact_json(serde_json::to_value(&report)?))
    })
    .await?;
    Ok(Json(value))
}

/// POST /library/lake/rollback: revierte la migración con el manifiesto.
async fn library_lake_rollback(State(st): State<Arc<AppState>>) -> Result<Json<Value>, ApiError> {
    let out_dir = st.default_out_dir.clone();
    let library_root = st.library_root.path().to_path_buf();
    run_lake_job(move || {
        crate::lake_migration::rollback(&library_root, &out_dir)?;
        Ok(json!({ "ok": true, "rollback": true }))
    })
    .await
    .map(Json)
}

/// La migración hace E/S bloqueante: se ejecuta fuera del runtime para no
/// congelar el resto de rutas de la API durante una corrida sobre /mixes.
async fn run_lake_job<F>(job: F) -> Result<Value, ApiError>
where
    F: FnOnce() -> anyhow::Result<Value> + Send + 'static,
{
    tokio::task::spawn_blocking(job)
        .await
        .map_err(|e| lake_job_error(&e.to_string()))?
        .map_err(|e| lake_job_error(&format!("{e:#}")))
}

/// Error humano (problema + acción), sin rutas absolutas, IPs ni tokens. El
/// detalle técnico redactado queda sólo en el log local del servidor.
fn lake_job_error(detail: &str) -> ApiError {
    eprintln!("# migración a Music Lake: {}", auth::redact(detail));
    human_error(
        StatusCode::INTERNAL_SERVER_ERROR,
        "No pudimos completar la operación sobre la carpeta común",
        "Comprueba que la biblioteca está disponible y vuelve a intentarlo.",
    )
}

/// Defensa en profundidad: ningún string del reporte expone rutas absolutas,
/// IPs ni tokens aunque el core cambiase. `auth::redact` cubre los tres casos.
fn redact_json(value: Value) -> Value {
    match value {
        Value::String(s) => Value::String(auth::redact(&s)),
        Value::Array(items) => Value::Array(items.into_iter().map(redact_json).collect()),
        Value::Object(map) => Value::Object(
            map.into_iter()
                .map(|(k, v)| (auth::redact(&k), redact_json(v)))
                .collect(),
        ),
        other => other,
    }
}

/// G4: el selector local emite un grant de un solo uso con la ruta ya
/// canonicalizada. El DTO de importación nunca contiene una ruta absoluta.
async fn issue_import_grant(
    State(st): State<Arc<AppState>>,
    Json(body): Json<GrantBody>,
) -> Result<Json<Value>, ApiError> {
    let (grant_id, expires_in_secs) = st
        .grants
        .issue(&st.library_root, &body.path, &["mp3"])
        .map_err(path_error)?;
    Ok(Json(
        json!({ "grant_id": grant_id, "expires_in_secs": expires_in_secs }),
    ))
}

/// Staging de importación: el selector del sistema entrega rutas fuera de
/// `library_root` (Descargas, almacenamiento externo) y el contrato G4 solo
/// concede grants dentro de la raíz. Aquí el cliente sube el archivo -ya
/// elegido por el usuario- y el servidor lo escribe en `.staging/` dentro
/// de la raíz, emitiendo el grant sobre esa copia. Sin esto, importar
/// cualquier MP3 fuera de la biblioteca era imposible (403 siempre).
async fn stage_import_file(
    State(st): State<Arc<AppState>>,
    headers: HeaderMap,
    body: Body,
) -> Result<Json<Value>, ApiError> {
    let raw_name = headers
        .get("x-juicy-filename")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("audio.mp3");
    let decoded = percent_encoding::percent_decode_str(raw_name)
        .decode_utf8_lossy()
        .into_owned();
    let file_name = std::path::Path::new(&decoded)
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_else(|| "audio.mp3".to_string());
    let ext_ok = file_name
        .rsplit('.')
        .next()
        .map(|e| e.eq_ignore_ascii_case("mp3"))
        .unwrap_or(false);
    if !ext_ok {
        return Err(ApiError(
            StatusCode::BAD_REQUEST,
            "Solo se pueden importar archivos MP3. Elige un MP3 de tu dispositivo.".into(),
        ));
    }
    let staging_dir = st.library_root.path().join(".staging");
    tokio::fs::create_dir_all(&staging_dir)
        .await
        .map_err(ApiError::from)?;
    let staged = staging_dir.join(format!("{}.mp3", uuid::Uuid::new_v4()));
    let mut file = tokio::fs::File::create(&staged)
        .await
        .map_err(ApiError::from)?;
    const MAX_STAGE_BYTES: u64 = 1024 * 1024 * 1024;
    let mut written: u64 = 0;
    let mut stream = body.into_data_stream();
    while let Some(chunk) = stream.next().await {
        let chunk = chunk.map_err(|_| {
            ApiError(
                StatusCode::BAD_REQUEST,
                "La subida se interrumpió. Vuelve a intentarlo.".into(),
            )
        })?;
        written += chunk.len() as u64;
        if written > MAX_STAGE_BYTES {
            drop(file);
            let _ = tokio::fs::remove_file(&staged).await;
            return Err(ApiError(
                StatusCode::PAYLOAD_TOO_LARGE,
                "El archivo supera el tamaño máximo de importación (1 GB).".into(),
            ));
        }
        use tokio::io::AsyncWriteExt;
        file.write_all(&chunk).await.map_err(ApiError::from)?;
    }
    drop(file);
    if written == 0 {
        let _ = tokio::fs::remove_file(&staged).await;
        return Err(ApiError(
            StatusCode::BAD_REQUEST,
            "El archivo elegido está vacío. Elige otro MP3.".into(),
        ));
    }
    let (grant_id, expires_in_secs) = st
        .grants
        .issue(
            &st.library_root,
            staged.to_str().unwrap_or_default(),
            &["mp3"],
        )
        .map_err(path_error)?;
    Ok(Json(
        json!({ "grant_id": grant_id, "expires_in_secs": expires_in_secs }),
    ))
}

/// Importa un MP3 con `grant_id`; `wait=false` crea un job cancelable.
async fn import_local_file(
    State(st): State<Arc<AppState>>,
    Json(body): Json<LocalImportBody>,
) -> Result<Response, ApiError> {
    // FR-001/FR-002: validación de autorización a través del servicio de
    // adquisición, antes de consumir el grant o copiar ningún byte.
    let auth = Authorization::for_user_file(&body.grant_id);
    let adapter = UserFileAdapter::new(Arc::clone(&st.grants));
    adapter.authorize(&auth).map_err(acquisition_error)?;
    let source = st.grants.consume(&body.grant_id).map_err(path_error)?;
    // Copia de staging ya importada: se borra al terminar (éxito o error)
    // para no dejar duplicados fuera del Music Lake.
    let staged_cleanup = {
        let staging = st.library_root.path().join(".staging");
        source.starts_with(&staging).then(|| source.clone())
    };
    if body.wait {
        let flag = AtomicBool::new(false);
        let outcome = import_local_core(&st, body, source, None, &flag).await;
        if let Some(staged) = staged_cleanup {
            let _ = tokio::fs::remove_file(staged).await;
        }
        let value = outcome?;
        return Ok(Json(value).into_response());
    }
    let request = json!({
        "kind": "file",
        "track_id": body.track_id,
        "title": body.title
    });
    let job_id = st.jobs.create("Importar MP3".into(), request).await;
    let task_state = Arc::clone(&st);
    let task_job = job_id.clone();
    tokio::spawn(async move {
        let staged_cleanup = staged_cleanup;
        let (tx, mut rx) = mpsc::unbounded_channel::<ProgressEvent>();
        let manager = task_state.jobs.clone();
        let forward_id = task_job.clone();
        let forwarder = tokio::spawn(async move {
            while let Some(event) = rx.recv().await {
                manager
                    .apply(JobEvent {
                        job_id: forward_id.clone(),
                        seq: None,
                        signal: JobSignal::Progress(event),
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
        let outcome = import_local_core(&task_state, body, source, Some(&progress), &flag).await;
        if let Some(staged) = staged_cleanup {
            let _ = tokio::fs::remove_file(staged).await;
        }
        drop(tx);
        forwarder.await.ok();
        match outcome {
            Ok(value) => task_state.jobs.finish_value(&task_job, true, value).await,
            Err(error) => task_state.jobs.finish_error(&task_job, &error).await,
        }
    });
    Ok((
        StatusCode::ACCEPTED,
        Json(json!({
            "job_id": job_id,
            "status": "queued",
            "poll": format!("/jobs/{job_id}"),
            "stream": format!("/jobs/{job_id}/events"),
        })),
    )
        .into_response())
}

/// Actualiza visualizaciones/likes/fecha y posiciones en charts.
/// Región por defecto de las listas configuradas (chart regional, D-MET-04).
const CHART_DEFAULT_REGION: &str = "PA";

/// Construye snapshots desde las posiciones ya refrescadas y los registra
/// con su delta contra el ciclo anterior. Best-effort: un fallo aquí no
/// invalida el refresco de métricas ya persistido.
async fn record_chart_snapshots(st: &Arc<AppState>) {
    let data = st.store.snapshot().await;
    let now = store::now();
    let mut by_title: std::collections::BTreeMap<String, (u64, Vec<store::ChartEntry>)> =
        std::collections::BTreeMap::new();
    for playlist in data.playlists.values() {
        for track in &playlist.tracks {
            let Some(m) = &track.metrics else { continue };
            let (Some(title), Some(rank)) = (&m.chart_title, m.chart_rank) else {
                continue;
            };
            if title.trim().is_empty() || m.is_expired(now) {
                continue;
            }
            let slot = by_title.entry(title.clone()).or_insert((0, Vec::new()));
            slot.0 = slot.0.max(m.fetched_at);
            slot.1.push(store::ChartEntry {
                rank,
                rank_delta: None,
                entity_id: track.id.clone(),
                title: track.title.clone(),
                artist_or_channel: track.channel.clone(),
                thumbnail_url: None,
            });
        }
    }
    for (title, (fetched_at, mut entries)) in by_title {
        entries.sort_by_key(|e| e.rank);
        let _ = st
            .store
            .record_chart_snapshot(store::ChartSnapshot {
                id: String::new(),
                chart_type: title,
                region_code: CHART_DEFAULT_REGION.to_string(),
                category_id: None,
                fetched_at: if fetched_at == 0 { now } else { fetched_at },
                etag: None,
                entries,
            })
            .await;
    }
}

#[derive(Deserialize)]
struct ChartsSyncQuery {
    region: Option<String>,
    since: Option<u64>,
}

/// Delta de charts para la app: snapshots posteriores al cursor, con
/// `rank_delta` ya calculado. La app decide con su TTL si vuelve a pedir
/// (stale-while-revalidate); el servidor no empuja nada.
async fn charts_sync(
    State(st): State<Arc<AppState>>,
    Query(q): Query<ChartsSyncQuery>,
) -> Json<Value> {
    let region = q
        .region
        .filter(|r| !r.trim().is_empty())
        .unwrap_or_else(|| CHART_DEFAULT_REGION.to_string());
    let since = q.since.unwrap_or(0);
    let snapshots = st.store.chart_snapshots_since(&region, since).await;
    let cursor = snapshots
        .iter()
        .map(|s| s.fetched_at)
        .max()
        .unwrap_or(since);
    Json(json!({
        "region": region,
        "since": since,
        "cursor": cursor,
        "count": snapshots.len(),
        "snapshots": snapshots,
    }))
}

async fn refresh_metrics_handler(
    State(st): State<Arc<AppState>>,
    Json(body): Json<MetricsBody>,
) -> Result<Json<Value>, ApiError> {
    let updated = metrics::refresh_metrics(&st.yt_dlp, &st.store, &st.charts, body.ids.as_deref())
        .await
        .map_err(ApiError::from)?;
    record_chart_snapshots(&st).await;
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
    // Append + dedupe como el fallback Dart: importar no debe sustituir los
    // hallados previos (upsert reemplaza la playlist entera).
    {
        let data = st.store.snapshot().await;
        if let Some(existing) = data.playlists.get("online:finds") {
            let known: std::collections::HashSet<&str> =
                existing.tracks.iter().map(|t| t.id.as_str()).collect();
            found.tracks.retain(|t| !known.contains(t.id.as_str()));
            let mut merged: Vec<crate::model::Track> = existing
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
                .collect();
            merged.extend(found.tracks);
            found.tracks = merged;
        }
    }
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
    let (new_tracks, removed, reordered) = run_watch_check(&st).await;
    Json(json!({ "new_tracks": new_tracks, "removed": removed, "reordered": reordered }))
}

#[allow(dead_code)] // RETIRADO (ADR-00Y): sólo compatibilidad, sin ruta activa.
fn download_body_from_request(request: Value) -> std::result::Result<DownloadBody, ApiError> {
    let mut request = request;
    if let Some(map) = request.as_object_mut() {
        map.remove("kind"); // marcador interno del subset allowlist
    }
    serde_json::from_value(request).map_err(|e| {
        ApiError(
            StatusCode::BAD_REQUEST,
            auth::redact(&format!("Solicitud de job no válida: {e}")),
        )
    })
}

/// Reintento explícito: recrea el job desde el request allowlist guardado.
async fn retry_job(
    State(_st): State<Arc<AppState>>,
    Path(_id): Path<String>,
) -> Result<Response, ApiError> {
    // ADR-00Y: los jobs de descarga quedan retirados.
    Err(ApiError(
        StatusCode::GONE,
        "El reintento de descargas fue retirado (ADR-00Y).".into(),
    ))
}

async fn resume_job(
    State(_st): State<Arc<AppState>>,
    Path(_id): Path<String>,
) -> Result<Json<Value>, ApiError> {
    Err(ApiError(
        StatusCode::GONE,
        "La reanudación de descargas fue retirada (ADR-00Y).".into(),
    ))
}

async fn cancel_job(
    State(st): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Response, ApiError> {
    let job = st.jobs.get(&id).await.ok_or_else(|| {
        human_error(
            StatusCode::NOT_FOUND,
            "No encontramos ese trabajo",
            "Comprueba la lista de trabajos y vuelve a intentarlo.",
        )
    })?;
    st.jobs.cancel(&id).await;
    let status = if is_terminal(&job.status) {
        job.status
    } else {
        "cancelled".to_string()
    };
    Ok((
        StatusCode::ACCEPTED,
        Json(json!({ "ok": true, "id": id, "status": status })),
    )
        .into_response())
}

/// Progreso del análisis: 5..100 sin desbordar `u8` (antes `pct*9` podía
/// overflowar con `pct>28` y romper el job `wait=false`).
fn map_progress(pct: u8) -> u8 {
    (5u16 + (pct as u16) * 9 / 10).min(100) as u8
}

/// Ejecuta el análisis real de un MP3 local y guarda un sidecar portable.
async fn run_analysis(
    st: &Arc<AppState>,
    id: &str,
    audio: PathBuf,
    buckets: usize,
    progress: Option<SharedProgressCallback>,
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
                callback(map_progress(pct), stage);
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
    let job_id = st
        .jobs
        .create(format!("Analizar {id}"), json!({ "id": id }))
        .await;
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
                        seq: None,
                        signal: JobSignal::Progress(event),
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
                    .finish_value(
                        &task_job,
                        true,
                        serde_json::to_value(value).unwrap_or(json!({})),
                    )
                    .await;
            }
            Err(error) => task_state.jobs.finish_error(&task_job, &error).await,
        }
    });
    Ok(Json(json!({
        "job_id": job_id,
        "status": "queued",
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
    let items = recommend::recommend(&data, &analyses, &id, q.limit.unwrap_or(10).min(100), &[]);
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
    // G4: revalidar justo antes de escribir ID3 sobre el MP3 del usuario.
    let audio = st.library_root.revalidate(&audio).map_err(path_error)?;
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
            if digits.len() == 4 {
                Some(digits)
            } else {
                None
            }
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
                link.size = std::fs::metadata(&audio)
                    .map(|m| m.len())
                    .unwrap_or(link.size);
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

async fn run_watch_check(st: &Arc<AppState>) -> (usize, usize, bool) {
    let entries: Vec<WatchEntry> = st.store.snapshot().await.watch.values().cloned().collect();
    let mut total_new = 0usize;
    let mut total_removed = 0usize;
    let mut order_changed = false;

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
        // Sin descarga de audio (ADR-00Y): las novedades entran como
        // referencias reproducibles en buffer al fusionar abajo.
        total_new += new_tracks.len();
        let removed: Vec<String> = entry
            .known_ids
            .iter()
            .filter(|id| !fresh.tracks.iter().any(|t| &t.id == *id))
            .cloned()
            .collect();
        total_removed += removed.len();
        let ids: Vec<String> = fresh.tracks.iter().map(|t| t.id.clone()).collect();
        if entry.known_ids != ids {
            order_changed = true;
        }
        let _ = st.store.update_watch(&entry.id, ids).await;
        // Fusión honesta: orden remoto con ediciones locales intactas.
        let stored_now = {
            let snapshot = st.store.snapshot().await;
            snapshot.playlists.get(&entry.id).cloned().or_else(|| {
                snapshot
                    .playlists
                    .values()
                    .find(|pl| pl.url == entry.url)
                    .cloned()
            })
        };
        match stored_now {
            Some(stored) => {
                let (merged, _, _, _) = merge_fresh_playlist(stored, &fresh);
                st.store
                    .data
                    .write()
                    .await
                    .playlists
                    .insert(entry.id.clone(), merged);
                let _ = st.store.save().await;
            }
            None => {
                let _ = st.store.upsert_playlist(&fresh).await;
            }
        }
    }
    (total_new, total_removed, order_changed)
}

async fn watch_loop(st: Arc<AppState>, interval_secs: u64) {
    let mut ticker = tokio::time::interval(std::time::Duration::from_secs(interval_secs.max(30)));
    ticker.tick().await;
    loop {
        ticker.tick().await;
        let count = st.store.snapshot().await.watch.len();
        if count > 0 {
            let (new_tracks, removed, reordered) = run_watch_check(&st).await;
            if new_tracks > 0 || removed > 0 || reordered {
                eprintln!(
                    "# watch: +{} nuevas, -{} removidas, reordenado={}",
                    new_tracks, removed, reordered
                );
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
    fn analysis_progress_does_not_overflow_u8() {
        // Antes `5 + pct*9/10` desbordaba con pct>28 (debug panic / release wrap).
        for pct in 0..=u8::MAX {
            assert!(map_progress(pct) <= 100, "pct={pct}");
        }
        assert_eq!(map_progress(0), 5);
        assert_eq!(map_progress(255), 100);
    }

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
            default_out_dir: dir.clone(),
            default_quality: "max".into(),
            default_jobs: 1,
            default_max_retries: 0,
            default_playlist_subdir: false,
            token: Some(TEST_TOKEN.to_string()),
            library_root: LibraryRoot::new(&dir).unwrap(),
            grants: Arc::new(paths::GrantStore::default()),
            allow_anonymous_loopback: false,
            store: Arc::clone(&store),
            jobs: Arc::new(JobManager::new(store)),
            watch_interval_secs: 3600,
            charts: vec!["https://example.invalid/chart".into()],
        })
    }

    const TEST_TOKEN: &str = "test-token-0123456789abcdef0123456789abcdef";

    async fn body_for(app: &Router, uri: &str) -> Value {
        let response = app
            .clone()
            .oneshot(
                Request::builder()
                    .uri(uri)
                    .header("authorization", format!("Bearer {TEST_TOKEN}"))
                    .body(Body::empty())
                    .unwrap(),
            )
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
    async fn put_tags_normalizes_like_the_contract() {
        let app = router(api_state().await);
        let response = app
            .clone()
            .oneshot(
                Request::builder()
                    .method("PUT")
                    .uri("/tracks/t1/tags")
                    .header("authorization", format!("Bearer {TEST_TOKEN}"))
                    .header("content-type", "application/json")
                    .body(Body::from(
                        json!({"tags": [" House ", "", "DJ"]}).to_string(),
                    ))
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(response.status(), StatusCode::OK);
        let bytes = axum::body::to_bytes(response.into_body(), usize::MAX)
            .await
            .unwrap();
        let value: Value = serde_json::from_slice(&bytes).unwrap();
        assert_eq!(value["tags"], json!(["house", "dj"]));
    }

    #[tokio::test]
    async fn track_info_paths_are_portable_and_file_supports_range() {
        let state = api_state().await;
        let dir = state.default_out_dir.clone();
        let max_dir = dir.join("max");
        std::fs::create_dir_all(&max_dir).unwrap();
        let mp3 = max_dir.join("t1.mp3");
        std::fs::write(&mp3, b"0123456789").unwrap();
        // Sidecar legado con ruta ABSOLUTA: el contrato debe devolver la
        // ruta portable relativa que acepta GET /file.
        std::fs::write(
            dir.join("t1.info.json"),
            json!({"id": "t1", "file": mp3.to_string_lossy()}).to_string(),
        )
        .unwrap();
        let app = router(state);
        let info = body_for(&app, "/tracks/t1/info").await;
        let files = info["files"].as_array().unwrap();
        assert_eq!(files.len(), 1);
        assert_eq!(files[0]["path"], "max/t1.mp3");
        assert_eq!(files[0]["kind"], "max");

        let full = app
            .clone()
            .oneshot(
                Request::builder()
                    .uri("/file?path=max/t1.mp3")
                    .header("authorization", format!("Bearer {TEST_TOKEN}"))
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(full.status(), StatusCode::OK);
        assert_eq!(full.headers().get("accept-ranges").unwrap(), "bytes");

        let ranged = app
            .clone()
            .oneshot(
                Request::builder()
                    .uri("/file?path=max/t1.mp3")
                    .header("authorization", format!("Bearer {TEST_TOKEN}"))
                    .header("range", "bytes=2-5")
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(ranged.status(), StatusCode::PARTIAL_CONTENT);
        assert_eq!(
            ranged.headers().get("content-range").unwrap(),
            "bytes 2-5/10"
        );
        let bytes = axum::body::to_bytes(ranged.into_body(), usize::MAX)
            .await
            .unwrap();
        assert_eq!(&bytes[..], b"2345");

        let invalid = app
            .oneshot(
                Request::builder()
                    .uri("/file?path=max/t1.mp3")
                    .header("authorization", format!("Bearer {TEST_TOKEN}"))
                    .header("range", "bytes=99-100")
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(invalid.status(), StatusCode::RANGE_NOT_SATISFIABLE);
    }

    #[tokio::test]
    async fn staging_upload_then_import_links_mp3() {
        let ffmpeg = PathBuf::from("/usr/bin/ffmpeg");
        if !ffmpeg.is_file() {
            return;
        }
        let state = api_state().await;
        let mp3_dir = std::env::temp_dir().join(format!("juicy-stage-src-{}", std::process::id()));
        std::fs::create_dir_all(&mp3_dir).unwrap();
        let source = mp3_dir.join("origen.mp3");
        let generated = std::process::Command::new(&ffmpeg)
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
            .arg(&source)
            .output()
            .map(|o| o.status.success())
            .unwrap_or(false);
        if !generated {
            return;
        }
        let bytes = std::fs::read(&source).unwrap();
        let app = router(Arc::clone(&state));
        let staged_resp = app
            .clone()
            .oneshot(
                Request::builder()
                    .method("POST")
                    .uri("/library/stage")
                    .header("authorization", format!("Bearer {TEST_TOKEN}"))
                    .header("x-juicy-filename", "origen.mp3")
                    .header("content-type", "application/octet-stream")
                    .body(Body::from(bytes))
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(staged_resp.status(), StatusCode::OK);
        let staged_bytes = axum::body::to_bytes(staged_resp.into_body(), usize::MAX)
            .await
            .unwrap();
        let staged_value: Value = serde_json::from_slice(&staged_bytes).unwrap();
        let grant_id = staged_value["grant_id"].as_str().unwrap().to_string();
        assert!(!grant_id.is_empty());

        let imported = app
            .oneshot(
                Request::builder()
                    .method("POST")
                    .uri("/library/import")
                    .header("authorization", format!("Bearer {TEST_TOKEN}"))
                    .header("content-type", "application/json")
                    .body(Body::from(
                        json!({"grant_id": grant_id, "track_id": "t1"}).to_string(),
                    ))
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(imported.status(), StatusCode::OK);
        // El staging no debe quedar como duplicado fuera del Music Lake.
        let staging_dir = state.library_root.path().join(".staging");
        let leftovers = std::fs::read_dir(&staging_dir)
            .map(|mut entries| entries.next().is_some())
            .unwrap_or(false);
        assert!(
            !leftovers,
            "el temporal de staging debe limpiarse al importar"
        );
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
        let state = api_state().await;
        let app = router(Arc::clone(&state));
        let source = state.library_root.path().join("otro.mp3");
        std::fs::write(&source, b"x").unwrap();
        let (grant, _) = state
            .grants
            .issue(&state.library_root, source.to_str().unwrap(), &["mp3"])
            .unwrap();
        for (payload, expected) in [
            (
                json!({"grant_id":"no-existe","track_id":"t1"}).to_string(),
                StatusCode::BAD_REQUEST,
            ),
            (
                json!({"grant_id":grant,"track_id":"desconocido"}).to_string(),
                StatusCode::NOT_FOUND,
            ),
        ] {
            let response = app
                .clone()
                .oneshot(
                    Request::builder()
                        .method("POST")
                        .uri("/library/import")
                        .header("authorization", format!("Bearer {TEST_TOKEN}"))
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
            .arg(&source)
            .output()
            .map(|o| o.status.success())
            .unwrap_or(false);
        if !generated {
            return;
        }
        let state = api_state_in(dir.clone()).await;
        let (grant_id, _) = state
            .grants
            .issue(&state.library_root, source.to_str().unwrap(), &["mp3"])
            .unwrap();
        let app = router(Arc::clone(&state));
        let payload = json!({ "grant_id": grant_id, "track_id": "t1" }).to_string();
        let response = app
            .clone()
            .oneshot(
                Request::builder()
                    .method("POST")
                    .uri("/library/import")
                    .header("authorization", format!("Bearer {TEST_TOKEN}"))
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
        assert!(
            dir.join(rel).is_file(),
            "el MP3 debe copiarse a la biblioteca"
        );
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
        // FR-002: la copia importada queda registrada como archivo del usuario.
        let snapshot = state.store.snapshot().await;
        let imported = snapshot
            .playlists
            .values()
            .flat_map(|p| p.tracks.iter())
            .find(|t| t.id == "t1")
            .expect("la pista importada debe existir");
        assert_eq!(imported.provenance.origin_kind, "user_file");
        assert_eq!(
            imported.provenance.license.as_deref(),
            Some("user-provided")
        );
        assert!(imported.provenance.authorization_ref.is_some());
        assert!(imported.provenance.acquired_at.is_some());
        std::fs::remove_dir_all(dir).ok();
    }
    #[test]
    fn merge_fresh_aplica_orden_remoto_y_conserva_ediciones_locales() {
        let stored = store::StoredPlaylist {
            id: "p1".into(),
            url: "https://example.invalid/playlist".into(),
            title: "Lista".into(),
            tracks: vec![
                store::StoredTrack {
                    id: "a".into(),
                    title: "A vieja".into(),
                    url: "https://example.invalid/a".into(),
                    bpm: Some(124.0),
                    tags: Some(vec!["favorito".into()]),
                    ..Default::default()
                },
                store::StoredTrack {
                    id: "b".into(),
                    title: "B".into(),
                    url: "https://example.invalid/b".into(),
                    ..Default::default()
                },
                store::StoredTrack {
                    id: "c".into(),
                    title: "C".into(),
                    url: "https://example.invalid/c".into(),
                    notes: Some("cue del DJ".into()),
                    ..Default::default()
                },
            ],
            updated_at: 1,
            original_ids: vec!["a".into(), "b".into(), "c".into()],
        };
        let fresh = Playlist {
            source_url: "https://example.invalid/playlist".into(),
            kind: crate::model::SourceKind::Playlist,
            id: Some("p1".into()),
            title: Some("Lista".into()),
            channel: None,
            tracks: vec![
                Track {
                    index: 0,
                    id: "c".into(),
                    title: "C nueva".into(),
                    url: "https://example.invalid/c2".into(),
                    channel: None,
                    duration_secs: Some(200),
                    thumbnail: None,
                    published_at: None,
                },
                Track {
                    index: 1,
                    id: "a".into(),
                    title: "A nueva".into(),
                    url: "https://example.invalid/a".into(),
                    channel: None,
                    duration_secs: None,
                    thumbnail: None,
                    published_at: None,
                },
                Track {
                    index: 2,
                    id: "d".into(),
                    title: "D nueva".into(),
                    url: "https://example.invalid/d".into(),
                    channel: None,
                    duration_secs: Some(180),
                    thumbnail: None,
                    published_at: None,
                },
            ],
        };
        let (merged, added, removed, reordered) = merge_fresh_playlist(stored, &fresh);
        assert_eq!(
            merged
                .tracks
                .iter()
                .map(|t| t.id.as_str())
                .collect::<Vec<_>>(),
            ["c", "a", "d"]
        );
        assert_eq!((added, removed, reordered), (1, 1, true));
        let a = &merged.tracks[1];
        assert_eq!(a.title, "A nueva");
        assert_eq!(a.bpm, Some(124.0));
        assert_eq!(a.tags.as_deref(), Some(["favorito".to_string()].as_slice()));
        let c = &merged.tracks[0];
        assert_eq!(c.notes.as_deref(), Some("cue del DJ"));
        assert_eq!(c.duration_secs, Some(200));
        assert_eq!(
            merged.original_ids,
            vec!["a".to_string(), "c".to_string(), "d".to_string()]
        );
    }
}
