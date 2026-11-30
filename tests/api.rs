use axum::body::Body;
use axum::http::{Request, StatusCode};
use juicy_crush::http::{router, AppState, JobManager};
use std::path::PathBuf;
use std::sync::Arc;
use tower::ServiceExt;

async fn state(token: Option<&str>) -> Arc<AppState> {
    let dir = std::env::temp_dir().join(format!("juicy-api-test-{}", std::process::id()));
    let store = Arc::new(
        juicy_crush::store::Store::open(dir.join("state.json"))
            .await
            .expect("store"),
    );
    Arc::new(AppState {
        yt_dlp: PathBuf::from("/bin/true"),
        ffmpeg: PathBuf::from("/bin/true"),
        default_out_dir: PathBuf::from("/tmp"),
        default_quality: "max".into(),
        default_jobs: 2,
        default_max_retries: 1,
        default_playlist_subdir: false,
        token: token.map(str::to_string),
        store: Arc::clone(&store),
        jobs: Arc::new(JobManager::new(store)),
        watch_interval_secs: 900,
        charts: vec![],
    })
}

#[tokio::test]
async fn health_works_without_token() {
    let app = router(state(None).await);
    let res = app
        .oneshot(
            Request::builder()
                .uri("/health")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK);
}

#[tokio::test]
async fn token_is_required_when_configured() {
    let app = router(state(Some("token-secreto")).await);

    let unauthorized = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/health")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(unauthorized.status(), StatusCode::UNAUTHORIZED);

    let authorized = app
        .oneshot(
            Request::builder()
                .uri("/health")
                .header("authorization", "Bearer token-secreto")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(authorized.status(), StatusCode::OK);
}

#[tokio::test]
async fn unknown_job_returns_404() {
    let app = router(state(None).await);
    let res = app
        .oneshot(
            Request::builder()
                .uri("/jobs/no-existe")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::NOT_FOUND);
}

#[tokio::test]
async fn empty_download_returns_400() {
    let app = router(state(None).await);
    let res = app
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/download")
                .header("content-type", "application/json")
                .body(Body::from(r#"{"urls":[]}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::BAD_REQUEST);
}
