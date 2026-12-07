use anyhow::{bail, Context, Result};
use sanitize_filename::sanitize;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use std::future::Future;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::Arc;
use std::time::Duration;
use tokio::process::Command;
use tokio::sync::mpsc::UnboundedSender;
use tokio::sync::Semaphore;
use tokio::task::JoinSet;

use crate::model::{Playlist, Track};
use crate::pacing::Pacing;
use std::sync::OnceLock;

static PACING: OnceLock<Pacing> = OnceLock::new();

/// Ritmo compartido (pausas, jitter y backoff; User-Agent honesto, sin rotación).
pub fn pacing() -> &'static Pacing {
    PACING.get_or_init(Pacing::from_env)
}

/// Perfil de calidad. `max` = mejor VBR disponible, `optimized` = ~192 kbps,
/// `both` = las dos versiones en subcarpetas `max/` y `optimized/`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum QualityProfile {
    Max,
    Optimized,
    Both,
    /// WAV PCM sin pérdida (fase local).
    Wav,
    Custom(String),
}

impl QualityProfile {
    pub fn parse(raw: &str) -> Self {
        let trimmed = raw.trim();
        match trimmed.to_ascii_lowercase().as_str() {
            "max" | "best" | "0" => QualityProfile::Max,
            "optimized" | "opt" => QualityProfile::Optimized,
            "both" => QualityProfile::Both,
            "wav" | "lossless" | "pcm" => QualityProfile::Wav,
            _ => QualityProfile::Custom(trimmed.to_string()),
        }
    }

    fn ytdlp_quality(&self) -> &str {
        match self {
            QualityProfile::Max | QualityProfile::Both | QualityProfile::Wav => "0",
            QualityProfile::Optimized => "192K",
            QualityProfile::Custom(q) => q,
        }
    }

    const OPTIMIZED_BITRATE: &'static str = "192k";

    fn primary_dir(&self, base: &Path) -> PathBuf {
        match self {
            QualityProfile::Both => base.join("max"),
            _ => base.to_path_buf(),
        }
    }

    fn needs_optimized_copy(&self) -> bool {
        matches!(self, QualityProfile::Both)
    }

    pub fn label(&self) -> &str {
        match self {
            QualityProfile::Max => "max",
            QualityProfile::Optimized => "optimized",
            QualityProfile::Wav => "wav",
            QualityProfile::Both => "max + optimized",
            QualityProfile::Custom(q) => q,
        }
    }
}

/// Evento de progreso emitido durante la descarga (para SSE / logs).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ProgressEvent {
    pub index: usize,
    pub total: usize,
    pub id: String,
    pub title: String,
    pub status: String,
    pub message: Option<String>,
}

fn emit(tx: &Option<UnboundedSender<ProgressEvent>>, event: ProgressEvent) {
    if let Some(tx) = tx {
        let _ = tx.send(event);
    }
}

/// Fallo tipado del contrato F1 §5: nunca un contador opaco.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct TrackFailure {
    pub code: String,
    pub scope: String,
    pub index: usize,
    pub total: usize,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub title: Option<String>,
    /// Mensaje humano: sin IP, token, ruta del servidor ni código técnico.
    pub reason: String,
    pub recoverable: bool,
    pub retry_hint: String,
}

