import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'local_library.dart';
import 'local_youtube.dart';

/// Ultimo fallo **traducido**: nunca contiene IP, puerto, URI, token ni stack.
/// La UI puede mostrar [ApiFault.humanMessage] sin filtrar nada.
class ApiFault {
  final String code;
  final String humanMessage;
  final DateTime at;

  ApiFault(this.code, this.humanMessage) : at = DateTime.now();

  @override
  String toString() => humanMessage;
}

/// Excepcion de API. [body] se conserva para diagnosticos internos, jamás se
/// devuelve en [toString] sin antes sanear direcciones y secretos.
class ApiException implements Exception {
  final int statusCode;
  final String body;
  final String? detail;

  ApiException(this.statusCode, this.body, {this.detail});

  String get message => detail ?? _messageForStatus(statusCode, body);

  @override
  String toString() => message;

  static String _messageForStatus(int status, String raw) {
    switch (status) {
      case 400:
        return 'No pudimos leer los datos enviados. Revisa el formulario y vuelve a intentarlo.';
      case 401:
        return 'Conexión local no autorizada. Comprueba la conexión con la app.';
      case 403:
        return 'No pudimos acceder a ese archivo desde tu biblioteca.';
      case 404:
        return 'No encontramos ese elemento en tu biblioteca.';
      case 409:
        return 'Ese trabajo ya terminó. Vuelve a intentarlo si lo necesitas.';
      case 422:
        return 'Faltan datos por completar. Revisa los campos y vuelve a intentarlo.';
      case 429:
        return 'La fuente está limitando las peticiones. Inténtalo en unos minutos.';
      case 500:
      case 502:
      case 503:
      case 504:
        return 'El servicio no responde ahora. Inténtalo en unos minutos.';
      default:
        return 'No pudimos completar la operación. Inténtalo de nuevo.';
    }
  }
}

/// Traduce cualquier error de red a lenguaje humano. No se devuelve nunca
/// `error.toString()` de `SocketException`/`ClientException`: en dispositivo
/// contiene `address = 127.0.0.1, port = …, uri = …` (evidencia `CAPTURAS.md`).
ApiFault humanFault(Object error, [String where = 'api']) {
  if (error is ApiException) return ApiFault('E_API_${error.statusCode}', error.message);
  if (error is TimeoutException) {
    return ApiFault('E_TIMEOUT', 'El servicio tardó demasiado en responder. Inténtalo en unos minutos.');
  }
  if (error is SocketException || error is http.ClientException) {
    return ApiFault('E_OFFLINE', 'El motor local no responde. Tu biblioteca sigue guardada en el dispositivo.');
  }
  if (error is FormatException || error is JsonDecoder) {
    return ApiFault('E_SCHEMA', 'La respuesta no se pudo leer. Inténtalo de nuevo.');
  }
  if (error is StateError) return ApiFault('E_STATE', error.toString());
  if (error is ApiFault) return error;
  return ApiFault('E_UNKNOWN', where.isEmpty
      ? 'No pudimos completar la operación. Inténtalo de nuevo.'
      : 'No pudimos completar $where. Inténtalo de nuevo.');
}

/// Token del motor. **Unico** destino persistente: FlutterSecureStorage.
/// El archivo 0600 escrito por `src/cli.rs` se lee una sola vez al arrancar y
/// se borra de memoria en cuanto se guarda en el almacen seguro.
class TokenStore {
  static const storage = FlutterSecureStorage();
  static const key = 'engine_token';
  static ApiFault? lastFault;

