//! Transporte por rangos HTTP genérico (CE-07 del retador): todo sintético y
//! en proceso. 0 sockets salientes, 0 servidores reales, 0 audio de YouTube.
//! Criterios B-01/B-02 (`ADAPTACION_RUST.md`) y B-2/B-3 (`ADAPTACION_FLUTTER.md`).

use juicy_crush::range_transport::{
    ByteRange, ContentRange, FetchOutcome, FixtureBehavior, HeaderRecord, HeaderStore,
    HttpRangeDownloader, LocalHttpFixture, MemoryByteSink, RangePlanner, ResumeManager,
    ResumeOutcome, StoreMutation, TransportError, DEFAULT_CHUNK_SIZE, HEADER_STORE_VERSION,
};

const LEN: u64 = 10_000;
const CHUNK: u64 = 4_096;

/// Comprueba cobertura exacta `[from, len)`: sin solapes ni huecos.
fn assert_contiguous(ranges: &[ByteRange], from: u64, len: u64) {
    let mut cursor = from;
    for &(start, end) in ranges {
        assert_eq!(start, cursor, "hueco o solape antes de {start}");
        assert!(end >= start && end < len, "rango fuera del contenido");
        cursor = end + 1;
    }
    assert_eq!(cursor, len, "no se cubrió todo el contenido");
}

#[test]
fn planner_is_deterministic_without_gaps_or_overlaps() {
    let planner = RangePlanner::new(LEN, CHUNK).unwrap();
    assert_eq!(planner.plan(), vec![(0, 4095), (4096, 8191), (8192, 9999)]);
    assert_eq!(
        planner.plan(),
        RangePlanner::new(LEN, CHUNK).unwrap().plan()
    );
    assert_contiguous(&planner.plan(), 0, LEN);
    assert_eq!(
        RangePlanner::with_default_chunk(LEN).chunk_size(),
        DEFAULT_CHUNK_SIZE
    );

    // Chunk configurable (decisión propia) y longitudes límite.
    let other = RangePlanner::new(LEN, 3_000).unwrap();
    assert_contiguous(&other.plan(), 0, LEN);
    assert_eq!(other.plan().first(), Some(&(0, 2_999)));
    assert!(RangePlanner::new(0, CHUNK).unwrap().plan().is_empty());
    assert!(matches!(
        RangePlanner::new(LEN, 0),
        Err(TransportError::Invalid(_))
    ));

    let resumed = planner.plan_from(4096).unwrap();
    assert_eq!(resumed, vec![(4096, 8191), (8192, 9999)]);
    assert_contiguous(&resumed, 4096, LEN);
    assert!(matches!(
        planner.plan_from(LEN + 1),
        Err(TransportError::Invalid(_))
    ));
    assert!(planner.plan_from(LEN).unwrap().is_empty());
}

#[test]
fn fixture_answers_206_416_and_200_in_process() {
    let mut fixture = LocalHttpFixture::new(LEN);
    assert_eq!(fixture.content_length(), LEN);

    let partial = fixture.request(Some((0, 4095)));
    assert_eq!(partial.status, 206);
    assert_eq!(partial.content_range.as_deref(), Some("bytes 0-4095/10000"));
    assert_eq!(partial.accept_ranges.as_deref(), Some("bytes"));
    assert_eq!(partial.body, fixture.bytes()[0..4096]);

    let invalid = fixture.request(Some((LEN, LEN + 10)));
    assert_eq!(invalid.status, 416);
    assert_eq!(invalid.content_range.as_deref(), Some("bytes */10000"));
    assert!(invalid.body.is_empty());

    let full = fixture.request(None);
    assert_eq!(full.status, 200);
    assert_eq!(full.body, fixture.bytes());

    // El servidor ignora Range: 200 aunque se pida un rango.
    *fixture.behavior_mut() = FixtureBehavior {
        ignore_range: true,
        ..FixtureBehavior::default()
    };
    let ignored = fixture.request(Some((4096, 8191)));
    assert_eq!(ignored.status, 200);
    assert_eq!(ignored.body.len() as u64, LEN);

    // Sólo peticiones en proceso: ninguna conexión saliente.
    assert_eq!(fixture.requests().len(), 4);
    assert_eq!(fixture.requests()[0], Some((0, 4095)));
}