/// Clasifica un error de yt-dlp/ffmpeg en la taxonomía de `docs/f1/06`.
/// El texto técnico original se descarta: nunca se publica en el DTO.
pub fn classify_failure(
    raw: &str,
    scope: &str,
    index: usize,
    total: usize,
    id: Option<String>,
    title: Option<String>,
) -> TrackFailure {
    let low = raw.to_ascii_lowercase();
    let (code, reason, recoverable, hint) = if low.contains("cancel") {
        (
            "CANCELLED",
            "Importación cancelada",
            false,
            "Vuelve a iniciarla cuando quieras.",
        )
    } else if low.contains("403") || low.contains("429") || low.contains("sign in") {
        (
            "SOURCE_BLOCKED",
            "La fuente bloqueó la descarga",
            true,
            "Inténtalo más tarde; si es privada, usa un archivo local.",
        )
    } else if low.contains("timeout") || low.contains("timed out") || low.contains("dns") {
        (
            "NET_TIMEOUT",
            "El servicio no responde ahora",
            true,
            "Inténtalo en unos minutos.",
        )
    } else if low.contains("500") || low.contains("502") || low.contains("503") {
        (
            "NET_HTTP_5XX",
            "El servicio no responde ahora",
            true,
            "Inténtalo en unos minutos.",
        )
    } else if low.contains("no space") || low.contains("disk full") {
        (
            "STORAGE_FULL",
            "No hay espacio o la copia no coincide",
            true,
            "Libera espacio y vuelve a importar.",
        )
    } else if low.contains("no produjo") || low.contains("no mp3") {
        (
            "NO_MP3_PRODUCED",
            "El archivo no se pudo convertir",
            false,
            "Comprueba el archivo y vuelve a intentarlo.",
        )
    } else if low.contains("no se pudo ejecutar") || low.contains("engine") {
        (
            "ENGINE_UNAVAILABLE",
            "Tu biblioteca sigue aquí, pero el motor no está listo",
            true,
            "Usa la búsqueda local o reinicia la app.",
        )
    } else {
        (
            "FORMAT_INVALID",
            "El archivo no se pudo leer/convertir",
            false,
            "Comprueba el archivo y vuelve a intentarlo.",
        )
    };
    TrackFailure {
        code: code.into(),
        scope: scope.into(),
        index,
        total,
        id,
        title,
        reason: reason.into(),
        recoverable,
        retry_hint: hint.into(),
    }
}

#[derive(Debug, Clone)]
pub struct DownloadOptions {
    pub out_dir: PathBuf,
    pub jobs: usize,
    pub quality: QualityProfile,
    pub max_retries: u32,
    /// Canal de eventos de progreso (opcional).
    pub progress: Option<UnboundedSender<ProgressEvent>>,
    pub overwrite: bool,
    pub dry_run: bool,
    pub playlist_subdir: bool,
    pub embed_thumbnail: bool,
    pub verbose: bool,
    /// Bandera compartida con `POST /jobs/{id}/cancel`. None = no cancelable.
    pub cancel: Option<Arc<AtomicBool>>,
}

#[derive(Debug, Default, Serialize)]
pub struct Summary {
    pub downloaded: usize,
    pub optimized: usize,
    pub skipped: usize,
    pub failed: Vec<TrackFailure>,
    /// El job termina en `cancelled`, nunca en `failed`.
    pub cancelled: bool,
}

#[derive(Debug)]
struct FailedTrack {
    failure: TrackFailure,
    cancelled: bool,
}

/// Espera `fut` revisando la bandera cada 50 ms (≤2 s de latencia real).
async fn cancellable<T, F: Future<Output = T>>(fut: F, cancel: &Arc<AtomicBool>) -> Option<T> {
    if cancel.load(Ordering::Relaxed) {
        return None;
    }
    tokio::pin!(fut);
    loop {
        tokio::select! {
            out = &mut fut => return Some(out),
            _ = tokio::time::sleep(Duration::from_millis(50)) => {
                if cancel.load(Ordering::Relaxed) { return None; }
            }
        }
    }
}

/// Future que se resuelve en cuanto la cancelación se observa.
async fn wait_cancelled(cancel: &Arc<AtomicBool>) {
    loop {
        if cancel.load(Ordering::Relaxed) {
            return;
        }
        tokio::time::sleep(Duration::from_millis(50)).await;
    }
}

/// Borra los `.part` incompletos sin tocar los MP3 ya guardados.
pub fn cleanup_partial(dir: &Path, stem: &str) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if name.starts_with(stem) && name.ends_with(".part") {
            let _ = std::fs::remove_file(entry.path());
        }
    }
}

/// Sólo los ítems sin resultado `ok|skipped`; la verificación por sha256 del
/// MP3 destino se hace en el handler de reanudación.
pub fn pending_tracks(playlist: &Playlist, completed_ids: &HashSet<String>) -> Vec<Track> {
    playlist
        .tracks
        .iter()
        .filter(|t| !completed_ids.contains(&t.id))
        .cloned()
        .collect()
}

