import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

/// Motor local: extrae el binario Rust incluido en la app y arranca la API
/// en 127.0.0.1, sin depender de ningún servidor central.
class LocalEngine {
  static const _port = 18080;
  static Process? _process;

  static String get baseUrl => 'http://127.0.0.1:$_port';

  static Future<bool> get isAvailable async => !Platform.isAndroid && !Platform.isIOS;

  static String _findBinary(String name, String fallback) {
    final paths = Platform.environment['PATH']?.split(':') ?? const <String>[];
    for (final dir in paths) {
      final candidate = File('$dir/$name');
      if (candidate.existsSync()) return candidate.path;
    }
    return fallback;
  }

  static Future<String?> start() async {
    if (!await isAvailable) return null;
    if (_process != null) return baseUrl;

    final home = Platform.environment['HOME'] ?? Directory.systemTemp.path;
    final dir = Directory('$home/.local/share/juicy-crush/app-bin');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final exe = File('${dir.path}/juicy-crush');

    if (!exe.existsSync()) {
      final data = await rootBundle.load('assets/bin/juicy-crush');
      final bytes = Uint8List.sublistView(data);
      await exe.writeAsBytes(bytes);
    }
    if ((await exe.stat()).mode & 0x111 == 0) {
      await Process.run('chmod', ['+x', exe.path]);
    }

    final config = File('${dir.path}/local-config.toml');
    await config.writeAsString(
      'host = "127.0.0.1"\n'
      'port = $_port\n'
      'out_dir = "/mixes"\n'
      'quality = "both"\n'
      'jobs = 4\n'
      'playlist_subdir = true\n'
      'socket_timeout = 25\n'
      'max_retries = 2\n'
      'watch_interval_secs = 900\n',
    );

    final ytdlp = _findBinary('yt-dlp', '/usr/bin/yt-dlp');
    final ffmpeg = _findBinary('ffmpeg', '/usr/bin/ffmpeg');

    _process = await Process.start(
      exe.path,
      ['serve'],
      environment: {
        'JUICE_CONFIG': config.path,
        'YTDLP_BIN': ytdlp,
        'FFMPEG_BIN': ffmpeg,
      },
      mode: ProcessStartMode.detached,
    );

    for (var i = 0; i < 40; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
      try {
        final response = await http.get(Uri.parse('$baseUrl/health')).timeout(
              const Duration(seconds: 2),
            );
        if (response.statusCode == 200) return baseUrl;
      } catch (_) {}
    }
    _process = null;
    return null;
  }

  static void stop() {
    _process?.kill();
    _process = null;
  }
}
