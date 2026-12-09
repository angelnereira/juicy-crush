import 'dart:async';

import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';

import 'db/database.dart';
import 'provenance.dart';

/// Estado verificable de persistencia local de una pista.
///
/// `importing` es una **importación autorizada en curso**: ADR-00Y retiró la
/// descarga de audio desde YouTube, así que nunca significa «descargando».
enum LocalTrackStatus { missing, importing, available }

/// Señales leídas hoy del índice Drift. Ninguna de ellas se inventa:
/// `downloaded_file` es la señal durable D-F1-15 y `source_ref` guarda la
/// ruta/hash del archivo del usuario.
class LocalTrackStatusFacts {
  const LocalTrackStatusFacts({
    required this.trackId,
    this.downloadedStatus,
    this.localSourceRef = false,
    this.importInProgress = false,
  });

  final String trackId;

  /// `present` / `absent` / `stale`; `null` = no hay fila `downloaded_file`.
  final String? downloadedStatus;

  /// `source_ref` que no es `youtube` con `path_rel` o `sha256` no vacíos.
  final bool localSourceRef;

  /// Job `import` en `queued`/`running` con la clave de idempotencia.
  final bool importInProgress;

  /// La señal explícita de integridad manda sobre la referencia de origen.
  bool get hasLocalFile => downloadedStatus != null
      ? downloadedStatus == 'present'
      : localSourceRef;
}

/// Función pura que combina copia local y marca de importación en curso.
/// Una copia ya disponible gana: reimportar no cambia el estado a `importing`.
LocalTrackStatus localTrackStatus(LocalTrackStatusFacts facts) {
  if (facts.hasLocalFile) return LocalTrackStatus.available;
  if (facts.importInProgress) return LocalTrackStatus.importing;
  return LocalTrackStatus.missing;
}

/// Cambio publicado para que filas de lista y reproductor se actualicen.
class LocalTrackStatusEvent {
  const LocalTrackStatusEvent(this.trackId, this.status);

  final String trackId;
  final LocalTrackStatus status;
}

/// Índice único Drift de pistas y playlists para consultas avanzadas.
/// Se alimenta desde `LocalLibrary` (JSON) pero permite filtros reales.
class LocalLibraryIndex {
  LocalLibraryIndex._(this.db);

  /// Base inyectable para pruebas y operaciones offline; no altera el singleton.
  LocalLibraryIndex.forTesting(this.db);

  static LocalLibraryIndex? _instance;

  static Future<LocalLibraryIndex> instance() async {
    if (_instance != null) return _instance!;
    final dir = await getApplicationDocumentsDirectory();
    _instance = LocalLibraryIndex._(
      LocalDatabase.forApp(supportDirectory: dir.path),
    );
    return _instance!;
  }

  final LocalDatabase db;

  final StreamController<LocalTrackStatusEvent> _statusController =
      StreamController<LocalTrackStatusEvent>.broadcast();

  /// Notificaciones de cambio de estado por `trackId` (sin sondeo).
  Stream<LocalTrackStatusEvent> get statusChanges => _statusController.stream;

  /// Prefijo del job `import` usado como marca de «importación en curso».
  /// La columna `jobs.idempotency_key` es UNIQUE: repetir la importación
  /// reutiliza la misma fila en vez de crear duplicados.
  static const String importJobKind = 'import';
  static String importIdempotencyKey(String trackId) => 'local_import|$trackId';

  int get now => DateTime.now().millisecondsSinceEpoch;

  String _norm(String text) => text.trim().toLowerCase();

  String _importJobId(String trackId) => 'job:${importIdempotencyKey(trackId)}';

  // ---------------------------------------------------------------------
  // Estado de persistencia local (sólo señales reales del índice)
  // ---------------------------------------------------------------------

