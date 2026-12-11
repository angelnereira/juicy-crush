import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';

import '../music_lake.dart';
import 'db/database.dart';
import 'provenance.dart';
// Fachada de solo lectura: la búsqueda por metadata/letra vive en search.dart.
import 'search.dart' as search_api;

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
    this.lakeFileExists,
  });

  final String trackId;

  /// `present` / `absent` / `stale`; `null` = no hay fila `downloaded_file`.
  final String? downloadedStatus;

  /// `source_ref` que no es `youtube` con `path_rel` o `sha256` no vacíos.
  final bool localSourceRef;

  /// Job `import` en `queued`/`running` con la clave de idempotencia.
  final bool importInProgress;

  /// Existencia real del archivo dentro del MusicLake (ADR-00W). `null` =
  /// sin lake configurado (índice en memoria de tests o señales heredadas).
  final bool? lakeFileExists;

  /// La existencia real en el lake manda sobre cualquier señal; cuando no
  /// hay lake, la señal explícita de integridad manda sobre `source_ref`.
  bool get hasLocalFile => lakeFileExists ??
      (downloadedStatus != null
          ? downloadedStatus == 'present'
          : localSourceRef);
}

/// Función pura que combina copia local y marca de importación en curso.
/// Una copia ya disponible gana: reimportar no cambia el estado a `importing`.
LocalTrackStatus localTrackStatus(LocalTrackStatusFacts facts) {
  if (facts.hasLocalFile) return LocalTrackStatus.available;
  if (facts.importInProgress) return LocalTrackStatus.importing;
  return LocalTrackStatus.missing;
}

