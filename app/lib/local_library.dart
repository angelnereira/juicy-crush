import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import 'data/library_index.dart';
import 'data/search.dart' show MetadataHit;
import 'music_lake.dart';

// Las pantallas consultan el estado desde la fachada de la biblioteca.
export 'data/library_index.dart'
    show
        LocalTrackStatus,
        LocalTrackStatusFacts,
        LocalTrackStatusEvent,
        localTrackStatus;

/// Nombre de archivo canónico y estable en el MusicLake (ADR-00W).
/// No depende de la posición en la playlist: evita duplicados al reordenar.
/// Delegamos en la regla única del lake para que `file_name` y `path_rel`
/// describan siempre el mismo archivo físico.
String canonicalAudioFileName(Map<String, dynamic> track) {
  final id = track['id']?.toString() ?? 'unknown';
  final title = track['title']?.toString() ?? id;
  return MusicLake.canonicalFileName(id, title);
}

/// Biblioteca persistida en el dispositivo, sin servidor central.
class LocalLibrary {
  /// [index] permite inyectar el índice Drift en pruebas sin plugins.
  LocalLibrary({LocalLibraryIndex? index}) : _indexOverride = index;

  static const _key = 'juicy_local_library_v1';

  final LocalLibraryIndex? _indexOverride;

