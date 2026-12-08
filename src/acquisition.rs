//! Servicio de adquisición: núcleo independiente de la fuente.
//!
//! Decisión H-3: el primer adaptador son **sólo archivos del usuario**. Este
//! módulo no conoce yt-dlp, YouTube ni credenciales, y no copia bytes: sólo
//! valida autorización y resuelve la ruta ya canonizada por un grant. La
//! conexión con el importador existente (`src/http.rs`) queda para un lote
//! posterior; aquí no se toca ninguna descarga ni se quita nada.

use crate::http::paths::{GrantStore, PathError};
use std::error::Error;
use std::fmt;
use std::path::{Component, Path, PathBuf};
use std::sync::Arc;
use std::time::SystemTime;

/// Extensión admitida por el primer adaptador, igual que el grant de
/// importación local existente (`src/http.rs:2306`).
pub const SUPPORTED_EXTENSIONS: &[&str] = &["mp3"];

/// Origen del adaptador de archivos del usuario.
pub const ORIGIN_USER_FILE: &str = "user_file";

/// Licencia declarativa del archivo aportado por el usuario. No es un
/// dictamen legal: registra quién aportó el archivo y bajo qué declaración.
pub const LICENSE_USER_PROVIDED: &str = "user-provided";

/// Errores del servicio de adquisición. `Unauthorized` es siempre previo a
/// cualquier resolución o copia.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum AcquisitionError {
    /// No hay autorización explícita (deny-by-default).
    Unauthorized,
    /// La autorización es de otro origen o está incompleta.
    AuthorizationMismatch,
    /// La fuente indicada no es válida (vacía, absoluta, traversal, extensión).
    InvalidSource(String),
    /// El grant no existe, ya se consumió o no corresponde a esta entrada.
    GrantInvalid,
    /// El grant existía pero su TTL ha caducado.
    GrantExpired,
    /// La ruta resuelta no está dentro de la biblioteca.
    OutsideLibrary,
    /// La ruta del grant ya no existe.
    NotFound,
    /// La entrada no pertenece a la fuente o al grant autorizados.
    EntryMismatch,
}

impl fmt::Display for AcquisitionError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let msg = match self {
            AcquisitionError::Unauthorized => "Fuente sin autorización explícita",
            AcquisitionError::AuthorizationMismatch => "La autorización no corresponde a esta fuente",
            AcquisitionError::InvalidSource(detail) => {
                return write!(f, "Fuente no válida: {}", detail)
            }
            AcquisitionError::GrantInvalid => "Autorización de archivo inválida o ya utilizada",
            AcquisitionError::GrantExpired => "La autorización del archivo caducó",
            AcquisitionError::OutsideLibrary => "El archivo está fuera de la biblioteca",
            AcquisitionError::NotFound => "No encontramos el archivo autorizado",
            AcquisitionError::EntryMismatch => "La entrada no coincide con la fuente autorizada",
        };
        write!(f, "{}", msg)
    }
}

impl Error for AcquisitionError {}

/// Procedencia explícita de una adquisición. Sin este objeto, cualquier
/// operación se rechaza antes de resolver la ruta o copiar nada.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Authorization {
    /// Adaptador que aportó la fuente (p. ej. `ORIGIN_USER_FILE`).
    pub origin: String,
    /// Declaración de licencia aportada con la fuente.
    pub license: String,
    /// Referencia que prueba la autorización: id de grant de un solo uso.
    pub authorization_ref: String,
    /// Momento en que se comprobó esta autorización.
    pub checked_at: SystemTime,
}

impl Authorization {
    /// Autorización explícita para un archivo seleccionado por el usuario.
    /// `grant_ref` es el `grant_id` emitido por `/library/grants`.
    pub fn for_user_file(grant_ref: impl Into<String>) -> Self {
        Self {
            origin: ORIGIN_USER_FILE.to_owned(),
            license: LICENSE_USER_PROVIDED.to_owned(),
            authorization_ref: grant_ref.into(),
            checked_at: SystemTime::now(),
        }
    }

    fn is_complete(&self) -> bool {
        !self.origin.trim().is_empty()
            && !self.license.trim().is_empty()
            && !self.authorization_ref.trim().is_empty()
    }
}

