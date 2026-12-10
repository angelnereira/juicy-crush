// F2 wave 1 · esquema drift v1 (contrato docs/f1/04-esquema-drift.md §2 +
// enmienda D-F1-15). Todos los timestamps son epoch-ms; booleanos SQLite 0/1;
// los valores polimórficos se guardan como JSON en TEXT.
library;

import 'package:drift/drift.dart';

/// Identidad de la canción (no de la fuente).
class Tracks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get trackId => text().named('track_id').unique()();
  TextColumn get title => text()();
  TextColumn get titleNorm =>
      text().named('title_norm').withDefault(const Constant(''))();
  TextColumn get channel => text().nullable()();
  IntColumn get durationMs => integer().named('duration_ms').nullable()();
  TextColumn get publishedAt => text().named('published_at').nullable()();
  IntColumn get folderId => integer().named('folder_id').nullable().references(
        Folders,
        #id,
        onDelete: KeyAction.setNull,
      )();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
  IntColumn get userEditedAt => integer().named('user_edited_at').nullable()();
  IntColumn get deletedAt => integer().named('deleted_at').nullable()();
  IntColumn get ftsDirty =>
      integer().named('fts_dirty').withDefault(const Constant(1))();
  IntColumn get completenessDirty => integer()
      .named('completeness_dirty')
      .withDefault(const Constant(1))();
}

/// Una canción puede tener varias fuentes sin colapsarlas.
class SourceRef extends Table {
  TextColumn get sourceId => text().named('source_id')();
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  TextColumn get kind => text().customConstraint(
      "NOT NULL CHECK (kind IN ('youtube','mp3_file','import','import_url'))")();
  TextColumn get nativeId => text().named('native_id')();
  TextColumn get url => text().nullable()();
  TextColumn get pathRel => text().named('path_rel').nullable()();
  TextColumn get channel => text().nullable()();
  IntColumn get durationMs => integer().named('duration_ms').nullable()();
  TextColumn get publishedAt => text().named('published_at').nullable()();
  TextColumn get sha256 => text().nullable().customConstraint(
      'CHECK (sha256 IS NULL OR length(sha256) = 64)')();
  /// JSON saneado: nunca credenciales ni tokens (T10).
  TextColumn get rawJson => text().named('raw_json').nullable()();
  IntColumn get observedAt => integer().named('observed_at')();
  IntColumn get priority => integer().withDefault(const Constant(5))();
  IntColumn get isCanonical =>
      integer().named('is_canonical').withDefault(const Constant(0))();
  IntColumn get isCurrent =>
      integer().named('is_current').withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {sourceId};
}

/// Procedencia y confianza POR CAMPO. Append-only.
class FieldAssertion extends Table {
  TextColumn get assertionId => text().named('assertion_id')();
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  TextColumn get field => text()();
  /// `null` o el literal `null` significa «limpiar el campo».
  TextColumn get valueJson => text().named('value_json').nullable()();
  TextColumn get origin => text().customConstraint(
      "NOT NULL CHECK (origin IN ('user','source_canonical','analysis','id3','youtube','heuristic'))")();
  RealColumn get confidence => real().customConstraint(
      'NOT NULL CHECK (confidence >= 0 AND confidence <= 1)')();
  IntColumn get observedAt => integer().named('observed_at')();
  TextColumn get deviceId => text().named('device_id').nullable()();
  IntColumn get baseVersion => integer().named('base_version').nullable()();
  IntColumn get superseded => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {assertionId};
}

/// Valor vigente materializado. SÓLO se escribe desde `applyAssertion`.
class FieldEffective extends Table {
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  TextColumn get field => text()();
  TextColumn get valueJson => text().named('value_json').nullable()();
  TextColumn get origin => text()();
  RealColumn get confidence => real()();
  TextColumn get assertionId => text().named('assertion_id').nullable().references(
        FieldAssertion,
        #assertionId,
        onDelete: KeyAction.setNull,
      )();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {trackId, field};
}

