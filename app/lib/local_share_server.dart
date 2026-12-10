import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Equivalente a `basename` para separadores POSIX y Windows. Se define aquí
/// para no añadir `package:path` como dependencia directa sólo por esta check.
String _basename(String path) => path.split(RegExp(r'[\\/]')).last;

/// Servidor HTTP local en el teléfono para que Mixxx (en el PC) consuma los
/// audios ya descargados, sin tenerlos guardados en el PC.
class LocalShareServer {
  LocalShareServer({this.port = 18090});

  final int port;
  HttpServer? _server;

  bool get isRunning => _server != null;
  String? get address => _server?.address.address;

  String? _displayHost;

  /// IP en la LAN anunciada al usuario. Nunca `0.0.0.0`: esa es la dirección
  /// de bind, inalcanzable desde Mixxx.
  String get displayHost => _displayHost ?? address ?? '127.0.0.1';

  Future<String> start() async {
    if (_server != null) return 'http://$displayHost:$port';
    _server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    _displayHost = await localIp();
    _server!.listen(_handle);
    return 'http://$displayHost:$port';
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  Future<String> localIp() async {
    for (final interface in await NetworkInterface.list()) {
      for (final address in interface.addresses) {
        if (!address.isLoopback && address.type == InternetAddressType.IPv4) {
          return address.address;
        }
      }
    }
    return '127.0.0.1';
  }

  Future<List<Map<String, dynamic>>> _audioFiles() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/juicy-crush/offline');
    if (!dir.existsSync()) return const <Map<String, dynamic>>[];
    final files = <Map<String, dynamic>>[];
    for (final entity in dir.listSync()) {
      if (entity is File &&
          (entity.path.endsWith('.mp3') || entity.path.endsWith('.wav'))) {
        files.add({
          'name': entity.path.split(Platform.pathSeparator).last,
          'size': entity.lengthSync(),
          'url': 'http://${await localIp()}:$port/audio/${Uri.encodeComponent(
            entity.path.split(Platform.pathSeparator).last,
          )}',
        });
      }
    }
    files.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
    return files;
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    response.headers.contentType = ContentType.json;
    response.headers.add('Access-Control-Allow-Origin', '*');
    try {
      final path = request.uri.path;
      if (path == '/' || path == '/info') {
        final files = await _audioFiles();
        response.write(jsonEncode({
          'name': 'juicy-crush',
          'ip': await localIp(),
          'port': port,
          'files': files,
        }));
      } else if (path == '/files') {
        response.write(jsonEncode(await _audioFiles()));
      } else if (path == '/playlist.m3u' || path == '/mixxx.m3u') {
        final files = await _audioFiles();
        final buffer = StringBuffer('#EXTM3U\n#PLAYLIST:juicy-crush\n');
        for (final file in files) {
          buffer.writeln('#EXTINF:-1,${file['name']}');
          buffer.writeln(file['url']);
        }
        response.headers.contentType = ContentType.parse('audio/x-mpegurl');
        response.write(buffer.toString());
      } else if (path.startsWith('/audio/')) {
        await _serveAudio(request, path.substring('/audio/'.length));
      } else {
        response.statusCode = HttpStatus.notFound;
        response.write('No encontrado');
      }
    } catch (error) {
      response.statusCode = HttpStatus.internalServerError;
      response.write('Error: $error');
    } finally {
      await response.close();
    }
  }

  Future<void> _serveAudio(HttpRequest request, String name) async {
    final response = request.response;
    final docs = await getApplicationDocumentsDirectory();
    final String decoded;
    try {
      decoded = Uri.decodeComponent(name);
    } on FormatException {
      response.statusCode = HttpStatus.badRequest;
      response.write('Nombre de archivo no válido');
      return;
    }
    // S-1: aceptar sólo un nombre de archivo simple. Cualquier separador,
    // `..` o barra invertida se rechaza antes de tocar el filesystem.
    if (decoded.isEmpty ||
        decoded.contains('..') ||
        decoded.contains('\\') ||
        _basename(decoded) != decoded) {
      response.statusCode = HttpStatus.badRequest;
      response.write('Nombre de archivo no válido');
      return;
    }
    final file = File('${docs.path}/juicy-crush/offline/$decoded');
    if (!file.existsSync()) {
      response.statusCode = HttpStatus.notFound;
      response.write('No existe $decoded');
      return;
    }

    final range = request.headers.value(HttpHeaders.rangeHeader);
    final length = file.lengthSync();
    var start = 0;
    var end = length - 1;
    if (range != null && range.startsWith('bytes=')) {
      final parts = range.substring(6).split('-');
      start = int.tryParse(parts.first) ?? 0;
      if (parts.length > 1 && parts.last.isNotEmpty) {
        end = int.tryParse(parts.last) ?? end;
      }
      response.statusCode = HttpStatus.partialContent;
      response.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $start-$end/$length',
      );
    }

    final mime = file.path.endsWith('.wav') ? 'audio/wav' : 'audio/mpeg';
    response.headers.contentType = ContentType.parse(mime);
    response.headers.add('Access-Control-Allow-Origin', '*');
    response.headers.set('Accept-Ranges', 'bytes');
    response.headers.contentLength = end - start + 1;

    final stream = file.openRead(start, end + 1);
    await response.addStream(stream);
  }
}
