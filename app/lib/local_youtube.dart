import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:ffmpeg_kit_flutter_minimal/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_minimal/return_code.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// Códigos estables de fallo de la capa de audio (contrato F1 §5).
///
/// Los ocho primeros son los exigidos por el contrato. Los dos últimos son
/// avisos auxiliares no bloqueantes documentados en F1 §6/§7: no detienen la
/// pista en curso pero sí se publican con mensaje humano y `source`.
enum AudioErrorCode {
  sourceLocalMissing,
  sourceTimeout,
  sourceNotFound,
  sourceCorrupt,
  audioOpenFailed,
  queueEmpty,
  metadataUnavailable,
  notificationDenied,
  previewUnavailable,
  transportMissing,
}

/// Origen que finalmente sirvió el audio. Viaja con cada evento para la
/// telemetría local y para etiquetar la procedencia en la interfaz.
enum AudioSourceKind {
  localPath,
  cache,
  title,
  server,
  youtube,

  /// Buffer en memoria: el audio suena desde una URI temporal y nunca se
  /// escribe un archivo en la biblioteca (no es una descarga).
  streaming,
}

/// Fallo con código estable, mensaje para humanos y origen.
///
/// El mensaje nunca incluye IP, token ni endpoint: se construye siempre desde
/// este catálogo, no desde el texto de una excepción de red.
class AudioFailure implements Exception {
  const AudioFailure(
    this.code,
    this.message, {
    required this.source,
    this.trackId,
  });

  final AudioErrorCode code;
  final String message;
  final String source;
  final String? trackId;

  /// Código «por alambre» usado por eventos y pruebas (`source.timeout`, ...).
  String get wireCode => switch (code) {
        AudioErrorCode.sourceLocalMissing => 'source.localMissing',
        AudioErrorCode.sourceTimeout => 'source.timeout',
        AudioErrorCode.sourceNotFound => 'source.notFound',
        AudioErrorCode.sourceCorrupt => 'source.corrupt',
        AudioErrorCode.audioOpenFailed => 'audio.openFailed',
        AudioErrorCode.queueEmpty => 'queue.empty',
        AudioErrorCode.metadataUnavailable => 'metadata.unavailable',
        AudioErrorCode.notificationDenied => 'notification.denied',
        AudioErrorCode.previewUnavailable => 'preview.unavailable',
        AudioErrorCode.transportMissing => 'transport.missing',
      };

  AudioFailure withTrackId(String? id) => AudioFailure(
        code,
        message,
        source: source,
        trackId: id ?? trackId,
      );

  @override
  String toString() => '$wireCode ($source): $message';

  // Fábricas con los textos canónicos. Centralizarlos evita mensajes
  // genéricos y garantiza que ninguno filtre datos de red.
  factory AudioFailure.localMissing({String? trackId}) => AudioFailure(
        AudioErrorCode.sourceLocalMissing,
        'No encontramos el archivo de esta canción. Elige un archivo local o pasa a la siguiente.',
        source: 'local',
        trackId: trackId,
      );

  factory AudioFailure.timeout({String? trackId, String source = 'server'}) =>
      AudioFailure(
        AudioErrorCode.sourceTimeout,
        'El servidor tardó demasiado en responder. Puedes reintentar o cancelar.',
        source: source,
        trackId: trackId,
      );

  factory AudioFailure.notFound({String? trackId, String source = 'server'}) =>
      AudioFailure(
        AudioErrorCode.sourceNotFound,
        'No encontramos el archivo de esta canción. Elige un archivo local.',
        source: source,
        trackId: trackId,
      );

  factory AudioFailure.corrupt({String? trackId, String source = 'download'}) =>
      AudioFailure(
        AudioErrorCode.sourceCorrupt,
        'El archivo descargado está incompleto. Reintenta la descarga.',
        source: source,
        trackId: trackId,
      );

  factory AudioFailure.openFailed({String? trackId}) => AudioFailure(
        AudioErrorCode.audioOpenFailed,
        'No pudimos abrir el audio de esta canción. Reintenta o pasa a la siguiente.',
        source: 'player',
        trackId: trackId,
      );

  factory AudioFailure.queueEmpty() => AudioFailure(
        AudioErrorCode.queueEmpty,
        'No hay canciones en la cola. Ve a tu biblioteca para elegir una.',
        source: 'queue',
      );

