import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';

import 'db/database.dart';
import 'provenance.dart';

/// Índice único Drift de pistas y playlists para consultas avanzadas.
/// Se alimenta desde `LocalLibrary` (JSON) pero permite filtros reales.
class LocalLibraryIndex {
  LocalLibraryIndex._(this.db);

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

  int get now => DateTime.now().millisecondsSinceEpoch;

  String _norm(String text) => text.trim().toLowerCase();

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
    _instance = null;
  }
}
