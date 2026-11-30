-- 0001_init.down.sql — reversa estructural del esquema base.
-- NO borra archivos de biblioteca. El rollback operativo es conmutar a JSON y
-- eliminar el espejo; el JSON original permanece intacto (reconstruible).
DROP TRIGGER IF EXISTS trg_metrics_snapshot_no_delete;
DROP TRIGGER IF EXISTS trg_metrics_snapshot_no_update;
DROP TABLE IF EXISTS mirror_state;
DROP TABLE IF EXISTS conflict_event;
DROP TABLE IF EXISTS field_assertion;
DROP TABLE IF EXISTS recommendation;
DROP TABLE IF EXISTS play_event;
DROP TABLE IF EXISTS track_tag;
DROP TABLE IF EXISTS tag;
DROP TABLE IF EXISTS cover_art;
DROP TABLE IF EXISTS cue_point;
DROP TABLE IF EXISTS analysis_result;
DROP TABLE IF EXISTS metrics_snapshot;
DROP TABLE IF EXISTS downloaded_file;
DROP TABLE IF EXISTS sync_state;
DROP TABLE IF EXISTS playlist_track;
DROP TABLE IF EXISTS playlist;
DROP TABLE IF EXISTS source_ref;
DROP TABLE IF EXISTS track;
