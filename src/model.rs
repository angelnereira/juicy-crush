use serde::{Deserialize, Serialize};

/// Tipo de fuente detectada a partir de la URL.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "lowercase")]
pub enum SourceKind {
    Playlist,
    Video,
    #[default]
    Unknown,
}

impl std::fmt::Display for SourceKind {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            SourceKind::Playlist => write!(f, "playlist"),
            SourceKind::Video => write!(f, "video"),
            SourceKind::Unknown => write!(f, "unknown"),
        }
    }
}

/// Un video/cancion dentro de una fuente.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Track {
    pub index: usize,
    pub id: String,
    pub title: String,
    pub url: String,
    pub channel: Option<String>,
    pub duration_secs: Option<u64>,
    pub thumbnail: Option<String>,
    /// Fecha original de publicación en YouTube (YYYY-MM-DD), inmutable.
    pub published_at: Option<String>,
}

impl Track {
    /// Nombre de archivo seguro, pensado para usar comme stem (`...%(ext)s`).
    pub fn file_stem(&self) -> String {
        let base = format!("{:02} - {}", self.index, self.title);
        let cleaned = sanitize_filename::sanitize(&base);
        let cleaned = cleaned.trim().replace("  ", " ");
        let mut stem = if cleaned.is_empty() {
            format!("{:02} - {}", self.index, self.id)
        } else {
            cleaned
        };
        // Evita nombres de archivo excesivamente largos (limites de 255 bytes).
        if stem.len() > 140 {
            stem.truncate(140);
            stem = stem.trim_end().to_string();
        }
        stem
    }
}

/// Resultado de extraer una fuente (playlist, album o video unico).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Playlist {
    pub source_url: String,
    pub kind: SourceKind,
    pub id: Option<String>,
    pub title: Option<String>,
    pub channel: Option<String>,
    pub tracks: Vec<Track>,
}
