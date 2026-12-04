// F2 wave 1 · seed idempotente desde `state.json` + blob
// `juicy_local_library_v1` + sidecars, SIN cutover del espejo SQLite.
// Esta API sólo LEE las fuentes que le pasan los llamadores: nunca escribe
// `state.json`, SharedPreferences ni `index.sqlite3` (F1-2).
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'assertions.dart';
import 'db/database.dart';
import 'models.dart';
import 'search.dart';

Future<SeedReport> seedFromSources(
  LocalDatabase db,
  SeedSources sources,
) async {
  final stateSha = sha256.convert(utf8.encode(sources.stateJson)).toString();
  final prefsSha = sources.prefsLibraryJson == null
      ? null
      : sha256.convert(utf8.encode(sources.prefsLibraryJson!)).toString();
  final now = DateTime.now().millisecondsSinceEpoch;

  return db.transaction(() async {
    final state = jsonDecode(sources.stateJson);
    if (state is! Map<String, dynamic>) {
      throw FormatException('state.json debe ser un objeto JSON');
    }
    Map<String, dynamic>? prefs;
    if (sources.prefsLibraryJson != null && sources.prefsLibraryJson!.isNotEmpty) {
      final decoded = jsonDecode(sources.prefsLibraryJson!);
      if (decoded is Map<String, dynamic>) prefs = decoded;
    }

    await _seedStatePlaylists(db, state, now);
    await _seedPrefsPlaylists(db, prefs, now);
    await _seedSidecars(db, sources.sidecars, now);
    await _seedLocalFiles(db, sources.localFiles, now);
    await _deriveFolders(db, now);

    final sync = await (db.select(db.deviceSyncState)
          ..where((s) => s.id.equals(1)))
        .getSingleOrNull();
    if (sync == null) {
      await db.into(db.deviceSyncState).insert(DeviceSyncStateCompanion.insert(
            id: const Value(1),
            mode: const Value('shadow'),
            stateJsonPath: Value(sources.stateJsonPath),
            stateJsonSha256: Value(stateSha),
            prefsKey: const Value('juicy_local_library_v1'),
            prefsSha256: Value(prefsSha),
            engineDbPath: Value(sources.engineDbPath),
            lastSeedAt: Value(now),
            note: const Value(
                'seed sin cutover: el motor sigue dueño de state.json'),
          ));
    }

    await reindexFts(db);
    await refreshCompleteness(db);

    final counts = <String, int>{};
    for (final table in [
      'tracks',
      'source_ref',
      'field_assertion',
      'field_effective',
      'conflict_event',
      'playlists',
      'playlist_track',
      'folders',
      'tags',
      'track_tag',
      'downloaded_file',
      'seed_map',
    ]) {
      final rows = await db.customSelect('SELECT COUNT(*) AS n FROM $table')
          .map((r) => r.read<int>('n'))
          .getSingle();
      counts[table] = rows;
    }
    final duplicates = await db
        .customSelect(
      'SELECT COUNT(*) AS n FROM (SELECT kind, native_id FROM source_ref '
      'GROUP BY kind, native_id HAVING COUNT(*) > 1)',
    )
        .map((r) => r.read<int>('n'))
        .getSingle();
    final modeRow = await db
        .customSelect('SELECT mode FROM device_sync_state WHERE id = 1')
        .map((r) => r.read<String>('mode'))
        .getSingle();

    return SeedReport(
      counts: counts,
      stateJsonSha256: stateSha,
      prefsSha256: prefsSha,
      seedMapSize: counts['seed_map'] ?? 0,
      duplicates: duplicates,
      mode: modeRow,
    );
  });
}

