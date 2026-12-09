//! Music Lake: una sola carpeta común para todas las canciones.
//!
//! Contrato:
//! - El nombre de cada archivo es su SHA-256 de contenido (`<hash>.<ext>`), de
//!   modo que hay **una única copia física** por contenido y las playlists sólo
//!   guardan referencias por Track ID.
//! - `place` es idempotente: si el hash ya está en el lago devuelve la entrada
//!   existente sin copiar un solo byte; si no, copia con SHA-256 verificado
//!   (`export::copy_verified`) mediante un temporal y un rename atómico.
//! - ADR-00Y: aquí nunca se descarga audio de YouTube. Sólo entran archivos
//!   del usuario autorizados por el grant de importación (`user_file`).
//! - `path_rel` es siempre relativo a la raíz de la biblioteca; ningún mensaje
//!   ni DTO expone rutas absolutas, IPs ni tokens.
//! - El índice de referencias vive fuera del lago, en `.juicy-crush/`, para que
//!   la carpeta común contenga exclusivamente canciones canónicas.

use anyhow::{bail, Context, Result};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};

use crate::acquisition;
use crate::export;
use crate::store;

/// Carpeta común, relativa a la raíz de la biblioteca.
pub const LAKE_DIR: &str = "MusicLake";
/// Índice de referencias por Track ID, relativo a la raíz de la biblioteca.
pub const LAKE_INDEX_FILE: &str = ".juicy-crush/lake-references.json";
pub const LAKE_INDEX_VERSION: u8 = 1;
const DEFAULT_EXT: &str = "mp3";

/// Una copia canónica dentro del lago. `path_rel` es portable.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct LakeEntry {
    pub sha256: String,
    /// `MusicLake/<sha256>.<ext>`; relativa a la raíz de la biblioteca.
    pub path_rel: String,
    pub size: u64,
    /// Origen del contenido: siempre `user_file` (ADR-00Y).
    pub kind: String,
}

/// Referencia de una playlist a una entrada del lago, por Track ID.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct LakeReference {
    pub track_id: String,
    pub sha256: String,
    pub path_rel: String,
    pub referenced_at: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct LakeIndex {
    #[serde(default)]
    pub version: u8,
    #[serde(default)]
    pub references: HashMap<String, LakeReference>,
}

/// Normaliza el hash: 64 hexadecimales en minúsculas, sin espacios ni rutas.
fn clean_hash(sha256: &str) -> Result<String> {
    let hash = sha256.trim().to_ascii_lowercase();
    if hash.len() != 64 || !hash.bytes().all(|b| b.is_ascii_hexdigit()) {
        bail!("Hash de contenido no válido");
    }
    Ok(hash)
}

/// Extensión saneada: sólo ASCII alfanumérico, en minúsculas y acotada.
fn clean_ext(ext: &str) -> Result<String> {
    let ext = ext.trim().trim_start_matches('.').to_ascii_lowercase();
    if ext.is_empty() || ext.len() > 8 || !ext.bytes().all(|b| b.is_ascii_alphanumeric()) {
        bail!("Extensión de archivo no válida");
    }
    Ok(ext)
}

fn source_ext(source: &Path) -> String {
    source
        .extension()
        .and_then(|e| e.to_str())
        .and_then(|e| clean_ext(e).ok())
        .unwrap_or_else(|| DEFAULT_EXT.to_string())
}

/// Reconoce únicamente nombres canónicos `<64 hex>.<ext>`.
fn parse_canonical_name(name: &str) -> Option<(String, String)> {
    let (hash, raw_ext) = name.rsplit_once('.')?;
    if hash.len() != 64
        || !hash.bytes().all(|b| b.is_ascii_hexdigit())
        || hash.bytes().any(|b| b.is_ascii_uppercase())
    {
        return None;
    }
    let ext = clean_ext(raw_ext).ok()?;
    if ext != raw_ext {
        return None;
    }
    Some((hash.to_string(), ext))
}

#[derive(Debug, Clone)]
pub struct MusicLake {
    library_root: PathBuf,
    root: PathBuf,
}

impl MusicLake {
    /// `library_root` es la raíz canonicalizada de la biblioteca (G4).
    pub fn new(library_root: impl AsRef<Path>) -> Self {
        let library_root = library_root.as_ref().to_path_buf();
        let root = library_root.join(LAKE_DIR);
        Self { library_root, root }
    }

    /// Ruta absoluta de la carpeta común (sólo uso interno del servidor).
    pub fn root(&self) -> &Path {
        &self.root
    }

    /// Ruta única por contenido, saneada y confinada a la carpeta común.
    pub fn canonical_path(&self, sha256: &str, ext: &str) -> Result<PathBuf> {
        let hash = clean_hash(sha256)?;
        let ext = clean_ext(ext)?;
        let candidate = self.root.join(format!("{hash}.{ext}"));
        if candidate.parent() != Some(self.root.as_path()) || !candidate.starts_with(&self.root) {
            bail!("La ruta canónica se sale de la carpeta común");
        }
        Ok(candidate)
    }