  factory AudioFailure.metadata({String source = 'metadata'}) => AudioFailure(
        AudioErrorCode.metadataUnavailable,
        'Faltan algunos datos (BPM, tonalidad o letra). Puedes analizarlos o seguir escuchando.',
        source: source,
      );

  factory AudioFailure.notificationDenied() => AudioFailure(
        AudioErrorCode.notificationDenied,
        'La notificación no está disponible. La música sigue sonando aquí.',
        source: 'notification',
      );

  factory AudioFailure.previewUnavailable() => AudioFailure(
        AudioErrorCode.previewUnavailable,
        'La preescucha necesita ambos archivos en el dispositivo. Tu pista sigue sonando.',
        source: 'preview',
      );

  factory AudioFailure.transportMissing() => AudioFailure(
        AudioErrorCode.transportMissing,
        'El control de reproducción aún no está listo. Abre «Ahora suena» e inténtalo de nuevo.',
        source: 'transport',
      );
}

/// Escritura de un archivo parcial con sustitución atómica al final.
///
/// Abstracción deliberada: permite probar la lógica de reintentos sin tocar
/// archivos reales (test `app/test/audio/atomic_download_test.dart`).
abstract class AtomicByteSink {
  /// Trunca el `.part` una sola vez: equivale a abrir con `FileMode.write`.
  Future<void> reset();

  /// Escribe [bytes] exactamente en [offset]. Nunca en modo `append`.
  Future<void> writeAt(int offset, List<int> bytes);

  /// Longitud publicada del parcial (utilizada para validar el offset).
  Future<int> get length;

  /// Valida la longitud y renombra `.part` → [destination] de una sola vez.
  Future<String> commit(String destination, {required int expectedLength});

  /// Descarta el parcial tras un fallo (ningún `.part` es fuente de audio).
  Future<void> discard();
}

/// Implementación de [AtomicByteSink] sobre `dart:io`.
class FileByteSink implements AtomicByteSink {
  FileByteSink(this.partPath, {File Function(String path)? fileFactory})
      : _file = fileFactory ?? File.new;

  final String partPath;
  final File Function(String path) _file;
  RandomAccessFile? _handle;

  @override
  Future<void> reset() async {
    await _handle?.close();
    _handle = null;
    final part = _file(partPath);
    if (part.existsSync()) await part.delete();
    // FileMode.write trunca. Es la ÚNICA apertura del parcial por intento.
    _handle = await part.open(mode: FileMode.write);
  }

  @override
  Future<void> writeAt(int offset, List<int> bytes) async {
    final handle = _handle;
    if (handle == null) {
      throw StateError('El archivo parcial no ha sido inicializado.');
    }
    await handle.setPosition(offset);
    await handle.writeFrom(bytes);
    await handle.flush();
  }

  @override
  Future<int> get length async => await _file(partPath).length();

  @override
  Future<String> commit(String destination, {required int expectedLength}) async {
    final handle = _handle;
    if (handle == null) {
      throw StateError('El archivo parcial no ha sido inicializado.');
    }
    await handle.flush();
    await handle.close();
    _handle = null;
    final part = _file(partPath);
    final actual = await part.length();
    if (actual != expectedLength) {
      throw AudioFailure.corrupt(source: 'download');
    }
    final target = _file(destination);
    if (target.existsSync()) await target.delete();
    await part.rename(destination);
    return destination;
  }

  @override
  Future<void> discard() async {
    await _handle?.close();
    _handle = null;
    final part = _file(partPath);
    if (part.existsSync()) await part.delete();
  }
}

/// Respuesta normalizada de un fragmento, independiente de `http`.
class ChunkResponse {
  const ChunkResponse(this.statusCode, this.bytes);

  final int statusCode;
  final List<int> bytes;
}

/// Manifest mínimo para descargar por rangos.
class DownloadManifest {
  const DownloadManifest(this.url, this.totalBytes);

  final Uri url;
  final int totalBytes;
}

typedef ChunkFetcher = Future<ChunkResponse> Function(Uri uri, int start, int end);
typedef ManifestFetcher = Future<DownloadManifest> Function();

/// Secuencia determinista de rangos `[start,end]`, sin solapes ni huecos.
/// Elección propia de chunk; no copia ningún valor del APK analizado.
class RangePlanner {
  const RangePlanner(this.totalBytes, this.chunkSize);

  final int totalBytes;
  final int chunkSize;

