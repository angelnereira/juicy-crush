//! Music Lake: dos importaciones del mismo contenido dejan una sola copia
//! física y dos referencias por Track ID. Usa exclusivamente la API pública.

use axum::body::Body;
use axum::http::{Request, StatusCode};
use axum::Router;
use juicy_crush::export;
use juicy_crush::http::paths::{GrantStore, LibraryRoot};
use juicy_crush::http::{router, AppState, JobManager};
use juicy_crush::music_lake::{MusicLake, LAKE_DIR};
use juicy_crush::store::Store;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use tower::ServiceExt;

const TOKEN: &str = "lake-test-token-0123456789abcdef0123456789abcdef";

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

async fn body_json(res: axum::response::Response) -> Value {
    let bytes = axum::body::to_bytes(res.into_body(), usize::MAX)
        .await
        .unwrap();
    serde_json::from_slice(&bytes).unwrap_or_default()
}

async fn import(app: &Router, grant_id: &str) -> Value {
    let res = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/library/import")
                .header("authorization", format!("Bearer {TOKEN}"))
                .header("content-type", "application/json")
                .body(Body::from(json!({ "grant_id": grant_id }).to_string()))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    body_json(res).await
}

#[tokio::test]
async fn importing_same_content_twice_yields_one_file_and_two_references() {
    let dir = std::env::temp_dir().join(format!("juicy-lake-api-{}", uuid::Uuid::new_v4()));
    std::fs::create_dir_all(&dir).unwrap();
    let source = dir.join("origen.mp3");
    let bytes = b"una cancion, una sola copia";
    std::fs::write(&source, bytes).unwrap();
    let expected_hash = export::sha256_file(&source).unwrap();

    let st = state(&dir).await;
    let app = router(Arc::clone(&st));
    // Grants de un solo uso: dos autorizaciones independientes del mismo archivo.
    let (grant_a, _) = st
        .grants
        .issue(&st.library_root, source.to_str().unwrap(), &["mp3"])
        .unwrap();
    let (grant_b, _) = st
        .grants
        .issue(&st.library_root, source.to_str().unwrap(), &["mp3"])
        .unwrap();
    let first = import(&app, &grant_a).await;
    let second = import(&app, &grant_b).await;

    assert_eq!(first["sha256"], expected_hash);
    assert_eq!(second["sha256"], expected_hash);
    assert_eq!(first["path"], second["path"], "misma ruta canónica");
    assert_ne!(first["id"], second["id"], "dos pistas referencian el audio");
    let rel = first["path"].as_str().unwrap();
    assert_eq!(rel, format!("{LAKE_DIR}/{expected_hash}.mp3"));
    assert!(!PathBuf::from(rel).is_absolute());

    // Una sola copia física, dentro de la carpeta común.
    let lake = MusicLake::new(&dir);
    let entries = lake.entries().unwrap();
    assert_eq!(entries.len(), 1);
    assert_eq!(entries[0].sha256, expected_hash);
    assert_eq!(entries[0].size, bytes.len() as u64);
    let physical: Vec<_> = std::fs::read_dir(lake.root())
        .unwrap()
        .flatten()
        .filter(|e| e.path().is_file())
        .collect();
    assert_eq!(physical.len(), 1, "cero duplicados físicos");
    assert_eq!(
        physical[0].file_name().to_string_lossy(),
        format!("{expected_hash}.mp3")
    );
    assert_eq!(export::sha256_file(&dir.join(rel)).unwrap(), expected_hash);

    // Dos referencias por Track ID, y el índice de vínculos sigue activo.
    let references = lake.references();
    assert_eq!(references.len(), 2);
    assert_eq!(
        lake.reference(first["id"].as_str().unwrap())
            .unwrap()
            .sha256,
        expected_hash
    );
    assert_eq!(
        lake.reference(second["id"].as_str().unwrap())
            .unwrap()
            .path_rel,
        rel
    );
    let links = export::read_link_index(&dir);
    assert_eq!(links.tracks.len(), 2);
    assert_eq!(links.tracks[first["id"].as_str().unwrap()].file, rel);
    assert_eq!(st.store.snapshot().await.playlists.len(), 2);

    // El endpoint de sólo lectura no expone rutas absolutas ni datos sensibles.
    let res = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/library/lake")
                .header("authorization", format!("Bearer {TOKEN}"))
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let report = body_json(res).await;
    assert_eq!(report["folder"], LAKE_DIR);
    assert_eq!(report["unique_files"], 1);
    assert_eq!(report["references"], 2);
    assert_eq!(report["canonical_hashes"][0], expected_hash);
    assert_eq!(report["youtube_download"], false);
    assert!(!report.to_string().contains(dir.to_string_lossy().as_ref()));
    assert!(!report.to_string().contains(TOKEN));

    std::fs::remove_dir_all(dir).ok();
}
