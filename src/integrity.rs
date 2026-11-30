//! Verificación de integridad: calcula SHA-256 de los MP3 a partir del manifiesto.

use anyhow::{bail, Context, Result};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::path::Path;

#[derive(Debug, Deserialize)]
struct Manifest {
    tracks: Vec<crate::model::Track>,
}

#[derive(Debug, Serialize)]
pub struct FileHash {
    pub index: usize,
    pub title: String,
    pub path: String,
    pub size: u64,
    pub sha256: String,
}

#[derive(Debug, Serialize)]
pub struct IntegrityReport {
    pub dir: String,
    pub verified: usize,
    pub missing: usize,
    pub files: Vec<FileHash>,
}

pub fn verify(manifest_path: &Path, dir: &Path) -> Result<IntegrityReport> {
    let text = std::fs::read_to_string(manifest_path)
        .with_context(|| format!("No se pudo leer {}", manifest_path.display()))?;
    let manifest: Manifest = serde_json::from_str(&text)
        .with_context(|| format!("Manifiesto invalido: {}", manifest_path.display()))?;

    let mut files = Vec::new();
    let mut missing = 0usize;

    for track in &manifest.tracks {
        let stem = track.file_stem();
        let name = format!("{}.mp3", stem);
        let candidates = [
            dir.join("max").join(&name),
            dir.join("optimized").join(&name),
            dir.join(&name),
        ];
        let Some(found) = candidates.iter().find(|p| p.is_file()) else {
            missing += 1;
            continue;
        };
        let bytes =
            std::fs::read(found).with_context(|| format!("No se pudo leer {}", found.display()))?;
        let mut hasher = Sha256::new();
        hasher.update(&bytes);
        files.push(FileHash {
            index: track.index,
            title: track.title.clone(),
            path: found.to_string_lossy().into_owned(),
            size: bytes.len() as u64,
            sha256: format!("{:x}", hasher.finalize()),
        });
    }

    if files.is_empty() && missing > 0 {
        bail!(
            "No se encontro ningun MP3 para verificar en {}",
            dir.display()
        );
    }

    let report = IntegrityReport {
        dir: dir.to_string_lossy().into_owned(),
        verified: files.len(),
        missing,
        files,
    };

    let out = dir.join("integrity.json");
    let file = std::fs::File::create(&out)
        .with_context(|| format!("No se pudo crear {}", out.display()))?;
    serde_json::to_writer_pretty(file, &report)?;

    Ok(report)
}