/// Política deny-by-default, reutilizable por cualquier adaptador. Debe
/// llamarse antes de listar o adquirir una fuente.
pub fn check_authorization(
    auth: Option<&Authorization>,
    expected_origin: &str,
) -> Result<(), AcquisitionError> {
    let auth = auth.ok_or(AcquisitionError::Unauthorized)?;
    if !auth.is_complete() {
        return Err(AcquisitionError::Unauthorized);
    }
    if auth.origin != expected_origin {
        return Err(AcquisitionError::AuthorizationMismatch);
    }
    Ok(())
}

/// Un adaptador de fuente: primero lista/valida, después adquiere.
/// `acquire` exige la misma autorización que validó la entrada.
pub trait SourceAdapter {
    /// Entrada opaca devuelta por la validación.
    type Entry: Clone;
    /// Resultado de la adquisición (sin copiar bytes).
    type Acquired;

    /// Lista y valida las entradas de `source` bajo `auth`.
    fn list_sources(
        &self,
        source: &str,
        auth: Option<&Authorization>,
    ) -> Result<Vec<Self::Entry>, AcquisitionError>;

    /// Adquiere una entrada ya validada. Nunca debe copiar nada sin
    /// autorización explícita.
    fn acquire(
        &self,
        source: &str,
        entry: &Self::Entry,
        auth: Option<&Authorization>,
    ) -> Result<Self::Acquired, AcquisitionError>;
}

/// Abstracción del almacén de grants: permite testear sin filesystem real.
/// La implementación de producción reutiliza `GrantStore` (`src/paths.rs`).
pub trait GrantResolver: Send + Sync {
    /// Comprueba el ref sin gastar el grant (fase de validación).
    fn validate(&self, authorization_ref: &str) -> Result<(), AcquisitionError>;

    /// Consume el grant de un solo uso y devuelve la ruta canonicalizada.
    fn consume(&self, authorization_ref: &str) -> Result<PathBuf, AcquisitionError>;
}

/// Puente con el modelo de grants existente: un solo uso, TTL de 120 s y
/// canonicalización dentro de la biblioteca. `validate` es sólo estructural
/// para no gastar el grant; el TTL y el unico uso los aplica `consume`.
struct PathsGrants {
    grants: Arc<GrantStore>,
}

impl GrantResolver for PathsGrants {
    fn validate(&self, authorization_ref: &str) -> Result<(), AcquisitionError> {
        if authorization_ref.trim().is_empty() {
            return Err(AcquisitionError::GrantInvalid);
        }
        Ok(())
    }

    fn consume(&self, authorization_ref: &str) -> Result<PathBuf, AcquisitionError> {
        self.grants.consume(authorization_ref).map_err(|e| match e {
            PathError::Expired => AcquisitionError::GrantExpired,
            PathError::Invalid => AcquisitionError::GrantInvalid,
            PathError::NotFound => AcquisitionError::NotFound,
            PathError::OutsideLibrary => AcquisitionError::OutsideLibrary,
        })
    }
}

/// Entrada validada de un archivo del usuario. No contiene la ruta: ésta
/// sólo aparece al consumir el grant en `acquire`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FileEntry {
    pub name: String,
    pub grant_ref: String,
}

/// Resultado de la adquisición: ruta autorizada y su procedencia, para que
/// el importador existente decida qué hacer con ella.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AcquiredFile {
    pub source: String,
    pub path: PathBuf,
    pub authorization: Authorization,
}

/// Primer adaptador: archivos locales del usuario. Sin red, sin yt-dlp y sin
/// credenciales de YouTube.
pub struct UserFileAdapter {
    grants: Arc<dyn GrantResolver>,
}

impl UserFileAdapter {
    /// Construye el adaptador sobre el `GrantStore` real.
    pub fn new(grants: Arc<GrantStore>) -> Self {
        Self {
            grants: Arc::new(PathsGrants { grants }),
        }
    }

    /// Construye el adaptador con un resolvedor inyectado (tests aislados).
    pub fn with_resolver(grants: Arc<dyn GrantResolver>) -> Self {
        Self { grants }
    }

    /// Valida la autorización y el grant ANTES de consumirlo. La ruta de
    /// importación existente consume el grant después de esta comprobación.
    pub fn authorize(&self, auth: &Authorization) -> Result<(), AcquisitionError> {
        check_authorization(Some(auth), ORIGIN_USER_FILE)?;
        self.grants.validate(&auth.authorization_ref)
    }
}

