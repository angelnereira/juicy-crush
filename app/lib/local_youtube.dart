import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// Motor YouTube embebido: búsqueda y descarga de audio sin servidor central.
class LocalYouTube {
  final YoutubeExplode _yt = YoutubeExplode();

  void close() => _yt.close();

  Future<List<Map<String, dynamic>>> search(String query) async {
    final list = await _yt.search.search(query);
    return list.take(12).map((v) {
      return <String, dynamic>{
        'id': v.id.value,
        'title': v.title,
        'channel': v.author,
        'url': 'https://www.youtube.com/watch?v=${v.id.value}',
        'duration_secs': v.duration?.inSeconds,
      };
    }).toList();
  }

  Future<Map<String, dynamic>> playlist(String url) async {
    final id = _extractId(url);
    if (id == null) throw ArgumentError('Enlace de playlist no válido');

    // youtube_explode no devuelve los videos de playlists de YouTube Music,
    // así que se lee el orden desde la página y se completa metadata por vídeo.
    final response = await http.get(
      Uri.parse('https://www.youtube.com/playlist?list=$id'),
      headers: const {
        'User-Agent':
            'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
      },
    ).timeout(const Duration(seconds: 30));
    final ids = <String>[];
    for (final match in RegExp(r'"videoId":"([\w-]{11})"').allMatches(response.body)) {
      final videoId = match.group(1)!;
      if (!ids.contains(videoId)) ids.add(videoId);
    }
    if (ids.isEmpty) throw StateError('No se pudo leer la playlist.');

    final tracks = <Map<String, dynamic>>[];
    for (var i = 0; i < ids.length; i++) {
      final videoId = ids[i];
      String title = 'Pista ${i + 1}';
      String? channel;
      int? duration;
      try {
        final video = await _yt.videos.get(VideoId(videoId));
        title = video.title;
        channel = video.author;
        duration = video.duration?.inSeconds;
      } catch (_) {}
      tracks.add({
        'id': videoId,
        'title': title,
        'channel': channel,
        'url': 'https://www.youtube.com/watch?v=$videoId',
        'duration_secs': duration,
      });
    }
    return {'id': id, 'title': 'Playlist importada', 'tracks': tracks};
  }

  Future<Map<String, dynamic>> video(String url) async {
    final id = _extractId(url);
    if (id == null) throw ArgumentError('Enlace de YouTube no válido');
    final v = await _yt.videos.get(VideoId(id));
    return {
      'id': v.id.value,
      'title': v.title,
      'channel': v.author,
      'url': 'https://www.youtube.com/watch?v=${v.id.value}',
      'duration_secs': v.duration?.inSeconds,
      'published_at': v.uploadDate?.toIso8601String().substring(0, 10),
      'view_count': v.engagement.viewCount,
    };
  }

  /// Descarga audio en fragmentos; si YouTube corta la conexión, renueva el manifest.
  Future<File> downloadAudio(
    String urlOrId,
    String destination, {
    void Function(int done, int total)? onProgress,
  }) async {
    final id = _extractId(urlOrId) ?? urlOrId;
    final target = File(destination);
    if (!target.parent.existsSync()) target.parent.createSync(recursive: true);

    const chunkSize = 512 * 1024;
    var start = 0;
    var total = 0;

    for (var attempt = 0; attempt < 24; attempt++) {
      final manifest = await _yt.videos.streamsClient.getManifest(id);
      final audio = manifest.audioOnly.withHighestBitrate();
      total = audio.size.totalBytes;
      final end = (start + chunkSize - 1) < total ? start + chunkSize - 1 : total - 1;
      final uri = audio.url.replace(queryParameters: {
        ...audio.url.queryParameters,
        'range': '$start-$end',
      });
      try {
        final response = await http
            .get(uri, headers: {'Range': 'bytes=$start-$end'})
            .timeout(const Duration(seconds: 40));
        if (response.statusCode != 206 && response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode}');
        }
        await target.writeAsBytes(response.bodyBytes, mode: FileMode.append);
        start = end + 1;
        onProgress?.call(start, total);
        if (start >= total) return target;
      } catch (_) {
        await Future.delayed(
          Duration(milliseconds: (1500 * (attempt + 1)).clamp(1500, 15000)),
        );
      }
    }

    if (target.existsSync() && target.lengthSync() > 0 && start >= total) {
      return target;
    }
    throw StateError('No se pudo completar la descarga. Inténtalo de nuevo.');
  }

  String? _extractId(String value) {
    final uri = Uri.tryParse(value);
    if (uri != null) {
      final listId = uri.queryParameters['list'];
      if (listId != null && listId.isNotEmpty) return listId;
      final videoId = uri.queryParameters['v'];
      if (videoId != null && videoId.isNotEmpty) return videoId;
    }
    final match = RegExp(r'(?:v=|list=|youtu\.be/|shorts/)([\w-]{11,})')
        .firstMatch(value);
    return match?.group(1);
  }
}