/// Auditoría de todo descarte/decisión.
class ConflictEvent extends Table {
  TextColumn get conflictId => text().named('conflict_id')();
  TextColumn get trackId => text().named('track_id').nullable().references(
        Tracks,
        #trackId,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get field => text().nullable()();
  TextColumn get winnerAssertionId =>
      text().named('winner_assertion_id').nullable()();
  TextColumn get loserAssertionIds =>
      text().named('loser_assertion_ids').nullable()();
  TextColumn get loserValues => text().named('loser_values').nullable()();
  TextColumn get reason => text()();
  IntColumn get detectedAt => integer().named('detected_at')();
  IntColumn get resolved => integer().withDefault(const Constant(0))();
  TextColumn get resolution => text().nullable()();
  TextColumn get resolvedBy => text().named('resolved_by').nullable()();
  IntColumn get resolvedAt => integer().named('resolved_at').nullable()();

  @override
  Set<Column> get primaryKey => {conflictId};
}

/// Control shadow: `mode='cutover'` SOLO por decisión humana.
class DeviceSyncState extends Table {
  IntColumn get id => integer()();
  TextColumn get mode =>
      text().customConstraint(
          "NOT NULL DEFAULT 'shadow' CHECK (mode IN ('shadow','cutover'))")();
  TextColumn get stateJsonPath => text().named('state_json_path').nullable()();
  TextColumn get stateJsonSha256 =>
      text().named('state_json_sha256').nullable()();
  TextColumn get prefsKey => text().named('prefs_key').nullable()();
  TextColumn get prefsSha256 => text().named('prefs_sha256').nullable()();
  TextColumn get engineDbPath => text().named('engine_db_path').nullable()();
  IntColumn get lastSeedAt => integer().named('last_seed_at').nullable()();
  IntColumn get lastCompareAt => integer().named('last_compare_at').nullable()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Carpetas jerárquicas. Los ciclos se previenen en el DAO/servicio.
class Folders extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get parentId => integer().named('parent_id').nullable().customConstraint(
      'CHECK (parent_id IS NULL OR parent_id <> id)')();
  TextColumn get name => text()();
  TextColumn get pathRel => text().named('path_rel').unique()();
  IntColumn get sortOrder => integer().named('sort_order').withDefault(const Constant(0))();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
}

class FolderTrack extends Table {
  IntColumn get folderId => integer().named('folder_id').references(Folders, #id,
      onDelete: KeyAction.cascade)();
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {folderId, trackId};
}

class Playlists extends Table {
  TextColumn get playlistId => text().named('playlist_id')();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get kind => text().customConstraint(
      "NOT NULL DEFAULT 'manual' CHECK (kind IN ('manual','smart','imported'))")();
  TextColumn get sourceUrl => text().named('source_url').nullable()();
  TextColumn get sourceRefId => text().named('source_ref_id').nullable().references(
        SourceRef,
        #sourceId,
        onDelete: KeyAction.setNull,
      )();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
  IntColumn get deletedAt => integer().named('deleted_at').nullable()();

  @override
  Set<Column> get primaryKey => {playlistId};
}

class PlaylistTrack extends Table {
  TextColumn get playlistId => text().named('playlist_id').references(
        Playlists,
        #playlistId,
        onDelete: KeyAction.cascade,
      )();
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  IntColumn get originalPosition => integer().named('original_position')();
  IntColumn get addedAt => integer().named('added_at').nullable()();
  TextColumn get addedBy => text().named('added_by').nullable()();

  @override
  Set<Column> get primaryKey => {playlistId, trackId};
}

class Tags extends Table {
  TextColumn get tagId => text().named('tag_id')();
  TextColumn get namespace => text().customConstraint(
      "NOT NULL CHECK (namespace IN ('user','auto','source'))")();
  TextColumn get label => text()();
  TextColumn get color => text().nullable()();

