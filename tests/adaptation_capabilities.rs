//! Verificación de las capacidades `R` adaptadas del análisis SnapTube.
//! Sólo datos sintéticos propios: 0 sockets, 0 endpoints de terceros,
//! 0 tablas `itag→calidad`, 0 tokens reales.

use juicy_crush::feature_flags::{FeatureFlagRegistry, FlagError, FlagSchema, FlagSnapshot};
use juicy_crush::media_format::{
    DescriptorValidator, Format, FormatCatalog, FormatClass, FormatClassifier, FormatDescriptor,
    NoOpQualityCatalog, QualityOption, QualityPolicy, StreamingData,
};
use juicy_crush::range_transport::{
    FixtureBehavior, HeaderRecord, HeaderStore, HttpRangeDownloader, LocalHttpFixture,
    MemoryByteSink, RangePlanner, ResumeManager, TransportError,
};
use juicy_crush::session_cache::{
    CacheLookup, DownloadJob, FakeClock, InventoryIndex, InventoryRow, JobState, MissReason,
    PermissionState, StoragePermissionPort, TtlCache,
};
use serde_json::json;
use std::collections::BTreeMap;
use std::sync::Arc;

// ---------------------------------------------------------------------------
// C04/C08 · contrato de formato/calidad
// ---------------------------------------------------------------------------

#[test]
fn streaming_data_normaliza_sin_fabricar_valores() {
    let raw = r#"{
      "formats":[{"id":"local-a","mimeType":"audio/mp4","bitrate":128000}],
      "adaptiveFormats":[{"id":"local-v","mimeType":"video/mp4","height":720}]
    }"#;
    let data = StreamingData::from_json(raw).unwrap();
    assert_eq!(data.all().len(), 2);
    let classifier = FormatClassifier::new();
    assert_eq!(classifier.classify(&data.formats[0]), FormatClass::Audio);
    assert_eq!(
        classifier.classify(&data.adaptive_formats[0]),
        FormatClass::Video
    );

    let empty = StreamingData::from_json(r#"{"formats":[{}]}"#).unwrap();
    assert_eq!(classifier.classify(&empty.formats[0]), FormatClass::Unknown);
    assert_eq!(empty.formats[0].catalog, FormatCatalog::Unknown);
    let descriptor = FormatDescriptor::from_format(&empty.formats[0]);
    assert!(!descriptor.unknown.is_empty(), "campos ausentes => unknown");
}

#[test]
fn validador_rechaza_campos_prohibidos_y_duplicados() {
    let payload = json!({
      "formats":[
        {"id":"a","mimeType":"audio/mp4","url":"https://example.invalid/x"},
        {"id":"a","mimeType":"audio/mp4"}
      ]
    });
    let report = DescriptorValidator::new(&[]).validate_payload(&payload);
    assert!(report.denied_fields.iter().any(|f| f.contains("url")));
    assert!(report
        .reasons
        .iter()
        .any(|r| r.contains("denylist") || r.contains("duplicate")));
}

#[test]
fn noop_catalog_devuelve_unknown_y_politica_es_determinista() {
    let selection = QualityPolicy::default().select(&NoOpQualityCatalog);
    assert_eq!(selection.catalog, FormatCatalog::Unknown);
    assert!(selection.options.is_empty());
    assert!(selection.reasons.iter().any(|r| r.contains("unknown")));

    let mk = |id: &str, bitrate: Option<u64>| {
        let f = Format {
            id: Some(id.to_string()),
            mime_type: Some("audio/mp4".to_string()),
            bitrate,
            catalog: FormatCatalog::Local,
            ..Default::default()
        };
        QualityOption::from_format(&f).unwrap()
    };
    let options = vec![
        mk("b", Some(128_000)),
        mk("a", Some(128_000)),
        mk("c", None),
    ];
    let ranked = QualityPolicy::default().rank(options.clone());
    assert_eq!(
        ranked.iter().map(|o| o.id.as_str()).collect::<Vec<_>>(),
        ["a", "b", "c"]
    );
    assert_eq!(ranked, QualityPolicy::default().rank(options));
    let denied = QualityPolicy::new(&["a"]).rank(vec![mk("a", Some(1)), mk("b", Some(2))]);
    assert_eq!(denied.len(), 1);
    assert_eq!(denied[0].id, "b");
}

// ---------------------------------------------------------------------------
// C06/C10 · transporte por rangos y reanudación
// ---------------------------------------------------------------------------

