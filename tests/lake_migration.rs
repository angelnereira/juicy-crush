//! Migración a Music Lake: inventario, SHA-256, deduplicación, reescritura
//! portable, respaldo, idempotencia y rollback. Usa sólo la API pública.

use juicy_crush::export;
use juicy_crush::lake_migration::{
    self, MigrationPlan, AUDIO_EXTENSIONS, BACKUP_DIR, MIGRATION_REPORT_FILE, ROLLBACK_JOURNAL_FILE,
};
use juicy_crush::music_lake::{MusicLake, LAKE_DIR};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

const BYTES: &[u8] = b"contenido identico de una sola cancion local";
const A_REL: &str = "Boi Listen/01 - Boi Listen.mp3";
const B_REL: &str = "Slangs/01 - Boi Listen.mp3";
const SIDECAR_DIR: &str = "Dancehall Planet";

fn tmp() -> PathBuf {
    let dir = PathBuf::from("/tmp/opencode")
        .join(format!("juicy-lake-migration-{}", uuid::Uuid::new_v4()));
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn text(path: &Path) -> String {
    fs::read_to_string(path).unwrap()
}

fn json_file(path: &Path) -> Value {
    serde_json::from_str(&text(path)).unwrap()
}

fn pretty(value: &Value) -> String {
    serde_json::to_string_pretty(value).unwrap()
}

fn audio_count(dir: &Path) -> usize {
    let mut count = 0;
    let Ok(read) = fs::read_dir(dir) else {
        return 0;
    };
    for entry in read.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if entry.path().is_dir() {
            if name == LAKE_DIR || name == ".juicy-crush" {
                continue;
            }
            count += audio_count(&entry.path());
        } else if entry
            .path()
            .extension()
            .and_then(|e| e.to_str())
            .map(|e| AUDIO_EXTENSIONS.contains(&e.to_ascii_lowercase().as_str()))
            .unwrap_or(false)
        {
            count += 1;
        }
    }
    count
}

fn snapshot_texts(dir: &Path, rels: &[&str]) -> BTreeMap<String, String> {
    rels.iter()
        .map(|rel| (rel.to_string(), text(&dir.join(rel))))
        .collect()
}

struct Fixture {
    dir: PathBuf,
    state_path: PathBuf,
    hash: String,
    canonical: String,
    originals: BTreeMap<String, String>,
}