  /// 32 bytes del RNG del SO = 256 bits, en hexadecimal.
  static String generate() {
    final random = Random.secure();
    return List<int>.generate(32, (_) => random.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  static bool isValid(String value) {
    final trimmed = value.trim();
    return trimmed.length >= 32 &&
        !trimmed.contains(RegExp(r'\s')) &&
        RegExp(r'^[0-9a-fA-F]+$').hasMatch(trimmed);
  }

  static Future<String?> read() async {
    try {
      final value = await storage.read(key: key);
      return (value != null && isValid(value)) ? value.trim() : null;
    } on MissingPluginException catch (e) {
      lastFault = humanFault(e, 'al leer el token');
      return null;
    } catch (e) {
      lastFault = humanFault(e, 'al leer el token');
      return null;
    }
  }

  static Future<void> save(String value) async {
    if (!isValid(value)) throw StateError('Token no válido; no se guardó.');
    try {
      await storage.write(key: key, value: value.trim());
    } on MissingPluginException catch (e) {
      lastFault = humanFault(e, 'al guardar el token');
      rethrow;
    }
  }

  static Future<void> clear() async {
    try {
      await storage.delete(key: key);
    } on MissingPluginException catch (e) {
      lastFault = humanFault(e, 'al borrar el token');
    }
  }

  /// Lee el token autogenerado por el motor en `<data_dir>/token` (0600).
  /// [explicitPath] se usa cuando la config escrita por la app fija `data_dir`.
  static Future<String?> readEngineTokenFile([String? explicitPath]) async {
    final candidates = <String>[
      if (explicitPath != null && explicitPath.isNotEmpty) explicitPath,
      '${Platform.environment['HOME'] ?? ''}/.local/share/juicy-crush/token',
    ];
    for (final candidate in candidates) {
      final file = File(candidate);
      if (!file.existsSync()) continue;
      try {
        // G3: rechazar un archivo legible por grupo/otros.
        if (!Platform.isWindows && (file.statSync().mode & 0x077) != 0) {
          lastFault = ApiFault(
            'E_TOKEN_PERMS',
            'El token del motor no tiene permisos seguros. Reinicia la app.',
          );
          continue;
        }
        final value = (await file.readAsString()).trim();
        if (isValid(value)) return value;
      } catch (e) {
        lastFault = humanFault(e, 'al leer el token del motor');
      }
    }
    return null;
  }
}

/// Cliente para la API HTTP de juicy-crush (G1: Bearer en todas las rutas).
class JuicyApi {
  static const _shortTimeout = Duration(seconds: 8);
  static const _defaultTimeout = Duration(seconds: 12);

  final String baseUrl;
  /// Compatibilidad con `AppSettings.api`. El valor eficaz se toma primero de
  /// FlutterSecureStorage; este campo sólo es respaldo en pruebas/CLI.
  final String token;
  final bool useSecureToken;
  final LocalLibrary _local = LocalLibrary();
  final LocalYouTube _youtube = LocalYouTube();

  static ApiFault? lastFault;

  JuicyApi(this.baseUrl, this.token, {this.useSecureToken = true});

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse(baseUrl.replaceAll(RegExp(r'/+$'), '') + path)
          .replace(queryParameters: query);

  Future<String> _bearer() async {
    if (useSecureToken) {
      final stored = await TokenStore.read();
      if (stored != null && stored.isNotEmpty) return stored;
    }
    return token.trim();
  }

  Future<Map<String, String>> _headers({bool json = true}) async {
    final bearer = await _bearer();
    return {
      if (json) 'Content-Type': 'application/json',
      if (bearer.isNotEmpty) 'Authorization': 'Bearer $bearer',
    };
  }

  static void _remember(Object error, String where) {
    lastFault = humanFault(error, where);
    TokenStore.lastFault = lastFault;
  }

  Map<String, dynamic> _decode(http.Response response, {bool accepted = false}) {
    final ok = response.statusCode == 200 ||
        (accepted && response.statusCode == 202);
    if (!ok) throw ApiException(response.statusCode, response.body);
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (e) {
      _remember(e, 'al leer la respuesta');
    }
    throw ApiException(
      response.statusCode,
      response.body,
      detail: 'La respuesta no se pudo leer. Inténtalo de nuevo.',
    );
  }

  Future<Map<String, dynamic>> _getJson(
    String path, [
    Map<String, String>? query,
    Duration? timeout,
  ]) async {
    final response = await http
        .get(_uri(path, query), headers: await _headers())
        .timeout(timeout ?? _defaultTimeout);
    return _decode(response);
  }

  Future<Map<String, dynamic>> _sendJson(
    String method,
    String path, {
    Object? body,
    Duration? timeout,
    bool accepted = false,
  }) async {
    final client = http.Client();
    try {
      final request = await _request(method, path, body: body);
      final streamed = await client.send(request).timeout(timeout ?? _defaultTimeout);
      return _decode(
        await http.Response.fromStream(streamed),
        accepted: accepted,
      );
    } finally {
      client.close();
    }
  }

  Future<http.Request> _request(String method, String path, {Object? body}) async {
    final request = http.Request(method, _uri(path));
    request.headers.addAll(await _headers());
    if (body != null) request.body = jsonEncode(body);
    return request;
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Object? body, {
    Duration? timeout,
    bool accepted = false,
  }) async {
    final response = await http
        .post(
          _uri(path),
          headers: await _headers(),
          body: body == null ? null : jsonEncode(body),
        )
        .timeout(timeout ?? _defaultTimeout);
    return _decode(response, accepted: accepted);
  }

  // ADR-00Y: la descarga y la reanudación de trabajos se retiraron.
  // `/download` y `/jobs/{id}/resume` responden 410 Gone.
  /// Delta de charts desde el motor (`/charts/sync`): snapshots posteriores
  /// al cursor, con `rank_delta` ya calculado en el servidor.
  Future<Map<String, dynamic>> chartsSync({
    String region = 'PA',
    int since = 0,
  }) =>
      _getJson('/charts/sync', {'region': region, 'since': '$since'});

  Future<Map<String, dynamic>> files({String? dir}) async {
    try {
      return await _getJson('/files', dir == null || dir.isEmpty ? null : {'dir': dir});
    } catch (e) {
      _remember(e, 'al listar archivos');
      final docs = await getApplicationDocumentsDirectory();
      final folder = Directory('${docs.path}/juicy-crush/offline');
      final files = <dynamic>[];
      if (folder.existsSync()) {
        for (final entity in folder.listSync()) {
          if (entity is File &&
              (entity.path.endsWith('.mp3') || entity.path.endsWith('.webm'))) {
            files.add({'path': entity.path, 'size': entity.lengthSync()});
          }
        }
      }
      return {'dir': folder.path, 'count': files.length, 'files': files};
    }
  }

  Future<Map<String, dynamic>> playlists({String query = ''}) async {
    try {
      return await _getJson('/playlists', query.isEmpty ? null : {'q': query});
    } catch (e) {
      _remember(e, 'al abrir la biblioteca');
      final all = await _local.playlists();
      final q = query.toLowerCase();
      final filtered = q.isEmpty
          ? all
          : all.where((p) =>
              (p['title']?.toString() ?? '').toLowerCase().contains(q)).toList();
      return {'count': filtered.length, 'playlists': filtered};
    }
  }

  Future<Map<String, dynamic>> playlist(String id) async {
    try {
      return await _getJson('/playlists/${Uri.encodeComponent(id)}');
    } catch (e) {
      _remember(e, 'al abrir la playlist');
      final local = await _local.playlist(id);
      if (local != null) return local;
      throw StateError('No encontramos esa playlist en el dispositivo.');
    }
  }

  Future<Map<String, dynamic>> reorderPlaylist(String id, List<String> ids) =>
      _postJson('/playlists/${Uri.encodeComponent(id)}/reorder', {'ids': ids});

  /// Charts de música sin cuenta: listas públicas de YouTube Music leídas
  /// por la capa local (sin API key en la app). Cacheadas 15 minutos.
  Future<Map<String, dynamic>> publicCharts() async {
    final charts = await _youtube.charts();
    return <String, dynamic>{
      'charts': charts,
      'fetched_at': charts.isEmpty ? 0 : charts.first['fetched_at'],
    };
  }

  /// Crea una playlist vacía del usuario (sólo referencias, sin audio).
  Future<Map<String, dynamic>> createPlaylist(String title) =>
      _postJson('/playlists', {'title': title});

  /// Quita una referencia de una playlist sin tocar el archivo de audio.
  Future<Map<String, dynamic>> removeTrackFromPlaylist(
    String id,
    String trackId,
  ) =>
      _sendJson(
        'DELETE',
        '/playlists/${Uri.encodeComponent(id)}/tracks/${Uri.encodeComponent(trackId)}',
      );

  /// Playlists públicas que coinciden con la búsqueda (YouTube Music
  /// incluido), leídas por la capa local sin descargar audio.
  Future<Map<String, dynamic>> searchPlaylists(String query) async {
    final playlists = await _youtube.searchPlaylists(query);
    return <String, dynamic>{'playlists': playlists, 'count': playlists.length};
  }

  /// Añade una referencia (sin audio) a una playlist; idempotente por id.
  Future<Map<String, dynamic>> addTrackToPlaylist(
    String id,
    Map<String, dynamic> track,
  ) =>
      _postJson('/playlists/${Uri.encodeComponent(id)}/tracks', {
        'track': track,
      });

  Future<Map<String, dynamic>> restorePlaylistOrder(String id) =>
      _postJson('/playlists/${Uri.encodeComponent(id)}/restore', null);

  /// Normaliza un patch contra el contrato real de `PATCH /tracks/{id}`:
  /// `artist` se traduce a `channel` (el campo canónico del motor) y las
  /// etiquetas se recortan/minusculizan igual que en el servidor, para que
  /// remoto y fallback local persistan exactamente lo mismo.
  static Map<String, dynamic> normalizeTrackPatch(
    Map<String, dynamic> patch,
  ) {
    final out = Map<String, dynamic>.from(patch);
    if (out.containsKey('artist')) {
      final artist = out.remove('artist');
      if (!out.containsKey('channel') || out['channel'] == null) {
        out['channel'] = artist;
      }
    }
    final tags = out['tags'];
    if (tags is List) {
      out['tags'] = tags
          .map((t) => t.toString().trim().toLowerCase())
          .where((t) => t.isNotEmpty)
          .toList();
    }
    return out;
  }

  Future<Map<String, dynamic>> updateTrack(String id, Map<String, dynamic> patch) async {
    final normalized = normalizeTrackPatch(patch);
    try {
      return await _sendJson(
        'PATCH',
        '/tracks/${Uri.encodeComponent(id)}',
        body: normalized,
      );
    } catch (e) {
      _remember(e, 'al guardar los cambios');
      await _local.patchTrack(id, normalized);
      return await _local.findTrack(id) ?? {'id': id, ...normalized};
    }
  }

  Future<Map<String, dynamic>> trackInfo(String id) async {
    try {
      return await _getJson('/tracks/${Uri.encodeComponent(id)}/info');
    } catch (e) {
      _remember(e, 'al abrir la canción');
      final track = await _local.findTrack(id);
      if (track == null) throw StateError('Canción no encontrada.');
      return {...track, 'files': <dynamic>[]};
    }
  }

  Future<Map<String, dynamic>> refreshMetrics({List<String>? ids}) {
    final body = <String, dynamic>{};
    if (ids != null && ids.isNotEmpty) body['ids'] = ids;
    return _postJson('/metrics/refresh', body, timeout: const Duration(seconds: 120));
  }

  Future<Map<String, dynamic>> trackMetrics(String id) async {
    try {
      return await _getJson(
        '/tracks/${Uri.encodeComponent(id)}/metrics',
        null,
        _shortTimeout,
      );
    } catch (e) {
      _remember(e, 'al leer métricas');
      return {'id': id, 'current': null, 'history': <dynamic>[]};
    }
  }

  Future<String> exportPlaylistText(String id, String format) async {
    final response = await http
        .get(
          _uri('/playlists/${Uri.encodeComponent(id)}/export', {'format': format}),
          headers: await _headers(json: false),
        )
        .timeout(_defaultTimeout);
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
    return response.body;
  }

  Future<Map<String, dynamic>> exportPlaylistFiles(String id) =>
      _postJson('/playlists/${Uri.encodeComponent(id)}/export', null);

  /// G4: el selector entrega una ruta; el backend emite un `grant_id` de un
  /// solo uso (TTL 120 s). La ruta **nunca** se envía a `/library/import`.
  /// Grant para la ruta elegida: directo si ya vive en la biblioteca;
  /// si el servidor la rechaza por estar fuera de la raíz (selector del
  /// sistema: Descargas, almacenamiento externo), se sube en streaming a
  /// `/library/stage` y el grant se emite sobre la copia en staging.
  Future<String> _grantForPath(String path) async {
    try {
      final granted = await _postJson('/library/grants', {'path': path});
      final grantId = granted['grant_id']?.toString() ?? '';
      if (grantId.isEmpty) {
        throw StateError(
          'No pudimos preparar el archivo seleccionado. Vuelve a intentarlo.',
        );
      }
      return grantId;
    } on ApiException catch (e) {
      if (e.statusCode != 400 && e.statusCode != 403) rethrow;
      return _stageFile(path);
    }
  }

  Future<String> _stageFile(String path) async {
    final file = File(path);
    if (!file.existsSync()) {
      throw StateError('No pudimos leer el archivo elegido. Elige otro MP3.');
    }
    final name = path.split(RegExp(r'[\\/]')).last;
    final client = http.Client();
    try {
      final request = http.StreamedRequest('POST', _uri('/library/stage'));
      request.headers.addAll(await _headers(json: false));
      request.headers['Content-Type'] = 'application/octet-stream';
      request.headers['x-juicy-filename'] = Uri.encodeComponent(name);
      final sendFuture = client
          .send(request)
          .timeout(const Duration(minutes: 5));
      try {
        await file.openRead().pipe(request.sink);
      } catch (_) {
        try {
          await request.sink.close();
        } catch (_) {
          // La respuesta de error del servidor manda sobre este cierre.
        }
        rethrow;
      }
      final streamed = await sendFuture;
      final decoded = _decode(await http.Response.fromStream(streamed));
      final grantId = decoded['grant_id']?.toString() ?? '';
      if (grantId.isEmpty) {
        throw StateError(
          'No pudimos preparar el archivo seleccionado. Vuelve a intentarlo.',
        );
      }
      return grantId;
    } finally {
      client.close();
    }
  }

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
    final grantId = await _grantForPath(path);
    final body = <String, dynamic>{'grant_id': grantId};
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
    return _postJson('/library/import', body, accepted: true);
  }

  Future<Map<String, dynamic>> importPlaylist(String url, {String? title}) async {
    final body = <String, dynamic>{'url': url};
    if (title != null && title.trim().isNotEmpty) body['title'] = title.trim();
    try {
      return await _postJson('/playlists/import', body, timeout: const Duration(seconds: 90));
    } catch (e) {
      _remember(e, 'al importar la playlist');
      final result = url.contains('list=')
          ? await _youtube.playlist(url)
          : {
              'id': 'local-${DateTime.now().millisecondsSinceEpoch}',
              'title': title ?? 'Video importado',
              'source_url': url,
              'tracks': [await _youtube.video(url)],
            };
      if (title != null && title.isNotEmpty) result['title'] = title;
      await _local.upsertPlaylist(result);
      return result;
    }
  }

  Future<Map<String, dynamic>> syncPlaylist(String id) =>
      _postJson(
        '/playlists/${Uri.encodeComponent(id)}/sync',
        null,
        timeout: const Duration(seconds: 90),
      );

  Future<Map<String, dynamic>> search(String query) async {
    try {
      return await _getJson('/search', {'q': query});
    } catch (e) {
      _remember(e, 'al buscar');
      final tokens = query
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList();
      bool matchesAll(String haystack) {
        final h = haystack.toLowerCase();
        return tokens.every(h.contains);
      }

      final local = await _local.playlists();
      final playlists = local
          .where((p) => matchesAll(p['title']?.toString() ?? ''))
          .toList();
      final tracks = <dynamic>[];
      for (final playlist in local) {
        for (final track in (playlist['tracks'] as List? ?? const <dynamic>[])) {
          if (track is Map<String, dynamic> &&
              matchesAll(
                '${track['title'] ?? ''} ${track['channel'] ?? ''} ${track['artist'] ?? ''} ${track['tags'] ?? ''}',
              )) {
            tracks.add(track);
          }
        }
      }
      return {
        'query': query,
        'playlists': playlists,
        'tracks': tracks,
        'count': playlists.length + tracks.length,
      };
    }
  }

  Future<Map<String, dynamic>> tags() async {
    try {
      return await _getJson('/tags', null, _shortTimeout);
    } catch (e) {
      _remember(e, 'al leer etiquetas');
      final tags = <String>{};
      for (final playlist in await _local.playlists()) {
        for (final track in (playlist['tracks'] as List? ?? const <dynamic>[])) {
          if (track is Map && track['tags'] is List) {
            for (final t in track['tags'] as List) {
              tags.add(t.toString());
            }
          }
        }
      }
      return {'tags': tags.map((t) => {'tag': t, 'count': 1}).toList()};
    }
  }

  Future<Map<String, dynamic>> generateAutoTags({String? playlistId}) {
    final body = <String, dynamic>{};
    if (playlistId != null && playlistId.trim().isNotEmpty) {
      body['playlist_id'] = playlistId.trim();
    }
    return _postJson('/tags/auto', body);
  }

  Future<Map<String, dynamic>> tracksByTag(String tag) async {
    try {
      return await _getJson('/tags/${Uri.encodeComponent(tag)}', null, _shortTimeout);
    } catch (e) {
      _remember(e, 'al leer una etiqueta');
      return {'tag': tag, 'tracks': <dynamic>[], 'count': 0};
    }
  }

  /// El contrato real es `PUT /tracks/{id}/tags` (src/http.rs); un POST
  /// recibía 405 y el fallback local lo enmascaraba. Normalización espejo
  /// del servidor: trim + minúsculas + sin vacíos.
  Future<Map<String, dynamic>> setTags(String trackId, List<String> tags) async {
    final normalized = tags
        .map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty)
        .toList();
    try {
      return await _sendJson(
        'PUT',
        '/tracks/${Uri.encodeComponent(trackId)}/tags',
        body: {'tags': normalized},
      );
    } catch (e) {
      _remember(e, 'al guardar etiquetas');
      await _local.patchTrack(trackId, {'tags': normalized});
      return {'id': trackId, 'tags': normalized};
    }
  }