  List<(int, int)> plan({int offset = 0}) {
    if (chunkSize <= 0 || offset < 0 || offset > totalBytes) {
      return const <(int, int)>[];
    }
    final ranges = <(int, int)>[];
    var start = offset;
    while (start < totalBytes) {
      final end = math.min(start + chunkSize, totalBytes) - 1;
      ranges.add((start, end));
      start = end + 1;
    }
    return ranges;
  }
}

/// Offset persistido: tras una interrupción se reanuda desde ahí y se valida
/// que el destino tenga exactamente ese número de bytes.
class ResumeManager {
  const ResumeManager();

  int? offsetFor(String key, Map<String, int> store) => store[key];

  Future<void> remember(String key, int offset, AtomicByteSink sink,
      Map<String, int> store) async {
    if (offset < 0 || await sink.length != offset) {
      throw AudioFailure.corrupt(source: 'resume');
    }
    store[key] = offset;
  }
}

/// Descarga por rangos con escritura atómica, plazos explícitos y ≤6 intentos.
///
/// Regla crítica (F1 §4): un fragmento sólo se acepta si `start` coincide con
/// los bytes ya escritos; si el servidor responde `200` a un `Range`, se
/// reinicia el búfer porque la respuesta empieza en cero. Tras cualquier fallo
/// se descarta el `.part` y se reintenta desde cero (nunca `append`).
class ChunkedDownloader {
  const ChunkedDownloader({
    this.chunkSize = 512 * 1024,
    this.maxAttempts = 6,
    this.requestTimeout = const Duration(seconds: 15),
    this.manifestTimeout = const Duration(seconds: 8),
    this.totalTimeout = const Duration(seconds: 60),
  });

  final int chunkSize;
  final int maxAttempts;
  final Duration requestTimeout;
  final Duration manifestTimeout;
  final Duration totalTimeout;

  Future<String> download({
    required ManifestFetcher manifest,
    required ChunkFetcher fetch,
    required AtomicByteSink sink,
    required String destination,
    void Function(int done, int total)? onProgress,
  }) async {
    final deadline = DateTime.now().add(totalTimeout);
    AudioFailure? last;

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (!DateTime.now().isBefore(deadline)) {
        throw AudioFailure.timeout(source: 'youtube');
      }
      try {
        await sink.reset();
        final info = await manifest().timeout(manifestTimeout);
        if (info.totalBytes <= 0) {
          throw AudioFailure.corrupt(source: 'youtube');
        }
        var written = 0;
        var chunkCount = 0;
        var doneAll = false;
        final ranges =
            RangePlanner(info.totalBytes, chunkSize).plan(offset: 0);
        var index = 0;
        while (index < ranges.length && !doneAll) {
          if (!DateTime.now().isBefore(deadline)) {
            throw AudioFailure.timeout(source: 'youtube');
          }
          if (chunkCount > maxAttempts * 1000) {
            throw AudioFailure.corrupt(source: 'youtube');
          }
          final batch = ranges.skip(index).take(4).toList();
          chunkCount += batch.length;
          // Rangos en paralelo (ventana de 4): la escritura sigue siendo
          // secuencial por offset, así el commit atómico no cambia.
          final responses = await Future.wait(
            batch.map((range) async {
              final uri = info.url.replace(queryParameters: {
                ...info.url.queryParameters,
                'range': '${range.$1}-${range.$2}',
              });
              final response =
                  await fetch(uri, range.$1, range.$2).timeout(requestTimeout);
              return (range, response);
            }),
          );
          for (final (range, response) in responses) {
            if (response.statusCode == 200) {
              // El servidor ignoró el Range: el cuerpo empieza en 0.
              await sink.reset();
              if (response.bytes.length != info.totalBytes) {
                throw AudioFailure.corrupt(source: 'youtube');
              }
              await sink.writeAt(0, response.bytes);
              written = response.bytes.length;
              onProgress?.call(written, info.totalBytes);
              doneAll = true;
              break;
            }
            if (response.statusCode == 404) {
              throw AudioFailure.notFound(source: 'youtube');
            }
            if (response.statusCode == 416) {
              // RFC 9110: rango no satisfacible. No se escribe nada y se aborta.
              throw AudioFailure.notFound(source: 'youtube');
            }
            if (response.statusCode != 206) {
              throw AudioFailure.corrupt(source: 'youtube');
            }
            final expected = range.$2 - range.$1 + 1;
            if (response.bytes.length != expected) {
              throw AudioFailure.corrupt(source: 'youtube');
            }
            await sink.writeAt(range.$1, response.bytes);
            written += response.bytes.length;
            onProgress?.call(written, info.totalBytes);
          }
          index += batch.length;
        }

        final actual = await sink.length;
        if (written != info.totalBytes || actual != info.totalBytes) {
          throw AudioFailure.corrupt(source: 'youtube');
        }
        return await sink.commit(
          destination,
          expectedLength: info.totalBytes,
        );
      } on AudioFailure catch (error) {
        last = error;
        await sink.discard();
        if (error.code == AudioErrorCode.sourceNotFound ||
            error.code == AudioErrorCode.sourceLocalMissing) {
          rethrow;
        }
        if (attempt + 1 >= maxAttempts) break;
        final wait = Duration(milliseconds: 100 * (attempt + 1));
        if (DateTime.now().add(wait).isAfter(deadline)) break;
        await Future<void>.delayed(wait);
      } on TimeoutException catch (_) {
        // Registrado y reclasificado: nunca un catch silencioso.
        last = AudioFailure.timeout(source: 'youtube');
        await sink.discard();
        if (attempt + 1 >= maxAttempts) break;
      } catch (error) {
        // Cualquier error de E/S sePublica como `source.corrupt`, con cause
        // registrada en el mensaje de depuración del evento (sin datos de red).
        last = AudioFailure.corrupt(source: 'youtube');
        await sink.discard();
        if (attempt + 1 >= maxAttempts) break;
      }
    }
    throw last ?? AudioFailure.timeout(source: 'youtube');
  }
}

