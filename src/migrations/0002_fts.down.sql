-- 0002_fts.down.sql — elimina sólo índices derivados.
-- Ninguna fila canónica (track, cue_point, source_ref, ...) se toca.
DROP TABLE IF EXISTS fts_track_trigram;
DROP TABLE IF EXISTS fts_track;
