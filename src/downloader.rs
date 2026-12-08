use anyhow::{bail, Result};
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use std::future::Future;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::Duration;
use tokio::sync::mpsc::UnboundedSender;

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
#[allow(dead_code)] // RETIRADO (ADR-00Y)
pub enum QualityProfile {
    Max,
    Optimized,
    Both,
    /// WAV PCM sin pérdida (fase local).
    Wav,
    Custom(String),
}

#[allow(dead_code)] // RETIRADO (ADR-00Y)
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

#[allow(dead_code)] // RETIRADO (ADR-00Y)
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
#[allow(dead_code)] // RETIRADO (ADR-00Y)
struct FailedTrack {
    failure: TrackFailure,
    cancelled: bool,
}

#[allow(dead_code)] // RETIRADO (ADR-00Y)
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

#[allow(dead_code)] // RETIRADO (ADR-00Y)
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
/// RETIRADO (ADR-00Y, decisión H-1 del 2026-12-07).
///
/// La descarga de audio desde YouTube no forma parte del producto. El servicio
/// de adquisición (`crate::acquisition`) sólo acepta fuentes con autorización
/// explícita; este adaptador queda como punto de fallo claro para clientes
/// antiguos que todavía llamen a la ruta. `yt-dlp` sigue usándose únicamente
/// para descubrimiento, playlists y métricas (`extractor.rs`, `metrics.rs`).
pub async fn download_all(
    _yt_dlp: &Path,
    _ffmpeg: &Path,
    _playlist: &Playlist,
    _opts: &DownloadOptions,
) -> Result<Summary> {
    bail!(
        "Descarga de audio retirada: use el servicio de adquisición con fuentes autorizadas (ADR-00Y)"
    );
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

    #[tokio::test]
    async fn download_all_esta_retirado_y_no_toca_binarios() {
        use crate::model::{Playlist, SourceKind};
        let playlist = Playlist {
            source_url: "https://example.invalid/playlist".into(),
            kind: SourceKind::Playlist,
            id: Some("p1".into()),
            title: Some("Prueba".into()),
            channel: None,
            tracks: Vec::new(),
        };
        let opts = DownloadOptions {
            out_dir: std::path::PathBuf::from("/tmp"),
            jobs: 1,
            quality: QualityProfile::Max,
            max_retries: 0,
            progress: None,
            overwrite: false,
            dry_run: true,
            playlist_subdir: false,
            embed_thumbnail: false,
            verbose: false,
            cancel: None,
        };
        let err = download_all(
            std::path::Path::new("/bin/false"),
            std::path::Path::new("/bin/false"),
            &playlist,
            &opts,
        )
        .await
        .expect_err("la descarga debe estar retirada");
        assert!(err.to_string().contains("retirada"));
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
