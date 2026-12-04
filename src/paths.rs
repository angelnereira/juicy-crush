//! Control G4: confinamiento de rutas y grants de un solo uso.
//!
//! `library_root` se resuelve por canonicalización al arrancar. Ninguna ruta
//! del cliente puede escapar de él, ni siquiera mediante symlinks. Las
//! importaciones locales usan un `grant_id` efímero emitido por el selector
//! del usuario; la ruta nunca viaja en el DTO de importación.

use anyhow::{bail, Result};
use std::collections::HashMap;
use std::path::{Component, Path, PathBuf};
use std::sync::{Arc, Mutex};
use std::time::Instant;

const GRANT_TTL_SECS: u64 = 120;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum PathError {
    OutsideLibrary,
    Invalid,
    NotFound,
    Expired,
}

impl PathError {
    pub fn message(&self) -> &'static str {
        match self {
            PathError::OutsideLibrary => "El archivo no está dentro de la biblioteca",
            PathError::Invalid => "La ruta indicada no es válida",
            PathError::NotFound => "No encontramos el archivo",
            PathError::Expired => "La autorización del archivo caducó",
        }
    }
}

#[derive(Debug, Clone)]
pub struct LibraryRoot(PathBuf);

impl LibraryRoot {
    /// Resuelve la raíz al arrancar: si no existe, falla en vez de crear una
    /// ruta ambigua que después pueda cambiar por un symlink.
    pub fn new(root: &Path) -> Result<Self> {
        let canon = std::fs::canonicalize(root)
            .map_err(|_| anyhow::anyhow!("La biblioteca no existe: {}", root.display()))?;
        Ok(Self(canon))
    }

    pub fn path(&self) -> &Path {
        &self.0
    }

    pub fn contains(&self, target: &Path) -> bool {
        target.starts_with(&self.0)
    }

    /// Resuelve una ruta relativa saneada. `allow_create` permite que el
    /// componente final no exista todavía, pero canonicaliza su padre.
    pub fn safe(&self, rel: &str, allow_create: bool) -> std::result::Result<PathBuf, PathError> {
        let candidate = PathBuf::from(rel);
        if candidate.as_os_str().is_empty()
            || candidate.is_absolute()
            || candidate.components().any(|c| {
                matches!(
                    c,
                    Component::ParentDir | Component::RootDir | Component::Prefix(_)
                )
            })
        {
            return Err(PathError::Invalid);
        }
        let target = self.0.join(&candidate);
        if let Ok(canon) = std::fs::canonicalize(&target) {
            if self.contains(&canon) {
                return Ok(if allow_create { target } else { canon });
            }
            return Err(PathError::OutsideLibrary);
        }
        if !allow_create {
            return Err(PathError::NotFound);
        }
        // El componente final (o varios) puede no existir aún: subimos hasta
        // el primer ancestro existente y verificamos que no escape del root.
        let mut ancestor = target.parent();
        while let Some(p) = ancestor {
            if let Ok(canon) = std::fs::canonicalize(p) {
                return if self.contains(&canon) {
                    Ok(target)
                } else {
                    Err(PathError::OutsideLibrary)
                };
            }
            ancestor = p.parent();
        }
        Err(PathError::NotFound)
    }

    /// Revalidación justo antes de escribir (cierra la ventana TOCTOU).
    pub fn revalidate(&self, target: &Path) -> std::result::Result<PathBuf, PathError> {
        let canon = std::fs::canonicalize(target).map_err(|_| PathError::NotFound)?;
        if self.contains(&canon) {
            Ok(canon)
        } else {
            Err(PathError::OutsideLibrary)
        }
    }
}

#[derive(Debug, Clone)]
struct Grant {
    path: PathBuf,
    expires_at: Instant,
}

/// Almacén en memoria de grants de un solo uso con TTL corto.
#[derive(Clone, Default)]
pub struct GrantStore {
    inner: Arc<Mutex<HashMap<String, Grant>>>,
}