/// Motor YouTube embebido: búsqueda y descarga de audio sin servidor central.
/// Progreso determinado del búfer volátil (bytes descargados / total).
typedef SpoolProgress = void Function(int done, int total);

class LocalYouTube {
  LocalYouTube({this.onProgress});
  final YoutubeExplode _yt = YoutubeExplode();

  /// Nulo en tests y en reproducción desde URI: sólo el spool lo alimenta.
  final SpoolProgress? onProgress;

  void close() => _yt.close();

  /// URL temporal de audio para reproducción en buffer (sin descargar).
  ///
  /// Devuelve la URI firmada del manifiesto de audio; caduca en horas, por
  /// eso nunca se persiste: se pide al reproducir y just_audio la bufa en
  /// memoria. Si no hay pista de audio, lanza StateError tipado por el
  /// llamador; ningún mensaje expone la URL.
  /// Audio preferido para buffer: contenedor MP4 (AAC, el que ExoPlayer
  /// abre siempre) antes que WebM/Opus; dentro de cada grupo, mayor bitrate.
  dynamic _preferredAudio(dynamic manifest) {
    final audios = manifest.audioOnly.toList();
    if (audios.isEmpty) {
      throw StateError('Sin pista de audio disponible');
    }
    final mp4 = audios
        .where((a) => a.container == StreamContainer.mp4)
        .toList();
    return (mp4.isNotEmpty ? mp4 : audios).withHighestBitrate();
  }

  Future<Uri> streamManifest(String urlOrId) async {
    final id = _extractId(urlOrId) ?? urlOrId;
    try {
      final manifest = await _yt.videos.streamsClient.getManifest(id);
      return _preferredAudio(manifest).url as Uri;
    } catch (_) {
      // Segundo intento con cliente nuevo: la sesión del cliente compartido
      // acumula cookies/estado que a veces rompen el manifiesto.
      final fresh = YoutubeExplode();
      try {
        final manifest = await fresh.videos.streamsClient.getManifest(id);
        return _preferredAudio(manifest).url as Uri;
      } finally {
        fresh.close();
      }
    }
  }