Future<void> _seedStatePlaylists(
  LocalDatabase db,
  Map<String, dynamic> state,
  int now,
) async {
  final playlists = state['playlists'];
  if (playlists is! List) return;
  for (final raw in playlists) {
    if (raw is! Map<String, dynamic>) continue;
    final playlistId = 'state:${raw['id'] ?? ''}';
    await _insertPlaylist(db,
        playlistId: playlistId,
        title: '${raw['title'] ?? ''}',
        sourceUrl: raw['url'] as String?,
        now: now);
    final originalIds = (raw['original_ids'] as List? ?? const <dynamic>[])
        .map((e) => e.toString())
        .toList();
    final tracks = raw['tracks'];
    if (tracks is! List) continue;
    for (var i = 0; i < tracks.length; i++) {
      final track = tracks[i];
      if (track is! Map<String, dynamic>) continue;
      final trackId = '${track['id'] ?? ''}';
      if (trackId.isEmpty) continue;
      final url = track['url'] as String?;
      final nativeId = _nativeId(url) ?? trackId;
      await _ensureTrack(db,
          trackId: trackId,
          title: '${track['title'] ?? ''}',
          channel: track['channel'] as String?,
          durationSecs: track['duration_secs'],
          publishedAt: track['published_at'] as String?,
          now: now);
      await _ensureSource(db,
          kind: 'youtube',
          nativeId: nativeId,
          trackId: trackId,
          url: url,
          channel: track['channel'] as String?,
          durationSecs: track['duration_secs'],
          publishedAt: track['published_at'] as String?,
          now: now);
      await _insertPlaylistTrack(db,
          playlistId: playlistId,
          trackId: trackId,
          position: i,
          originalPosition: i < originalIds.length ? i : i,
          now: now);
      await _insertSeedMap(db,
          source: 'state', sourceKey: '$playlistId:$trackId', trackId: trackId);
      await _seedUserFields(db, trackId, track, now);
    }
  }
}

Future<void> _seedPrefsPlaylists(
  LocalDatabase db,
  Map<String, dynamic>? prefs,
  int now,
) async {
  if (prefs == null) return;
  final playlists = prefs['playlists'];
  if (playlists is! List) return;
  for (final raw in playlists) {
    if (raw is! Map<String, dynamic>) continue;
    final playlistId = 'prefs:${raw['id'] ?? ''}';
    await _insertPlaylist(db,
        playlistId: playlistId,
        title: '${raw['title'] ?? raw['name'] ?? ''}',
        sourceUrl: raw['url'] as String?,
        now: now);
    final tracks = raw['tracks'];
    if (tracks is! List) continue;
    for (var i = 0; i < tracks.length; i++) {
      final track = tracks[i];
      if (track is! Map<String, dynamic>) continue;
      final trackId = '${track['id'] ?? ''}';
      if (trackId.isEmpty) continue;
      final url = track['url'] as String?;
      final nativeId = _nativeId(url) ?? trackId;
      await _ensureTrack(db,
          trackId: trackId,
          title: '${track['title'] ?? ''}',
          channel: track['channel'] as String?,
          durationSecs: track['duration_secs'] ?? track['durationMs'],
          now: now);
      await _ensureSource(db,
          kind: url != null ? 'import_url' : 'import',
          nativeId: nativeId,
          trackId: trackId,
          url: url,
          channel: track['channel'] as String?,
          durationSecs: track['duration_secs'] ?? track['durationMs'],
          now: now);
      await _insertPlaylistTrack(db,
          playlistId: playlistId,
          trackId: trackId,
          position: i,
          originalPosition: i,
          now: now);
      await _insertSeedMap(db,
          source: 'prefs', sourceKey: '$playlistId:$trackId', trackId: trackId);
      await _seedUserFields(db, trackId, track, now);
    }
  }
}

Future<void> _seedUserFields(
  LocalDatabase db,
  String trackId,
  Map<String, dynamic> track,
  int now,
) async {
  for (final field in const [
    'bpm',
    'musical_key',
    'genre',
    'notes',
    'tags',
    'cue_points',
    'energy',
  ]) {
    final value = track[field];
    if (value == null) continue;
    await applyAssertionInTx(
      db,
      AssertionInput(
        trackId: trackId,
        field: field,
        value: value,
        origin: 'user',
        confidence: 1.0,
        observedAt: 0,
      ),
    );
  }
  final autoTags = track['auto_tags'];
  if (autoTags is List) {
    for (final tag in autoTags) {
      if (tag == null) continue;
      await applyAssertionInTx(
        db,
        AssertionInput(
          trackId: trackId,
          field: 'tags',
          value: [tag.toString()],
          origin: 'heuristic',
          confidence: 0.4,
          observedAt: 0,
        ),
      );
    }
  }
}