    fn entry(&self, sha256: &str, ext: &str, size: u64) -> LakeEntry {
        let absolute = self.root.join(format!("{sha256}.{ext}"));
        LakeEntry {
            sha256: sha256.to_string(),
            path_rel: export::portable_relative(&absolute, &self.library_root),
            size,
            kind: acquisition::ORIGIN_USER_FILE.to_string(),
        }
    }

    /// Crea el lago y comprueba que ni él ni sus archivos escapan por symlink.
    fn confine(&self) -> Result<()> {
        fs::create_dir_all(&self.root).context("No se pudo crear la carpeta común")?;
        let canon_root = fs::canonicalize(&self.root).context("Carpeta común no disponible")?;
        let canon_library =
            fs::canonicalize(&self.library_root).context("Biblioteca no disponible")?;
        if !canon_root.starts_with(&canon_library) {
            bail!("La carpeta común está fuera de la biblioteca");
        }
        Ok(())
    }

    fn confined_file(&self, path: &Path) -> Result<bool> {
        let canon = fs::canonicalize(path).context("Archivo no disponible")?;
        let canon_root = fs::canonicalize(&self.root).context("Carpeta común no disponible")?;
        Ok(canon.starts_with(&canon_root))
    }

    /// Aloja un archivo autorizado del usuario. Idempotente por SHA-256.
    pub fn place(&self, source: &Path) -> Result<LakeEntry> {
        if !source.is_file() {
            bail!("El archivo de origen no está disponible");
        }
        let sha256 = export::sha256_file(source).context("No se pudo leer el archivo")?;
        let ext = source_ext(source);
        let destination = self.canonical_path(&sha256, &ext)?;
        self.confine()?;

        // Si el contenido ya vive en el lago, no se copia nada.
        if destination.is_file() {
            if !self.confined_file(&destination)? {
                bail!("La copia canónica está fuera de la carpeta común");
            }
            let actual = export::sha256_file(&destination)?;
            if actual != sha256 {
                bail!("La copia canónica no coincide con su contenido");
            }
            return Ok(self.entry(&sha256, &ext, fs::metadata(&destination)?.len()));
        }

        // Temporal + rename atómico: nunca deja una copia a medias con nombre
        // canónico, y dos importaciones simultáneas del mismo contenido convergen.
        let tmp = self
            .root
            .join(format!(".{sha256}.{}.tmp", uuid::Uuid::new_v4()));
        let copy = export::copy_verified(source, &tmp).and_then(|verified| {
            if verified != sha256 {
                bail!("La copia no coincide con el archivo original");
            }
            if destination.is_file() {
                fs::remove_file(&tmp)?;
            } else {
                fs::rename(&tmp, &destination)?;
            }
            Ok(())
        });
        if copy.is_err() {
            let _ = fs::remove_file(&tmp);
        }
        copy.context("No se pudo guardar la canción en la carpeta común")?;

        Ok(self.entry(&sha256, &ext, fs::metadata(&destination)?.len()))
    }

    fn index_path(&self) -> PathBuf {
        self.library_root.join(LAKE_INDEX_FILE)
    }

    fn read_index(&self) -> LakeIndex {
        fs::read_to_string(self.index_path())
            .ok()
            .and_then(|text| serde_json::from_str::<LakeIndex>(&text).ok())
            .unwrap_or_default()
    }

    /// Escritura atómica, igual que el índice de vínculos existente.
    fn write_index(&self, index: &LakeIndex) -> Result<()> {
        let path = self.index_path();
        if let Some(parent) = path.parent() {
            fs::create_dir_all(parent).context("No se pudo crear el índice del lago")?;
        }
        let tmp = path.with_extension("json.tmp");
        fs::write(&tmp, serde_json::to_string_pretty(index)?)
            .context("No se pudo guardar el índice del lago")?;
        fs::rename(&tmp, &path).context("No se pudo finalizar el índice del lago")?;
        Ok(())
    }

    /// Registra que `track_id` invoca esta entrada, sin copiar audio.
    pub fn add_reference(&self, track_id: &str, entry: &LakeEntry) -> Result<()> {
        let track_id = track_id.trim();
        if track_id.is_empty() {
            bail!("Identificador de pista vacío");
        }
        let name = entry.path_rel.rsplit('/').next().unwrap_or_default();
        let (hash, ext) =
            parse_canonical_name(name).ok_or_else(|| anyhow::anyhow!("Entrada no canónica"))?;
        if hash != entry.sha256 || !self.canonical_path(&entry.sha256, &ext)?.is_file() {
            bail!("La entrada no pertenece a esta carpeta común");
        }
        let mut index = self.read_index();
        index.version = LAKE_INDEX_VERSION;
        index.references.insert(
            track_id.to_string(),
            LakeReference {
                track_id: track_id.to_string(),
                sha256: entry.sha256.clone(),
                path_rel: entry.path_rel.clone(),
                referenced_at: store::now(),
            },
        );
        self.write_index(&index)
    }

