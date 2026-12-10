use axum::body::Body;
use axum::http::{Request, StatusCode};
use futures_util::StreamExt;
use juicy_crush::downloader::ProgressEvent;
use juicy_crush::http::paths::{GrantStore, LibraryRoot};
use juicy_crush::http::{
    derive_job_status, router, sanitize_download_request, AppState, DownloadBody, JobManager,
};
use juicy_crush::store::{self, Job, Store};
use serde_json::{json, Value};
use std::path::PathBuf;
use std::sync::Arc;
use std::time::Duration;
use tower::ServiceExt;

const TOKEN: &str = "api-test-token-0123456789abcdef0123456789abcdef";

async fn state(token: Option<&str>) -> Arc<AppState> {
    let dir = std::env::temp_dir().join(format!(
        "juicy-api-test-{}-{}",
        std::process::id(),
        uuid::Uuid::new_v4()
    ));
    std::fs::create_dir_all(&dir).unwrap();
    let store = Arc::new(Store::open(dir.join("state.json")).await.expect("store"));
    Arc::new(AppState {
        yt_dlp: PathBuf::from("/bin/true"),
        ffmpeg: PathBuf::from("/bin/true"),
        default_out_dir: dir.clone(),
        default_quality: "max".into(),
        default_jobs: 2,
        default_max_retries: 1,
        default_playlist_subdir: false,
        token: token.map(str::to_string),
        library_root: LibraryRoot::new(&dir).unwrap(),
        grants: Arc::new(GrantStore::default()),
        allow_anonymous_loopback: false,
        store: Arc::clone(&store),
        jobs: Arc::new(JobManager::new(store)),
        watch_interval_secs: 900,
        charts: vec![],
    })
}

fn authorized(builder: axum::http::request::Builder) -> axum::http::request::Builder {
    builder.header("authorization", format!("Bearer {TOKEN}"))
}

async fn body_json(response: axum::response::Response) -> Value {
    let bytes = axum::body::to_bytes(response.into_body(), usize::MAX)
        .await
        .unwrap();
    serde_json::from_slice(&bytes).unwrap_or_default()
}

#[tokio::test]
async fn health_is_public_and_reveals_no_server_paths() {
    let app = router(state(Some(TOKEN)).await);
    let res = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/health")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let body = body_json(res).await;
    assert_eq!(body["status"], "ok");
    assert_eq!(body["auth"], true);
    assert!(body.get("default_out_dir").is_none());
    assert!(!body.to_string().contains("/tmp"));
}