  /// Falla de forma aislada: sin índice, el estado por defecto es `missing`.
  Future<LocalLibraryIndex?> _index() async {
    final injected = _indexOverride;
    if (injected != null) return injected;
    try {
      return await LocalLibraryIndex.instance();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return {'playlists': <dynamic>[]};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {'playlists': <dynamic>[]};
  }

  Future<void> _write(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data));
  }

  Future<List<dynamic>> playlists() async {
    final data = await _read();
    return List<dynamic>.from(data['playlists'] ?? const <dynamic>[]);
  }

  /// Inserta o actualiza una playlist SIN duplicar pistas por ID de vídeo.
  /// Conserva orden, metadata DJ y etiquetas ya existentes; añade sólo lo nuevo.
  Future<void> upsertPlaylist(Map<String, dynamic> playlist) async {
    final data = await _read();
    final list = List<Map<String, dynamic>>.from(
      (data['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    final id = playlist['id']?.toString() ?? '';
    final index = list.indexWhere((p) => p['id']?.toString() == id);

    final incoming = (playlist['tracks'] as List? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList();
    final seen = <String>{};
    final tracks = <Map<String, dynamic>>[];
    for (final track in incoming) {
      final trackId = track['id']?.toString();
      if (trackId == null || trackId.isEmpty || seen.contains(trackId)) {
        continue;
      }
      seen.add(trackId);
      final previous = index >= 0
          ? (list[index]['tracks'] as List? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .cast<Map<String, dynamic>>()
              .firstWhere(
                (old) => old['id']?.toString() == trackId,
                orElse: () => const <String, dynamic>{},
              )
          : const <String, dynamic>{};
      tracks.add({...previous, ...track});
    }

    // Conserva el orden previo del DJ si existía; añade las nuevas al final.
    if (index >= 0) {
      final previousTracks = (list[index]['tracks'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .toList();
      final ordered = <Map<String, dynamic>>[];
      final already = <String>{};
      for (final old in previousTracks) {
        final oldId = old['id']?.toString();
        if (oldId == null || oldId.isEmpty || already.contains(oldId)) continue;
        already.add(oldId);
        final replacement = tracks.firstWhere(
          (t) => t['id'] == oldId,
          orElse: () => old,
        );
        ordered.add(replacement);
      }
      for (final track in tracks) {
        if (!already.contains(track['id'])) ordered.add(track);
      }
      tracks
        ..clear()
        ..addAll(ordered);
    }

    playlist['tracks'] = tracks;
    playlist['track_count'] = tracks.length;
    playlist['updated_at'] = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    if (index >= 0) {
      list[index] = playlist;
    } else {
      list.add(playlist);
    }
    data['playlists'] = list;
    await _write(data);
    // Índice Drift: consultas avanzadas sin cambiar el formato JSON.
    // Se usa el índice inyectado (tests/offline) o el singleton de la app;
    // `importPlaylist` registra las referencias por ID dentro del lake.
    try {
      final index = await _index();
      if (index != null) await index.importPlaylist(playlist);
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> playlist(String id) async {
    final list = await playlists();
    for (final item in list) {
      if (item is Map<String, dynamic> && item['id']?.toString() == id) {
        return item;
      }
    }
    return null;
  }

  Future<void> patchTrack(String id, Map<String, dynamic> patch) async {
    final data = await _read();
    final list = List<Map<String, dynamic>>.from(
      (data['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    for (final playlist in list) {
      final tracks = List<Map<String, dynamic>>.from(
        (playlist['tracks'] as List? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>(),
      );
      for (var i = 0; i < tracks.length; i++) {
        if (tracks[i]['id']?.toString() == id) {
          tracks[i] = {...tracks[i], ...patch};
        }
      }
      playlist['tracks'] = tracks;
    }
    data['playlists'] = list;
    await _write(data);
  }

  /// Añade una referencia a una playlist sin duplicar por id (idempotente).
  Future<bool> addTrackToPlaylist(
    String playlistId,
    Map<String, dynamic> track,
  ) async {
    final data = await _read();
    final list = List<Map<String, dynamic>>.from(
      (data['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    final index = list.indexWhere((p) => p['id']?.toString() == playlistId);
    if (index < 0) return false;
    final playlist = list[index];
    final id = track['id']?.toString() ?? '';
    if (id.isEmpty) return false;
    final tracks = List<Map<String, dynamic>>.from(
      (playlist['tracks'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    if (tracks.any((t) => t['id']?.toString() == id)) return false;
    tracks.add(<String, dynamic>{...track});
    playlist['tracks'] = tracks;
    playlist['track_count'] = tracks.length;
    playlist['updated_at'] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    data['playlists'] = list;
    await _write(data);
    try {
      final indexDb = await LocalLibraryIndex.instance();
      await indexDb.importPlaylist(playlist);
    } catch (_) {}
    return true;
  }

  /// Reordena las referencias de una playlist según `ids` (sin copiar audio).
  Future<bool> reorderPlaylist(String playlistId, List<String> ids) async {
    final data = await _read();
    final list = List<Map<String, dynamic>>.from(
      (data['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    final index = list.indexWhere((p) => p['id']?.toString() == playlistId);
    if (index < 0) return false;
    final playlist = list[index];
    final tracks = List<Map<String, dynamic>>.from(
      (playlist['tracks'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    final byId = <String, Map<String, dynamic>>{
      for (final t in tracks) (t['id']?.toString() ?? ''): t,
    };
    final used = <String>{};
    final ordered = <Map<String, dynamic>>[];
    for (final id in ids) {
      final track = byId[id];
      if (track != null && used.add(id)) ordered.add(track);
    }
    for (final track in tracks) {
      final id = track['id']?.toString() ?? '';
      if (used.add(id)) ordered.add(track);
    }
    playlist['tracks'] = ordered;
    playlist['updated_at'] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    data['playlists'] = list;
    await _write(data);
    try {
      final indexDb = await LocalLibraryIndex.instance();
      await indexDb.importPlaylist(playlist);
    } catch (_) {}
    return true;
  }

  /// Crea una playlist vacía del usuario y devuelve su mapa persistido.
  Future<Map<String, dynamic>?> createPlaylist(String name) async {
    final title = name.trim();
    if (title.isEmpty) return null;
    final data = await _read();
    final list = List<Map<String, dynamic>>.from(
      (data['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    final id =
        'mine:${DateTime.now().microsecondsSinceEpoch}-${math.Random.secure().nextInt(1 << 30)}';
    final playlist = <String, dynamic>{
      'id': id,
      'title': title,
      'url': 'local://$id',
      'tracks': <dynamic>[],
      'track_count': 0,
      'updated_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
    };
    list.add(playlist);
    data['playlists'] = list;
    await _write(data);
    try {
      final indexDb = await LocalLibraryIndex.instance();
      await indexDb.importPlaylist(playlist);
    } catch (_) {}
    return playlist;
  }

  /// Quita una referencia de una playlist local sin tocar el archivo.
  Future<bool> removeTrackFromPlaylist(String playlistId, String trackId) async {
    final data = await _read();
    final list = List<Map<String, dynamic>>.from(
      (data['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    final index = list.indexWhere((p) => p['id']?.toString() == playlistId);
    if (index < 0) return false;
    final playlist = list[index];
    final tracks = List<Map<String, dynamic>>.from(
      (playlist['tracks'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    final before = tracks.length;
    tracks.removeWhere((t) => t['id']?.toString() == trackId);
    if (tracks.length == before) return false;
    playlist['tracks'] = tracks;
    playlist['track_count'] = tracks.length;
    playlist['updated_at'] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    data['playlists'] = list;
    await _write(data);
    try {
      final indexDb = await LocalLibraryIndex.instance();
      await indexDb.importPlaylist(playlist);
    } catch (_) {}
    return true;
  }

  Future<Map<String, dynamic>?> findTrack(String id) async {
    for (final playlist in await playlists()) {
      if (playlist is! Map<String, dynamic>) continue;
      for (final track in (playlist['tracks'] as List? ?? const <dynamic>[])) {
        if (track is Map<String, dynamic> && track['id']?.toString() == id) {
          return {...track, 'file_name': canonicalAudioFileName(track)};
        }
      }
    }
    return null;
  }

  /// Sincronización incremental desde la fuente: devuelve IDs nuevos y respeta orden.
  Future<List<String>> syncPlaylist(
    String id,
    List<Map<String, dynamic>> freshTracks,
  ) async {
    final existing = await playlist(id) ?? <String, dynamic>{};
    final existingTracks = (existing['tracks'] as List? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList();
    final known = existingTracks.map((t) => t['id']?.toString()).toSet();
    final added = <String>[];
    for (final track in freshTracks) {
      final tid = track['id']?.toString();
      if (tid != null && tid.isNotEmpty && !known.contains(tid)) {
        added.add(tid);
      }
    }
    if (added.isNotEmpty) {
      existing['tracks'] = <dynamic>[...existingTracks, ...freshTracks.where(
        (t) => added.contains(t['id']),
      )];
      existing['updated_at'] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await upsertPlaylist(existing);
    }
    return added;
  }

  // ---------------------------------------------------------------------
  // Búsqueda por metadata del lake (índice FTS5, sin backend remoto)
  // ---------------------------------------------------------------------

  /// Título/artista/tags/notas con límite y paginación; extensible a letra.
  /// Falla de forma aislada: sin índice devuelve una lista vacía.
  Future<List<MetadataHit>> searchMetadata(
    String query, {
    int limit = 20,
    int offset = 0,
  }) async {
    final index = await _index();
    if (index == null) return const <MetadataHit>[];
    return index.searchMetadata(query, limit: limit, offset: offset);
  }

  /// Refresca el índice de búsqueda cuando cambia la metadata local.
  Future<int> reindexMetadataSearch() async {
    final index = await _index();
    return index == null ? 0 : index.reindexMetadataSearch();
  }

  // ---------------------------------------------------------------------
  // Estado de persistencia local por pista (índice Drift, sin descargas)
  // ---------------------------------------------------------------------

  /// Consulta el estado verificable: `missing` / `importing` / `available`.
  Future<LocalTrackStatus> statusOf(String id) async {
    final index = await _index();
    if (index == null) return LocalTrackStatus.missing;
    return index.statusOf(id);
  }

  /// Señales del índice que sostienen el estado mostrado.
  Future<LocalTrackStatusFacts> statusFacts(String id) async {
    final index = await _index();
    return index == null
        ? LocalTrackStatusFacts(trackId: id)
        : index.factsOf(id);
  }

  /// Publica «importación autorizada en curso» (ADR-00Y: no es una descarga).
  Future<void> beginImport(String id) async {
    final index = await _index();
    if (index != null) await index.beginImport(id);
  }

  /// Registra el archivo importado con evidencia real de ruta y tamaño.
  Future<void> finishImport(
    String id, {
    required String pathRel,
    required int size,
    String? fileSha256,
  }) async {
    final index = await _index();
    if (index != null) {
      await index.finishImport(
        id,
        pathRel: pathRel,
        size: size,
        fileSha256: fileSha256,
      );
    }
  }

  Future<void> cancelImport(String id) async {
    final index = await _index();
    if (index != null) await index.cancelImport(id);
  }

  /// Actualización por `trackId`; delega la idempotencia en el índice Drift.
  Future<void> setStatus(
    String id,
    LocalTrackStatus status, {
    String? pathRel,
    int? size,
    String? fileSha256,
  }) async {
    final index = await _index();
    if (index != null) {
      await index.setStatus(
        id,
        status,
        pathRel: pathRel,
        size: size,
        fileSha256: fileSha256,
      );
    }
  }
}