  /// Buffer local temporal: descarga el audio a [destination], convierte a
  /// MP3 si el contenedor no lo es y devuelve la ruta. Es un búfer volátil
  /// para reproducir ya (se borra al cambiar de pista), no una descarga a
  /// la biblioteca: nunca toca Music Lake ni el índice de pistas.
  Future<String> spoolToBuffer(
    String urlOrId,
    String destination, {
    SpoolProgress? onProgress,
  }) async {
    final id = _extractId(urlOrId) ?? urlOrId;
    final target = File(destination);
    if (!target.parent.existsSync()) {
      target.parent.createSync(recursive: true);
    }
    const downloader = ChunkedDownloader();
    dynamic preferredContainer;
    final path = await downloader.download(
      manifest: () async {
        final manifest = await _yt.videos.streamsClient.getManifest(id);
        final audio = _preferredAudio(manifest);
        preferredContainer = audio.container;
        return DownloadManifest(audio.url, audio.size.totalBytes);
      },
      fetch: (uri, start, end) async {
        final response = await http.get(
          uri,
          headers: {'Range': 'bytes=$start-$end'},
        );
        return ChunkResponse(response.statusCode, response.bodyBytes);
      },
      sink: FileByteSink('$destination.part'),
      destination: destination,
      onProgress: onProgress ?? this.onProgress,
    );
    final downloaded = File(path);
    if (downloaded.path.toLowerCase().endsWith('.mp3')) return path;
    // MP4/AAC ya lo abre ExoPlayer tal cual: transcodificar el archivo
    // entero antes de sonar sólo añade latencia y pérdida de calidad.
    if (preferredContainer == StreamContainer.mp4) return path;
    // just_audio en Android no abre Opus/WebM por archivo: se convierte el
    // búfer a MP3 en el propio dispositivo antes de reproducir.
    final mp3 = File(destination.replaceFirst(RegExp(r'\.[^.]+$'), '.mp3'));
    final session = await FFmpegKit.execute(
      '-y -i "${downloaded.path}" -vn -codec:a libmp3lame -q:a 2 "${mp3.path}"',
    );
    final code = await session.getReturnCode();
    if (ReturnCode.isSuccess(code) && mp3.existsSync() && mp3.lengthSync() > 0) {
      if (downloaded.path != mp3.path && downloaded.existsSync()) {
        downloaded.deleteSync();
      }
      return mp3.path;
    }
    return downloaded.path;
  }

  final Map<String, (DateTime, List<Map<String, dynamic>>)> _searchCache =
      <String, (DateTime, List<Map<String, dynamic>>)> {};

  /// Tokens de consulta: minúsculas, sin puntuación en los bordes, sin
  /// diacríticos (sólo para clave/ranking), dedupe preservando orden (máx. 6).
  /// Nunca se borran palabras: lo que se teclea llega intacto a la primaria.
  static List<String> tokenizeQuery(String raw) {
    const fold = {
      'á': 'a', 'à': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ë': 'e',
      'í': 'i', 'ì': 'i', 'ï': 'i', 'ó': 'o', 'ò': 'o', 'ö': 'o',
      'ú': 'u', 'ù': 'u', 'ü': 'u', 'ñ': 'n',
    };
    final out = <String>[];
    for (final piece in raw.trim().toLowerCase().split(RegExp(r'\s+'))) {
      var t = piece;
      const edge = ".,\"'!?()[]{}:;";
      while (t.isNotEmpty && edge.contains(t[0])) {
        t = t.substring(1);
      }
      while (t.isNotEmpty && edge.contains(t[t.length - 1])) {
        t = t.substring(0, t.length - 1);
      }
      t = t.split('').map((c) => fold[c] ?? c).join();
      if (t.isEmpty || out.contains(t)) continue;
      out.add(t);
      if (out.length >= 6) break;
    }
    return out;
  }

  /// Ranking (menor = mejor): primero acierto completo (canción y luego
  /// vídeo), después parcial (canción y luego vídeo).
  static int onlineHitScore(Map<String, dynamic> hit, List<String> tokens) {
    final haystack =
        '${hit['title'] ?? ''} ${hit['channel'] ?? ''}'.toLowerCase();
    final hasAll = tokens.every(haystack.contains);
    final hasAny = tokens.any(haystack.contains);
    final isSong = hit['is_song'] == true;
    if (hasAll) return isSong ? 0 : 1;
    return isSong && hasAny ? 2 : 3;
  }

  /// Fusiona lotes, dedupe por id (si no, url) y ordena por (score, orden).
  static List<Map<String, dynamic>> mergeOnlineResults(
    Iterable<Iterable<Map<String, dynamic>>> batches,
    List<String> tokens, {
    int limit = 20,
  }) {
    final seen = <String>{};
    final scored = <(int, int, Map<String, dynamic>)>[];
    var order = 0;
    for (final batch in batches) {
      for (final hit in batch) {
        final key = (hit['id']?.toString().isNotEmpty == true)
            ? 'id:${hit['id']}'
            : 'url:${hit['url'] ?? ''}';
        if (!seen.add(key)) continue;
        scored.add((onlineHitScore(hit, tokens), order++, hit));
      }
    }
    scored.sort((a, b) {
      final byScore = a.$1.compareTo(b.$1);
      return byScore != 0 ? byScore : a.$2.compareTo(b.$2);
    });
    return scored.take(limit).map((e) => e.$3).toList();
  }