/// Señal honesta que ya trae el mapa de la pista cuando el índice no está
/// disponible (offline/pruebas): `files` no vacío o `downloaded` verdadero.
/// Única derivación offline; las pantallas no reimplementan la regla.
LocalTrackStatus derivedLocalTrackStatus(Map<String, dynamic>? track) {
  if (track == null) return LocalTrackStatus.missing;
  final files = track['files'] as List? ?? const <dynamic>[];
  return files.isNotEmpty || track['downloaded'] == true
      ? LocalTrackStatus.available
      : LocalTrackStatus.missing;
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
  LocalLibraryIndex._(this.db, {this.lake});

  /// Base inyectable para pruebas y operaciones offline; no altera el singleton.
  /// [lake] permite verificar la existencia real de los archivos sin plugins.
  LocalLibraryIndex.forTesting(this.db, {this.lake});

  static LocalLibraryIndex? _instance;

  static Future<LocalLibraryIndex> instance() async {
    if (_instance != null) return _instance!;
    final dir = await getApplicationDocumentsDirectory();
    _instance = LocalLibraryIndex._(
      LocalDatabase.forApp(supportDirectory: dir.path),
      lake: MusicLake(documentsPath: dir.path),
    );
    return _instance!;
  }

  final LocalDatabase db;

  /// Carpeta común del lake; `null` en índices sin sistema de archivos.
  final MusicLake? lake;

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
      lakeFileExists: _lakeExistence(file?.pathRel, refs),
    );
  }

  /// Sólo las rutas del lake se verifican contra el disco: una referencia
  /// heredada a otra carpeta conserva las señales D-F1-15 (sin `stat` por fila).
  bool? _lakeExistence(String? pathRel, List<SourceRefData> refs) {
    final lake = this.lake;
    if (lake == null) return null;
    final candidates = <String?>[
      pathRel,
      ...refs.where(_isLocalFileRef).map((r) => r.pathRel),
    ];
    for (final path in candidates) {
      if (path != null && lake.isLakePath(path)) return lake.exists(path);
    }
    return null;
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

  // ---------------------------------------------------------------------
  // Music Lake: una sola entrada física, referencias por ID (ADR-00W)
  // ---------------------------------------------------------------------

  /// Reconsilia una pista con el lake al importar/upsert una playlist.
  ///
  /// NO copia ni descarga audio: reutiliza `downloaded_file` y `source_ref`
  /// existentes y los apunta al `path_rel` canónico del lake. Si el hash ya
  /// pertenece a otra pista, reutiliza esa entrada y sólo añade una
  /// referencia (`source_ref`), nunca una segunda entrada física.
  Future<void> _registerLakeReference(Map<String, dynamic> track) async {
    final lake = this.lake;
    if (lake == null) return;
    final trackId = track['id']?.toString() ?? '';
    if (trackId.isEmpty) return;
    final title = track['title']?.toString() ?? trackId;
    final ext = _extOf(track);
    final ref = lake.reference(trackId, title: title, ext: ext);

    final file = await (db.select(db.downloadedFile)
          ..where((f) => f.trackId.equals(trackId)))
        .getSingleOrNull();
    final localRefs = (await (db.select(db.sourceRef)
          ..where((r) => r.trackId.equals(trackId)))
        .get())
        .where(_isLocalFileRef)
        .toList();
    final exists = lake.exists(ref.pathRel);
    // Una referencia de YouTube es descubrimiento/metadatos: sin evidencia
    // local no se registra ningún archivo (ADR-00Y, FR-002).
    if (!exists &&
        file == null &&
        localRefs.isEmpty &&
        !_declaresLocalFile(track)) {
      return;
    }

    final hash = _validHash(_hashOf(track, file, localRefs));
    final owner = hash == null ? null : await trackIdByHash(hash);
    if (owner != null && owner != trackId) {
      final ownerFile = await (db.select(db.downloadedFile)
            ..where((f) => f.trackId.equals(owner)))
          .getSingleOrNull();
      final ownerPath = ownerFile?.pathRel;
      if (ownerPath != null && lake.isLakePath(ownerPath)) {
        // Hash ya presente: cero copias nuevas, sólo otra referencia lógica.
        await _putLakeSourceRef(
          trackId,
          ownerPath,
          hash,
          nativeId: '$trackId|$ownerPath',
        );
        return;
      }
    }

    final absolute = lake.pathForRel(ref.pathRel);
    final size = exists
        ? await File(absolute).length()
        : (file?.size ?? _sizeOf(track) ?? 0);
    final status = exists ? 'present' : 'absent';
    final stamp = now;

    if (file != null) {
      await (db.update(db.downloadedFile)
            ..where((f) => f.trackId.equals(trackId)))
          .write(DownloadedFileCompanion(
        pathRel: Value(ref.pathRel),
        sha256: Value(hash ?? file.sha256),
        size: Value(size),
        status: Value(status),
        validatedAt: Value(stamp),
      ));
    } else {
      await db.into(db.downloadedFile).insert(
            DownloadedFileCompanion.insert(
              trackId: trackId,
              pathRel: ref.pathRel,
              sha256: Value(hash),
              size: size,
              kind: const Value('mp3'),
              status: Value(status),
              validatedAt: Value(stamp),
            ),
            mode: InsertMode.insertOrReplace,
          );
    }
    await _putLakeSourceRef(trackId, ref.pathRel, hash);
    // Una sola ruta canónica por pista: las referencias heredadas se resuelven
    // contra el lake en vez de apuntar a carpetas distintas.
    for (final legacy in localRefs) {
      if (legacy.pathRel == ref.pathRel) continue;
      await (db.update(db.sourceRef)
            ..where((r) => r.sourceId.equals(legacy.sourceId)))
          .write(SourceRefCompanion(
        pathRel: Value(ref.pathRel),
        sha256: Value(hash ?? legacy.sha256),
      ));
    }
  }

  /// `source_ref` determinista por (track, ruta canónica): repetir la
  /// importación no crea una segunda fila. [nativeId] distingue una
  /// referencia a una copia ajena del propio archivo canónico, respetando
  /// `UNIQUE(kind, native_id)` sin duplicar audio.
  Future<void> _putLakeSourceRef(
    String trackId,
    String pathRel,
    String? hash, {
    String? nativeId,
  }) async {
    final native = nativeId ?? pathRel;
    final sourceId = sha256
        .convert(utf8.encode('mp3_file|$trackId|$native'))
        .toString();
    await db.into(db.sourceRef).insert(
          SourceRefCompanion.insert(
            sourceId: sourceId,
            trackId: trackId,
            kind: 'mp3_file',
            nativeId: native,
            pathRel: Value(pathRel),
            sha256: Value(hash),
            observedAt: now,
            isCurrent: const Value(1),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  bool _declaresLocalFile(Map<String, dynamic> track) =>
      track['downloaded'] == true ||
      track['path_rel'] != null ||
      track['pathRel'] != null ||
      track['file_name'] != null ||
      track['sha256'] != null ||
      track['size'] != null;

  String? _hashOf(
    Map<String, dynamic> track,
    DownloadedFileData? file,
    List<SourceRefData> localRefs,
  ) {
    final declared = track['sha256'] ?? track['file_sha256'];
    if (declared != null) return declared.toString();
    if (file?.sha256 != null) return file!.sha256;
    for (final ref in localRefs) {
      if (ref.sha256 != null) return ref.sha256;
    }
    return null;
  }

  /// El esquema exige 64 caracteres hexadecimales; nada de hashes inventados.
  String? _validHash(String? value) {
    final hash = value?.trim().toLowerCase() ?? '';
    return RegExp(r'^[0-9a-f]{64}$').hasMatch(hash) ? hash : null;
  }

  int? _sizeOf(Map<String, dynamic> track) {
    final size = track['size'] ?? track['file_size'];
    return size is int ? size : (size is num ? size.toInt() : null);
  }

  /// Sólo extensiones de audio conocidas: un campo ajeno del track no debe
  /// cambiar el nombre canónico del lake.
  String _extOf(Map<String, dynamic> track) {
    final ext = (track['ext'] ?? track['file_ext'] ?? 'mp3')
        .toString()
        .replaceAll(RegExp(r'^\.+'), '')
        .toLowerCase();
    return RegExp(r'^(mp3|m4a|flac|wav|ogg|aac|aiff)$').hasMatch(ext)
        ? ext
        : 'mp3';
  }

  /// Consulta de deduplicación: el track que ya posee [sha256], si existe.
  /// Busca primero en `downloaded_file` y luego en `source_ref` locales.
  Future<String?> trackIdByHash(String sha256Hash) async {
    final hash = _validHash(sha256Hash);
    if (hash == null) return null;
    final files = await (db.select(db.downloadedFile)
          ..where((f) => f.sha256.equals(hash)))
        .get();
    if (files.isNotEmpty) return files.first.trackId;
    final refs = await (db.select(db.sourceRef)
          ..where((r) => r.sha256.equals(hash)))
        .get();
    for (final ref in refs) {
      if (_isLocalFileRef(ref)) return ref.trackId;
    }
    return null;
  }

  /// Índice `hash -> única referencia canónica` de las entradas del lake.
  /// Comprueba que un mismo contenido existe una sola vez físicamente.
  Future<Map<String, MusicLakeReference>> lakeHashIndex() async {
    final lake = this.lake;
    if (lake == null) return <String, MusicLakeReference>{};
    final rows = await db.select(db.downloadedFile).get();
    return lake.dedupeByHash(
      rows
          .where((r) => lake.isLakePath(r.pathRel))
          .map(
            (r) => MusicLakeReference(
              trackId: r.trackId,
              pathRel: r.pathRel,
              sha256: r.sha256,
            ),
          ),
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
      await _registerLakeReference(track);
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

  /// Búsqueda pública por metadata del lake: título, artista (`channel`),
  /// tags, notas, `path_rel` y letra cuando esté disponible.
  ///
  /// Fachada que REUTILIZA `search_api.searchMetadata` (data/search.dart, que
  /// ya cubre esos campos con FTS5 + `field_effective.lyrics`); [offset] y
  /// [limit] añaden paginación estable por relevancia sin tocar ese archivo.
  /// La letra es una extensión ya prevista: `MetadataHit.fields` la distingue.
  Future<List<search_api.MetadataHit>> searchMetadata(
    String query, {
    int limit = 20,
    int offset = 0,
  }) async {
    if (limit <= 0 || offset < 0 || query.trim().isEmpty) {
      return const <search_api.MetadataHit>[];
    }
    final hits = await search_api.searchMetadata(
      db,
      query,
      limit: offset + limit,
    );
    return hits.skip(offset).take(limit).toList();
  }

  /// Refresca el índice de metadata antes de buscar (FTS5 no admite upsert).
  Future<int> reindexMetadataSearch() => search_api.reindexFts(db);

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
