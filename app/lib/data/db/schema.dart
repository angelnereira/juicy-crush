// F2 wave 1 · SQL auxiliar del esquema v1 que drift no genera:
// índices compuestos/parciales, FTS5, triggers de `fts_dirty`, vista de
// completitud y SQL de reversión (`onDowngrade`, condición F1-5).
library;

/// Índices adicionales. Los UNIQUE de columna y PRIMARY KEY ya van en el DDL
/// generado por drift.
const String kCreateIndexes = r'''
CREATE INDEX IF NOT EXISTS idx_tracks_title_norm ON tracks(title_norm);
CREATE INDEX IF NOT EXISTS idx_tracks_updated_at ON tracks(updated_at);
CREATE INDEX IF NOT EXISTS idx_tracks_deleted_at ON tracks(deleted_at);
CREATE INDEX IF NOT EXISTS idx_tracks_folder_id ON tracks(folder_id);
CREATE INDEX IF NOT EXISTS idx_tracks_fts_dirty ON tracks(fts_dirty);
CREATE INDEX IF NOT EXISTS idx_tracks_completeness_dirty ON tracks(completeness_dirty);
CREATE UNIQUE INDEX IF NOT EXISTS uq_source_kind_native ON source_ref(kind, native_id);
CREATE INDEX IF NOT EXISTS idx_source_ref_track ON source_ref(track_id);
CREATE INDEX IF NOT EXISTS idx_source_ref_native ON source_ref(native_id);
CREATE INDEX IF NOT EXISTS idx_source_ref_sha256 ON source_ref(sha256);
CREATE INDEX IF NOT EXISTS idx_assertion_track_field ON field_assertion(track_id, field);
CREATE INDEX IF NOT EXISTS idx_assertion_track_field_superseded ON field_assertion(track_id, field, superseded);
CREATE INDEX IF NOT EXISTS idx_assertion_origin_confidence ON field_assertion(origin, confidence);
CREATE INDEX IF NOT EXISTS idx_effective_track ON field_effective(track_id);
CREATE INDEX IF NOT EXISTS idx_conflict_track_detected ON conflict_event(track_id, detected_at DESC);
CREATE INDEX IF NOT EXISTS idx_conflict_resolved ON conflict_event(resolved);
CREATE INDEX IF NOT EXISTS idx_folders_parent ON folders(parent_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_playlist_position ON playlist_track(playlist_id, position);
CREATE INDEX IF NOT EXISTS idx_playlist_track_track ON playlist_track(track_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_tags_namespace_label ON tags(namespace, label);
CREATE INDEX IF NOT EXISTS idx_track_tag_tag ON track_tag(tag_id);
CREATE INDEX IF NOT EXISTS idx_smart_rules_playlist_order ON smart_rules(playlist_id, sort_order);
CREATE UNIQUE INDEX IF NOT EXISTS uq_set_position ON set_track(set_id, position);
CREATE INDEX IF NOT EXISTS idx_set_track_track ON set_track(track_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_marker_slot ON markers(track_id, slot) WHERE slot IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_marker_track_position ON markers(track_id, position_ms);
CREATE INDEX IF NOT EXISTS idx_jobs_status_created ON jobs(status, created_at);
CREATE INDEX IF NOT EXISTS idx_jobs_kind ON jobs(kind);
CREATE INDEX IF NOT EXISTS idx_job_event_job_created ON job_event(job_id, created_at);
CREATE UNIQUE INDEX IF NOT EXISTS uq_downloaded_track_path ON downloaded_file(track_id, path_rel);
CREATE INDEX IF NOT EXISTS idx_downloaded_track ON downloaded_file(track_id);
CREATE INDEX IF NOT EXISTS idx_undo_log_batch_seq ON undo_log(batch_id, seq);
CREATE INDEX IF NOT EXISTS idx_seed_map_track ON seed_map(track_id);
CREATE INDEX IF NOT EXISTS idx_batch_log_created ON batch_log(created_at);
''';

/// FTS5 con dos tokenizadores. `rowid` = `tracks.id` (id interno, jamás
/// exportado). Condición F1-1: verificar tokenizadores en dispositivo.
const String kCreateFts = r'''
CREATE VIRTUAL TABLE IF NOT EXISTS fts_track USING fts5(
  title, channel, tags, notes, path_rel,
  tokenize = 'unicode61 remove_diacritics 2');
CREATE VIRTUAL TABLE IF NOT EXISTS fts_track_trigram USING fts5(
  title, channel, tags, notes, path_rel,
  tokenize = 'trigram');
''';