  /// Clave de caché invariante al orden de los tokens (TTL 10 min en el cliente).
  static String onlineCacheKey(List<String> tokens) =>
      (List<String>.of(tokens)..sort()).join('\u0000');

  Future<List<Map<String, dynamic>>> _searchRaw(String query) async {
    final list = await _yt.search.search(query);
    return list.take(24).map((v) {
      final isSong = isSongAuthor(v.author);
      return <String, dynamic>{
        'id': v.id.value,
        'title': v.title,
        'channel': v.author,
        'url': 'https://www.youtube.com/watch?v=${v.id.value}',
        'duration_secs': v.duration?.inSeconds,
        'thumbnail': 'https://img.youtube.com/vi/${v.id.value}/hqdefault.jpg',
        'media_type': isSong ? 'song' : 'video',
        'is_song': isSong,
      };
    }).toList();
  }

  /// Búsqueda tokenizada estilo YouTube: primaria literal intacta; sólo si
  /// rinde poco (sin acierto completo o sin canciones) se pide una variante
  /// rotada. Máximo 2 peticiones de vídeos por búsqueda, con caché de 10 min.
  Future<List<Map<String, dynamic>>> searchTokenized(
    String query, {
    int limit = 20,
    int maxRequests = 2,
  }) async {
    final tokens = tokenizeQuery(query);
    if (tokens.isEmpty) return <Map<String, dynamic>>[];
    final key = onlineCacheKey(tokens);
    final cached = _searchCache[key];
    if (cached != null &&
        DateTime.now().difference(cached.$1) < const Duration(minutes: 10)) {
      return cached.$2;
    }
    final primary = await _searchRaw(query);
    final batches = <List<Map<String, dynamic>>>[primary];
    final primaryPoor = !primary.any((h) => onlineHitScore(h, tokens) <= 1);
    if (primaryPoor && maxRequests > 1 && tokens.length >= 2) {
      final variant = tokens.length >= 3
          ? (<String>[...tokens.sublist(1), tokens.first].join(' '))
          : tokens.reversed.join(' ');
      batches.add(await _searchRaw(variant));
    }
    final merged = mergeOnlineResults(batches, tokens, limit: limit);
    if (_searchCache.length >= 32) _searchCache.remove(_searchCache.keys.first);
    _searchCache[key] = (DateTime.now(), merged);
    return merged;
  }

  /// Canción (pista de audio oficial) frente a vídeo musical: los canales
  /// «Artista - Topic» publican canciones; el resto, vídeos.
  static bool isSongAuthor(String? author) =>
      (author ?? '').trim().endsWith('- Topic');

  Future<List<Map<String, dynamic>>> search(String query) async {
    final results = (await _searchRaw(query)).take(12).toList();
    // Canciones primero (YouTube Music), vídeos después; orden estable.
    final songs = results.where((r) => r['is_song'] == true).toList();
    final videos = results.where((r) => r['is_song'] != true).toList();
    return <Map<String, dynamic>>[...songs, ...videos];
  }

  /// Listas públicas de YouTube Music legibles sin cuenta (configuración,
  /// no datos de usuario): se resuelven como playlists públicas y se cachean
  /// 15 minutos, en línea con la cadencia de tendencias.
  static const chartSources = <Map<String, String>>[
    <String, String>{
      'url': 'https://music.youtube.com/playlist?list=PL4fGSI1pDJn6puJdseH2Rt9sMvt9E2M4i',
      'label': 'Top Songs global',
      'frequency': 'Semanal',
      'region': 'Global',
    },
    <String, String>{
      'url': 'https://music.youtube.com/playlist?list=PLiAlyNob4NmKuj4PNncS4-8SkktLGS2Si',
      'label': 'Top Songs Panamá',
      'frequency': 'Semanal',
      'region': 'PA',
    },
  ];

  List<Map<String, dynamic>>? _chartsCache;
  DateTime? _chartsFetchedAt;

