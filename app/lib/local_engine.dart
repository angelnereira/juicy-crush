import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Motor local: extrae el binario Rust incluido en la app y arranca la API
/// en 127.0.0.1, sin depender de ningún servidor central.
class LocalEngine {
  static const _port = 18080;
  static Process? _process;

  static String get baseUrl => 'http://127.0.0.1:$_port';

  /// Último motivo de fallo legible para la UI (sin rutas ni mensajes crudos).
  static String? lastFailure;

  /// El motor corre en escritorio y en Android (binario ARM64 embebido).
  /// iOS sigue sin soporte por restricciones de ejecución de binarios.
  static Future<bool> get isAvailable async => !Platform.isIOS;

  static String get _engineAsset => Platform.isAndroid
      ? 'assets/bin/juicy-crush-android-arm64'
      : 'assets/bin/juicy-crush';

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

    final Directory support = Platform.isAndroid
        ? await getApplicationSupportDirectory()
        : Directory(
            '${Platform.environment['HOME'] ?? Directory.systemTemp.path}/'
            '.local/share/juicy-crush',
          );
    final dir = Directory('${support.path}/app-bin');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final exe = File('${dir.path}/juicy-crush');

    if (!exe.existsSync()) {
      try {
        final data = await rootBundle.load(_engineAsset);
        final bytes = Uint8List.sublistView(data);
        await exe.writeAsBytes(bytes);
      } catch (_) {
        // No hay binario para esta plataforma: se degrada a servidor remoto.
        return null;
      }
    }
    if ((await exe.stat()).mode & 0x111 == 0) {
      try {
        await Process.run('chmod', ['+x', exe.path]);
      } catch (_) {
        // En Android el permiso puede venir del asset; si chmod no existe,
        // el error de arranque se reporta al usuario en lenguaje humano.
      }
    }

    final outDir = Platform.isAndroid
        ? '${support.path}/library/mixes'
        : '/mixes';
    if (Platform.isAndroid) Directory(outDir).createSync(recursive: true);

    final config = File('${dir.path}/local-config.toml');
    // En Android el estado debe vivir en el directorio de soporte escribible
    // de la app; sin data_dir caería en ~/.local (HOME no existe allí).
    final dataDirLine =
        Platform.isAndroid ? 'data_dir = "${support.path}/library/state.json"\n' : '';
    await config.writeAsString(
      'host = "127.0.0.1"\n'
      'port = $_port\n'
      'out_dir = "$outDir"\n'
      '$dataDirLine'
      'quality = "both"\n'
      'jobs = 4\n'
      'playlist_subdir = true\n'
      'socket_timeout = 25\n'
      'max_retries = 2\n'
      'watch_interval_secs = 900\n',
    );

    // En Android no hay binaries de sistema: se dejan vacíos para que el
    // backend explique la limitación en lugar de apuntar a /usr/bin.
    final ytdlp = Platform.isAndroid ? '' : _findBinary('yt-dlp', '/usr/bin/yt-dlp');
    final ffmpeg = Platform.isAndroid ? '' : _findBinary('ffmpeg', '/usr/bin/ffmpeg');

    // Nunca pasar variables de entorno vacías: clap aborta con
    // «a value is required» antes de escuchar. Sin binario, el motor
    // arranca degradado y cada extracción reporta su limitación.
    final environment = <String, String>{'JUICE_CONFIG': config.path};
    if (ytdlp.isNotEmpty) environment['YTDLP_BIN'] = ytdlp;
    if (ffmpeg.isNotEmpty) environment['FFMPEG_BIN'] = ffmpeg;
    try {
      _process = await Process.start(
        exe.path,
        ['serve'],
        environment: environment,
        mode: ProcessStartMode.detached,
      );
    } catch (_) {
      // Arquitectura incompatible o permisos: degradar sin tumbar la app.
      lastFailure = 'process-start';
      return null;
    }

    var exited = false;
    unawaited(_process!.exitCode.then((_) => exited = true));
    for (var i = 0; i < 40; i++) {
      if (exited) {
        lastFailure = 'process-exit';
        _process = null;
        return null;
      }
      await Future.delayed(const Duration(milliseconds: 250));
      try {
        final response = await http.get(Uri.parse('$baseUrl/health')).timeout(
              const Duration(seconds: 2),
            );
        if (response.statusCode == 200) {
          lastFailure = null;
          return baseUrl;
        }
      } catch (_) {}
    }
    lastFailure = 'health-timeout';
    _process = null;
    return null;
  }

  static void stop() {
    _process?.kill();
    _process = null;
  }
}