fn validate_source_name(source: &str) -> Result<(), AcquisitionError> {
    if source.trim().is_empty() {
        return Err(AcquisitionError::InvalidSource("nombre vacío".into()));
    }
    let path = Path::new(source);
    if path.is_absolute()
        || path.components().any(|c| {
            matches!(
                c,
                Component::ParentDir | Component::RootDir | Component::Prefix(_)
            )
        })
    {
        return Err(AcquisitionError::InvalidSource(
            "ruta absoluta o con traversal".into(),
        ));
    }
    let ext = path.extension().and_then(|e| e.to_str()).unwrap_or("");
    if !SUPPORTED_EXTENSIONS
        .iter()
        .any(|allowed| allowed.eq_ignore_ascii_case(ext))
    {
        return Err(AcquisitionError::InvalidSource(format!(
            "extensión '{}' no admitida",
            ext
        )));
    }
    Ok(())
}

impl SourceAdapter for UserFileAdapter {
    type Entry = FileEntry;
    type Acquired = AcquiredFile;

    fn list_sources(
        &self,
        source: &str,
        auth: Option<&Authorization>,
    ) -> Result<Vec<Self::Entry>, AcquisitionError> {
        check_authorization(auth, ORIGIN_USER_FILE)?;
        let auth = auth.expect("check_authorization garantiza que existe");
        validate_source_name(source)?;
        self.grants.validate(&auth.authorization_ref)?;
        Ok(vec![FileEntry {
            name: source.to_owned(),
            grant_ref: auth.authorization_ref.clone(),
        }])
    }