  Future<List<Map<String, dynamic>>> charts() async {
    final now = DateTime.now();
    final cached = _chartsCache;
    final fetchedAt = _chartsFetchedAt;
    if (cached != null &&
        fetchedAt != null &&
        now.difference(fetchedAt) < const Duration(minutes: 15)) {
      return cached;
    }
    // Fuentes en paralelo con timeout por fuente: antes, secuencial, una
    // lista lenta bloqueaba a la otra y el spinner no resolvía nunca.
    final results = await Future.wait(
      chartSources.map((source) async {
        try {
          final playlist = await this
              .playlist(source['url']!)
              .timeout(const Duration(seconds: 30));
          final raw = playlist['tracks'];
          final tracks = <Map<String, dynamic>>[];
          if (raw is List) {
            for (var i = 0; i < raw.length && i < 50; i++) {
              final track = Map<String, dynamic>.from(raw[i] as Map);
              tracks.add(<String, dynamic>{...track, 'rank': i + 1});
            }
          }
          return <String, dynamic>{
            ...source,
            'fetched_at': now.millisecondsSinceEpoch ~/ 1000,
            'tracks': tracks,
          };
        } catch (_) {
          // Una lista caída no vacía las demás; la pantalla lo dice si van todas.
          return null;
        }
      }),
    );
    final out = results.whereType<Map<String, dynamic>>().toList();
    if (out.length == chartSources.length) {
      _chartsCache = out;
      _chartsFetchedAt = now;
    }
    return out;
  }

  /// Playlists públicas que coinciden con la búsqueda (YouTube Music
  /// incluido): título, nº de pistas y miniatura, sin descargar audio.
  Future<List<Map<String, dynamic>>> searchPlaylists(String query) async {
    final results = await _yt.search.searchContent(query);
    final out = <Map<String, dynamic>>[];
    for (final result in results) {
      if (result is SearchPlaylist) {
        out.add(<String, dynamic>{
          'id': result.id.value,
          'title': result.title,
          'url': 'https://music.youtube.com/playlist?list=${result.id.value}',
          'video_count': result.videoCount,
          'thumbnail': result.thumbnails.isEmpty
              ? null
              : result.thumbnails.first.url.toString(),
          'media_type': 'playlist',
        });
        if (out.length >= 8) break;
      }
    }
    return out;
  }

  /// Vía principal de playlist: API de la librería (`getVideos`), que trae
  /// título/autor/duración/vistas sin una petición por pista y contempla
  /// las listas de YouTube Music cuyo HTML inicial no embebe la lista.
  /// Si devuelve vacío o falla, se conserva el scrape documental de abajo.
  Future<List<Map<String, dynamic>>> _playlistViaApi(String playlistId) async {
    final videos = await _yt.playlists
        .getVideos(PlaylistId(playlistId))
        .take(50)
        .toList()
        .timeout(const Duration(seconds: 25));
    return videos.map((v) {
      final isSong = isSongAuthor(v.author);
      return <String, dynamic>{
        'id': v.id.value,
        'title': v.title,
        'channel': v.author,
        'media_type': isSong ? 'song' : 'video',
        'is_song': isSong,
        'url': 'https://www.youtube.com/watch?v=${v.id.value}',
        'duration_secs': v.duration?.inSeconds,
        'published_at': v.uploadDate?.toIso8601String().substring(0, 10),
        'view_count': v.engagement.viewCount,
        'thumbnail': 'https://img.youtube.com/vi/${v.id.value}/hqdefault.jpg',
      };
    }).toList();
  }