/// Descarga y transcodifica todas las pistas a MP3 en lotes concurrentes.
pub async fn download_all(
    yt_dlp: &Path,
    ffmpeg: &Path,
    playlist: &Playlist,
    opts: &DownloadOptions,
) -> Result<Summary> {
    let mut opts = opts.clone();
    if opts.playlist_subdir {
        if let Some(title) = playlist.title.as_ref().map(|t| sanitize(t.trim())) {
            if !title.is_empty() {
                opts.out_dir = opts.out_dir.join(title);
            }
        }
    }

    let primary = opts.quality.primary_dir(&opts.out_dir);
    std::fs::create_dir_all(&primary)
        .with_context(|| format!("No se pudo crear {}", primary.display()))?;
    if opts.quality.needs_optimized_copy() {
        std::fs::create_dir_all(opts.out_dir.join("optimized"))?;
    }

    let total = playlist.tracks.len();
    if total == 0 {
        bail!("La fuente no contiene pistas para descargar.");
    }

    let cancel = opts
        .cancel
        .clone()
        .unwrap_or_else(|| Arc::new(AtomicBool::new(false)));
    let sem = Arc::new(Semaphore::new(opts.jobs.max(1)));
    let done = Arc::new(AtomicUsize::new(0));
    let ffmpeg_path = ffmpeg.to_path_buf();
    let mut set = JoinSet::new();

    for track in playlist.tracks.iter().cloned() {
        if cancel.load(Ordering::Relaxed) {
            break;
        }
        let sem = Arc::clone(&sem);
        let done = Arc::clone(&done);
        let cancel = Arc::clone(&cancel);
        let yt = yt_dlp.to_path_buf();
        let ff = ffmpeg_path.clone();
        let o = opts.clone();
        let tx = opts.progress.clone();
        let n = total;

        set.spawn(async move {
            let permit = match cancellable(sem.acquire(), &cancel).await {
                Some(Ok(permit)) => permit,
                Some(Err(_)) => {
                    return Err(FailedTrack {
                        failure: classify_failure(
                            "semaphore cerrado",
                            "track",
                            0,
                            n,
                            Some(track.id.clone()),
                            Some(track.title.clone()),
                        ),
                        cancelled: true,
                    })
                }
                None => {
                    cleanup_partial(&o.quality.primary_dir(&o.out_dir), &track.file_stem());
                    return Err(FailedTrack {
                        failure: classify_failure(
                            "cancelada",
                            "track",
                            0,
                            n,
                            Some(track.id.clone()),
                            Some(track.title.clone()),
                        ),
                        cancelled: true,
                    });
                }
            };
            let _permit = permit;
            if cancel.load(Ordering::Relaxed) {
                cleanup_partial(&o.quality.primary_dir(&o.out_dir), &track.file_stem());
                return Err(FailedTrack {
                    failure: classify_failure(
                        "cancelada",
                        "track",
                        0,
                        n,
                        Some(track.id.clone()),
                        Some(track.title.clone()),
                    ),
                    cancelled: true,
                });
            }
            let i = done.fetch_add(1, Ordering::SeqCst) + 1;
            emit(
                &tx,
                ProgressEvent {
                    index: i,
                    total: n,
                    id: track.id.clone(),
                    title: track.title.clone(),
                    status: "downloading".into(),
                    message: None,
                },
            );
            let result = download_one(&yt, &ff, &track, &o, i, n, &tx, &cancel).await;
            match &result {
                Ok(Outcome::Downloaded) => {
                    eprintln!("[{}/{}] OK   {}", i, n, track.title);
                    emit(
                        &tx,
                        ProgressEvent {
                            index: i,
                            total: n,
                            id: track.id.clone(),
                            title: track.title.clone(),
                            status: "ok".into(),
                            message: None,
                        },
                    );
                }
                Ok(Outcome::Skipped) => {
                    eprintln!("[{}/{}] SKIP {}", i, n, track.title);
                    emit(
                        &tx,
                        ProgressEvent {
                            index: i,
                            total: n,
                            id: track.id.clone(),
                            title: track.title.clone(),
                            status: "skipped".into(),
                            message: None,
                        },
                    );
                }
                Ok(Outcome::DryRun) => eprintln!("[{}/{}] PLAN {}", i, n, track.title),
                Err(failed) => {
                    cleanup_partial(&o.quality.primary_dir(&o.out_dir), &track.file_stem());
                    eprintln!("[{}/{}] FAIL {}", i, n, failed.failure.reason);
                    emit(
                        &tx,
                        ProgressEvent {
                            index: i,
                            total: n,
                            id: track.id.clone(),
                            title: track.title.clone(),
                            status: if failed.cancelled {
                                "cancelled".into()
                            } else {
                                "failed".into()
                            },
                            message: Some(failed.failure.reason.clone()),
                        },
                    );
                }
            }
            result
        });
    }

    let mut summary = Summary::default();
    while let Some(joined) = set.join_next().await {
        match joined {
            Ok(Ok(Outcome::Downloaded)) => {
                summary.downloaded += 1;
                if opts.quality.needs_optimized_copy() {
                    summary.optimized += 1;
                }
            }
            Ok(Ok(Outcome::Skipped)) => summary.skipped += 1,
            Ok(Ok(Outcome::DryRun)) => {}
            Ok(Err(failed)) => {
                summary.cancelled |= failed.cancelled;
                if !failed.cancelled {
                    summary.failed.push(failed.failure);
                }
            }
            Err(e) => summary.failed.push(classify_failure(
                &e.to_string(),
                "track",
                0,
                total,
                None,
                None,
            )),
        }
    }
    if cancel.load(Ordering::Relaxed) {
        summary.cancelled = true;
    }
    Ok(summary)
}