/// Marca `fts_dirty=1` sin recursión: las actualizaciones disparadas por los
/// propios triggers sólo tocan `fts_dirty`, que no está en la lista `OF`.
const String kCreateTriggers = r'''
CREATE TRIGGER IF NOT EXISTS trg_tracks_title_dirty AFTER UPDATE OF title, channel, deleted_at ON tracks
BEGIN UPDATE tracks SET fts_dirty = 1 WHERE id = NEW.id; END;
CREATE TRIGGER IF NOT EXISTS trg_field_assertion_dirty AFTER INSERT ON field_assertion
BEGIN UPDATE tracks SET fts_dirty = 1, completeness_dirty = 1 WHERE track_id = NEW.track_id; END;
CREATE TRIGGER IF NOT EXISTS trg_field_effective_dirty AFTER UPDATE ON field_effective
BEGIN UPDATE tracks SET fts_dirty = 1, completeness_dirty = 1 WHERE track_id = NEW.track_id; END;
CREATE TRIGGER IF NOT EXISTS trg_track_tag_insert_dirty AFTER INSERT ON track_tag
BEGIN UPDATE tracks SET fts_dirty = 1, completeness_dirty = 1 WHERE track_id = NEW.track_id; END;
CREATE TRIGGER IF NOT EXISTS trg_track_tag_delete_dirty AFTER DELETE ON track_tag
BEGIN UPDATE tracks SET fts_dirty = 1, completeness_dirty = 1 WHERE track_id = OLD.track_id; END;
CREATE TRIGGER IF NOT EXISTS trg_tags_update_dirty AFTER UPDATE OF label ON tags
BEGIN UPDATE tracks SET fts_dirty = 1 WHERE track_id IN (SELECT track_id FROM track_tag WHERE tag_id = NEW.tag_id); END;
CREATE TRIGGER IF NOT EXISTS trg_marker_dirty AFTER INSERT ON markers
BEGIN UPDATE tracks SET completeness_dirty = 1 WHERE track_id = NEW.track_id; END;
CREATE TRIGGER IF NOT EXISTS trg_cover_dirty AFTER INSERT ON cover_cache
BEGIN UPDATE tracks SET completeness_dirty = 1 WHERE track_id = NEW.track_id; END;
''';

/// Vista derivada única para «Por completar» (docs/f1/04-esquema-drift.md §8).
/// factor = 1.0 (user/source_canonical) | confidence (analysis/id3/youtube) |
/// confidence*0.5 (heuristic). `missing_required` = campo required con
/// origin != user o confidence < 0.8.
const String kCreateCompletenessView = r'''
CREATE VIEW IF NOT EXISTS v_track_completeness AS
WITH contrib AS (
  SELECT fe.track_id AS track_id, c.field AS field, c.weight AS weight,
         c.required AS required, fe.origin AS origin, fe.confidence AS confidence,
         CASE
           WHEN fe.origin IN ('user','source_canonical') THEN 1.0
           WHEN fe.origin IN ('analysis','id3','youtube') THEN COALESCE(fe.confidence, 0)
           WHEN fe.origin = 'heuristic' THEN COALESCE(fe.confidence, 0) * 0.5
           ELSE 0 END AS factor,
         CASE WHEN c.required = 1 AND (fe.origin <> 'user' OR COALESCE(fe.confidence, 0) < 0.8)
              THEN 1 ELSE 0 END AS bad
    FROM field_effective fe
    JOIN completeness_config c ON c.field = fe.field
   WHERE fe.value_json IS NOT NULL AND fe.value_json <> 'null'
  UNION ALL
  SELECT t.track_id, 'title', c.weight, c.required, 'source_canonical', 1.0, 1.0, 0
    FROM tracks t JOIN completeness_config c ON c.field = 'title'
   WHERE t.deleted_at IS NULL AND t.title <> ''
  UNION ALL
  SELECT t.track_id, 'source_ref', c.weight, c.required, 'source_canonical', 1.0, 1.0, 0
    FROM tracks t JOIN completeness_config c ON c.field = 'source_ref'
   WHERE t.deleted_at IS NULL AND EXISTS (SELECT 1 FROM source_ref s WHERE s.track_id = t.track_id)
  UNION ALL
  SELECT t.track_id, 'duration_ms', c.weight, c.required, 'source_canonical', 1.0, 1.0, 0
    FROM tracks t JOIN completeness_config c ON c.field = 'duration_ms'
   WHERE t.deleted_at IS NULL AND t.duration_ms IS NOT NULL
  UNION ALL
  SELECT m.track_id, 'marker', c.weight, c.required, 'user', 1.0, 1.0, 0
    FROM markers m JOIN completeness_config c ON c.field = 'marker'
    JOIN tracks t ON t.track_id = m.track_id
   WHERE t.deleted_at IS NULL
   GROUP BY m.track_id
  UNION ALL
  SELECT tt.track_id, 'manual_tag', c.weight, c.required, 'user', 1.0, 1.0, 0
    FROM track_tag tt JOIN completeness_config c ON c.field = 'manual_tag'
    JOIN tracks t ON t.track_id = tt.track_id
   WHERE tt.origin = 'user' AND t.deleted_at IS NULL
   GROUP BY tt.track_id
  UNION ALL
  SELECT cc.track_id, 'cover', c.weight, c.required, 'source_canonical', 1.0, 1.0, 0
    FROM cover_cache cc JOIN completeness_config c ON c.field = 'cover'
),
best AS (
  SELECT track_id, field, MAX(weight) AS weight, MAX(factor) AS factor, MAX(bad) AS bad
    FROM contrib GROUP BY track_id, field
)
SELECT t.track_id AS track_id,
       COALESCE((SELECT SUM(b.weight * b.factor) FROM best b WHERE b.track_id = t.track_id), 0) AS score,
       COALESCE((SELECT MAX(b.bad) FROM best b WHERE b.track_id = t.track_id), 0) AS missing_required,
       CASE WHEN COALESCE((SELECT SUM(b.weight * b.factor) FROM best b WHERE b.track_id = t.track_id), 0) < 70
              OR COALESCE((SELECT MAX(b.bad) FROM best b WHERE b.track_id = t.track_id), 0) = 1
            THEN 1 ELSE 0 END AS is_incomplete,
       t.updated_at AS computed_at
  FROM tracks t
 WHERE t.deleted_at IS NULL;
''';