#[test]
fn plan_de_rangos_no_tiene_solapes_ni_huecos() {
    let plan = RangePlanner::new(10, 4).unwrap().plan();
    assert_eq!(plan, vec![(0, 3), (4, 7), (8, 9)]);
    let resumed = RangePlanner::new(10, 4).unwrap().plan_from(5).unwrap();
    assert_eq!(resumed[0].0, 5, "el primer rango empieza en el offset");
    assert!(resumed.iter().all(|&(a, b)| a <= b && b < 10));
    assert!(RangePlanner::new(10, 4).unwrap().plan_from(11).is_err());
    assert!(RangePlanner::new(10, 0).is_err());
}

#[test]
fn descarga_por_rangos_ensambla_y_verifica_hash() {
    let mut fixture = LocalHttpFixture::new(10_000);
    let expected = fixture.sha256_hex();
    let mut sink = MemoryByteSink::default();
    let outcome = HttpRangeDownloader::new(10_000, 512)
        .unwrap()
        .fetch(&mut fixture, &mut sink, 0)
        .unwrap();
    assert_eq!(outcome.sha256(), expected);
    assert_eq!(sink.data(), fixture.bytes());
    assert_eq!(sink.len(), 10_000);
}

#[test]
fn unsatisfiable_y_content_range_incoherente_no_escriben() {
    let bytes = LocalHttpFixture::new(64).bytes().to_vec();
    let mut fixture = LocalHttpFixture::with_behavior(
        bytes.clone(),
        FixtureBehavior {
            force_unsatisfiable: true,
            ..Default::default()
        },
    );
    let mut sink = MemoryByteSink::default();
    let err = HttpRangeDownloader::new(64, 16)
        .unwrap()
        .fetch(&mut fixture, &mut sink, 0)
        .unwrap_err();
    assert!(matches!(err, TransportError::Abort(_)));
    assert_eq!(sink.writes(), 0);

    let mut fixture = LocalHttpFixture::with_behavior(
        bytes,
        FixtureBehavior {
            content_range_override: Some("bytes 1-2/64".into()),
            ..Default::default()
        },
    );
    let mut sink = MemoryByteSink::default();
    assert!(HttpRangeDownloader::new(64, 16)
        .unwrap()
        .fetch(&mut fixture, &mut sink, 0)
        .is_err());
    assert_eq!(sink.writes(), 0);
}

#[test]
fn reanudacion_desde_offset_persistido() {
    let mut fixture = LocalHttpFixture::new(2_000);
    let expected = fixture.sha256_hex();
    let mut manager = ResumeManager::new("k", &fixture, 256).unwrap();
    let mut sink = MemoryByteSink::default();
    manager.interrupt("k", &fixture, &mut sink, 700).unwrap();
    assert_eq!(manager.offset("k"), Some(700));
    let outcome = manager.resume("k", &mut fixture, &mut sink).unwrap();
    let sha = match outcome {
        juicy_crush::range_transport::ResumeOutcome::Completed { sha256, .. } => sha256,
        juicy_crush::range_transport::ResumeOutcome::AlreadyComplete { sha256, .. } => sha256,
    };
    assert_eq!(sha, expected);
    assert_eq!(manager.offset("k"), Some(2_000));
    assert_eq!(sink.len(), 2_000);
}

#[test]
fn header_store_es_idempotente_y_valida_offset() {
    let mut store = HeaderStore::new();
    let record = HeaderRecord::new("k", "audio/mp4", 100);
    assert_eq!(
        store.insert(record).unwrap(),
        juicy_crush::range_transport::StoreMutation::Inserted
    );
    let before = store.writes;
    assert_eq!(
        store
            .insert(HeaderRecord::new("k", "audio/mp4", 100))
            .unwrap(),
        juicy_crush::range_transport::StoreMutation::Unchanged
    );
    assert_eq!(store.writes, before);
    assert!(store.set_offset("k", 101).is_err());
}

// ---------------------------------------------------------------------------
// C02/C05/C10/C12/C13 · caché, permisos, jobs, flags e inventario
// ---------------------------------------------------------------------------

#[test]
fn ttl_con_reloj_sintetico_es_determinista() {
    let clock = Arc::new(FakeClock::new(100));
    let mut cache = TtlCache::with_clock(clock.clone(), 120).unwrap();
    cache.put("k").unwrap();
    assert_eq!(cache.lookup("k"), CacheLookup::Hit);
    clock.advance(119);
    assert_eq!(cache.lookup("k"), CacheLookup::Hit);
    clock.advance(1);
    assert_eq!(cache.lookup("k"), CacheLookup::Miss(MissReason::Expired));
    cache.invalidate("otro");
    assert_eq!(
        cache.lookup("otro"),
        CacheLookup::Miss(MissReason::Invalidated)
    );
}

