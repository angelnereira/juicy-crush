-- 0001_init.up.sql — esquema canónico local-first (shadow mirror).
-- Regla: la DB es un ÍNDICE del archivo MP3; el snapshot JSON sigue siendo la
-- fuente de verdad hasta un cutover aprobado por humano (D5). Nada aquí borra
-- archivos ni activa el cutover.

CREATE TABLE IF NOT EXISTS track (
    track_id        TEXT PRIMARY KEY,
    title           TEXT NOT NULL,
    title_norm      TEXT NOT NULL DEFAULT '',
    channel         TEXT,
    -- Duración siempre en milisegundos enteros.
    duration_ms     INTEGER,
    created_at      INTEGER NOT NULL,
    updated_at      INTEGER NOT NULL,
    user_edited_at  INTEGER,
    deleted_at      INTEGER,
    -- Inmutable; pertenece a la fuente declarada.
    published_at    TEXT,
    notes           TEXT,
    fts_dirty       INTEGER NOT NULL DEFAULT 1
);
CREATE INDEX IF NOT EXISTS idx_track_updated_at ON track(updated_at);
CREATE INDEX IF NOT EXISTS idx_track_title_norm ON track(title_norm);
CREATE INDEX IF NOT EXISTS idx_track_deleted_at ON track(deleted_at);

CREATE TABLE IF NOT EXISTS source_ref (
    source_id       TEXT PRIMARY KEY,
    track_id        TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    kind            TEXT NOT NULL CHECK (kind IN ('youtube', 'mp3_file', 'import')),
    native_id       TEXT NOT NULL,
    url             TEXT,
    path_rel        TEXT,
    channel         TEXT,
    duration_ms     INTEGER,
    published_at    TEXT,
    observed_at     INTEGER NOT NULL DEFAULT 0,
    -- 1=user, 2=source_canonical, 3=analysis, 4=id3, 5=youtube, 6=heuristic.
    priority        INTEGER NOT NULL DEFAULT 5,
    is_canonical    INTEGER NOT NULL DEFAULT 0 CHECK (is_canonical IN (0, 1)),
    -- Nunca contiene secretos: se sanea antes de insertar (S-1/S-2).
    raw_json        TEXT,
    UNIQUE (kind, native_id)
);
CREATE INDEX IF NOT EXISTS idx_source_ref_track ON source_ref(track_id);
CREATE INDEX IF NOT EXISTS idx_source_ref_native_id ON source_ref(native_id);
-- Búsqueda directa del track por native_id del MP3 (hash/ruta) sin crear
-- duplicados. UNIQUE(kind,native_id) ya provee el índice compuesto; este
-- índice explícito hace la intención consultable e independiente del kind.
CREATE INDEX IF NOT EXISTS idx_source_ref_kind_native ON source_ref(kind, native_id);

