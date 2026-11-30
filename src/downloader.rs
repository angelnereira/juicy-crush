use anyhow::{bail, Context, Result};
use sanitize_filename::sanitize;
use serde::{Deserialize, Serialize};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Arc;
use tokio::process::Command;
use tokio::sync::mpsc::UnboundedSender;
use tokio::sync::Semaphore;
use tokio::task::JoinSet;

use crate::model::{Playlist, Track};
use crate::pacing::Pacing;
use std::sync::OnceLock;

static PACING: OnceLock<Pacing> = OnceLock::new();

/// Ritmo compartido (pausas, jitter, backoff y User-Agent rotativo).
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
    Custom(String),
}

impl QualityProfile {
    pub fn parse(raw: &str) -> Self {
        let trimmed = raw.trim();
        match trimmed.to_ascii_lowercase().as_str() {
            "max" | "best" | "0" => QualityProfile::Max,
            "optimized" | "opt" => QualityProfile::Optimized,
            "both" => QualityProfile::Both,
            _ => QualityProfile::Custom(trimmed.to_string()),
        }
    }

    /// Valor que recibe `--audio-quality` de yt-dlp.
    fn ytdlp_quality(&self) -> &str {
        match self {
            QualityProfile::Max | QualityProfile::Both => "0",
            QualityProfile::Optimized => "192K",
            QualityProfile::Custom(q) => q,
        }
    }

    /// Los archivos optimizados se derivan del maximo con este bitrate.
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

#[derive(Debug, Clone)]
pub struct DownloadOptions {
    pub out_dir: PathBuf,
    pub jobs: usize,
    pub quality: QualityProfile,
    /// Reintentos adicionales por pista ante fallo de red.
    pub max_retries: u32,
    /// Canal de eventos de progreso (opcional).
    pub progress: Option<UnboundedSender<ProgressEvent>>,
    pub overwrite: bool,
    pub dry_run: bool,
    /// Crea una subcarpeta con el titulo de la playlist dentro de out_dir.
    pub playlist_subdir: bool,
    pub embed_thumbnail: bool,
    pub cookies: Option<PathBuf>,
    pub cookies_from_browser: Option<String>,
    pub verbose: bool,
}

#[derive(Debug, Default, Serialize)]
pub struct Summary {
    pub downloaded: usize,
    pub optimized: usize,
    pub skipped: usize,
    pub failed: Vec<(String, String)>,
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

    let sem = Arc::new(Semaphore::new(opts.jobs.max(1)));
    let done = Arc::new(AtomicUsize::new(0));
    let ffmpeg_path = ffmpeg.to_path_buf();

    let mut set = JoinSet::new();
    for track in playlist.tracks.iter().cloned() {
        let sem = Arc::clone(&sem);
        let done = Arc::clone(&done);
        let yt = yt_dlp.to_path_buf();
        let ff = ffmpeg_path.clone();
        let o = opts.clone();
        let tx = opts.progress.clone();
        let n = total;

        set.spawn(async move {
            let _permit = sem.acquire().await.context("semaphore cerrado")?;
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
            let result = download_one(&yt, &ff, &track, &o, i, n, &tx).await;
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
                Err(e) => {
                    eprintln!("[{}/{}] FAIL {} -> {}", i, n, track.title, e);
                    emit(
                        &tx,
                        ProgressEvent {
                            index: i,
                            total: n,
                            id: track.id.clone(),
                            title: track.title.clone(),
                            status: "failed".into(),
                            message: Some(e.to_string()),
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
            Ok(Err(e)) => summary.failed.push(("".into(), e.to_string())),
            Err(e) => summary.failed.push(("join".into(), e.to_string())),
        }
    }

    Ok(summary)
}

enum Outcome {
    Downloaded,
    Skipped,
    DryRun,
}

async fn download_one(
    yt_dlp: &Path,
    ffmpeg: &Path,
    track: &Track,
    opts: &DownloadOptions,
    i: usize,
    n: usize,
    tx: &Option<UnboundedSender<ProgressEvent>>,
) -> Result<Outcome> {
    let stem = track.file_stem();
    let primary_dir = opts.quality.primary_dir(&opts.out_dir);
    let mp3 = primary_dir.join(format!("{}.mp3", stem));
    let partial = primary_dir.join(format!("{}.part", stem));

    let optimized = opts.out_dir.join("optimized").join(format!("{}.mp3", stem));
    let optimized_ready = optimized.exists() && !opts.overwrite;
    let max_ready = mp3.exists() && !opts.overwrite;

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
    if let Some(c) = &opts.cookies {
        args.push("--cookies".into());
        args.push(c.to_string_lossy().into_owned());
    }
    if let Some(b) = &opts.cookies_from_browser {
        args.push("--cookies-from-browser".into());
        args.push(b.clone());
    }

    args.push("-f".into());
    args.push("bestaudio/best".into());
    args.push("-x".into());
    args.push("--audio-format".into());
    args.push("mp3".into());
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
        if opts.quality.needs_optimized_copy() {
            eprintln!(
                "[{}/{}] $ ffmpeg -i {} -b:a {} {}",
                i,
                n,
                mp3.display(),
                QualityProfile::OPTIMIZED_BITRATE,
                optimized.display()
            );
        }
        return Ok(Outcome::DryRun);
    }

    if !max_ready {
        let mut last_error = String::from("error desconocido");
        let mut ok = false;

        for attempt in 0..=opts.max_retries {
            pacing().wait().await;
            let output = Command::new(yt_dlp)
                .args(&args)
                .output()
                .await
                .with_context(|| format!("No se pudo ejecutar yt-dlp para {}", track.url))?;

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
                let wait = pacing().backoff(attempt).as_millis();
                emit(
                    tx,
                    ProgressEvent {
                        index: i,
                        total: n,
                        id: track.id.clone(),
                        title: track.title.clone(),
                        status: "retrying".into(),
                        message: Some(format!(
                            "intento {} fallido, reintentando en {}ms",
                            attempt + 1,
                            wait
                        )),
                    },
                );
                tokio::time::sleep(pacing().backoff(attempt)).await;
            }
        }

        if !ok {
            bail!("{}", last_error);
        }

        // yt-dlp escribe con la extension real; verifica / renombra si hace falta.
        if !mp3.exists() {
            let found = std::fs::read_dir(&primary_dir).ok().and_then(|rd| {
                rd.filter_map(Result::ok)
                    .find(|e| {
                        let name = e.file_name().to_string_lossy().into_owned();
                        name.starts_with(&stem) && name.ends_with(".mp3")
                    })
                    .map(|e| e.path())
            });
            if let Some(p) = found {
                let _ = std::fs::rename(&p, &mp3);
            } else if partial.exists() {
                bail!("yt-dlp termino pero no produjo MP3 (quedo .part)");
            } else {
                bail!("yt-dlp termino pero no produjo {}", mp3.display());
            }
        }
    }

    if opts.quality.needs_optimized_copy() && !optimized_ready {
        let out = Command::new(ffmpeg)
            .args([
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
            .output()
            .await
            .with_context(|| "No se pudo ejecutar ffmpeg")?;
        if !out.status.success() {
            bail!(
                "ffmpeg fallo: {}",
                String::from_utf8_lossy(&out.stderr)
                    .trim()
                    .lines()
                    .last()
                    .unwrap_or("")
            );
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
}
