//! Integración mínima de la política deny-by-default del servicio de adquisición.
//! Usa sólo la API pública del módulo; sin red, sin archivos reales.

use juicy_crush::acquisition::{
    check_authorization, AcquisitionError, Authorization, GrantResolver, SourceAdapter,
    UserFileAdapter,
};
use std::path::PathBuf;
use std::sync::Arc;

/// Resolvedor que falla de forma explícita si se intenta consumir un grant
/// sin autorización: detecta cualquier copia/resolución prematura.
struct NoGrantsAllowed;

impl GrantResolver for NoGrantsAllowed {
    fn validate(&self, _authorization_ref: &str) -> Result<(), AcquisitionError> {
        Ok(())
    }

    fn consume(&self, _authorization_ref: &str) -> Result<PathBuf, AcquisitionError> {
        panic!("no se debe consumir ningún grant sin autorización explícita");
    }
}

#[test]
fn deny_by_default_without_explicit_authorization() {
    assert_eq!(
        check_authorization(None, "user_file"),
        Err(AcquisitionError::Unauthorized)
    );

    let adapter = UserFileAdapter::with_resolver(Arc::new(NoGrantsAllowed));
    assert_eq!(
        adapter.list_sources("song.mp3", None),
        Err(AcquisitionError::Unauthorized)
    );
}

#[test]
fn incomplete_authorization_is_denied() {
    let mut auth = Authorization::for_user_file("grant-1");
    auth.authorization_ref.clear();
    assert_eq!(
        check_authorization(Some(&auth), "user_file"),
        Err(AcquisitionError::Unauthorized)
    );
}