  /// Consulta las señales que sostienen el estado mostrado en la UI.
  Future<LocalTrackStatusFacts> factsOf(String trackId) async {
    final file = await (db.select(db.downloadedFile)
          ..where((f) => f.trackId.equals(trackId)))
        .getSingleOrNull();
    final refs = await (db.select(db.sourceRef)
          ..where((r) => r.trackId.equals(trackId)))
        .get();
    final key = importIdempotencyKey(trackId);
    final jobs = await (db.select(db.jobs)
          ..where((j) => j.kind.equals(importJobKind) & j.idempotencyKey.equals(key)))
        .get();
    return LocalTrackStatusFacts(
      trackId: trackId,
      downloadedStatus: file?.status,
      localSourceRef: refs.any(_isLocalFileRef),
      importInProgress: jobs.any(
        (j) => j.status == 'queued' || j.status == 'running',
      ),
    );
  }

  /// Una referencia de YouTube es descubrimiento/metadatos, NO audio local.
  bool _isLocalFileRef(SourceRefData ref) {
    if (ref.kind == 'youtube') return false;
    final path = ref.pathRel?.trim() ?? '';
    final hash = ref.sha256?.trim() ?? '';
    return path.isNotEmpty || hash.isNotEmpty;
  }

  Future<LocalTrackStatus> statusOf(String trackId) async =>
      localTrackStatus(await factsOf(trackId));