impl GrantStore {
    /// Emite un grant para una ruta absoluta ya seleccionada por el usuario.
    /// La ruta debe estar dentro de `library_root` y tener extensión permitida.
    pub fn issue(
        &self,
        root: &LibraryRoot,
        absolute: &str,
        allowed_ext: &[&str],
    ) -> Result<(String, u64), PathError> {
        let path = PathBuf::from(absolute);
        if !path.is_absolute() {
            return Err(PathError::Invalid);
        }
        let canon = std::fs::canonicalize(&path).map_err(|_| PathError::NotFound)?;
        if !root.contains(&canon) {
            return Err(PathError::OutsideLibrary);
        }
        if let Some(ext) = canon.extension().and_then(|e| e.to_str()) {
            if !allowed_ext.iter().any(|a| a.eq_ignore_ascii_case(ext)) {
                return Err(PathError::Invalid);
            }
        } else {
            return Err(PathError::Invalid);
        }
        let id = uuid::Uuid::new_v4().to_string();
        let expires_at = Instant::now() + std::time::Duration::from_secs(GRANT_TTL_SECS);
        self.inner.lock().unwrap_or_else(|e| e.into_inner()).insert(
            id.clone(),
            Grant {
                path: canon,
                expires_at,
            },
        );
        Ok((id, GRANT_TTL_SECS))
    }

    /// Consume el grant: la segunda llamada con el mismo id siempre falla.
    pub fn consume(&self, id: &str) -> std::result::Result<PathBuf, PathError> {
        let grant = self
            .inner
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .remove(id)
            .ok_or(PathError::Invalid)?;
        if Instant::now() >= grant.expires_at {
            return Err(PathError::Expired);
        }
        Ok(grant.path)
    }
}

/// Valida una ruta escrita por el motor antes de cualquier copia.
pub fn ensure_writable(root: &LibraryRoot, target: &Path) -> Result<PathBuf> {
    if let Some(parent) = target.parent() {
        std::fs::create_dir_all(parent)?;
    }
    let parent = std::fs::canonicalize(target.parent().unwrap_or(root.path()))?;
    if !root.contains(&parent) {
        bail!("Ruta fuera de la biblioteca");
    }
    Ok(target.to_path_buf())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tmp() -> PathBuf {
        let dir = std::env::temp_dir().join(format!("juicy-paths-{}", uuid::Uuid::new_v4()));
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn rejects_traversal_and_absolute_paths() {
        let dir = tmp();
        let root = LibraryRoot::new(&dir).unwrap();
        assert_eq!(root.safe("../etc/passwd", false), Err(PathError::Invalid));
        assert_eq!(root.safe("/etc/passwd", false), Err(PathError::Invalid));
        assert_eq!(root.safe("a/./b.mp3", true), Ok(dir.join("a/b.mp3")));
        std::fs::remove_dir_all(dir).ok();
    }

    #[test]
    fn grant_is_single_use_and_extension_checked() {
        let dir = tmp();
        let file = dir.join("song.mp3");
        std::fs::write(&file, b"x").unwrap();
        let root = LibraryRoot::new(&dir).unwrap();
        let store = GrantStore::default();
        let (id, ttl) = store
            .issue(&root, file.to_str().unwrap(), &["mp3"])
            .unwrap();
        assert_eq!(ttl, GRANT_TTL_SECS);
        assert_eq!(store.consume(&id).unwrap(), file);
        assert_eq!(store.consume(&id), Err(PathError::Invalid));
        assert_eq!(
            store.issue(&root, "/etc/passwd", &["mp3"]),
            Err(PathError::OutsideLibrary)
        );
        assert!(store
            .issue(&root, file.to_str().unwrap(), &["flac"])
            .is_err());
        std::fs::remove_dir_all(dir).ok();
    }

    #[cfg(unix)]
    #[test]
    fn symlink_cannot_escape_library() {
        let dir = tmp();
        let outside = tmp();
        std::fs::write(outside.join("secret.mp3"), b"x").unwrap();
        let link = dir.join("link.mp3");
        std::os::unix::fs::symlink(outside.join("secret.mp3"), &link).unwrap();
        let root = LibraryRoot::new(&dir).unwrap();
        assert_eq!(root.safe("link.mp3", false), Err(PathError::OutsideLibrary));
        std::fs::remove_dir_all(dir).ok();
        std::fs::remove_dir_all(outside).ok();
    }
}