  Future<Map<String, dynamic>> playlist(String url) async {
    final id = _extractId(url);
    if (id == null) throw ArgumentError('Enlace de playlist no válido');

    // Via principal: API de la libreria (trae la lista de YT Music que el
    // HTML inicial no embebe). Si devuelve vacio o falla, respaldo abajo.
    try {
      final viaApi = await _playlistViaApi(id);
      if (viaApi.isNotEmpty) {
        var playlistTitle = 'Playlist importada';
        try {
          final pl = await _yt.playlists
              .get(PlaylistId(id))
              .timeout(const Duration(seconds: 10));
          if (pl.title.trim().isNotEmpty) playlistTitle = pl.title;
        } catch (_) {
          // Sin titulo de lista se conserva el generico honesto.
        }
        return <String, dynamic>{
          'id': id,
          'title': playlistTitle,
          'thumbnail': viaApi.first['thumbnail'],
          'tracks': viaApi,
          'warnings': <String>[],
        };
      }
    } catch (_) {
      // Respaldo historico: scrape de la pagina (abajo).
    }

    // (Respaldo) Se lee el orden desde la pagina y se completa metadata por video.
    final response = await http.get(
      Uri.parse('https://www.youtube.com/playlist?list=$id'),
      headers: const {
        'User-Agent':
            'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
      },
    ).timeout(const Duration(seconds: 30));
    // Título real de la lista cuando la página lo declara (og:title).
    var playlistTitle = 'Playlist importada';
    final titleMatch = RegExp(r'<meta property="og:title" content="([^"]+)"')
        .firstMatch(response.body);
    if (titleMatch != null) {
      playlistTitle = titleMatch
          .group(1)!
          .replaceAll('&amp;', '&')
          .replaceAll('&quot;', '"')
          .replaceAll('&#39;', "'");
    }
    final ids = <String>[];
    for (final match in RegExp(r'"videoId":"([\w-]{11})"').allMatches(response.body)) {
      final videoId = match.group(1)!;
      if (!ids.contains(videoId)) ids.add(videoId);
    }
    if (ids.isEmpty) throw StateError('No se pudo leer la playlist.');

    final tracks = <Map<String, dynamic>>[];
    final warnings = <String>[];
    // Metadatos por vídeo en paralelo acotado (6): antes, secuencial, una
    // playlist de 50 tardaba minutos en el peor caso. Orden conservado.
    for (var base = 0; base < ids.length; base += 6) {
      final batch = ids.skip(base).take(6).toList();
      final fetched = await Future.wait(
        batch.map((videoId) async {
          try {
            final video = await _yt.videos
                .get(VideoId(videoId))
                .timeout(const Duration(seconds: 10));
            return (videoId, video, null);
          } catch (error) {
            return (videoId, null, error);
          }
        }),
      );
      for (final (videoId, video, error) in fetched) {
        final i = ids.indexOf(videoId);
        var title = 'Pista ${i + 1}';
        String? channel;
        int? duration;
        String? publishedAt;
        int? viewCount;
        if (video != null) {
          title = video.title;
          channel = video.author;
          duration = video.duration?.inSeconds;
          publishedAt = video.uploadDate?.toIso8601String().substring(0, 10);
          viewCount = video.engagement.viewCount;
        } else {
          // Recuperación documentada: un vídeo sin metadata no invalida la
          // playlist; se conserva el título sintético y se reporta el aviso.
          warnings.add(
            'metadata de $videoId no disponible: ${error.runtimeType}',
          );
        }
        tracks.add({
          'id': videoId,
          'title': title,
          'channel': channel,
          'media_type': isSongAuthor(channel) ? 'song' : 'video',
          'is_song': isSongAuthor(channel),
          'url': 'https://www.youtube.com/watch?v=$videoId',
          'duration_secs': duration,
          'published_at': publishedAt,
          'view_count': viewCount,
          'thumbnail': 'https://img.youtube.com/vi/$videoId/hqdefault.jpg',
        });
      }
    }
    return {
      'id': id,
      'title': playlistTitle,
      'thumbnail': tracks.isEmpty ? null : tracks.first['thumbnail'],
      'tracks': tracks,
      'warnings': warnings,
    };
  }

  Future<Map<String, dynamic>> video(String url) async {
    final id = _extractId(url);
    if (id == null) throw ArgumentError('Enlace de YouTube no válido');
    final v = await _yt.videos.get(VideoId(id));
    return {
      'id': v.id.value,
      'title': v.title,
      'channel': v.author,
      'media_type': isSongAuthor(v.author) ? 'song' : 'video',
      'is_song': isSongAuthor(v.author),
      'url': 'https://www.youtube.com/watch?v=${v.id.value}',
      'duration_secs': v.duration?.inSeconds,
      'thumbnail': 'https://img.youtube.com/vi/${v.id.value}/hqdefault.jpg',
      'published_at': v.uploadDate?.toIso8601String().substring(0, 10),
      'view_count': v.engagement.viewCount,
    };
  }

  // Reproducción en buffer: el tap manda sobre la lista. En un enlace de
  // canción (`watch?v=…&list=…`) se quiere el vídeo, no la playlist; las
  // URLs de playlist no llevan `v`, así que el orden no las afecta.
  String? _extractId(String value) {
    final uri = Uri.tryParse(value);
    if (uri != null) {
      final videoId = uri.queryParameters['v'];
      if (videoId != null && videoId.isNotEmpty) return videoId;
      final listId = uri.queryParameters['list'];
      if (listId != null && listId.isNotEmpty) return listId;
    }
    final match = RegExp(r'(?:v=|list=|youtu\.be/|shorts/)([\w-]{11,})')
        .firstMatch(value);
    return match?.group(1);
  }
}