fn fixture() -> Fixture {
    let dir = tmp();
    fs::create_dir_all(dir.join("Boi Listen")).unwrap();
    fs::create_dir_all(dir.join("Slangs")).unwrap();
    fs::create_dir_all(dir.join(SIDECAR_DIR)).unwrap();
    fs::create_dir_all(dir.join(".juicy-crush")).unwrap();
    fs::write(dir.join(A_REL), BYTES).unwrap();
    fs::write(dir.join(B_REL), BYTES).unwrap();
    let hash = export::sha256_file(&dir.join(A_REL)).unwrap();
    let canonical = format!("{LAKE_DIR}/{hash}.mp3");
    let a_abs = dir.join(A_REL).to_string_lossy().into_owned();
    let b_abs = dir.join(B_REL).to_string_lossy().into_owned();

    // Índice de vínculos: dos Track IDs que referencian las dos copias.
    let mut links = export::LinkIndex::default();
    for (id, rel) in [("t1", A_REL), ("t2", B_REL)] {
        links.tracks.insert(
            id.into(),
            export::TrackLink {
                track_id: id.into(),
                file: rel.into(),
                sha256: hash.clone(),
                size: BYTES.len() as u64,
                source_refs: vec![export::SourceRef {
                    kind: "mp3_file".into(),
                    file: Some(rel.into()),
                    sha256: Some(hash.clone()),
                    size: Some(BYTES.len() as u64),
                    url: None,
                    added_at: 1,
                }],
                assertions: vec![],
                linked_at: 1,
            },
        );
    }
    export::write_link_index(&dir, &links).unwrap();

    // Sidecars con rutas absolutas, relativas y hashes: todos deben quedar
    // portables tras la migración.
    fs::write(
        dir.join(format!("{SIDECAR_DIR}/01 - Boi Listen.info.json")),
        pretty(&json!({
            "id": "t1", "title": "Boi Listen", "file": a_abs,
            "sha256": hash, "tags": ["favoritas"]
        })),
    )
    .unwrap();
    fs::write(
        dir.join(format!("{SIDECAR_DIR}/playlist.m3u8")),
        format!("#EXTM3U\n#EXTINF:153,Boi Listen\n{a_abs}\n"),
    )
    .unwrap();
    fs::write(
        dir.join(format!("{SIDECAR_DIR}/playlist.json")),
        pretty(&json!({
            "id": "p1", "title": "Dancehall Planet",
            "tracks": [{"index": 1, "id": "t1", "file": "01 - Boi Listen.mp3"}]
        })),
    )
    .unwrap();
    fs::write(
        dir.join(format!("{SIDECAR_DIR}/manifest.json")),
        pretty(&json!({"id": "p1", "track_count": 1, "tracks": []})),
    )
    .unwrap();
    fs::write(
        dir.join(format!("{SIDECAR_DIR}/integrity.json")),
        pretty(&json!({
            "dir": dir.join(SIDECAR_DIR).to_string_lossy().into_owned(),
            "verified": 1,
            "files": [{"path": a_abs, "sha256": hash, "size": BYTES.len()}]
        })),
    )
    .unwrap();

    let state_path = dir.join("state.json");
    fs::write(
        &state_path,
        pretty(&json!({
            "playlists": {"p1": {
                "id": "p1", "title": "Dancehall Planet",
                "tracks": [
                    {"id": "t1", "url": format!("file://{a_abs}")},
                    {"id": "t2", "url": format!("file://{b_abs}")}
                ]
            }}
        })),
    )
    .unwrap();

    let rels = [
        ".juicy-crush/links.json",
        "Dancehall Planet/01 - Boi Listen.info.json",
        "Dancehall Planet/playlist.m3u8",
        "Dancehall Planet/playlist.json",
        "Dancehall Planet/manifest.json",
        "Dancehall Planet/integrity.json",
        "state.json",
    ];
    let originals = snapshot_texts(&dir, &rels);
    Fixture {
        dir,
        state_path,
        hash,
        canonical,
        originals,
    }
}

fn assert_no_absolute(dir: &Path, rels: &[&str]) {
    let absolute = dir.to_string_lossy().into_owned();
    for rel in rels {
        let content = text(&dir.join(rel));
        assert!(
            !content.contains(&absolute),
            "{rel} conserva una ruta absoluta"
        );
        assert!(
            !content.starts_with("\"/"),
            "{rel} conserva una ruta absoluta"
        );
    }
}