    /// Resuelve un Track ID a su referencia del lago (nunca a una carpeta).
    pub fn reference(&self, track_id: &str) -> Option<LakeReference> {
        self.read_index().references.get(track_id.trim()).cloned()
    }

    /// Todas las referencias por Track ID.
    pub fn references(&self) -> HashMap<String, LakeReference> {
        self.read_index().references
    }

    /// Copias físicas únicas del lago, ordenadas por hash. Los sidecars y
    /// temporales no cuentan: sólo los nombres canónicos.
    pub fn entries(&self) -> Result<Vec<LakeEntry>> {
        let Ok(read) = fs::read_dir(&self.root) else {
            return Ok(Vec::new());
        };
        let mut out = Vec::new();
        for item in read.flatten() {
            let name = item.file_name().to_string_lossy().into_owned();
            let Some((hash, ext)) = parse_canonical_name(&name) else {
                continue;
            };
            if !item.path().is_file() || !self.confined_file(&item.path()).unwrap_or(false) {
                continue;
            }
            out.push(self.entry(&hash, &ext, item.metadata().map(|m| m.len()).unwrap_or(0)));
        }
        out.sort_by(|a, b| a.sha256.cmp(&b.sha256));
        Ok(out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tmp() -> PathBuf {
        let dir = std::env::temp_dir().join(format!("juicy-lake-{}", uuid::Uuid::new_v4()));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    fn hash_of(bytes: &[u8]) -> String {
        use sha2::{Digest, Sha256};
        format!("{:x}", Sha256::digest(bytes))
    }

    #[test]
    fn canonical_path_is_sanitized_and_confined() {
        let dir = tmp();
        let lake = MusicLake::new(&dir);
        let hash = "a".repeat(64);
        assert_eq!(
            lake.canonical_path(&hash, "MP3").unwrap(),
            dir.join(LAKE_DIR).join(format!("{hash}.mp3"))
        );
        assert_eq!(
            lake.canonical_path(&"A".repeat(64), ".Mp3 ").unwrap(),
            dir.join(LAKE_DIR).join(format!("{hash}.mp3"))
        );
        assert!(lake.canonical_path("cafe", "mp3").is_err());
        assert!(lake.canonical_path(&hash, "../escape").is_err());
        assert!(lake.canonical_path(&hash, "").is_err());
        fs::remove_dir_all(dir).ok();
    }

    #[test]
    fn place_is_idempotent_and_references_track_ids() {
        let dir = tmp();
        let lake = MusicLake::new(&dir);
        let bytes = b"contenido de una sola cancion";
        let first = dir.join("origen.mp3");
        let second = dir.join("otra-carpeta.mp3");
        fs::write(&first, bytes).unwrap();
        fs::write(&second, bytes).unwrap();

        let a = lake.place(&first).unwrap();
        let b = lake.place(&second).unwrap();
        assert_eq!(a, b);
        assert_eq!(a.sha256, hash_of(bytes));
        assert_eq!(a.path_rel, format!("{LAKE_DIR}/{}.mp3", a.sha256));
        assert_eq!(a.size, bytes.len() as u64);
        assert_eq!(a.kind, acquisition::ORIGIN_USER_FILE);
        assert!(!PathBuf::from(&a.path_rel).is_absolute());

        // Una sola copia física y una sola entrada canónica.
        let physical = fs::read_dir(lake.root())
            .unwrap()
            .flatten()
            .filter(|e| e.path().is_file())
            .count();
        assert_eq!(physical, 1);
        assert_eq!(lake.entries().unwrap(), vec![a.clone()]);
        assert_eq!(
            export::sha256_file(&dir.join(&a.path_rel)).unwrap(),
            a.sha256
        );

        // Las playlists referencian por Track ID, no por carpeta.
        lake.add_reference("t1", &a).unwrap();
        lake.add_reference("t2", &b).unwrap();
        let refs = lake.references();
        assert_eq!(refs.len(), 2);
        assert_eq!(lake.reference("t1").unwrap().sha256, a.sha256);
        assert_eq!(lake.reference("t2").unwrap().path_rel, a.path_rel);
        assert!(lake.reference("desconocido").is_none());

        // El índice se conserva al reabrir y no contamina la carpeta común.
        let reopened = MusicLake::new(&dir);
        assert_eq!(reopened.references().len(), 2);
        assert_eq!(reopened.entries().unwrap(), vec![a.clone()]);
        assert_eq!(
            reopened.place(&first).unwrap(),
            a,
            "reimportar no debe copiar de nuevo"
        );
        fs::remove_dir_all(dir).ok();
    }

    #[test]
    fn entries_ignore_non_canonical_files() {
        let dir = tmp();
        let lake = MusicLake::new(&dir);
        let source = dir.join("cancion.mp3");
        fs::write(&source, b"audio").unwrap();
        let entry = lake.place(&source).unwrap();
        fs::write(lake.root().join("notas.txt"), b"sidecar").unwrap();
        fs::write(lake.root().join(".temporal.tmp"), b"tmp").unwrap();
        assert_eq!(lake.entries().unwrap(), vec![entry]);
        fs::remove_dir_all(dir).ok();
    }
}