#[test]
fn permiso_denied_no_escribe_y_scoped_confina() {
    let denied = StoragePermissionPort::new(PermissionState::Denied);
    assert!(denied.write("a.mp3", b"x").is_err());
    assert_eq!(denied.writes(), 0);
    let scoped = StoragePermissionPort::new(PermissionState::Scoped);
    let path = scoped.write("a.mp3", b"x").unwrap();
    assert!(path.as_str().starts_with("library/"));
    assert_eq!(scoped.writes(), 1);
}

#[test]
fn job_avanza_en_orden_y_no_retrocede() {
    let clock = Arc::new(FakeClock::new(1));
    let mut job = DownloadJob::new("job-1", clock);
    assert_eq!(job.state(), JobState::Queued);
    job.transition_to(JobState::Running, "inicio").unwrap();
    job.advance_offset(10);
    assert_eq!(job.offset(), 10);
    job.transition_to(JobState::Done, "fin").unwrap();
    assert!(job.transition_to(JobState::Running, "retroceso").is_err());
    assert!(job.seqs().windows(2).all(|w| w[0] < w[1]));
}

#[test]
fn flags_off_por_defecto_y_snapshot_alterado_se_rechaza() {
    let clock = Arc::new(FakeClock::new(100));
    let mut registry = FeatureFlagRegistry::new();
    registry
        .register(FlagSchema::new("range_transport", "humano"))
        .unwrap();
    assert!(!registry
        .evaluate("range_transport", None, clock.as_ref(), 10)
        .unwrap());
    let mut values = BTreeMap::new();
    values.insert("range_transport".to_string(), true);
    let snapshot = FlagSnapshot::new(100, values);
    assert!(registry
        .evaluate("range_transport", Some(&snapshot), clock.as_ref(), 10)
        .unwrap());
    clock.advance(10);
    assert!(!registry
        .evaluate("range_transport", Some(&snapshot), clock.as_ref(), 10)
        .unwrap());

    let mut altered = snapshot.clone();
    altered.values.insert("range_transport".to_string(), false);
    assert_eq!(
        registry.evaluate("range_transport", Some(&altered), clock.as_ref(), 10),
        Err(FlagError::RejectedSnapshot)
    );
}

#[test]
fn inventario_rechaza_trafico_observado() {
    let mut index = InventoryIndex::new(100);
    let mut row = InventoryRow::unknown("literal", "contracts/api.yaml", "LOCAL-005");
    row.categoria = juicy_crush::session_cache::TRAFFIC_CATEGORY.to_string();
    assert!(index.push(row).is_err());
    let ok = InventoryRow::unknown("literal", "contracts/api.yaml", "LOCAL-005");
    index.push(ok).unwrap();
    assert_eq!(index.canonical_rows().len(), 1);
}

// ---------------------------------------------------------------------------
// D-MET-01/02 · separación de familias y retención de 30 días
// ---------------------------------------------------------------------------