#[test]
fn inventory_apply_idempotence_and_rollback() {
    let f = fixture();
    let dir = &f.dir;
    let lake = MusicLake::new(dir);

    // --- Inventario -------------------------------------------------------
    let plan: MigrationPlan = lake_migration::inventory(dir, dir).unwrap();
    assert_eq!(plan.audio.len(), 2);
    assert_eq!(plan.unique.len(), 1);
    assert_eq!(plan.duplicates_avoided, 1);
    assert_eq!(plan.unique[0].sha256, f.hash);
    assert_eq!(plan.unique[0].canonical_rel, f.canonical);
    assert_eq!(plan.unique[0].sources, vec![A_REL, B_REL]);
    assert_eq!(plan.references.len(), 2);
    let mut ids: Vec<_> = plan.references.iter().map(|r| r.track_id.clone()).collect();
    ids.sort();
    assert_eq!(ids, vec!["t1", "t2"]);
    assert!(plan
        .references
        .iter()
        .all(|r| r.canonical_rel == f.canonical));
    assert!(plan
        .files
        .iter()
        .all(|file| !Path::new(&file.path_rel).is_absolute()));
    let plan_json = serde_json::to_value(&plan).unwrap();
    assert_eq!(plan_json["duplicates_avoided"], 1);
    let captured: Vec<_> = plan
        .files
        .iter()
        .map(|file| file.path_rel.clone())
        .collect();
    for expected in [
        ".juicy-crush/links.json",
        "Dancehall Planet/01 - Boi Listen.info.json",
        "Dancehall Planet/playlist.m3u8",
        "Dancehall Planet/playlist.json",
        "Dancehall Planet/manifest.json",
        "Dancehall Planet/integrity.json",
    ] {
        assert!(captured.contains(&expected.to_string()), "falta {expected}");
    }

    // --- Aplicación ------------------------------------------------------
    let report = lake_migration::apply(&plan, &lake, dir, dir, Some(&f.state_path)).unwrap();
    assert_eq!(report.scanned, 2);
    assert_eq!(report.unique, 1);
    assert_eq!(report.duplicates_avoided, 1);
    assert_eq!(report.references, 2);
    assert_eq!(report.applied, 2);
    assert_eq!(report.errors, 0, "{:?}", report.error_messages);
    assert!(report.rewritten >= 6);

    let entries = lake.entries().unwrap();
    assert_eq!(entries.len(), 1, "una sola copia física");
    assert_eq!(entries[0].path_rel, f.canonical);
    assert_eq!(entries[0].sha256, f.hash);
    let physical: Vec<_> = fs::read_dir(lake.root())
        .unwrap()
        .flatten()
        .filter(|e| e.path().is_file())
        .collect();
    assert_eq!(physical.len(), 1);
    assert_eq!(
        export::sha256_file(&dir.join(&f.canonical)).unwrap(),
        f.hash
    );
    assert_eq!(lake.references().len(), 2);
    assert_eq!(lake.reference("t1").unwrap().sha256, f.hash);
    assert_eq!(lake.reference("t2").unwrap().path_rel, f.canonical);

    // Índices y sidecars reescritos a la ruta canónica relativa.
    let links = export::read_link_index(dir);
    assert_eq!(links.tracks.len(), 2, "sin vínculos huérfanos derivados");
    assert_eq!(links.tracks["t1"].file, f.canonical);
    assert_eq!(links.tracks["t2"].file, f.canonical);
    assert_eq!(
        links.tracks["t1"].source_refs[0].file.as_deref(),
        Some(f.canonical.as_str())
    );
    let info = json_file(&dir.join(format!("{SIDECAR_DIR}/01 - Boi Listen.info.json")));
    assert_eq!(info["file"], f.canonical);
    assert_eq!(info["sha256"], f.hash);
    let playlist = json_file(&dir.join(format!("{SIDECAR_DIR}/playlist.json")));
    assert_eq!(playlist["tracks"][0]["file"], f.canonical);
    let integrity = json_file(&dir.join(format!("{SIDECAR_DIR}/integrity.json")));
    assert_eq!(integrity["files"][0]["path"], f.canonical);
    assert_eq!(integrity["dir"], SIDECAR_DIR);
    let m3u = text(&dir.join(format!("{SIDECAR_DIR}/playlist.m3u8")));
    assert!(m3u.contains(&f.canonical));
    let state = json_file(&f.state_path);
    assert_eq!(
        state["playlists"]["p1"]["tracks"][0]["url"],
        format!("file://{}", f.canonical)
    );
    assert_eq!(
        state["playlists"]["p1"]["tracks"][1]["url"],
        format!("file://{}", f.canonical)
    );

    let rewritten: Vec<&str> = vec![
        ".juicy-crush/links.json",
        "Dancehall Planet/01 - Boi Listen.info.json",
        "Dancehall Planet/playlist.m3u8",
        "Dancehall Planet/playlist.json",
        "Dancehall Planet/manifest.json",
        "Dancehall Planet/integrity.json",
        "state.json",
        MIGRATION_REPORT_FILE,
    ];
    assert_no_absolute(dir, &rewritten);
    // El journal guarda el contenido original íntegro (incluidas las rutas
    // absolutas previas) porque es el rollback exacto; sus campos de ruta sí
    // son siempre relativos.
    let journal: Value = json_file(&dir.join(ROLLBACK_JOURNAL_FILE));
    for key in ["moved", "lake_entries"] {
        for value in journal[key].as_array().unwrap() {
            assert!(!Path::new(value.as_str().unwrap()).is_absolute());
        }
    }
    for file in journal["files"].as_array().unwrap() {
        assert!(!Path::new(file["path_rel"].as_str().unwrap()).is_absolute());
    }
    assert_eq!(journal["moved"].as_array().unwrap().len(), 2);
    assert_eq!(journal["lake_entries"].as_array().unwrap().len(), 1);

    // Ni audio duplicado en las carpetas de playlist ni originales borrados.
    assert_eq!(audio_count(dir), 0);
    for rel in [A_REL, B_REL] {
        let backup = dir.join(BACKUP_DIR).join(rel);
        assert!(backup.is_file(), "falta el respaldo de {rel}");
        assert_eq!(fs::read(&backup).unwrap(), BYTES);
    }
    assert!(dir.join(ROLLBACK_JOURNAL_FILE).is_file());
    let report_file = json_file(&dir.join(MIGRATION_REPORT_FILE));
    assert_eq!(report_file["applied"], 2);
    assert_eq!(report_file["errors"], 0);

    // --- Segunda ejecución: sin cambios ----------------------------------
    let journal_before = text(&dir.join(ROLLBACK_JOURNAL_FILE));
    let files_before = snapshot_texts(dir, &rewritten[..7]);
    let second_plan = lake_migration::inventory(dir, dir).unwrap();
    assert!(second_plan.audio.is_empty());
    assert!(second_plan.unique.is_empty());
    let second = lake_migration::apply(&second_plan, &lake, dir, dir, Some(&f.state_path)).unwrap();
    assert_eq!(second.applied, 0);
    assert_eq!(second.rewritten, 0);
    assert_eq!(second.errors, 0);
    assert_eq!(text(&dir.join(ROLLBACK_JOURNAL_FILE)), journal_before);
    assert_eq!(snapshot_texts(dir, &rewritten[..7]), files_before);
    assert_eq!(lake.entries().unwrap().len(), 1);
    assert_eq!(lake.references().len(), 2);

    // --- Rollback: todo vuelve a su sitio --------------------------------
    lake_migration::rollback(dir, dir).unwrap();
    assert_eq!(fs::read(dir.join(A_REL)).unwrap(), BYTES);
    assert_eq!(fs::read(dir.join(B_REL)).unwrap(), BYTES);
    assert!(!dir.join(BACKUP_DIR).exists());
    assert_eq!(snapshot_texts(dir, &rewritten[..7]), f.originals);
    assert!(lake.entries().unwrap().is_empty());
    assert!(lake.references().is_empty());
    assert!(!dir.join(ROLLBACK_JOURNAL_FILE).exists());
    assert_eq!(audio_count(dir), 2);
    // Rollback idempotente.
    lake_migration::rollback(dir, dir).unwrap();

    fs::remove_dir_all(dir).ok();
}

