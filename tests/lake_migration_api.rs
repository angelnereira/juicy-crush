//! Migración a Music Lake por API HTTP: ejecuta inventario+apply de verdad
//! sobre una biblioteca temporal y comprueba que `GET /library/lake` sigue
//! coherente. Usa exclusivamente la API pública del crate.

use axum::body::Body;
use axum::http::{Request, StatusCode};
use juicy_crush::export;
use juicy_crush::http::paths::{GrantStore, LibraryRoot};
use juicy_crush::http::{router, AppState, JobManager};
use juicy_crush::music_lake::LAKE_DIR;
use juicy_crush::store::Store;
use serde_json::Value;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use tower::ServiceExt;

const TOKEN: &str = "lake-migration-token-0123456789abcdef0123456789";

fn tmp() -> PathBuf {
    let dir =
        std::env::temp_dir().join(format!("juicy-lake-migration-api-{}", uuid::Uuid::new_v4()));
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

/// `state()` de `tests/api.rs` es privado a ese binario de integración, así
/// que se construye un `AppState` equivalente con el mismo contrato público.
async fn state(dir: &Path) -> Arc<AppState> {
    let store = Arc::new(Store::open(dir.join("state.json")).await.unwrap());
    Arc::new(AppState {
        yt_dlp: PathBuf::from("/bin/true"),
        ffmpeg: PathBuf::from("/bin/true"),
        default_out_dir: dir.to_path_buf(),
        default_quality: "max".into(),
        default_jobs: 1,
        default_max_retries: 0,
        default_playlist_subdir: false,
        token: Some(TOKEN.to_string()),
        library_root: LibraryRoot::new(dir).unwrap(),
        grants: Arc::new(GrantStore::default()),
        allow_anonymous_loopback: false,
        store: Arc::clone(&store),
        jobs: Arc::new(JobManager::new(store)),
        watch_interval_secs: 3600,
        charts: vec![],
    })
}

fn get(uri: &str) -> Request<Body> {
    Request::builder()
        .uri(uri)
        .header("authorization", format!("Bearer {TOKEN}"))
        .body(Body::empty())
        .unwrap()
}

fn post(uri: &str) -> Request<Body> {
    Request::builder()
        .method("POST")
        .uri(uri)
        .header("authorization", format!("Bearer {TOKEN}"))
        .body(Body::empty())
        .unwrap()
}

async fn body_json(res: axum::response::Response) -> Value {
    let bytes = axum::body::to_bytes(res.into_body(), usize::MAX)
        .await
        .unwrap();
    serde_json::from_slice(&bytes).unwrap_or_default()
}

/// Ninguna respuesta puede exponer rutas absolutas ni el token.
fn assert_portable(value: &Value) {
    match value {
        Value::String(s) => {
            assert!(!s.starts_with('/'), "ruta absoluta expuesta: {s}");
            assert!(!s.contains(TOKEN), "token expuesto");
        }
        Value::Array(items) => items.iter().for_each(assert_portable),
        Value::Object(map) => {
            for (k, v) in map {
                assert!(!k.starts_with('/'), "clave con ruta absoluta: {k}");
                assert_portable(v);
            }
        }
        _ => {}
    }
}

#[tokio::test]
async fn migrate_endpoint_executes_and_lake_get_stays_coherent() {
    let dir = tmp();
    // El estado por defecto se deriva de HOME: se aísla para que el test no
    // lea ni escriba el estado real del usuario.
    std::env::set_var("HOME", &dir);
    let bytes_a = b"cancion A: una sola copia canonica";
    let bytes_b = b"cancion B: otra copia canonica";
    std::fs::write(dir.join("origen.mp3"), bytes_a).unwrap();
    std::fs::create_dir_all(dir.join("sub")).unwrap();
    std::fs::write(dir.join("sub/duplicado.mp3"), bytes_a).unwrap();
    std::fs::write(dir.join("otro.mp3"), bytes_b).unwrap();
    let hash_a = export::sha256_file(&dir.join("origen.mp3")).unwrap();
    let hash_b = export::sha256_file(&dir.join("otro.mp3")).unwrap();

    let app = router(state(&dir).await);

    let res = app
        .clone()
        .oneshot(post("/library/lake/migrate"))
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK, "POST /library/lake/migrate");
    let report = body_json(res).await;
    // Claves reales de `MigrationReport` (src/lake_migration.rs).
    assert_eq!(report["scanned"], 3, "inventario: {report}");
    assert_eq!(report["unique"], 2, "dos contenidos únicos: {report}");
    assert_eq!(
        report["duplicates_avoided"], 1,
        "un duplicado evitado: {report}"
    );
    assert_eq!(report["errors"], 0, "sin errores: {report}");
    assert_eq!(report["applied"], 3, "originales respaldados: {report}");
    assert_portable(&report);

    // El endpoint de sólo lectura sigue vivo y refleja las copias canónicas.
    let res = app.clone().oneshot(get("/library/lake")).await.unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let lake_view = body_json(res).await;
    assert_eq!(lake_view["ok"], true);
    assert_eq!(lake_view["folder"], LAKE_DIR);
    assert_eq!(lake_view["youtube_download"], false);
    let hashes: Vec<String> = lake_view["canonical_hashes"]
        .as_array()
        .unwrap()
        .iter()
        .map(|v| v.as_str().unwrap().to_string())
        .collect();
    assert!(
        hashes.contains(&hash_a),
        "falta la copia canónica A: {hashes:?}"
    );
    assert!(
        hashes.contains(&hash_b),
        "falta la copia canónica B: {hashes:?}"
    );
    assert_eq!(
        lake_view["unique_files"].as_u64().unwrap() as usize,
        hashes.len()
    );
    assert_portable(&lake_view);

    // El rollback también se expone y no filtra rutas del servidor.
    let res = app
        .clone()
        .oneshot(post("/library/lake/rollback"))
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK, "POST /library/lake/rollback");
    let rolled_back = body_json(res).await;
    assert_eq!(rolled_back["ok"], true);
    assert_portable(&rolled_back);

    let res = app.oneshot(get("/library/lake")).await.unwrap();
    assert_eq!(
        res.status(),
        StatusCode::OK,
        "GET /library/lake tras rollback"
    );

    std::fs::remove_dir_all(dir).ok();
}

#[tokio::test]
async fn migrate_error_is_human_and_never_leaks_paths() {
    let dir = tmp();
    let app = router(state(&dir).await);
    // La biblioteca desaparece: el inventario falla antes de tocar nada.
    std::fs::remove_dir_all(&dir).unwrap();
    let res = app.oneshot(post("/library/lake/migrate")).await.unwrap();
    assert_eq!(res.status(), StatusCode::INTERNAL_SERVER_ERROR);
    let body = body_json(res).await;
    let message = body["error"].as_str().unwrap_or("");
    assert!(message.contains("Comprueba"), "error poco humano: {body}");
    assert_portable(&body);
}

#[tokio::test]
async fn migrate_and_rollback_require_auth() {
    let dir = tmp();
    let app = router(state(&dir).await);
    for uri in ["/library/lake/migrate", "/library/lake/rollback"] {
        let res = app
            .clone()
            .oneshot(
                Request::builder()
                    .method("POST")
                    .uri(uri)
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(res.status(), StatusCode::UNAUTHORIZED, "POST {uri}");
    }
    std::fs::remove_dir_all(dir).ok();
}