    fn acquire(
        &self,
        source: &str,
        entry: &Self::Entry,
        auth: Option<&Authorization>,
    ) -> Result<Self::Acquired, AcquisitionError> {
        check_authorization(auth, ORIGIN_USER_FILE)?;
        let auth = auth.expect("check_authorization garantiza que existe");
        validate_source_name(source)?;
        if entry.name != source || entry.grant_ref != auth.authorization_ref {
            return Err(AcquisitionError::EntryMismatch);
        }
        // El grant se consume aquí, antes de devolver cualquier ruta. No hay
        // `fs::copy`: este módulo no mueve ni escribe archivos.
        let path = self.grants.consume(&auth.authorization_ref)?;
        Ok(AcquiredFile {
            source: source.to_owned(),
            path,
            authorization: auth.clone(),
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicUsize, Ordering};

    #[derive(Debug, Clone, Copy)]
    enum GrantState {
        Valid,
        Invalid,
        Expired,
    }

    /// Grant falso: simula TTL/unico uso sin tocar el filesystem.
    struct FakeGrants {
        state: GrantState,
        consumed: AtomicUsize,
    }

    impl FakeGrants {
        fn new(state: GrantState) -> Self {
            Self {
                state,
                consumed: AtomicUsize::new(0),
            }
        }

        fn consume_count(&self) -> usize {
            self.consumed.load(Ordering::SeqCst)
        }

        fn check(&self) -> Result<(), AcquisitionError> {
            match self.state {
                GrantState::Valid => Ok(()),
                GrantState::Invalid => Err(AcquisitionError::GrantInvalid),
                GrantState::Expired => Err(AcquisitionError::GrantExpired),
            }
        }
    }

    impl GrantResolver for FakeGrants {
        fn validate(&self, _authorization_ref: &str) -> Result<(), AcquisitionError> {
            self.check()
        }

        fn consume(&self, _authorization_ref: &str) -> Result<PathBuf, AcquisitionError> {
            self.check()?;
            if self.consumed.fetch_add(1, Ordering::SeqCst) > 0 {
                return Err(AcquisitionError::GrantInvalid);
            }
            Ok(PathBuf::from("/biblioteca/song.mp3"))
        }
    }

    fn adapter(state: GrantState) -> (UserFileAdapter, Arc<FakeGrants>) {
        let grants = Arc::new(FakeGrants::new(state));
        (
            UserFileAdapter::with_resolver(grants.clone()),
            grants,
        )
    }

    #[test]
    fn authorize_validates_without_consuming_the_grant() {
        let (valid, grants) = adapter(GrantState::Valid);
        let auth = Authorization::for_user_file("g1");
        assert!(valid.authorize(&auth).is_ok());
        // Sigue siendo válida: `authorize` no consume el grant.
        assert!(valid.authorize(&auth).is_ok());
        assert_eq!(grants.consume_count(), 0);

        let (invalid, _) = adapter(GrantState::Invalid);
        assert!(invalid.authorize(&auth).is_err());

        let (expired, _) = adapter(GrantState::Expired);
        assert!(expired.authorize(&auth).is_err());
    }

    #[test]
    fn source_without_authorization_is_rejected_before_any_resolution() {
        let (adapter, grants) = adapter(GrantState::Valid);
        assert_eq!(
            adapter.list_sources("song.mp3", None),
            Err(AcquisitionError::Unauthorized)
        );
        let entry = FileEntry {
            name: "song.mp3".into(),
            grant_ref: "grant-1".into(),
        };
        assert_eq!(
            adapter.acquire("song.mp3", &entry, None),
            Err(AcquisitionError::Unauthorized)
        );
        // Sin autorización no se consumió ningún grant: no se copió nada.
        assert_eq!(grants.consume_count(), 0);
    }

    #[test]
    fn incomplete_authorization_is_rejected() {
        let (adapter, _) = adapter(GrantState::Valid);
        let mut auth = Authorization::for_user_file("grant-1");
        auth.license.clear();
        assert_eq!(
            adapter.list_sources("song.mp3", Some(&auth)),
            Err(AcquisitionError::Unauthorized)
        );
    }

    #[test]
    fn invalid_and_expired_grants_are_rejected() {
        let (invalid, grants_invalid) = adapter(GrantState::Invalid);
        let auth = Authorization::for_user_file("grant-bad");
        assert_eq!(
            invalid.list_sources("song.mp3", Some(&auth)),
            Err(AcquisitionError::GrantInvalid)
        );
        assert_eq!(grants_invalid.consume_count(), 0);

        let (expired, grants_expired) = adapter(GrantState::Expired);
        assert_eq!(
            expired.list_sources("song.mp3", Some(&auth)),
            Err(AcquisitionError::GrantExpired)
        );
        let entry = FileEntry {
            name: "song.mp3".into(),
            grant_ref: "grant-bad".into(),
        };
        assert_eq!(
            expired.acquire("song.mp3", &entry, Some(&auth)),
            Err(AcquisitionError::GrantExpired)
        );
        assert_eq!(grants_expired.consume_count(), 0);
    }

    #[test]
    fn authorized_local_file_passes_validation_and_is_single_use() {
        let (adapter, grants) = adapter(GrantState::Valid);
        let auth = Authorization::for_user_file("grant-1");
        let entries = adapter
            .list_sources("song.mp3", Some(&auth))
            .expect("fuente autorizada");
        assert_eq!(
            entries,
            vec![FileEntry {
                name: "song.mp3".into(),
                grant_ref: "grant-1".into(),
            }]
        );
        assert_eq!(grants.consume_count(), 0);

        let acquired = adapter
            .acquire("song.mp3", &entries[0], Some(&auth))
            .expect("adquisición autorizada");
        assert_eq!(acquired.path, PathBuf::from("/biblioteca/song.mp3"));
        assert_eq!(acquired.authorization.origin, ORIGIN_USER_FILE);
        assert_eq!(grants.consume_count(), 1);
        // Segundo uso del mismo grant: rechazado (un solo uso).
        assert_eq!(
            adapter.acquire("song.mp3", &entries[0], Some(&auth)),
            Err(AcquisitionError::GrantInvalid)
        );
    }

    #[test]
    fn traversal_and_unsupported_extension_are_rejected() {
        let (adapter, grants) = adapter(GrantState::Valid);
        let auth = Authorization::for_user_file("grant-1");
        assert!(matches!(
            adapter.list_sources("../outside.mp3", Some(&auth)),
            Err(AcquisitionError::InvalidSource(_))
        ));
        assert!(matches!(
            adapter.list_sources("song.wav", Some(&auth)),
            Err(AcquisitionError::InvalidSource(_))
        ));
        assert_eq!(grants.consume_count(), 0);
    }
}