  /// Publica la marca de importación autorizada en curso. Idempotente.
  Future<void> beginImport(String trackId) async {
    if (trackId.isEmpty) return;
    final key = importIdempotencyKey(trackId);
    final stamp = now;
    await db.into(db.jobs).insert(
          JobsCompanion.insert(
            jobId: _importJobId(trackId),
            kind: importJobKind,
            status: 'running',
            payloadJson: Value(jsonEncode(<String, dynamic>{'track_id': trackId})),
            idempotencyKey: Value(key),
            createdAt: stamp,
            updatedAt: stamp,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    // Un reintento tras `done`/`canceled` reactiva LA MISMA fila.
    await (db.update(db.jobs)
          ..where((j) => j.kind.equals(importJobKind) & j.idempotencyKey.equals(key)))
        .write(JobsCompanion(
      status: const Value('running'),
      progress: const Value(0.0),
      finishedAt: const Value(null),
      error: const Value(null),
      updatedAt: Value(stamp),
    ));
    await _publish(trackId);
  }

  /// Registra el archivo ya importado: `downloaded_file.present` + `source_ref`
  /// con ruta/hash. Requiere evidencia real (`pathRel` y `size`); no descarga
  /// nada y no inventa un hash de audio cuando no se conoce.
  Future<void> finishImport(
    String trackId, {
    required String pathRel,
    required int size,
    String? fileSha256,
    String kind = 'mp3',
  }) async {
    if (trackId.isEmpty || pathRel.trim().isEmpty) return;
    await _ensureTrackRow(trackId);
    final stamp = now;
    await db.into(db.downloadedFile).insert(
          DownloadedFileCompanion.insert(
            trackId: trackId,
            pathRel: pathRel,
            sha256: Value(fileSha256),
            size: size,
            kind: Value(kind),
            status: const Value('present'),
            validatedAt: Value(stamp),
          ),
          mode: InsertMode.insertOrReplace,
        );
    final sourceId = sha256
        .convert(utf8.encode('mp3_file|$trackId|$pathRel'))
        .toString();
    await db.into(db.sourceRef).insert(
          SourceRefCompanion.insert(
            sourceId: sourceId,
            trackId: trackId,
            kind: 'mp3_file',
            nativeId: pathRel,
            pathRel: Value(pathRel),
            sha256: Value(fileSha256),
            observedAt: stamp,
            isCurrent: const Value(1),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    await _setJobStatus(trackId, 'done');
    await _publish(trackId);
  }

  /// Cancela la importación en curso sin tocar ningún archivo.
  Future<void> cancelImport(String trackId) async {
    await _setJobStatus(trackId, 'canceled', createIfMissing: false);
    await _publish(trackId);
  }

  /// Actualización por `trackId`. `available` exige evidencia del archivo;
  /// `missing` marca la señal durable como ausente, sin borrar referencias.
  Future<void> setStatus(
    String trackId,
    LocalTrackStatus status, {
    String? pathRel,
    int? size,
    String? fileSha256,
  }) async {
    switch (status) {
      case LocalTrackStatus.importing:
        await beginImport(trackId);
      case LocalTrackStatus.available:
        final path = pathRel?.trim();
        if (path == null || path.isEmpty || size == null) {
          throw ArgumentError(
            'Para «En el dispositivo» hacen falta pathRel y size reales.',
          );
        }
        await finishImport(
          trackId,
          pathRel: path,
          size: size,
          fileSha256: fileSha256,
        );
      case LocalTrackStatus.missing:
        await cancelImport(trackId);
        await _markMissing(trackId);
        await _publish(trackId);
    }
  }

  Future<void> _ensureTrackRow(String trackId) async {
    await db.into(db.tracks).insert(
          TracksCompanion.insert(
            trackId: trackId,
            title: trackId,
            createdAt: now,
            updatedAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  /// Señal durable de ausencia: nunca borra la referencia de origen ni el audio.
  Future<void> _markMissing(String trackId) async {
    final stamp = now;
    final existing = await (db.select(db.downloadedFile)
          ..where((f) => f.trackId.equals(trackId)))
        .getSingleOrNull();
    if (existing != null) {
      await (db.update(db.downloadedFile)
            ..where((f) => f.trackId.equals(trackId)))
          .write(DownloadedFileCompanion(
        status: const Value('absent'),
        validatedAt: Value(stamp),
      ));
      return;
    }
    // Si sólo había `source_ref` con ruta/hash, hace falta una señal explícita
    // para que la referencia no siga leyéndose como copia local presente.
    final refs = await (db.select(db.sourceRef)
          ..where((r) => r.trackId.equals(trackId)))
        .get();
    final localRefs = refs.where(_isLocalFileRef).toList();
    if (localRefs.isEmpty) return;
    await _ensureTrackRow(trackId);
    await db.into(db.downloadedFile).insert(
          DownloadedFileCompanion.insert(
            trackId: trackId,
            pathRel: localRefs.first.pathRel ?? '',
            size: 0,
            status: const Value('absent'),
            validatedAt: Value(stamp),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> _setJobStatus(
    String trackId,
    String status, {
    bool createIfMissing = true,
  }) async {
    final key = importIdempotencyKey(trackId);
    final stamp = now;
    if (createIfMissing) {
      await db.into(db.jobs).insert(
            JobsCompanion.insert(
              jobId: _importJobId(trackId),
              kind: importJobKind,
              status: status,
              idempotencyKey: Value(key),
              createdAt: stamp,
              updatedAt: stamp,
              finishedAt: Value(stamp),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    await (db.update(db.jobs)
          ..where((j) => j.kind.equals(importJobKind) & j.idempotencyKey.equals(key)))
        .write(JobsCompanion(
      status: Value(status),
      progress: Value(status == 'done' ? 1.0 : 0.0),
      finishedAt: Value(stamp),
      updatedAt: Value(stamp),
    ));
  }

  Future<void> _publish(String trackId) async {
    if (_statusController.isClosed) return;
    _statusController.add(LocalTrackStatusEvent(trackId, await statusOf(trackId)));
  }

  Future<void> _ensureTrack(Map<String, dynamic> track) async {
    final id = track['id']?.toString();
    if (id == null || id.isEmpty) return;
    final title = track['title']?.toString() ?? id;
    final existing = await (db.select(db.tracks)
          ..where((t) => t.trackId.equals(id)))
        .getSingleOrNull();
    if (existing == null) {
      await db.into(db.tracks).insert(
            TracksCompanion.insert(
              trackId: id,
              title: title,
              titleNorm: Value(_norm(title)),
              channel: Value(track['channel']?.toString()),
              durationMs: Value(
                track['duration_secs'] is int
                    ? track['duration_secs'] * 1000
                    : null,
              ),
              publishedAt: Value(track['published_at']?.toString()),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
    // FR-002: una referencia importada desde YouTube NO es un archivo
    // adquirido. Queda registrada como `youtube_reference` y sin licencia.
    await TrackProvenanceApi(db).put(
      id,
      originKind: 'youtube_reference',
    );
    final sourceId = sha256
        .convert(utf8.encode('youtube|$id'))
        .toString();
    await db.into(db.sourceRef).insert(
          SourceRefCompanion.insert(
            sourceId: sourceId,
            trackId: id,
            kind: 'youtube',
            nativeId: id,
            url: Value(track['url']?.toString()),
            channel: Value(track['channel']?.toString()),
            durationMs: Value(
              track['duration_secs'] is int
                  ? track['duration_secs'] * 1000
                  : null,
            ),
            publishedAt: Value(track['published_at']?.toString()),
            observedAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> importPlaylist(Map<String, dynamic> playlist) async {
    final id = playlist['id']?.toString();
    if (id == null || id.isEmpty) return;
    final title = playlist['title']?.toString() ?? id;
    final tracks = (playlist['tracks'] as List? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList();

    await db.into(db.playlists).insert(
          PlaylistsCompanion.insert(
            playlistId: id,
            title: title,
            kind: const Value('imported'),
            sourceUrl: Value(playlist['source_url']?.toString() ??
                playlist['url']?.toString()),
            createdAt: now,
            updatedAt: now,
          ),
          mode: InsertMode.insertOrReplace,
        );

    var position = 0;
    for (final track in tracks) {
      await _ensureTrack(track);
      position++;
      final trackId = track['id']!.toString();
      await db.into(db.playlistTrack).insert(
            PlaylistTrackCompanion.insert(
              playlistId: id,
              trackId: trackId,
              position: position,
              originalPosition: position,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
  }

  /// Consulta avanzada de la biblioteca local.
  Future<List<Track>> searchTracks({
    String query = '',
    int? bpmMin,
    int? bpmMax,
    String? musicalKey,
    String? tag,
    bool onlyDownloaded = false,
    int limit = 200,
  }) async {
    final select = db.select(db.tracks)..limit(limit);
    if (query.isNotEmpty) {
      final q = '%${_norm(query)}%';
      select.where(
        (t) => t.titleNorm.like(q) | t.channel.like(q),
      );
    }
    if (bpmMin != null || bpmMax != null) {
      final bpmValues = db.select(db.fieldEffective)
        ..where((f) => f.field.equals('bpm'));
      final ids = (await bpmValues.get())
          .where((f) {
            final value = f.valueJson;
            final bpm = value == null ? null : num.tryParse(value);
            if (bpm == null) return false;
            if (bpmMin != null && bpm < bpmMin) return false;
            if (bpmMax != null && bpm > bpmMax) return false;
            return true;
          })
          .map((f) => f.trackId)
          .toSet();
      select.where((t) => t.trackId.isIn(ids));
    }
    if (musicalKey != null && musicalKey.isNotEmpty) {
      final keyValues = db.select(db.fieldEffective)
        ..where((f) => f.field.equals('musical_key') &
            f.valueJson.equals(musicalKey));
      final ids = (await keyValues.get()).map((f) => f.trackId).toSet();
      select.where((t) => t.trackId.isIn(ids));
    }
    if (tag != null && tag.isNotEmpty) {
      final tagged = db.select(db.trackTag)
        ..where((t) => t.tagId.equals(tag));
      final ids = (await tagged.get()).map((row) => row.trackId).toSet();
      select.where((t) => t.trackId.isIn(ids));
    }
    if (onlyDownloaded) {
      final downloaded = db.select(db.downloadedFile)
        ..where((f) => f.status.equals('present'));
      final ids = (await downloaded.get()).map((f) => f.trackId).toSet();
      select.where((t) => t.trackId.isIn(ids));
    }
    return select.get();
  }

  Future<List<PlaylistTrackData>> playlistOrder(String playlistId) async {
    final rows = await (db.select(db.playlistTrack)
          ..where((t) => t.playlistId.equals(playlistId))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get();
    return rows;
  }

  Future<void> close() async {
    await db.close();
    await _statusController.close();
    _instance = null;
  }
}