CREATE TABLE IF NOT EXISTS playlist (
    playlist_id     TEXT PRIMARY KEY,
    source_url      TEXT,
    title           TEXT NOT NULL,
    kind            TEXT NOT NULL DEFAULT 'playlist',
    channel         TEXT,
    updated_at      INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_playlist_source_url ON playlist(source_url);

CREATE TABLE IF NOT EXISTS playlist_track (
    playlist_id       TEXT NOT NULL REFERENCES playlist(playlist_id) ON DELETE CASCADE,
    track_id          TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    position          INTEGER NOT NULL,
    original_position INTEGER NOT NULL,
    PRIMARY KEY (playlist_id, track_id),
    UNIQUE (playlist_id, position)
);
CREATE INDEX IF NOT EXISTS idx_playlist_track_track ON playlist_track(track_id);

CREATE TABLE IF NOT EXISTS sync_state (
    playlist_id   TEXT PRIMARY KEY REFERENCES playlist(playlist_id) ON DELETE CASCADE,
    last_sync_at  INTEGER,
    watch_enabled INTEGER NOT NULL DEFAULT 0 CHECK (watch_enabled IN (0, 1)),
    known_ids     TEXT NOT NULL DEFAULT '[]',
    last_error    TEXT,
    version_token TEXT
);

CREATE TABLE IF NOT EXISTS downloaded_file (
    file_id     TEXT PRIMARY KEY,
    track_id    TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    -- 'max' y 'optimized' NO son duplicados lógicos: dos filas legítimas.
    kind        TEXT NOT NULL CHECK (kind IN ('max', 'optimized', 'user_import')),
    path_rel    TEXT NOT NULL,
    sha256      TEXT,
    present     INTEGER NOT NULL DEFAULT 0 CHECK (present IN (0, 1)),
    size_bytes  INTEGER,
    observed_at INTEGER NOT NULL DEFAULT 0,
    UNIQUE (track_id, kind),
    CHECK (present = 0 OR (sha256 IS NOT NULL AND length(sha256) = 64))
);
CREATE INDEX IF NOT EXISTS idx_downloaded_file_sha256 ON downloaded_file(sha256);

CREATE TABLE IF NOT EXISTS metrics_snapshot (
    snapshot_id    TEXT PRIMARY KEY,
    track_id       TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    source_ref_id  TEXT REFERENCES source_ref(source_id) ON DELETE SET NULL,
    fetched_at     INTEGER NOT NULL,
    view_count     INTEGER,
    like_count     INTEGER,
    chart_title    TEXT,
    chart_rank     INTEGER,
    trend_score    REAL,
    raw_json       TEXT,
    UNIQUE (track_id, source_ref_id, fetched_at)
);
CREATE INDEX IF NOT EXISTS idx_metrics_track_fetched
    ON metrics_snapshot(track_id, fetched_at DESC);

-- append-only: los snapshots se escriben una vez, nunca se mutan ni se podan
-- automáticamente (la retención la decide un humano, D5).
CREATE TRIGGER IF NOT EXISTS trg_metrics_snapshot_no_update
BEFORE UPDATE ON metrics_snapshot
BEGIN
    SELECT RAISE(ABORT, 'metrics_snapshot is append-only');
END;
CREATE TRIGGER IF NOT EXISTS trg_metrics_snapshot_no_delete
BEFORE DELETE ON metrics_snapshot
BEGIN
    SELECT RAISE(ABORT, 'metrics_snapshot is append-only');
END;

CREATE TABLE IF NOT EXISTS analysis_result (
    analysis_id    TEXT PRIMARY KEY,
    track_id       TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    analyzer       TEXT NOT NULL,
    version        TEXT NOT NULL,
    bpm            REAL,
    bpm_raw        REAL,
    bpm_multiplier REAL,
    key_camelot    TEXT,
    key_open       TEXT,
    key_original   TEXT,
    energy         REAL,
    confidence     REAL NOT NULL DEFAULT 0,
    peaks_json     TEXT,
    computed_at    INTEGER NOT NULL,
    UNIQUE (track_id, analyzer, version)
);
CREATE INDEX IF NOT EXISTS idx_analysis_track ON analysis_result(track_id);

-- Carátula local derivada del MP3 (nunca fetch remoto). Si el archivo no
-- trae carátula, NO hay fila: la UI usa el placeholder del tema.
CREATE TABLE IF NOT EXISTS cover_art (
    track_id   TEXT PRIMARY KEY REFERENCES track(track_id) ON DELETE CASCADE,
    path_rel   TEXT NOT NULL,
    sha256     TEXT NOT NULL CHECK (length(sha256) = 64),
    source     TEXT NOT NULL CHECK (source IN ('mp3_embedded', 'placeholder')),
    mime       TEXT,
    width      INTEGER,
    height     INTEGER,
    observed_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS cue_point (
    track_id    TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    slot        INTEGER NOT NULL CHECK (slot BETWEEN 1 AND 4),
    position_ms INTEGER NOT NULL,
    label       TEXT,
    hot_cue     INTEGER NOT NULL DEFAULT 0 CHECK (hot_cue IN (0, 1)),
    color       TEXT,
    -- Los cues son dominio del usuario; el análisis sólo sugiere.
    origin      TEXT NOT NULL DEFAULT 'user',
    PRIMARY KEY (track_id, slot)
);

CREATE TABLE IF NOT EXISTS tag (
    tag_id     TEXT PRIMARY KEY,
    namespace  TEXT NOT NULL CHECK (namespace IN ('user', 'auto', 'source')),
    label      TEXT NOT NULL,
    UNIQUE (namespace, label)
);

CREATE TABLE IF NOT EXISTS track_tag (
    track_id   TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    tag_id     TEXT NOT NULL REFERENCES tag(tag_id) ON DELETE CASCADE,
    confidence REAL NOT NULL DEFAULT 1.0,
    origin     TEXT NOT NULL DEFAULT 'user',
    PRIMARY KEY (track_id, tag_id)
);
CREATE INDEX IF NOT EXISTS idx_track_tag_tag ON track_tag(tag_id);

CREATE TABLE IF NOT EXISTS play_event (
    event_id          TEXT PRIMARY KEY,
    track_id          TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    played_at         INTEGER NOT NULL,
    completion_ratio  REAL,
    -- Seudónimo local; nunca un identificador de persona.
    session_id        TEXT
);
CREATE INDEX IF NOT EXISTS idx_play_event_track_played
    ON play_event(track_id, played_at DESC);

CREATE TABLE IF NOT EXISTS recommendation (
    rec_id         TEXT PRIMARY KEY,
    track_id       TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    score          REAL NOT NULL,
    model_version  TEXT NOT NULL,
    reason_codes   TEXT NOT NULL DEFAULT '[]',
    evidence_refs  TEXT NOT NULL DEFAULT '[]',
    feedback       TEXT,
    generated_at   INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_recommendation_track_generated
    ON recommendation(track_id, generated_at DESC);

-- Proveniencia: cada campo mutable se guarda como aserción. El valor perdedor
-- NUNCA se descarta: sigue vivo aquí y se referencia desde conflict_event.
CREATE TABLE IF NOT EXISTS field_assertion (
    assertion_id  TEXT PRIMARY KEY,
    track_id      TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    field         TEXT NOT NULL,
    -- JSON del valor (null = limpiar campo). Texto para admitir cualquier tipo.
    value         TEXT,
    origin        TEXT NOT NULL CHECK (origin IN
        ('user', 'source_canonical', 'analysis', 'id3', 'youtube', 'heuristic')),
    observed_at   INTEGER NOT NULL,
    confidence    REAL NOT NULL DEFAULT 0,
    -- Derivado de origin (y degradado si analysis confidence < 0.8).
    priority      INTEGER NOT NULL,
    superseded    INTEGER NOT NULL DEFAULT 0 CHECK (superseded IN (0, 1)),
    created_at    INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_assertion_track_field
    ON field_assertion(track_id, field);

CREATE TABLE IF NOT EXISTS conflict_event (
    conflict_id          TEXT PRIMARY KEY,
    track_id             TEXT NOT NULL REFERENCES track(track_id) ON DELETE CASCADE,
    field                TEXT NOT NULL,
    winner_assertion_id  TEXT REFERENCES field_assertion(assertion_id) ON DELETE SET NULL,
    -- IDs y valores de TODAS las aserciones perdedoras (auditoría / explicación UI).
    loser_assertion_ids  TEXT NOT NULL DEFAULT '[]',
    loser_values         TEXT NOT NULL DEFAULT '[]',
    reason               TEXT NOT NULL,
    resolved             INTEGER NOT NULL DEFAULT 0 CHECK (resolved IN (0, 1)),
    created_at           INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_conflict_track
    ON conflict_event(track_id, created_at DESC);

-- Control del espejo. mode='shadow' es el único estado operativo permitido
-- sin aprobación humana; el campo existe para leer el flag, nunca para
-- conmutarlo automáticamente.
CREATE TABLE IF NOT EXISTS mirror_state (
    id              INTEGER PRIMARY KEY CHECK (id = 1),
    source_json_path TEXT NOT NULL,
    source_sha256    TEXT NOT NULL,
    mode             TEXT NOT NULL DEFAULT 'shadow'
        CHECK (mode IN ('shadow', 'cutover')),
    migrated_at      INTEGER NOT NULL,
    last_verified_at INTEGER,
    note             TEXT
);
