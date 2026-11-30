import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Cliente para la API HTTP de juicy-crush.
class JuicyApi {
  final String baseUrl;
  final String token;

  JuicyApi(this.baseUrl, this.token);

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse(baseUrl.replaceAll(RegExp(r'/+$'), '') + path)
          .replace(queryParameters: query);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token.trim().isNotEmpty) 'Authorization': 'Bearer ${token.trim()}',
      };

  Future<Map<String, dynamic>> _getJson(String path, [Map<String, String>? query]) async {
    final response = await http.get(_uri(path, query), headers: _headers);
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> health() => _getJson('/health');

  Future<Map<String, dynamic>> list(List<String> urls) async {
    final response = await http.post(
      _uri('/list'),
      headers: _headers,
      body: jsonEncode({'urls': urls}),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Lanza una descarga asíncrona y devuelve job_id / poll / stream.
  Future<Map<String, dynamic>> startDownload(Map<String, dynamic> body) async {
    final response = await http.post(
      _uri('/download'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> job(String id) => _getJson('/jobs/$id');

  Future<Map<String, dynamic>> files({String? dir}) =>
      _getJson('/files', dir == null || dir.isEmpty ? null : {'dir': dir});

  Future<Map<String, dynamic>> playlists({String query = ''}) =>
      _getJson('/playlists', query.isEmpty ? null : {'q': query});

  Future<Map<String, dynamic>> playlist(String id) => _getJson('/playlists/$id');

  Future<Map<String, dynamic>> refreshPlaylist(String id) async {
    final response = await http.post(
      _uri('/playlists/${Uri.encodeComponent(id)}/refresh'),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Reordena las canciones de una playlist enviando la lista completa de IDs.
  Future<Map<String, dynamic>> reorderPlaylist(String id, List<String> ids) async {
    final response = await http.post(
      _uri('/playlists/${Uri.encodeComponent(id)}/reorder'),
      headers: _headers,
      body: jsonEncode({'ids': ids}),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Restaura el orden original de las canciones de una playlist.
  Future<Map<String, dynamic>> restorePlaylistOrder(String id) async {
    final response = await http.post(
      _uri('/playlists/${Uri.encodeComponent(id)}/restore'),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Actualiza metadatos de una canción (título, BPM, key, género, notas,
  /// etiquetas, cue points, letra, …).
  Future<Map<String, dynamic>> updateTrack(
    String id,
    Map<String, dynamic> patch,
  ) async {
    final response = await http.patch(
      _uri('/tracks/${Uri.encodeComponent(id)}'),
      headers: _headers,
      body: jsonEncode(patch),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Metadata completa de una canción: cue_points, lyrics y files.
  Future<Map<String, dynamic>> trackInfo(String id) =>
      _getJson('/tracks/${Uri.encodeComponent(id)}/info');

  /// Fuerza la actualización de métricas. Si [ids] es null se refresca todo.
  Future<Map<String, dynamic>> refreshMetrics({List<String>? ids}) async {
    final body = <String, dynamic>{};
    if (ids != null && ids.isNotEmpty) body['ids'] = ids;
    final response = await http.post(
      _uri('/metrics/refresh'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Métricas actuales e historial de una canción.
  Future<Map<String, dynamic>> trackMetrics(String id) =>
      _getJson('/tracks/${Uri.encodeComponent(id)}/metrics');

  /// Exporta una playlist como texto plano (json o m3u).
  Future<String> exportPlaylistText(String id, String format) async {
    final response = await http.get(
      _uri('/playlists/${Uri.encodeComponent(id)}/export', {'format': format}),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return response.body;
  }

  /// Pide al servidor que escriba playlist.json / playlist.m3u8 en disco.
  Future<Map<String, dynamic>> exportPlaylistFiles(String id) async {
    final response = await http.post(
      _uri('/playlists/${Uri.encodeComponent(id)}/export'),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Registra un archivo MP3 local en la biblioteca.
  Future<Map<String, dynamic>> importLocalFile({
    required String path,
    String? title,
    num? bpm,
    String? musicalKey,
    String? genre,
    String? notes,
    List<String>? tags,
    String? trackId,
  }) async {
    final body = <String, dynamic>{'path': path};
    if (trackId != null && trackId.trim().isNotEmpty) {
      body['track_id'] = trackId.trim();
    }
    if (title != null && title.trim().isNotEmpty) body['title'] = title.trim();
    if (bpm != null) body['bpm'] = bpm;
    if (musicalKey != null && musicalKey.trim().isNotEmpty) {
      body['musical_key'] = musicalKey.trim();
    }
    if (genre != null && genre.trim().isNotEmpty) body['genre'] = genre.trim();
    if (notes != null && notes.trim().isNotEmpty) body['notes'] = notes.trim();
    if (tags != null && tags.isNotEmpty) body['tags'] = tags;
    final response = await http.post(
      _uri('/library/import'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Importa una playlist desde una URL y devuelve su detalle.
  Future<Map<String, dynamic>> importPlaylist(String url, {String? title}) async {
    final body = <String, dynamic>{'url': url};
    if (title != null && title.trim().isNotEmpty) {
      body['title'] = title.trim();
    }
    final response = await http.post(
      _uri('/playlists/import'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Sincroniza una playlist (equivalente a refrescarla).
  Future<Map<String, dynamic>> syncPlaylist(String id) async {
    final response = await http.post(
      _uri('/playlists/${Uri.encodeComponent(id)}/sync'),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> search(String query) =>
      _getJson('/search', {'q': query});

  Future<Map<String, dynamic>> tags() => _getJson('/tags');

  /// Genera etiquetas automáticas, opcionalmente para una playlist concreta.
  Future<Map<String, dynamic>> generateAutoTags({String? playlistId}) async {
    final body = <String, dynamic>{};
    if (playlistId != null && playlistId.trim().isNotEmpty) {
      body['playlist_id'] = playlistId.trim();
    }
    final response = await http.post(
      _uri('/tags/auto'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Charts disponibles en el servidor.
  Future<Map<String, dynamic>> charts() => _getJson('/charts');

  Future<Map<String, dynamic>> tracksByTag(String tag) =>
      _getJson('/tags/${Uri.encodeComponent(tag)}');

  Future<Map<String, dynamic>> setTags(String trackId, List<String> tags) async {
    final response = await http.put(
      _uri('/tracks/${Uri.encodeComponent(trackId)}/tags'),
      headers: _headers,
      body: jsonEncode({'tags': tags}),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Descarga un MP3 al almacenamiento local de la app para reproducirlo sin red.
  Future<File> downloadAudioFile(String serverPath, String localName) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/juicy-crush/offline');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final target = File('${dir.path}/$localName');
    if (target.existsSync() && target.lengthSync() > 0) return target;

    final response = await http.get(
      _uri('/file', {'path': serverPath}),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    await target.writeAsBytes(response.bodyBytes);
    return target;
  }

  Future<Map<String, dynamic>> onlineSearch(String query) =>
      _getJson('/online/search', {'q': query});

  Future<Map<String, dynamic>> importFoundTrack(String url, {String? title}) async {
    final body = <String, dynamic>{'url': url};
    if (title != null && title.isNotEmpty) body['title'] = title;
    final response = await http.post(
      _uri('/tracks/import-url'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> watchList() => _getJson('/watch');

  Future<Map<String, dynamic>> addWatch(String url) async {
    final response = await http.post(
      _uri('/watch'),
      headers: _headers,
      body: jsonEncode({'url': url}),
    );
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> checkWatch() async {
    final response = await http.post(_uri('/watch/check'), headers: _headers);
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Eventos Server-Sent Events del job (progreso en vivo).
  Stream<Map<String, dynamic>> jobEvents(String id) async* {
    final request = http.Request('GET', _uri('/jobs/$id/events'));
    request.headers.addAll({'Accept': 'text/event-stream'});
    if (token.trim().isNotEmpty) {
      request.headers.addAll({'Authorization': 'Bearer ${token.trim()}'});
    }
    final client = http.Client();
    try {
      final response = await client.send(request);
      if (response.statusCode != 200) {
        throw ApiException(response.statusCode, 'No se pudo abrir el stream');
      }
      String event = 'message';
      await for (final line
          in response.stream.transform(utf8.decoder).transform(const LineSplitter())) {
        if (line.startsWith('event:')) {
          event = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          final payload = jsonDecode(line.substring(5).trim());
          if (payload is Map<String, dynamic>) {
            yield {'event': event, ...payload};
          }
        }
      }
    } finally {
      client.close();
    }
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String body;

  ApiException(this.statusCode, this.body);

  @override
  String toString() {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] != null) {
        return 'HTTP $statusCode: ${decoded['error']}';
      }
    } catch (_) {}
    return 'HTTP $statusCode: $body';
  }
}