#[test]
fn without_links_uses_stable_hash_id_and_rollback_removes_created_index() {
    let dir = tmp();
    fs::create_dir_all(dir.join("Boi Listen")).unwrap();
    fs::write(dir.join(A_REL), BYTES).unwrap();
    let hash = export::sha256_file(&dir.join(A_REL)).unwrap();
    let canonical = format!("{LAKE_DIR}/{hash}.mp3");
    let state_path = dir.join("state.json");
    let state = pretty(&json!({
        "playlists": {"p1": {"tracks": [
            {"id": "t1", "url": format!("file://{}", dir.join(A_REL).to_string_lossy())}
        ]}}
    }));
    fs::write(&state_path, &state).unwrap();

    let lake = MusicLake::new(&dir);
    let plan = lake_migration::inventory(&dir, &dir).unwrap();
    assert_eq!(plan.references.len(), 1);
    assert_eq!(plan.references[0].track_id, format!("lake:{}", &hash[..16]));
    let report = lake_migration::apply(plan, &lake, &dir, &dir, Some(&state_path)).unwrap();
    assert_eq!(report.applied, 1);
    assert_eq!(report.errors, 0);
    assert_eq!(lake.references().len(), 1);
    assert_eq!(
        lake.reference(&format!("lake:{}", &hash[..16]))
            .unwrap()
            .path_rel,
        canonical
    );
    let links = export::read_link_index(&dir);
    assert_eq!(links.tracks.len(), 1);
    assert_eq!(links.tracks.values().next().unwrap().file, canonical);
    assert_eq!(
        json_file(&state_path)["playlists"]["p1"]["tracks"][0]["url"],
        format!("file://{canonical}")
    );

    lake_migration::rollback(&dir, &dir).unwrap();
    assert_eq!(text(&state_path), state);
    assert!(!dir.join(".juicy-crush/links.json").exists());
    assert!(!dir.join(".juicy-crush/lake-references.json").exists());
    assert_eq!(fs::read(dir.join(A_REL)).unwrap(), BYTES);
    assert!(lake.entries().unwrap().is_empty());

    fs::remove_dir_all(dir).ok();
}