  /// URI + cabeceras para reproducir en streaming un archivo del motor
  /// (`GET /file` con Range): ExoPlayer bufa progresivamente y suena sin
  /// esperar la descarga completa. El Bearer va en cabecera, nunca en la URL.
  Future<(Uri, Map<String, String>)> serverFileStream(String serverPath) async =>
      (_uri('/file', {'path': serverPath}), await _headers(json: false));

  Future<File> downloadAudioFile(String serverPath, String localName) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/juicy-crush/offline');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    // Nombre plano siempre: el contrato de /file jamás recibe rutas del
    // buzón local, y un `localName` con separadores no debe escapar.
    final safeName = localName.split(RegExp(r'[\\/]')).last;
    if (safeName.isEmpty || safeName == '.' || safeName == '..') {
      throw StateError('Nombre de archivo local no válido.');
    }
    final target = File('${dir.path}/$safeName');
    if (target.existsSync() && target.lengthSync() > 0) return target;
    final client = http.Client();
    try {
      final request = http.Request(
        'GET',
        _uri('/file', {'path': serverPath}),
      )..headers.addAll(await _headers(json: false));
      // Timeout solo hasta cabeceras: el cuerpo puede tardar lo que tarde
      // el archivo; se vuelca a disco en streaming, nunca entero en memoria.
      final streamed = await client.send(request).timeout(_defaultTimeout);
      if (streamed.statusCode != 200) {
        final body = await streamed.stream.bytesToString();
        throw ApiException(streamed.statusCode, body);
      }
      final sink = target.openWrite();
      try {
        await streamed.stream.pipe(sink);
      } catch (_) {
        await sink.close();
        if (target.existsSync()) target.deleteSync();
        rethrow;
      }
      return target;
    } finally {
      client.close();
    }
  }

  Future<Map<String, dynamic>> onlineSearch(String query) async {
    try {
      return await _getJson('/online/search', {'q': query});
    } catch (e) {
      _remember(e, 'al buscar en línea');
      final results = await _youtube.searchTokenized(query);
      return {'query': query, 'count': results.length, 'results': results};
    }
  }

  Future<Map<String, dynamic>> importFoundTrack(String url, {String? title}) async {
    final body = <String, dynamic>{'url': url};
    if (title != null && title.isNotEmpty) body['title'] = title;
    try {
      return await _postJson('/tracks/import-url', body, timeout: const Duration(seconds: 90));
    } catch (e) {
      _remember(e, 'al importar el enlace');
      final video = await _youtube.video(url);
      if (title != null && title.isNotEmpty) video['title'] = title;
      final existing = await _local.playlist('online:finds');
      final tracks = List<dynamic>.from(existing?['tracks'] ?? const <dynamic>[]);
      if (!tracks.any((t) => t is Map && t['id'] == video['id'])) {
        tracks.add(video);
      }
      await _local.upsertPlaylist({
        'id': 'online:finds',
        'title': 'Hallados online',
        'source_url': url,
        'tracks': tracks,
      });
      return {'ok': true, 'id': video['id'], 'title': video['title']};
    }
  }

  Future<Map<String, dynamic>> addWatch(String url) =>
      _postJson('/watch', {'url': url});

}