#[tokio::test]
async fn auth_is_required_on_every_route_except_health() {
    let st = state(Some(TOKEN)).await;
    let app = router(Arc::clone(&st));
    for uri in [
        "/list?q=x",
        "/download",
        "/jobs",
        "/jobs/none",
        "/jobs/none/events",
        "/jobs/none/cancel",
        "/files",
        "/file?path=a.mp3",
        "/playlists",
        "/tracks/t1/info",
        "/search?q=a",
        "/library/grants",
        "/watch",
        "/charts",
        "/metrics/refresh",
    ] {
        let res = app
            .clone()
            .oneshot(Request::builder().uri(uri).body(Body::empty()).unwrap())
            .await
            .unwrap();
        assert_eq!(res.status(), StatusCode::UNAUTHORIZED, "GET {uri}");
    }
    let ok = app
        .oneshot(
            authorized(Request::builder().uri("/jobs"))
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_ne!(ok.status(), StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn external_origin_and_host_are_rejected_without_cors_header() {
    let app = router(state(Some(TOKEN)).await);
    let res = app
        .clone()
        .oneshot(
            authorized(Request::builder().uri("/jobs"))
                .header("origin", "https://mal.example")
                .header("host", "mal.example")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::FORBIDDEN);
    assert!(res.headers().get("access-control-allow-origin").is_none());
    // Sin allowlist configurada, cualquier Origin se rechaza; el cliente
    // nativo (sin Origin) con Host loopback sí pasa. Nunca se emite `*`.
    let res = app
        .oneshot(
            authorized(Request::builder().uri("/health"))
                .header("host", "127.0.0.1:18080")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    assert_ne!(
        res.headers()
            .get("access-control-allow-origin")
            .and_then(|v| v.to_str().ok()),
        Some("*")
    );
}

#[tokio::test]
async fn cookies_are_rejected_in_http_dtos() {
    let app = router(state(Some(TOKEN)).await);
    for uri in ["/list", "/download"] {
        let payload = r#"{"urls":["https://example.invalid/a"],"cookies":"/tmp/c.txt","cookies_from_browser":"chrome"}"#;
        let res = app
            .clone()
            .oneshot(
                authorized(Request::builder().method("POST").uri(uri))
                    .header("content-type", "application/json")
                    .body(Body::from(payload))
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(res.status(), StatusCode::BAD_REQUEST, "POST {uri}");
    }
}

#[tokio::test]
async fn file_paths_are_confined_to_library_root() {
    let app = router(state(Some(TOKEN)).await);
    for uri in [
        "/files?dir=/etc",
        "/file?path=../../etc/passwd",
        "/file?path=/etc/passwd",
    ] {
        let res = app
            .clone()
            .oneshot(
                authorized(Request::builder().uri(uri))
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();
        assert!(
            matches!(
                res.status(),
                StatusCode::BAD_REQUEST | StatusCode::FORBIDDEN | StatusCode::NOT_FOUND
            ),
            "GET {uri}"
        );
    }
    let res = app
        .clone()
        .oneshot(
            authorized(Request::builder().method("POST").uri("/library/grants"))
                .header("content-type", "application/json")
                .body(Body::from(r#"{"path":"/etc/passwd"}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert!(matches!(
        res.status(),
        StatusCode::BAD_REQUEST | StatusCode::FORBIDDEN
    ));
    let res = app
        .oneshot(
            authorized(Request::builder().method("POST").uri("/library/import"))
                .header("content-type", "application/json")
                .body(Body::from(r#"{"path":"/etc/passwd"}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::BAD_REQUEST); // sin grant
}

#[test]
fn job_state_machine_is_monotonic_and_partial_is_explicit() {
    assert_eq!(derive_job_status(0, 0, 0, false), "running");
    assert_eq!(derive_job_status(20, 0, 20, false), "done");
    assert_eq!(derive_job_status(18, 2, 20, false), "partial");
    assert_eq!(derive_job_status(0, 2, 2, false), "failed");
    assert_eq!(derive_job_status(6, 0, 20, true), "cancelled");
}

#[test]
fn stored_job_request_only_has_allowlisted_fields() {
    let body: DownloadBody = serde_json::from_value(json!({
        "urls": ["https://example.invalid/a"],
        "wait": false
    }))
    .unwrap();
    let request = sanitize_download_request(&body);
    let text = request.to_string();
    assert!(!text.contains("cookie"));
    assert!(!text.contains("secreto"));
    assert!(!text.contains("token"));
    assert_eq!(request["wait"], false);
    assert!(request.get("kind").is_some());
}

#[tokio::test]
async fn job_snapshot_replay_terminal_and_polling_backoff() {
    let st = state(Some(TOKEN)).await;
    let store = Arc::clone(&st.store);
    let job = Job {
        id: "j1".into(),
        status: "partial".into(),
        total: 2,
        completed: 1,
        failed: 1,
        target: "biblioteca".into(),
        created_at: store::now(),
        request: Some(json!({"kind":"download","urls":["https://example.invalid/a"]})),
        events: vec![
            ProgressEvent {
                index: 1,
                total: 2,
                id: "t1".into(),
                title: "Uno".into(),
                status: "ok".into(),
                message: None,
            },
            ProgressEvent {
                index: 2,
                total: 2,
                id: "t2".into(),
                title: "Dos".into(),
                status: "failed".into(),
                message: Some("La fuente bloqueó la descarga".into()),
            },
        ],
        result: Some(json!({
            "ok": false, "partial": true, "completed": 1,
            "failed": [{"code":"SOURCE_BLOCKED","scope":"track","index":2,"total":2,
                        "reason":"La fuente bloqueó la descarga","recoverable":true,
                        "retry_hint":"Inténtalo más tarde"}],
            "message": "1 de 2 importadas, 1 fallaron"
        })),
    };
    store.set_job(job).await.unwrap();
    let app = router(Arc::clone(&st));

    let res = app
        .clone()
        .oneshot(
            authorized(Request::builder().uri("/jobs/j1"))
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let body = body_json(res).await;
    assert_eq!(body["status"], "partial");
    assert_eq!(body["result"]["partial"], true);
    assert_eq!(body["result"]["failed"][0]["code"], "SOURCE_BLOCKED");
    assert_eq!(body["poll"]["backoff_ms"][0], 2000);
    assert_eq!(body["poll"]["max_reconnect"], 3);

    // SSE: snapshot inicial, replay con seq y evento terminal.
    let res = app
        .oneshot(
            authorized(Request::builder().uri("/jobs/j1/events"))
                .header("last-event-id", "0")
                .header("accept", "text/event-stream")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let mut stream = res.into_body().into_data_stream();
    let mut text = String::new();
    for _ in 0..8 {
        if let Ok(Some(Ok(chunk))) =
            tokio::time::timeout(Duration::from_secs(2), stream.next()).await
        {
            text.push_str(&String::from_utf8_lossy(&chunk));
        }
    }
    assert!(text.contains("event: snapshot"), "{text}");
    assert!(text.contains("event: progress"), "{text}");
    assert!(text.contains("event: terminal"), "{text}");
    assert!(text.contains("retry: 3000"), "{text}");
}

#[tokio::test]
async fn cancel_is_idempotent_and_terminal_status_is_cancelled() {
    let st = state(Some(TOKEN)).await;
    let store = Arc::clone(&st.store);
    store
        .set_job(Job {
            id: "j2".into(),
            status: "running".into(),
            total: 0,
            completed: 0,
            failed: 0,
            target: "biblioteca".into(),
            created_at: store::now(),
            request: None,
            events: vec![],
            result: None,
        })
        .await
        .unwrap();
    let app = router(Arc::clone(&st));
    for _ in 0..2 {
        let res = app
            .clone()
            .oneshot(
                authorized(Request::builder().method("POST").uri("/jobs/j2/cancel"))
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(res.status(), StatusCode::ACCEPTED);
        let body = body_json(res).await;
        assert_eq!(body["status"], "cancelled");
    }
    let res = app
        .oneshot(
            authorized(Request::builder().uri("/jobs/j2"))
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(body_json(res).await["status"], "cancelled");
}

#[tokio::test]
async fn download_route_is_retired() {
    let st = state(Some(TOKEN)).await;
    let app = router(Arc::clone(&st));
    let res = app
        .oneshot(
            authorized(
                Request::builder()
                    .uri("/download")
                    .method("POST")
                    .header("content-type", "application/json"),
            )
            .body(Body::from(
                r#"{"urls":["https://example.invalid/watch?v=x"]}"#,
            ))
            .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::GONE);
    assert_eq!(body_json(res).await["error"], "La descarga de audio desde YouTube fue retirada (ADR-00Y). Importa archivos autorizados con /library/import.");
}

#[tokio::test]
async fn retry_and_resume_are_retired() {
    let st = state(Some(TOKEN)).await;
    let app = router(Arc::clone(&st));
    for uri in ["/jobs/none/retry", "/jobs/none/resume"] {
        let res = app
            .clone()
            .oneshot(
                authorized(Request::builder().uri(uri).method("POST"))
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(res.status(), StatusCode::GONE, "{uri}");
    }
}