/// Pesos iniciales (suma 100) y fila única de control shadow.
const String kSeedConfig = r'''
INSERT OR IGNORE INTO completeness_config(field, weight, required) VALUES
 ('title',10,0), ('source_ref',10,0), ('bpm',15,1), ('musical_key',15,1),
 ('energy',10,0), ('marker',15,1), ('manual_tag',10,0), ('cover',10,0),
 ('duration_ms',5,0);
INSERT OR IGNORE INTO device_sync_state(id, mode, note)
VALUES (1, 'shadow', 'Sin cutover: state.json y juicy_local_library_v1 siguen intactos');
''';

/// Reversión v1 -> 0. Nunca toca `state.json`, prefs ni `index.sqlite3`.
const String kDropAll = r'''
DROP VIEW IF EXISTS v_track_completeness;
DROP TRIGGER IF EXISTS trg_tracks_title_dirty;
DROP TRIGGER IF EXISTS trg_field_assertion_dirty;
DROP TRIGGER IF EXISTS trg_field_effective_dirty;
DROP TRIGGER IF EXISTS trg_track_tag_insert_dirty;
DROP TRIGGER IF EXISTS trg_track_tag_delete_dirty;
DROP TRIGGER IF EXISTS trg_tags_update_dirty;
DROP TRIGGER IF EXISTS trg_marker_dirty;
DROP TRIGGER IF EXISTS trg_cover_dirty;
DROP TABLE IF EXISTS fts_track;
DROP TABLE IF EXISTS fts_track_trigram;
DROP TABLE IF EXISTS chart_entries;
DROP TABLE IF EXISTS chart_snapshots;
DROP TABLE IF EXISTS media_metrics;
DROP TABLE IF EXISTS sync_state;
DROP TABLE IF EXISTS undo_event;
DROP TABLE IF EXISTS undo_log;
DROP TABLE IF EXISTS batch_log;
DROP TABLE IF EXISTS seed_map;
DROP TABLE IF EXISTS job_event;
DROP TABLE IF EXISTS jobs;
DROP TABLE IF EXISTS cover_cache;
DROP TABLE IF EXISTS downloaded_file;
DROP TABLE IF EXISTS markers;
DROP TABLE IF EXISTS set_track;
DROP TABLE IF EXISTS sets;
DROP TABLE IF EXISTS smart_rules;
DROP TABLE IF EXISTS track_tag;
DROP TABLE IF EXISTS tags;
DROP TABLE IF EXISTS playlist_track;
DROP TABLE IF EXISTS playlists;
DROP TABLE IF EXISTS folder_track;
DROP TABLE IF EXISTS folders;
DROP TABLE IF EXISTS conflict_event;
DROP TABLE IF EXISTS field_effective;
DROP TABLE IF EXISTS field_assertion;
DROP TABLE IF EXISTS track_provenance;
DROP TABLE IF EXISTS source_ref;
DROP TABLE IF EXISTS completeness_config;
DROP TABLE IF EXISTS device_sync_state;
DROP TABLE IF EXISTS tracks;
''';