  @override
  Set<Column> get primaryKey => {tagId};
}

class TrackTag extends Table {
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  TextColumn get tagId => text().named('tag_id').references(Tags, #tagId,
      onDelete: KeyAction.cascade)();
  TextColumn get origin => text().nullable()();
  RealColumn get confidence => real().nullable()();
  TextColumn get assertionId => text().named('assertion_id').nullable().references(
        FieldAssertion,
        #assertionId,
        onDelete: KeyAction.setNull,
      )();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {trackId, tagId};
}

class SmartRules extends Table {
  TextColumn get ruleId => text().named('rule_id')();
  TextColumn get playlistId => text().named('playlist_id').references(
        Playlists,
        #playlistId,
        onDelete: KeyAction.cascade,
      )();
  TextColumn get field => text()();
  TextColumn get op => text().customConstraint(
      "NOT NULL CHECK (op IN ('eq','neq','gt','gte','lt','lte','between','contains','in','is_null'))")();
  TextColumn get valueJson => text().named('value_json')();
  // Nombre SQL `join`; se escribe entre comillas en el DDL generado.
  TextColumn get joinOp => text().named('join').customConstraint(
      "NOT NULL DEFAULT 'AND' CHECK (\"join\" IN ('AND','OR'))")();
  IntColumn get negate => integer().withDefault(const Constant(0))();
  IntColumn get sortOrder => integer().named('sort_order')();
  IntColumn get enabled => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {ruleId};
}

@DataClassName('DJSet')
class Sets extends Table {
  TextColumn get setId => text().named('set_id')();
  TextColumn get name => text()();
  TextColumn get notes => text().nullable()();
  IntColumn get targetDurationMs =>
      integer().named('target_duration_ms').nullable()();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
  IntColumn get deletedAt => integer().named('deleted_at').nullable()();
  TextColumn get exportPathRel => text().named('export_path_rel').nullable()();

  @override
  Set<Column> get primaryKey => {setId};
}

@DataClassName('DJSetTrack')
class SetTracks extends Table {
  @override
  String get tableName => 'set_track';

  TextColumn get setId => text().named('set_id').references(Sets, #setId,
      onDelete: KeyAction.cascade)();
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  IntColumn get entryMs => integer().named('entry_ms').withDefault(const Constant(0))();
  IntColumn get exitMs => integer().named('exit_ms').nullable()();
  RealColumn get deltaBpm => real().named('delta_bpm').nullable()();
  TextColumn get camelotFrom => text().named('camelot_from').nullable()();
  TextColumn get camelotTo => text().named('camelot_to').nullable()();
  RealColumn get compatibility =>
      real().nullable().customConstraint('CHECK (compatibility IS NULL OR (compatibility >= -1 AND compatibility <= 1))')();
  RealColumn get energyFrom => real().named('energy_from').nullable().customConstraint(
      'CHECK (energy_from IS NULL OR (energy_from >= 0 AND energy_from <= 100))')();
  RealColumn get energyTo => real().named('energy_to').nullable().customConstraint(
      'CHECK (energy_to IS NULL OR (energy_to >= 0 AND energy_to <= 100))')();
  TextColumn get transitionNote => text().named('transition_note').nullable()();
  IntColumn get addedAt => integer().named('added_at').nullable()();