#[test]
fn downloader_assembles_in_order_and_matches_sha256() {
    let mut fixture = LocalHttpFixture::new(LEN);
    let mut sink = MemoryByteSink::default();
    let downloader = HttpRangeDownloader::new(LEN, CHUNK).unwrap();
    let outcome = downloader.fetch(&mut fixture, &mut sink, 0).unwrap();

    assert!(matches!(outcome, FetchOutcome::Completed { .. }));
    assert_eq!(outcome.sha256(), fixture.sha256_hex());
    assert_eq!(sink.data(), fixture.bytes());
    assert_eq!(sink.bytes_written(), LEN);
    assert_eq!(
        fixture.requests(),
        &[Some((0, 4095)), Some((4096, 8191)), Some((8192, 9999))]
    );
    match outcome {
        FetchOutcome::Completed {
            last_content_range, ..
        } => assert_eq!(last_content_range.as_deref(), Some("bytes 8192-9999/10000")),
        _ => unreachable!(),
    }
}

#[test]
fn synthetic_416_aborts_without_corrupting_file() {
    let mut fixture = LocalHttpFixture::new(LEN);
    let prefix = fixture.bytes()[..4096].to_vec();
    let hash_before = MemoryByteSink::with_prefix(prefix.clone()).sha256_hex();
    let mut sink = MemoryByteSink::with_prefix(prefix.clone());
    *fixture.behavior_mut() = FixtureBehavior {
        force_unsatisfiable: true,
        ..FixtureBehavior::default()
    };

    let downloader = HttpRangeDownloader::new(LEN, CHUNK).unwrap();
    let error = downloader.fetch(&mut fixture, &mut sink, 4096).unwrap_err();
    assert!(matches!(error, TransportError::Abort(_)));
    assert!(error.reason().contains("416"));
    assert_eq!(sink.writes(), 1, "0 escrituras nuevas");
    assert_eq!(sink.data(), prefix.as_slice());
    assert_eq!(sink.sha256_hex(), hash_before);
}

#[test]
fn incoherent_content_range_aborts_with_zero_writes() {
    // Total distinto del content_length y start distinto del rango pedido.
    for override_header in ["bytes 0-4095/999", "bytes 1-4096/10000"] {
        let mut fixture = LocalHttpFixture::new(LEN);
        *fixture.behavior_mut() = FixtureBehavior {
            content_range_override: Some(override_header.into()),
            ..FixtureBehavior::default()
        };
        let mut sink = MemoryByteSink::default();
        let downloader = HttpRangeDownloader::new(LEN, CHUNK).unwrap();
        let error = downloader.fetch(&mut fixture, &mut sink, 0).unwrap_err();
        assert!(matches!(error, TransportError::Abort(_)));
        assert!(error.reason().contains("Content-Range"));
        assert_eq!(sink.writes(), 0);
        assert!(sink.is_empty());
    }

    // Accept-Ranges ausente también aborta antes de escribir.
    let mut fixture = LocalHttpFixture::new(LEN);
    *fixture.behavior_mut() = FixtureBehavior {
        omit_accept_ranges: true,
        ..FixtureBehavior::default()
    };
    let mut sink = MemoryByteSink::default();
    let error = HttpRangeDownloader::new(LEN, CHUNK)
        .unwrap()
        .fetch(&mut fixture, &mut sink, 0)
        .unwrap_err();
    assert!(matches!(error, TransportError::Abort(_)));
    assert_eq!(sink.writes(), 0);
}