Future<void> _seedSidecars(
  LocalDatabase db,
  Map<String, String> sidecars,
  int now,
) async {
  var seq = 0;
  for (final entry in sidecars.entries) {
    final decoded = jsonDecode(entry.value);
    if (decoded is! Map<String, dynamic>) continue;
    final trackId = (decoded['track_id'] ?? decoded['id'])?.toString();
    if (trackId == null || trackId.isEmpty) continue;
    final exists = await (db.select(db.tracks)
          ..where((t) => t.trackId.equals(trackId)))
        .getSingleOrNull();
    if (exists == null) continue;
    for (final key in const ['bpm', 'musical_key', 'genre', 'energy', 'notes']) {
      final raw = decoded[key];
      if (raw == null) continue;
      Object? value = raw;
      var confidence = 0.7;
      if (raw is Map<String, dynamic>) {
        value = raw['value'];
        confidence = (raw['confidence'] as num?)?.toDouble() ?? 0.7;
      }
      if (value == null) continue;
      await applyAssertionInTx(
        db,
        AssertionInput(
          trackId: trackId,
          field: key,
          value: value,
          origin: 'analysis',
          confidence: confidence,
          observedAt: seq,
        ),
      );
      seq++;
    }
  }
}

Future<void> _seedLocalFiles(
  LocalDatabase db,
  Map<String, LocalFileInfo> files,
  int now,
) async {
  for (final entry in files.entries) {
    final ref = await (db.select(db.sourceRef)
          ..where((s) => s.pathRel.equals(entry.key)))
      .getSingleOrNull();
    if (ref == null) continue;
    final status = ref.sha256 != null && ref.sha256 != entry.value.sha256
        ? 'stale'
        : entry.value.status;
    await markDownloaded(
      db,
      DownloadedInput(
        trackId: ref.trackId,
        pathRel: entry.key,
        sha256: entry.value.sha256,
        size: entry.value.size,
        kind: entry.value.kind,
        status: status,
        validatedAt: now,
      ),
    );
  }
}

Future<void> _deriveFolders(LocalDatabase db, int now) async {
  final refs = await (db.select(db.sourceRef)
        ..where((s) => s.pathRel.isNotNull()))
    .get();
  for (final ref in refs) {
    final path = ref.pathRel;
    if (path == null || path.isEmpty) continue;
    final parts = path.split(RegExp(r'[/\\]'))..removeLast();
    if (parts.isEmpty) continue;
    int? parent;
    var acc = <String>[];
    for (final segment in parts) {
      if (segment.isEmpty || segment == '.' || segment == '..') continue;
      acc.add(segment);
      final rel = acc.join('/');
      final existing = await (db.select(db.folders)
            ..where((f) => f.pathRel.equals(rel)))
          .getSingleOrNull();
      if (existing != null) {
        parent = existing.id;
      } else {
        parent = await ensureFolderPath(db, rel, now: now);
      }
    }
    if (parent != null) {
      await (db.into(db.folderTrack)).insert(
            FolderTrackCompanion.insert(
                folderId: parent, trackId: ref.trackId),
            mode: InsertMode.insertOrIgnore,
          );
    }
  }
}

/// Crea (si falta) la jerarquía de `path_rel` relativa y devuelve el folder
/// hoja. Prevención de ciclos: un padre nunca puede ser el propio nodo.
Future<int> ensureFolderPath(
  LocalDatabase db,
  String pathRel, {
  int? now,
}) async {
  final ts = now ?? DateTime.now().millisecondsSinceEpoch;
  final parts = pathRel.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) throw ArgumentError.value(pathRel, 'pathRel', 'ruta vacía');
  int? parent;
  final acc = <String>[];
  for (final part in parts) {
    if (part == '.' || part == '..') continue;
    acc.add(part);
    final rel = acc.join('/');
    var folder = await (db.select(db.folders)..where((f) => f.pathRel.equals(rel)))
        .getSingleOrNull();
    if (folder == null) {
      final id = await db.into(db.folders).insert(
            FoldersCompanion.insert(
              parentId: Value(parent),
              name: part,
              pathRel: rel,
              createdAt: ts,
              updatedAt: ts,
            ),
          );
      folder = Folder(
            id: id,
            parentId: parent,
            name: part,
            pathRel: rel,
            sortOrder: 0,
            createdAt: ts,
            updatedAt: ts,
          );
    }
    if (parent == folder.id) {
      throw StateError('folder_cycle: $rel');
    }
    parent = folder.id;
  }
  return parent!;
}