  @override
  Set<Column> get primaryKey => {setId, trackId};
}

class Markers extends Table {
  TextColumn get markerId => text().named('marker_id')();
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  IntColumn get slot => integer().nullable().customConstraint(
      'CHECK (slot IS NULL OR (slot BETWEEN 1 AND 4))')();
  IntColumn get positionMs => integer().named('position_ms')();
  TextColumn get label => text().nullable()();
  IntColumn get hotCue => integer().named('hot_cue').withDefault(const Constant(0))();
  TextColumn get color => text().nullable()();
  TextColumn get origin => text().nullable()();
  RealColumn get confidence => real().nullable()();
  TextColumn get assertionId => text().named('assertion_id').nullable().references(
        FieldAssertion,
        #assertionId,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get peaksRef => text().named('peaks_ref').nullable()();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {markerId};
}

class Jobs extends Table {
  TextColumn get jobId => text().named('job_id')();
  TextColumn get kind => text().customConstraint(
      "NOT NULL CHECK (kind IN ('import','analyze','id3_write','sidecar_write','fts_reindex','smart_refresh','set_export','seed'))")();
  TextColumn get status => text().customConstraint(
      "NOT NULL CHECK (status IN ('queued','running','done','failed','canceled'))")();
  TextColumn get payloadJson => text().named('payload_json').nullable()();
  RealColumn get progress => real().withDefault(const Constant(0))();
  IntColumn get attempt => integer().withDefault(const Constant(0))();
  IntColumn get maxAttempts => integer().named('max_attempts').withDefault(const Constant(3))();
  TextColumn get idempotencyKey =>
      text().named('idempotency_key').nullable().unique()();
  TextColumn get error => text().nullable()();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
  IntColumn get finishedAt => integer().named('finished_at').nullable()();

  @override
  Set<Column> get primaryKey => {jobId};
}

class JobEvent extends Table {
  TextColumn get eventId => text().named('event_id')();
  TextColumn get jobId => text().named('job_id').references(Jobs, #jobId,
      onDelete: KeyAction.cascade)();
  TextColumn get level => text()();
  TextColumn get message => text()();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {eventId};
}

class CoverCache extends Table {
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  TextColumn get pathRel => text().named('path_rel')();
  TextColumn get sha256 => text().customConstraint('NOT NULL CHECK (length(sha256) = 64)')();
  TextColumn get source => text().customConstraint(
      "NOT NULL CHECK (source IN ('mp3_embedded','file','generated','placeholder'))")();
  TextColumn get mime => text().nullable()();
  IntColumn get width => integer().nullable()();
  IntColumn get height => integer().nullable()();
  IntColumn get dominantColor => integer().named('dominant_color').nullable()();
  BlobColumn get bytes => blob().nullable()();
  IntColumn get observedAt => integer().named('observed_at')();

  @override
  Set<Column> get primaryKey => {trackId};
}

class CompletenessConfig extends Table {
  TextColumn get field => text()();
  IntColumn get weight => integer()();
  IntColumn get required => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {field};
}

/// D-F1-15: señal durable de archivo local (evita un `stat` por fila).
class DownloadedFile extends Table {
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  TextColumn get pathRel => text().named('path_rel')();
  TextColumn get sha256 => text().nullable().customConstraint(
      'CHECK (sha256 IS NULL OR length(sha256) = 64)')();
  IntColumn get size => integer()();
  TextColumn get kind => text().withDefault(const Constant('mp3'))();
  TextColumn get status => text().customConstraint(
      "NOT NULL DEFAULT 'present' CHECK (status IN ('present','absent','stale'))")();
  IntColumn get validatedAt => integer().named('validated_at').nullable()();