#[test]
fn ignored_range_triggers_controlled_restart() {
    let mut fixture = LocalHttpFixture::new(LEN);
    *fixture.behavior_mut() = FixtureBehavior {
        ignore_range: true,
        ..FixtureBehavior::default()
    };
    let mut sink = MemoryByteSink::with_prefix(b"parcial".to_vec());
    let downloader = HttpRangeDownloader::new(LEN, CHUNK).unwrap();
    let outcome = downloader.fetch(&mut fixture, &mut sink, 4096).unwrap();

    assert!(outcome.is_restart());
    match &outcome {
        FetchOutcome::Restarted { reason, .. } => {
            assert!(reason.contains("200"));
            assert!(reason.contains("reinicio"));
        }
        _ => unreachable!(),
    }
    assert_eq!(outcome.sha256(), fixture.sha256_hex());
    assert_eq!(sink.data(), fixture.bytes());
    assert_eq!(fixture.requests(), &[Some((4096, 8191))]);
}

#[test]
fn header_store_is_idempotent_and_rejects_bad_offset() {
    let mut store = HeaderStore::new();
    assert_eq!(store.version(), HEADER_STORE_VERSION);
    let record = HeaderRecord::new("k", "application/octet-stream", LEN);

    assert_eq!(
        store.insert(record.clone()).unwrap(),
        StoreMutation::Inserted
    );
    assert_eq!(store.writes(), 1);
    assert_eq!(
        store.insert(record.clone()).unwrap(),
        StoreMutation::Unchanged
    );
    assert_eq!(
        store.writes(),
        1,
        "inserción idempotente: 0 escrituras nuevas"
    );
    assert_eq!(store.len(), 1);
    assert_eq!(store.get("k"), Some(&record));

    // Offset fuera de rango ⇒ Invalid y 0 escrituras.
    let error = store.set_offset("k", LEN + 1).unwrap_err();
    assert!(matches!(error, TransportError::Invalid(_)));
    assert!(error.reason().contains("fuera de rango"));
    assert_eq!(store.writes(), 1);
    assert_eq!(store.get("k").unwrap().offset, 0);

    let bad = HeaderRecord {
        offset: LEN + 7,
        ..record.clone()
    };
    assert!(matches!(store.insert(bad), Err(TransportError::Invalid(_))));
    assert_eq!(store.writes(), 1);

    assert_eq!(store.set_offset("k", 4096).unwrap(), StoreMutation::Updated);
    assert_eq!(
        store.set_offset("k", 4096).unwrap(),
        StoreMutation::Unchanged
    );
    assert_eq!(
        store.writes(),
        2,
        "dos reanudaciones convergen al mismo offset"
    );
    assert_eq!(store.get("k").unwrap().offset, 4096);

    // Serializable, con versión; corrupto o versión desconocida ⇒ Invalid.
    let json = store.to_json().unwrap();
    assert_eq!(HeaderStore::from_json(&json).unwrap(), store);
    assert_eq!(
        HeaderStore::from_json(&json)
            .unwrap()
            .get("k")
            .unwrap()
            .offset,
        4096
    );
    assert!(HeaderStore::from_json("{\"version\":1,\"records\":{}}").is_ok());
    assert!(matches!(
        HeaderStore::from_json("{\"version\":99,\"records\":{}}"),
        Err(TransportError::Invalid(_))
    ));
    assert!(matches!(
        HeaderStore::from_json("no es json"),
        Err(TransportError::Invalid(_))
    ));
}