Future<void> _insertPlaylist(
  LocalDatabase db, {
  required String playlistId,
  required String title,
  String? sourceUrl,
  required int now,
}) async {
  await db.into(db.playlists).insert(
        PlaylistsCompanion.insert(
          playlistId: playlistId,
          title: title,
          kind: const Value('imported'),
          sourceUrl: Value(sourceUrl),
          createdAt: now,
          updatedAt: now,
        ),
        mode: InsertMode.insertOrIgnore,
      );
}

Future<void> _insertPlaylistTrack(
  LocalDatabase db, {
  required String playlistId,
  required String trackId,
  required int position,
  required int originalPosition,
  required int now,
}) async {
  await db.into(db.playlistTrack).insert(
        PlaylistTrackCompanion.insert(
          playlistId: playlistId,
          trackId: trackId,
          position: position,
          originalPosition: originalPosition,
          addedAt: Value(now),
        ),
        mode: InsertMode.insertOrIgnore,
      );
}

Future<void> _insertSeedMap(
  LocalDatabase db, {
  required String source,
  required String sourceKey,
  required String trackId,
}) async {
  await db.into(db.seedMap).insert(
        SeedMapCompanion.insert(
            source: source, sourceKey: sourceKey, trackId: trackId),
        mode: InsertMode.insertOrIgnore,
      );
}

Future<void> _ensureTrack(
  LocalDatabase db, {
  required String trackId,
  required String title,
  String? channel,
  Object? durationSecs,
  String? publishedAt,
  required int now,
}) async {
  final existing = await (db.select(db.tracks)
        ..where((t) => t.trackId.equals(trackId)))
      .getSingleOrNull();
  if (existing != null) return;
  await db.into(db.tracks).insert(
        TracksCompanion.insert(
          trackId: trackId,
          title: title,
          titleNorm: Value(_normalize(title)),
          channel: Value(channel),
          durationMs: Value(_durationMs(durationSecs)),
          publishedAt: Value(publishedAt),
          createdAt: now,
          updatedAt: now,
        ),
      );
}

Future<void> _ensureSource(
  LocalDatabase db, {
  required String kind,
  required String nativeId,
  required String trackId,
  String? url,
  String? channel,
  Object? durationSecs,
  String? publishedAt,
  required int now,
}) async {
  final sourceId = sha256.convert(utf8.encode('$kind|$nativeId')).toString();
  await db.into(db.sourceRef).insert(
        SourceRefCompanion.insert(
          sourceId: sourceId,
          trackId: trackId,
          kind: kind,
          nativeId: nativeId,
          url: Value(url),
          channel: Value(channel),
          durationMs: Value(_durationMs(durationSecs)),
          publishedAt: Value(publishedAt),
          observedAt: now,
          priority: const Value(5),
          isCanonical: const Value(1),
          isCurrent: const Value(1),
        ),
        mode: InsertMode.insertOrIgnore,
      );
}

int? _durationMs(Object? value) {
  if (value == null) return null;
  if (value is num) return (value * 1000).round();
  return int.tryParse(value.toString());
}

String? _nativeId(String? url) {
  if (url == null || url.isEmpty) return null;
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  final v = uri.queryParameters['v'];
  if (v != null && v.isNotEmpty) return v;
  if (uri.pathSegments.isNotEmpty) return uri.pathSegments.last;
  return null;
}

String _normalize(String value) {
  const accents = <String, String>{
    'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ñ': 'n', 'ü': 'u',
    'à': 'a', 'è': 'e', 'ì': 'i', 'ò': 'o', 'ù': 'u', 'ç': 'c',
  };
  var out = value.toLowerCase();
  accents.forEach((key, replacement) {
    out = out.replaceAll(key, replacement);
  });
  return out;
}