  @override
  Set<Column> get primaryKey => {trackId};
}

/// Inversa de cada operación `origin=user`, agrupada por lote.
class UndoLog extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get batchId => text().named('batch_id')();
  IntColumn get seq => integer()();
  TextColumn get trackId => text().named('track_id')();
  TextColumn get field => text()();
  TextColumn get previousAssertionId =>
      text().named('previous_assertion_id').nullable()();
  TextColumn get previousValueJson =>
      text().named('previous_value_json').nullable()();
  TextColumn get previousOrigin => text().named('previous_origin').nullable()();
  RealColumn get previousConfidence =>
      real().named('previous_confidence').nullable()();
  TextColumn get newAssertionId => text().named('new_assertion_id')();
  IntColumn get createdAt => integer().named('created_at')();
}

class UndoEvent extends Table {
  TextColumn get eventId => text().named('event_id')();
  TextColumn get batchId => text().named('batch_id')();
  TextColumn get kind => text()();
  TextColumn get detail => text().nullable()();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {eventId};
}

/// Idempotencia del seed: `old_id -> track_id` por fuente.
class SeedMap extends Table {
  TextColumn get source => text()();
  TextColumn get sourceKey => text().named('source_key')();
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {source, sourceKey};
}

class BatchLog extends Table {
  TextColumn get batchId => text().named('batch_id')();
  TextColumn get kind => text()();
  TextColumn get origin => text()();
  IntColumn get undoable => integer()();
  TextColumn get status => text().withDefault(const Constant('open'))();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {batchId};
}

/// FR-002: procedencia y derechos de la copia local.
///
/// `unknown` + sin licencia es el valor por defecto y significa
/// «no adquirida»: el servicio de adquisición decide con política
/// deny-by-default. Esta tabla NO es un permiso.
class TrackProvenance extends Table {
  TextColumn get trackId => text().named('track_id').references(Tracks, #trackId,
      onDelete: KeyAction.cascade)();
  TextColumn get originKind => text().named('origin_kind')();
  TextColumn get license => text().nullable()();
  TextColumn get authorizationRef => text().named('authorization_ref').nullable()();
  IntColumn get acquiredAt => integer().named('acquired_at').nullable()();

  @override
  Set<Column> get primaryKey => {trackId};
}

/// D-MET-04/05 (esquema v3): snapshots fechados de charts. La posición es una
/// señal declarada de la fuente configurada; jamás se deriva de `view_count`.
class ChartSnapshots extends Table {
  TextColumn get id => text()();
  TextColumn get chartType => text().named('chart_type')();
  TextColumn get regionCode => text().named('region_code')();
  TextColumn get categoryId => text().named('category_id').nullable()();
  IntColumn get fetchedAt => integer().named('fetched_at')();
  TextColumn get etag => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Entradas de un snapshot con su movimiento contra el ciclo anterior.
class ChartEntries extends Table {
  TextColumn get snapshotId => text().named('snapshot_id').references(
        ChartSnapshots,
        #id,
        onDelete: KeyAction.cascade,
      )();
  IntColumn get rank => integer()();
  IntColumn get rankDelta => integer().named('rank_delta').nullable()();
  TextColumn get entityId => text().named('entity_id')();
  TextColumn get title => text()();
  TextColumn get artistOrChannel =>
      text().named('artist_or_channel').nullable()();
  TextColumn get thumbnailUrl => text().named('thumbnail_url').nullable()();

  @override
  Set<Column> get primaryKey => {snapshotId, rank};
}

/// Métricas públicas por entidad (audiencia mensual a nivel de artista en
/// `monthlyAudience`). Sincaducidad: se purga a los 30 días (D-MET-04).
class MediaMetrics extends Table {
  TextColumn get entityId => text().named('entity_id').references(
        Tracks,
        #trackId,
        onDelete: KeyAction.cascade,
      )();
  IntColumn get viewCount => integer().named('view_count').nullable()();
  IntColumn get likeCount => integer().named('like_count').nullable()();
  IntColumn get commentCount => integer().named('comment_count').nullable()();
  IntColumn get monthlyAudience =>
      integer().named('monthly_audience').nullable()();
  IntColumn get metricsUpdatedAt =>
      integer().named('metrics_updated_at')();

  @override
  Set<Column> get primaryKey => {entityId};
}

/// Estado de sincronización por clave (`PA:most_popular`): cursor del último
/// snapshot aplicado, cuándo y su TTL para stale-while-revalidate.
class SyncState extends Table {
  TextColumn get syncKey => text().named('sync_key')();
  IntColumn get lastCursor => integer().named('last_cursor')();
  IntColumn get lastSyncedAt => integer().named('last_synced_at')();
  IntColumn get ttlSeconds => integer().named('ttl_seconds')();

  @override
  Set<Column> get primaryKey => {syncKey};
}