#[test]
fn resume_after_synthetic_interruption_matches_sha256_and_offset() {
    let mut fixture = LocalHttpFixture::new(LEN);
    let mut manager = ResumeManager::new("k", &fixture, CHUNK).unwrap();
    let mut sink = MemoryByteSink::default();

    manager.interrupt("k", &fixture, &mut sink, 4096).unwrap();
    assert_eq!(manager.offset("k"), Some(4096));
    assert_eq!(manager.offset("k").unwrap(), sink.bytes_written());
    assert_eq!(sink.len(), 4096);

    let outcome = manager.resume("k", &mut fixture, &mut sink).unwrap();
    assert!(matches!(outcome, ResumeOutcome::Completed { .. }));
    match outcome {
        ResumeOutcome::Completed {
            offset,
            sha256,
            bytes_written,
        } => {
            assert_eq!(offset, LEN);
            assert_eq!(sha256, fixture.sha256_hex());
            assert_eq!(bytes_written, sink.bytes_written());
        }
        _ => unreachable!(),
    }
    assert_eq!(manager.offset("k").unwrap(), sink.bytes_written());
    assert_eq!(sink.data(), fixture.bytes());
    assert_eq!(sink.sha256_hex(), fixture.sha256_hex());
    // CE-R01.4: Content-Range.start == offset persistido.
    assert_eq!(fixture.requests()[0], Some((4096, 8191)));
    assert_eq!(
        manager.store().get("k").unwrap().content_range.as_deref(),
        Some("bytes 8192-9999/10000")
    );

    // Segunda reanudación concurrente: idempotente, sin escrituras nuevas.
    let writes = sink.writes();
    assert!(matches!(
        manager.resume("k", &mut fixture, &mut sink),
        Ok(ResumeOutcome::AlreadyComplete { .. })
    ));
    assert_eq!(sink.writes(), writes);
    assert_eq!(manager.offset("k"), Some(LEN));
}

#[test]
fn resume_survives_serialized_cut() {
    let mut fixture = LocalHttpFixture::new(LEN);
    let manager = ResumeManager::new("k", &fixture, CHUNK).unwrap();
    let mut partial = MemoryByteSink::default();
    let mut interrupted = ResumeManager::new("k", &fixture, CHUNK).unwrap();
    interrupted
        .interrupt("k", &fixture, &mut partial, 8192)
        .unwrap();
    let json = interrupted.store().to_json().unwrap();
    let mut restored =
        ResumeManager::from_store(HeaderStore::from_json(&json).unwrap(), CHUNK).unwrap();
    assert_eq!(restored.offset("k"), Some(8192));
    assert_eq!(manager.store().version(), restored.store().version());

    let outcome = restored.resume("k", &mut fixture, &mut partial).unwrap();
    assert!(matches!(outcome, ResumeOutcome::Completed { .. }));
    assert_eq!(partial.data(), fixture.bytes());
    assert_eq!(partial.sha256_hex(), fixture.sha256_hex());
    assert_eq!(restored.offset("k").unwrap(), partial.bytes_written());
    assert_eq!(fixture.requests(), &[Some((8192, 9999))]);
}

#[test]
fn resume_rejects_incoherent_content_range_without_writes() {
    let mut fixture = LocalHttpFixture::new(LEN);
    let mut manager = ResumeManager::new("k", &fixture, CHUNK).unwrap();
    let mut sink = MemoryByteSink::default();
    manager.interrupt("k", &fixture, &mut sink, 4096).unwrap();
    let prefix = sink.data().to_vec();
    let writes = sink.writes();

    *fixture.behavior_mut() = FixtureBehavior {
        content_range_override: Some("bytes 0-4095/10000".into()),
        ..FixtureBehavior::default()
    };
    let error = manager.resume("k", &mut fixture, &mut sink).unwrap_err();
    assert!(matches!(error, TransportError::Abort(_)));
    assert_eq!(sink.writes(), writes, "0 escrituras");
    assert_eq!(sink.data(), prefix.as_slice());
    assert_eq!(manager.offset("k"), Some(4096));
}

#[test]
fn content_range_parser_handles_unsatisfied_and_rejects_garbage() {
    assert_eq!(
        ContentRange::parse("bytes 0-4095/10000").unwrap(),
        ContentRange::Bytes {
            start: 0,
            end: 4095,
            total: 10000
        }
    );
    let unsatisfied = ContentRange::parse("bytes */10000").unwrap();
    assert_eq!(unsatisfied, ContentRange::Unsatisfied { total: 10000 });
    assert_eq!(unsatisfied.total(), 10000);
    assert_eq!(unsatisfied.start(), None);
    assert_eq!(unsatisfied.format(), "bytes */10000");
    for raw in [
        "",
        "items 0-1/2",
        "bytes 5-1/100",
        "bytes 0-100/100",
        "bytes 0-n/100",
    ] {
        assert!(matches!(
            ContentRange::parse(raw),
            Err(TransportError::Invalid(_))
        ));
    }
}