#[test]
fn metricas_antiguas_cargan_sin_campos_nuevos() {
    let old: juicy_crush::store::Metrics =
        serde_json::from_str(r#"{"view_count":10,"like_count":1,"fetched_at":100}"#).unwrap();
    assert_eq!(old.view_count, Some(10));
    assert_eq!(old.comment_count, None);
    assert_eq!(old.source, None);
    assert_eq!(old.chart_frequency, None);
    assert_eq!(old.chart_metric_kind, None);
    assert_eq!(old.trend_score, None);
}

#[test]
fn snapshot_caduca_a_los_30_dias() {
    let m = juicy_crush::store::Metrics {
        fetched_at: 100,
        ..Default::default()
    };
    assert!(!m.is_expired(100 + juicy_crush::store::METRICS_MAX_AGE_SECS));
    assert!(m.is_expired(100 + juicy_crush::store::METRICS_MAX_AGE_SECS + 1));
    assert!(!juicy_crush::store::Metrics::default().is_expired(u64::MAX));
}

// ---------------------------------------------------------------------------
// D-MET-04/05 · snapshots de chart, rank_delta y cursor de delta sync
// ---------------------------------------------------------------------------

fn chart_snapshot(fetched_at: u64, entries: Vec<(&str, u64)>) -> juicy_crush::store::ChartSnapshot {
    juicy_crush::store::ChartSnapshot {
        id: String::new(),
        chart_type: "configured_list".into(),
        region_code: "PA".into(),
        category_id: None,
        fetched_at,
        etag: None,
        entries: entries
            .iter()
            .map(|(id, rank)| juicy_crush::store::ChartEntry {
                rank: *rank,
                rank_delta: None,
                entity_id: (*id).to_string(),
                title: format!("Tema {id}"),
                artist_or_channel: None,
                thumbnail_url: None,
            })
            .collect(),
    }
}

#[tokio::test]
async fn chart_snapshot_calcula_rank_delta_y_respeta_cursor() {
    let dir = std::env::temp_dir().join(format!("juicy-charts-{}", uuid::Uuid::new_v4()));
    std::fs::create_dir_all(&dir).unwrap();
    let store = juicy_crush::store::Store::open(dir.join("state.json"))
        .await
        .unwrap();
    let now = juicy_crush::store::now();

    let first = store
        .record_chart_snapshot(chart_snapshot(now, vec![("a", 5), ("b", 2)]))
        .await
        .unwrap();
    assert!(first.entries.iter().all(|e| e.rank_delta.is_none()));
    assert!(!first.id.is_empty());

    let second = store
        .record_chart_snapshot(chart_snapshot(now + 60, vec![("a", 3), ("c", 1)]))
        .await
        .unwrap();
    let a = second.entries.iter().find(|e| e.entity_id == "a").unwrap();
    assert_eq!(a.rank_delta, Some(2), "5 -> 3 = subió 2 posiciones");
    let c = second.entries.iter().find(|e| e.entity_id == "c").unwrap();
    assert_eq!(c.rank_delta, None, "entrada nueva: sin delta inventado");

    // Idempotente por id.
    let again = store.record_chart_snapshot(second.clone()).await.unwrap();
    assert_eq!(again.id, second.id);
    assert_eq!(store.chart_snapshots_since("PA", 0).await.len(), 2);

    // Cursor: sólo lo posterior a `since`.
    assert_eq!(store.chart_snapshots_since("PA", now).await.len(), 1);
    assert_eq!(store.chart_snapshots_since("PA", now + 60).await.len(), 0);
    assert_eq!(store.chart_snapshots_since("US", 0).await.len(), 0);
    std::fs::remove_dir_all(dir).ok();
}

#[tokio::test]
async fn add_track_a_playlist_es_idempotente() {
    let dir = std::env::temp_dir().join(format!("juicy-addtrack-{}", uuid::Uuid::new_v4()));
    std::fs::create_dir_all(&dir).unwrap();
    let store = juicy_crush::store::Store::open(dir.join("state.json"))
        .await
        .unwrap();
    let playlist = juicy_crush::model::Playlist {
        source_url: "https://example.invalid/list".into(),
        kind: juicy_crush::model::SourceKind::Playlist,
        id: Some("p1".into()),
        title: Some("Lista".into()),
        channel: None,
        tracks: vec![],
    };
    store.upsert_playlist(&playlist).await.unwrap();
    let track = juicy_crush::store::StoredTrack {
        id: "nueva".into(),
        title: "Nueva".into(),
        url: "https://www.youtube.com/watch?v=nueva".into(),
        ..Default::default()
    };
    assert!(store
        .add_track_to_playlist("p1", track.clone())
        .await
        .unwrap());
    assert!(!store.add_track_to_playlist("p1", track).await.unwrap());
    let snapshot = store.snapshot().await;
    assert_eq!(snapshot.playlists["p1"].tracks.len(), 1);
    assert!(store
        .add_track_to_playlist(
            "inexistente",
            juicy_crush::store::StoredTrack {
                id: "x".into(),
                ..Default::default()
            },
        )
        .await
        .is_err());
    std::fs::remove_dir_all(dir).ok();
}

#[tokio::test]
async fn crear_y_quitar_de_playlist() {
    let dir = std::env::temp_dir().join(format!("juicy-playlistops-{}", uuid::Uuid::new_v4()));
    std::fs::create_dir_all(&dir).unwrap();
    let store = juicy_crush::store::Store::open(dir.join("state.json"))
        .await
        .unwrap();
    assert!(store.create_playlist("  ").await.is_err());
    let playlist = store.create_playlist("Mi mix").await.unwrap();
    assert!(playlist.id.starts_with("mine:"));
    assert!(playlist.tracks.is_empty());
    let track = juicy_crush::store::StoredTrack {
        id: "x".into(),
        title: "X".into(),
        url: "https://www.youtube.com/watch?v=x".into(),
        ..Default::default()
    };
    assert!(store
        .add_track_to_playlist(&playlist.id, track)
        .await
        .unwrap());
    assert!(store
        .remove_track_from_playlist(&playlist.id, "x")
        .await
        .unwrap());
    assert!(!store
        .remove_track_from_playlist(&playlist.id, "x")
        .await
        .unwrap());
    assert!(store.remove_track_from_playlist("nope", "x").await.is_err());
    std::fs::remove_dir_all(dir).ok();
}