enum Outcome {
    Downloaded,
    Skipped,
    DryRun,
}

#[allow(clippy::too_many_arguments)]
async fn download_one(
    yt_dlp: &Path,
    ffmpeg: &Path,
    track: &Track,
    opts: &DownloadOptions,
    i: usize,
    n: usize,
    tx: &Option<UnboundedSender<ProgressEvent>>,
    cancel: &Arc<AtomicBool>,
) -> std::result::Result<Outcome, FailedTrack> {
    let stopped = || cancel.load(Ordering::Relaxed);
    let fail = |raw: &str| FailedTrack {
        failure: classify_failure(
            raw,
            "track",
            i,
            n,
            Some(track.id.clone()),
            Some(track.title.clone()),
        ),
        cancelled: stopped(),
    };
    let stem = track.file_stem();
    let ext = if matches!(opts.quality, QualityProfile::Wav) {
        "wav"
    } else {
        "mp3"
    };
    let primary_dir = opts.quality.primary_dir(&opts.out_dir);
    let mp3 = primary_dir.join(format!("{}.{}", stem, ext));

    let optimized = opts.out_dir.join("optimized").join(format!("{}.mp3", stem));
    let optimized_ready = optimized.exists() && !opts.overwrite;
    let max_ready = mp3.exists() && !opts.overwrite;

    if stopped() {
        return Err(fail("cancelada"));
    }
    if max_ready && (!opts.quality.needs_optimized_copy() || optimized_ready) && !opts.dry_run {
        return Ok(Outcome::Skipped);
    }

    let mut args: Vec<String> = Vec::new();
    args.push("--no-warnings".into());
    args.push("--user-agent".into());
    args.push(pacing().user_agent().to_string());
    args.push("--no-playlist".into());
    args.push("--socket-timeout".into());
    args.push("30".into());
    if opts.verbose {
        args.push("--verbose".into());
    }
    if let Some(dir) = ffmpeg.parent().filter(|p| !p.as_os_str().is_empty()) {
        args.push("--ffmpeg-location".into());
        args.push(dir.to_string_lossy().into_owned());
    }
    // V5: ni cookies ni cookies-from-browser por la vía API/HTTP; el único
    // uso permitido es CLI local explícito (ExtractOptions), nunca aquí.

    args.push("-f".into());
    args.push("bestaudio/best".into());
    args.push("-x".into());
    args.push("--audio-format".into());
    args.push(ext.to_string());
    args.push("--audio-quality".into());
    args.push(opts.quality.ytdlp_quality().to_string());
    args.push("--add-metadata".into());
    if opts.embed_thumbnail {
        args.push("--embed-thumbnail".into());
    }
    if opts.overwrite {
        args.push("--force-overwrites".into());
    }

    let template = format!("{}.%(ext)s", primary_dir.join(&stem).display());
    args.push("-o".into());
    args.push(template);
    args.push(track.url.clone());

    if opts.dry_run {
        let printable = std::iter::once(yt_dlp.to_string_lossy().into_owned())
            .chain(args.iter().cloned())
            .collect::<Vec<_>>()
            .join(" ");
        eprintln!("[{}/{}] $ {}", i, n, printable);
        return Ok(Outcome::DryRun);
    }

    if !max_ready {
        let mut last_error = String::from("error desconocido");
        let mut ok = false;

        for attempt in 0..=opts.max_retries {
            if stopped() {
                cleanup_partial(&primary_dir, &stem);
                return Err(fail("cancelada"));
            }
            tokio::select! {
                _ = pacing().wait() => {}
                _ = wait_cancelled(cancel) => {
                    cleanup_partial(&primary_dir, &stem);
                    return Err(fail("cancelada"));
                }
            }
            if stopped() {
                cleanup_partial(&primary_dir, &stem);
                return Err(fail("cancelada"));
            }

            // `kill_on_drop` garantiza que un select ganado por cancelación
            // mate el proceso yt-dlp en el mismo punto de control.
            let mut cmd = Command::new(yt_dlp);
            cmd.args(&args).kill_on_drop(true);
            let output = tokio::select! {
                out = cmd.output() => out.map_err(|e| fail(&format!("No se pudo ejecutar yt-dlp: {e}")))?,
                _ = wait_cancelled(cancel) => {
                    cleanup_partial(&primary_dir, &stem);
                    return Err(fail("cancelada"));
                }
            };
            if stopped() {
                cleanup_partial(&primary_dir, &stem);
                return Err(fail("cancelada"));
            }

            if output.status.success() {
                ok = true;
                break;
            }

            let err = String::from_utf8_lossy(&output.stderr);
            last_error = err
                .trim()
                .lines()
                .rev()
                .take(6)
                .collect::<Vec<_>>()
                .join(" | ");

            if attempt < opts.max_retries {
                let wait = pacing().backoff(attempt);
                emit(
                    tx,
                    ProgressEvent {
                        index: i,
                        total: n,
                        id: track.id.clone(),
                        title: track.title.clone(),
                        status: "retrying".into(),
                        message: Some(format!(
                            "Intento {} fallido; reintentando en {} ms",
                            attempt + 1,
                            wait.as_millis()
                        )),
                    },
                );
                tokio::select! {
                    _ = tokio::time::sleep(wait) => {}
                    _ = wait_cancelled(cancel) => {
                        cleanup_partial(&primary_dir, &stem);
                        return Err(fail("cancelada"));
                    }
                }
            }
        }

        if !ok {
            return Err(fail(&last_error));
        }

        // yt-dlp escribe con la extensión real; verifica / renombra si hace falta.
        if !mp3.exists() {
            let found = std::fs::read_dir(&primary_dir).ok().and_then(|rd| {
                rd.filter_map(Result::ok)
                    .find(|e| {
                        let name = e.file_name().to_string_lossy().into_owned();
                        name.starts_with(&stem) && name.ends_with(&format!(".{}", ext))
                    })
                    .map(|e| e.path())
            });
            if let Some(p) = found {
                let _ = std::fs::rename(&p, &mp3);
            } else {
                cleanup_partial(&primary_dir, &stem);
                return Err(fail("no produjo MP3"));
            }
        }
    }

    if opts.quality.needs_optimized_copy() && !optimized_ready {
        if stopped() {
            cleanup_partial(&primary_dir, &stem);
            return Err(fail("cancelada"));
        }
        let mut cmd = Command::new(ffmpeg);
        cmd.args([
            "-nostdin",
            "-hide_banner",
            "-loglevel",
            "error",
            "-y",
            "-i",
            &mp3.to_string_lossy(),
            "-map",
            "0",
            "-c:v",
            "copy",
            "-c:a",
            "libmp3lame",
            "-b:a",
            QualityProfile::OPTIMIZED_BITRATE,
            "-id3v2_version",
            "3",
            &optimized.to_string_lossy(),
        ])
        .kill_on_drop(true);
        let out = tokio::select! {
            out = cmd.output() => out.map_err(|e| fail(&format!("No se pudo ejecutar ffmpeg: {e}")))?,
            _ = wait_cancelled(cancel) => {
                cleanup_partial(&primary_dir, &stem);
                return Err(fail("cancelada"));
            }
        };
        if !out.status.success() {
            return Err(fail("ffmpeg fallo"));
        }
    }

    Ok(Outcome::Downloaded)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quality_profiles_parse() {
        assert_eq!(QualityProfile::parse("max"), QualityProfile::Max);
        assert_eq!(QualityProfile::parse("BEST"), QualityProfile::Max);
        assert_eq!(
            QualityProfile::parse("optimized"),
            QualityProfile::Optimized
        );
        assert_eq!(QualityProfile::parse("both"), QualityProfile::Both);
        assert_eq!(QualityProfile::parse("wav"), QualityProfile::Wav);
        assert_eq!(QualityProfile::Wav.label(), "wav");
        assert_eq!(
            QualityProfile::parse("320K"),
            QualityProfile::Custom("320K".into())
        );
    }

    #[test]
    fn quality_uses_max_source_for_both() {
        assert_eq!(QualityProfile::Both.ytdlp_quality(), "0");
        assert_eq!(QualityProfile::Optimized.ytdlp_quality(), "192K");
        assert!(QualityProfile::Both.needs_optimized_copy());
        assert!(!QualityProfile::Max.needs_optimized_copy());
    }

    #[test]
    fn failures_are_typed_and_human() {
        let f = classify_failure(
            "ERROR 429 Too Many Requests https://secret/token/xy",
            "track",
            3,
            20,
            Some("t3".into()),
            None,
        );
        assert_eq!(f.code, "SOURCE_BLOCKED");
        assert_eq!(f.scope, "track");
        assert_eq!(f.index, 3);
        assert!(f.recoverable);
        assert!(!f.reason.contains("http"));
        assert!(!f.retry_hint.contains('/'));
        let c = classify_failure("cancelada", "track", 1, 2, None, None);
        assert_eq!(c.code, "CANCELLED");
        assert!(!c.recoverable);
    }

    #[test]
    fn resume_only_returns_missing_tracks() {
        let playlist = Playlist {
            source_url: "https://example.invalid/l".into(),
            kind: crate::model::SourceKind::Playlist,
            id: None,
            title: None,
            channel: None,
            tracks: (1..=3)
                .map(|i| Track {
                    index: i,
                    id: format!("t{i}"),
                    title: format!("T{i}"),
                    url: format!("https://example.invalid/{i}"),
                    channel: None,
                    duration_secs: None,
                    thumbnail: None,
                    published_at: None,
                })
                .collect(),
        };
        let done: HashSet<String> = ["t1".to_string(), "t3".to_string()].into_iter().collect();
        let pending = pending_tracks(&playlist, &done);
        assert_eq!(pending.len(), 1);
        assert_eq!(pending[0].id, "t2");
    }

    #[test]
    fn cleanup_only_removes_part_files() {
        let dir = std::env::temp_dir().join(format!("juicy-part-{}", uuid::Uuid::new_v4()));
        std::fs::create_dir_all(&dir).unwrap();
        std::fs::write(dir.join("a.mp3"), b"ok").unwrap();
        std::fs::write(dir.join("a.part"), b"half").unwrap();
        cleanup_partial(&dir, "a");
        assert!(dir.join("a.mp3").is_file());
        assert!(!dir.join("a.part").exists());
        std::fs::remove_dir_all(dir).ok();
    }
}
