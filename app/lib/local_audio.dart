import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'analysis/audio_analyzer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'download_notifications.dart';
import 'local_youtube.dart';
import 'app_state.dart';

// API pública reexportada: el agente 10 (wave 2) puede importar sólo este
// archivo para acceder a errores, códigos y al descargador atómico.
export 'local_youtube.dart'
    show
        AudioErrorCode,
        AudioFailure,
        AudioSourceKind,
        AtomicByteSink,
        ChunkFetcher,
        ChunkResponse,
        ChunkedDownloader,
        DownloadManifest,
        FileByteSink,
        ManifestFetcher;

/// Causa legible de un fallo del búfer temporal, sin URLs ni detalles
/// internos: es lo que ve el usuario en la notificación de error.
String spoolFailureReason(Object error) {
  if (error is TimeoutException) {
    return 'La descarga tardó demasiado. Revisa tu conexión e inténtalo otra vez.';
  }
  if (error is SocketException || error is http.ClientException) {
    return 'Sin conexión con YouTube ahora. Revisa tu red e inténtalo otra vez.';
  }
  if (error is ArgumentError) {
    return 'YouTube no entregó el audio de esta pista ahora. Inténtalo otra vez.';
  }
  return 'No pudimos preparar esta canción. Inténtalo otra vez.';
}

/// Progreso real del búfer temporal (0..1) mientras se descarga para sonar.
/// Lo alimenta el único dueño del spool y lo pinta el mini-player global:
/// el usuario ve cuánto falta sin abrir la canción. Nulo = sin descarga.
final ValueNotifier<double?> spoolProgress = ValueNotifier<double?>(null);

/// Modo de repetición de la cola de reproducción.
enum AudioRepeatMode {
  off,
  all,
  one,
}

/// Estados de la máquina de reproducción (F1 §2). `previewing` no es un
/// estado de esta máquina: es ortogonal y se expone por [AudioPreviewState],
/// para que la preescucha no cambie la pista ni la cola.
enum AudioPlaybackState {
  idle,
  selected,
  resolving,
  preparing,
  ready,
  playing,
  paused,
  completed,
  degradedLocal,
  error,
}

/// Subestado ortogonal de preescucha del empalme (F1 §7).
enum AudioPreviewState {
  idle,
  preparing,
  playing,
  unavailable,
}

/// Anclas navegables sobre la onda real (F1 §7).
enum AnchorKind {
  intro,
  outro,
  cueA,
  cueB,
  cueC,
  cueD,
  pct30,
  pct60,
}

/// Evento emitido en cada transición. [source] es la procedencia servida y
/// [code] el error, cuando el evento es de fallo.
class AudioStateEvent {
  const AudioStateEvent(
    this.state, {
    this.trackId,
    this.source,
    this.code,
    this.message,
    required this.at,
  });

  final AudioPlaybackState state;
  final String? trackId;
  final AudioSourceKind? source;
  final AudioErrorCode? code;
  final String? message;
  final DateTime at;

  factory AudioStateEvent.failure(AudioFailure failure) => AudioStateEvent(
        AudioPlaybackState.error,
        trackId: failure.trackId,
        code: failure.code,
        message: failure.message,
        source: switch (failure.source) {
          'local' => AudioSourceKind.localPath,
          'cache' => AudioSourceKind.cache,
          'title' => AudioSourceKind.title,
          'youtube' => AudioSourceKind.youtube,
          _ => AudioSourceKind.server,
        },
        at: DateTime.now(),
      );
}

/// Cálculo puro de anclas: intro/outro, cues A–D y saltos al 30 %/60 % de la
/// duración **decodificada**, siempre con clamping a `[0, duración]`.
class TransitionAnchors {
  static const Duration preRoll = Duration(seconds: 8);
  static const Duration postRoll = Duration(seconds: 4);

  static Duration outroStart(Duration outro) =>
      outro > preRoll ? outro - preRoll : Duration.zero;

  static Duration introEnd(Duration intro) => intro + postRoll;

  static Duration clampPosition(Duration position, Duration duration) {
    if (duration <= Duration.zero) return Duration.zero;
    if (position <= Duration.zero) return Duration.zero;
    if (position >= duration) return duration;
    return position;
  }

  static Duration fraction(Duration duration, double ratio) => clampPosition(
        Duration(
          milliseconds: (duration.inMilliseconds * ratio).round(),
        ),
        duration,
      );

  static Duration cueAt(List<Duration> cues, int slot) => (slot >= 1 && slot <= cues.length)
      ? clampPosition(cues[slot - 1], cues[slot - 1])
      : Duration.zero;

  /// Resuelve [kind] con la menor cantidad de datos posible. Los valores
  /// desconocidos caen en `Duration.zero` (nunca en un valor inventado).
  static Duration resolve({
    required AnchorKind kind,
    required Duration duration,
    Duration? intro,
    Duration? outro,
    List<Duration>? cues,
    double? ratio,
  }) {
    final cuesList = cues ?? const <Duration>[];
    return switch (kind) {
      AnchorKind.intro => clampPosition(
          intro ?? (cuesList.isNotEmpty ? cuesList.first : Duration.zero),
          duration,
        ),
      AnchorKind.outro => clampPosition(
          outro ??
              (cuesList.isNotEmpty
                  ? cuesList.last
                  : (duration > preRoll ? duration - preRoll : Duration.zero)),
          duration,
        ),
      AnchorKind.cueA => clampPosition(cueAt(cuesList, 1), duration),
      AnchorKind.cueB => clampPosition(cueAt(cuesList, 2), duration),
      AnchorKind.cueC => clampPosition(cueAt(cuesList, 3), duration),
      AnchorKind.cueD => clampPosition(cueAt(cuesList, 4), duration),
      AnchorKind.pct30 => fraction(duration, ratio ?? 0.30),
      AnchorKind.pct60 => fraction(duration, ratio ?? 0.60),
    };
  }
}

/// Instantánea persistida para reanudar sin autoplay (F1 §6).
class AudioResumeSnapshot {
  const AudioResumeSnapshot({
    this.trackId,
    this.positionMs = 0,
    this.queueIds = const <String>[],
    this.repeat = AudioRepeatMode.off,
    this.shuffle = false,
    this.speed = 1.0,
    this.volume = 1.0,
  });

  final String? trackId;
  final int positionMs;
  final List<String> queueIds;
  final AudioRepeatMode repeat;
  final bool shuffle;
  final double speed;
  final double volume;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'trackId': trackId,
        'positionMs': positionMs,
        'queueIds': queueIds,
        'repeat': repeat.name,
        'shuffle': shuffle,
        'speed': speed,
        'volume': volume,
      };

  factory AudioResumeSnapshot.fromJson(Map<String, dynamic> json) =>
      AudioResumeSnapshot(
        trackId: json['trackId']?.toString(),
        positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
        queueIds: (json['queueIds'] as List? ?? const <dynamic>[])
            .map((id) => id.toString())
            .toList(growable: false),
        repeat: AudioRepeatMode.values.firstWhere(
          (mode) => mode.name == json['repeat'],
          orElse: () => AudioRepeatMode.off,
        ),
        shuffle: json['shuffle'] == true,
        speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
        volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      );
}

/// Persistencia mínima; inyectable para pruebas sin `SharedPreferences`.
abstract class AudioPersistence {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class SharedPrefsAudioPersistence implements AudioPersistence {
  @override
  Future<String?> read(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String key, String value) async =>
      (await SharedPreferences.getInstance()).setString(key, value);
}

/// Sondeo de archivos inyectable: la resolución local se prueba sin disco.
abstract class AudioFileProbe {
  bool exists(String path);
  int length(String path);
  List<String> list(String directory);
}

class IoAudioFileProbe implements AudioFileProbe {
  String? lastError;

  @override
  bool exists(String path) => File(path).existsSync();

  @override
  int length(String path) {
    try {
      return File(path).lengthSync();
    } on FileSystemException catch (error) {
      // Recuperación documentada: un archivo ilegible se trata como ausente.
      lastError = error.toString();
      return 0;
    }
  }

  @override
  List<String> list(String directory) {
    try {
      final folder = Directory(directory);
      if (!folder.existsSync()) return const <String>[];
      return folder
          .listSync()
          .whereType<File>()
          .map((file) => file.path)
          .toList(growable: false);
    } on FileSystemException catch (error) {
      lastError = error.toString();
      return const <String>[];
    }
  }
}

/// Normaliza un título para comparar por nombre de archivo.
String normalizeAudioTitle(String value) {
  const equivalents = <String, String>{
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
    'à': 'a',
    'è': 'e',
    'ì': 'i',
    'ò': 'o',
    'ù': 'u',
    'â': 'a',
    'ê': 'e',
    'î': 'i',
    'ô': 'o',
    'û': 'u',
    'ã': 'a',
    'õ': 'o',
    'ç': 'c',
  };
  var text = value.toLowerCase();
  for (final entry in equivalents.entries) {
    text = text.replaceAll(entry.key, entry.value);
  }
  return text
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Nombre de archivo seguro y estable por id (compatible con la caché actual).
String juicyAudioFileName(String id) =>
    '${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.mp3';

typedef TrackInfoFetcher = Future<Map<String, dynamic>> Function(String id);
typedef ServerAudioDownloader = Future<String> Function(
    String serverPath, String name);
typedef YouTubeAudioDownloader = Future<String> Function(
    String url, String destination, void Function(int, int)? onProgress);

/// Manifiesto de audio para buffer en memoria: URI temporal, sin archivo.
typedef StreamManifestFetcher = Future<Uri> Function(String urlOrId);

/// Respaldo del buffer: vuelca el audio a un temporal reproducible
/// (destino `.audio`; devuelve la ruta final, MP3 si convirtió). Es búfer
/// volátil, nunca biblioteca.
typedef StreamSpooler = Future<String> Function(
  String urlOrId,
  String destination,
);

/// URI progresiva de un archivo del motor (el servidor ya no «descarga
/// primero»: ExoPlayer bufa por rangos y suena al instante).
typedef ServerStreamFetcher = Future<(Uri, Map<String, String>)> Function(
  String serverPath,
);

/// Fuente resuelta: ya está en disco, así que nunca debe volver a descargarse.
class AudioSourceResolution {
  const AudioSourceResolution(
    this.path,
    this.kind, {
    this.streamUri,
    this.streamHeaders,
  });

  /// Ruta local cuando [kind] no es streaming; vacía en modo buffer.
  final String path;
  final AudioSourceKind kind;

  /// URI temporal para reproducción en buffer (nunca se persiste).
  final Uri? streamUri;

  /// Cabeceras del stream (Bearer del motor cuando la URI es `/file`).
  final Map<String, String>? streamHeaders;

  bool get isStream => streamUri != null;
  bool get isDegraded => kind == AudioSourceKind.title;
}

/// Elige la copia de mayor calidad ofrecida por el motor. `optimized` sólo
/// se usa si no hay una copia `max`: la preferencia del usuario es máxima por
/// defecto y ninguna ruta silenciosamente degrada el audio.
String? preferredServerFile(List<Map<String, dynamic>> files) {
  if (files.isEmpty) return null;
  final best = files.firstWhere(
    (file) => file['kind'] == 'max',
    orElse: () => files.first,
  );
  final path = best['path']?.toString() ?? '';
  return path.isEmpty ? null : path;
}

/// Resolución local-first estricta (F1 §3): ruta persistida → caché por id →
/// coincidencia por título → servidor. Los tres primeros pasos no tocan la red;
/// el cuarto sólo se alcanza si no hay archivo. La descarga de YouTube queda
/// fuera de la ruta de reproducción (decisión H-1).
class AudioSourceResolver {
  AudioSourceResolver({
    required this.cacheDirectory,
    required this.trackInfo,
    required this.downloadServer,
    this.streamManifest,
    this.streamSpooler,
    this.serverStream,
    this.manifestTimeout = const Duration(seconds: 25),
    AudioFileProbe? probe,
    this.trackInfoTimeout = const Duration(seconds: 12),
    this.requestTimeout = const Duration(seconds: 10),
    this.totalTimeout = const Duration(seconds: 20),
    this.preparingTimeout = const Duration(seconds: 60),
    this.maxAttempts = 6,
    this.onSpoolProgress,
  }) : probe = probe ?? IoAudioFileProbe();

  final String cacheDirectory;
  final TrackInfoFetcher trackInfo;
  final ServerAudioDownloader downloadServer;

  /// Buffer en memoria para pistas sin archivo local. Nulo en tests y en
  /// modo totalmente offline: sin él se conserva el error honesto.
  final StreamManifestFetcher? streamManifest;

  /// Spool temporal cuando el manifiesto URI falla o no abre.
  final StreamSpooler? streamSpooler;

  /// Stream progresivo del motor para copias ya en la biblioteca. Nulo en
  /// pruebas/offline: se conserva la descarga completa como respaldo.
  final ServerStreamFetcher? serverStream;

  /// Progreso real del spool (bytes/total). Lo fija `LocalAudio`, único dueño
  /// de la notificación: nunca lo inventa el resolvedor.
  final SpoolProgress? onSpoolProgress;

  /// Presupuesto para pedir el manifiesto de audio en buffer.
  final Duration manifestTimeout;
  final AudioFileProbe probe;
  final Duration trackInfoTimeout;
  final Duration requestTimeout;
  final Duration totalTimeout;
  final Duration preparingTimeout;
  final int maxAttempts;

  bool _valid(String path) => probe.exists(path) && probe.length(path) > 0;

  Future<AudioSourceResolution?> resolveLocal(Map<String, dynamic> track) async {
    final id = track['id']?.toString() ?? '';
    final title = track['title']?.toString() ?? '';

    final persisted = track['localPath']?.toString() ?? '';
    if (persisted.isNotEmpty && _valid(persisted)) {
      return AudioSourceResolution(persisted, AudioSourceKind.localPath);
    }
    if (id.isNotEmpty) {
      final cached = '$cacheDirectory/${juicyAudioFileName(id)}';
      if (_valid(cached)) {
        return AudioSourceResolution(cached, AudioSourceKind.cache);
      }
    }
    if (title.isNotEmpty) {
      final wanted = normalizeAudioTitle(title);
      for (final candidate in probe.list(cacheDirectory)) {
        final base = _baseName(candidate);
        if (_titleMatches(wanted, normalizeAudioTitle(base))) {
          return AudioSourceResolution(candidate, AudioSourceKind.title);
        }
      }
    }
    return null;
  }

  Future<AudioSourceResolution> resolve(
    Map<String, dynamic> track, {
    void Function()? onPreparing,
  }) async {
    final local = await resolveLocal(track);
    if (local != null) return local;

    final id = track['id']?.toString() ?? '';
    if (id.isEmpty) throw AudioFailure.localMissing(trackId: id);

    // Se avisa ANTES del primer await: la interfaz entra en `preparing` en el
    // mismo frame del tap. Si hay fuente local este callback nunca se llama.
    onPreparing?.call();

    // Orden honesto: archivo local -> (sonda servidor ∥ manifiesto) ->
    // buffer en memoria. El manifiesto corre en paralelo con la sonda: si
    // ya respondió cuando el servidor contesta, suena al instante sin
    // descargar el archivo entero. El buffer sólo reproduce: NO escribe
    // ningún archivo en la biblioteca ni en Music Lake, y la pista sigue
    // figurando como no descargada (dot gris) mientras suena en línea.
    final stream = streamManifest;
    final rawUrl = track['url']?.toString().trim() ?? '';
    final target = rawUrl.isNotEmpty ? rawUrl : id;
    // Sólo se pide manifiesto para URLs http o ids de vídeo plausibles:
    // pedirlo para ids locales (`local:…`) o semillas sin URL sólo añade
    // esperas y reintentos inútiles antes del error honesto.
    final canStream =
        rawUrl.startsWith('http://') ||
        rawUrl.startsWith('https://') ||
        RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id);
    final manifestDone = Completer<Uri?>();
    if (canStream && stream != null) {
      unawaited(() async {
        try {
          final uri = await stream(target).timeout(manifestTimeout);
          manifestDone.complete(
            (uri.scheme == 'https' || uri.scheme == 'http') ? uri : null,
          );
        } catch (_) {
          if (!manifestDone.isCompleted) manifestDone.complete(null);
        }
      }());
    }
    AudioFailure? serverFailure;
    final probeTimeout = streamManifest != null
        ? (trackInfoTimeout < const Duration(seconds: 3)
            ? trackInfoTimeout
            : const Duration(seconds: 3))
        : trackInfoTimeout;
    try {
      final info = await trackInfo(id).timeout(probeTimeout);
      final files = (info['files'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
      if (files.isNotEmpty) {
        if (manifestDone.isCompleted) {
          final readyUri = await manifestDone.future;
          if (readyUri != null) {
            return AudioSourceResolution(
              '',
              AudioSourceKind.streaming,
              streamUri: readyUri,
            );
          }
        }
        final chosen = preferredServerFile(files);
        if (chosen == null) throw AudioFailure.notFound(trackId: id);
        final serverPath = chosen;
        if (serverPath.isEmpty) throw AudioFailure.notFound(trackId: id);
        final serverStreamer = serverStream;
        if (serverStreamer != null) {
          try {
            final (streamUri, streamHeaders) =
                await serverStreamer(serverPath).timeout(probeTimeout);
            return AudioSourceResolution(
              serverPath,
              AudioSourceKind.streaming,
              streamUri: streamUri,
              streamHeaders: streamHeaders,
            );
          } catch (_) {
            // Sin URI progresiva utilizable: descarga completa abajo.
          }
        }
        final name = juicyAudioFileName(id);
        final downloaded = await _downloadFromServer(serverPath, name, id);
        if (!_valid(downloaded)) {
          throw AudioFailure.corrupt(trackId: id, source: 'server');
        }
        return AudioSourceResolution(downloaded, AudioSourceKind.server);
      }
    } on TimeoutException {
      serverFailure = AudioFailure.timeout(trackId: id, source: 'server');
    } on ApiException catch (error) {
      serverFailure = error.statusCode == 404
          ? AudioFailure.notFound(trackId: id)
          : AudioFailure.timeout(trackId: id, source: 'server');
    } on AudioFailure catch (error) {
      serverFailure = error;
    } catch (error) {
      // Sin servidor no se expone el mensaje (puede contener una URL).
      serverFailure = AudioFailure.timeout(trackId: id, source: 'server');
    }

    var streamFailed = false;
    if (canStream && stream != null) {
      final uri = await manifestDone.future;
      if (uri != null) {
        return AudioSourceResolution(
          '',
          AudioSourceKind.streaming,
          streamUri: uri,
        );
      }
      streamFailed = true;
    }
    final spooler = streamSpooler;
    if (canStream && spooler != null && (streamFailed || stream == null)) {
      await DownloadNotifications.showProgress(
        title: 'Descargando canción',
        body: track['title']?.toString() ?? id,
        percent: 0,
      );
      var ok = false;
      var failureBody = 'El audio temporal no quedó válido. Inténtalo otra vez.';
      try {
        final dest =
            '$cacheDirectory/stream-buffer/${juicyAudioFileName(id).replaceAll('.mp3', '.audio')}';
        final spooled = await spooler(target, dest).timeout(preparingTimeout);
        if (_valid(spooled)) {
          ok = true;
          return AudioSourceResolution(spooled, AudioSourceKind.streaming);
        }
      } catch (error) {
        failureBody = spoolFailureReason(error);
        // Sin spool: se cae al error honesto de abajo.
      } finally {
        spoolProgress.value = null;
        await DownloadNotifications.showDone(
          ok: ok,
          body: ok ? (track['title']?.toString() ?? id) : failureBody,
        );
      }
      streamFailed = true;
    }

    if (streamFailed && serverFailure != null) {
      // El servidor no respondió y el buffer tampoco: el mensaje honesto es
      // el de la preparación en línea, no el del motor.
      throw AudioFailure(
        AudioErrorCode.sourceTimeout,
        'No pudimos preparar esta canción en línea. '
        'Revisa tu conexión e inténtalo de nuevo.',
        source: 'stream',
        trackId: id,
      );
    }
    if (serverFailure != null) throw serverFailure;
    final missing = AudioFailure.localMissing(trackId: id);
    throw AudioFailure(
      missing.code,
      '${missing.message} No está disponible offline.',
      source: missing.source,
      trackId: id,
    );
  }

  /// Descarga con reintentos/timeouts del resolver (misma política que la
  /// ruta servidor normal), para no descargar a pelo desde `_startAt`.
  Future<String> downloadServerFile(
    String serverPath,
    String name,
    String trackId,
  ) =>
      _downloadFromServer(serverPath, name, trackId);

  Future<String> _downloadFromServer(
    String serverPath,
    String name,
    String id,
  ) async {
    final deadline = DateTime.now().add(totalTimeout);
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (!DateTime.now().isBefore(deadline)) {
        throw AudioFailure.timeout(trackId: id, source: 'server');
      }
      try {
        return await downloadServer(serverPath, name).timeout(requestTimeout);
      } on TimeoutException {
        if (attempt + 1 >= maxAttempts || !DateTime.now().isBefore(deadline)) {
          throw AudioFailure.timeout(trackId: id, source: 'server');
        }
      } on AudioFailure {
        rethrow;
      } on ApiException catch (error) {
        if (error.statusCode == 404) {
          throw AudioFailure.notFound(trackId: id);
        }
        throw AudioFailure.timeout(trackId: id, source: 'server');
      } catch (error) {
        if (attempt + 1 >= maxAttempts || !DateTime.now().isBefore(deadline)) {
          throw AudioFailure(
            AudioErrorCode.sourceTimeout,
            'No pudimos descargar el archivo. Puedes reintentar o cancelar.',
            source: 'server',
            trackId: id,
          );
        }
      }
    }
    throw AudioFailure.timeout(trackId: id, source: 'server');
  }

  static String _baseName(String path) {
    final name = path.split(RegExp(r'[\\/]')).last;
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  static bool _titleMatches(String normalizedTitle, String normalizedFile) {
    if (normalizedTitle.isEmpty || normalizedFile.isEmpty) return false;
    if (normalizedTitle == normalizedFile) return true;
    final wanted = normalizedTitle
        .split(' ')
        .where((token) => token.length > 2)
        .toList(growable: false);
    final parts = normalizedFile.split(' ');
    return wanted.isNotEmpty && wanted.every(parts.contains);
  }
}

/// Puerto mínimo del segundo reproductor (preescucha). Inyectable en tests.
abstract class PreviewPlayerPort {
  Stream<PlayerState> get playerStateStream;
  Future<void> setFilePath(String path);
  Future<Duration?> setClip({Duration? start, Duration? end});
  Future<void> setLoopMode(LoopMode mode);
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> dispose();
}

class JustAudioPreviewPlayer implements PreviewPlayerPort {
  JustAudioPreviewPlayer(this._player);

  final AudioPlayer _player;

  @override
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;

  @override
  Future<void> setFilePath(String path) => _player.setFilePath(path);

  @override
  Future<Duration?> setClip({Duration? start, Duration? end}) =>
      _player.setClip(start: start, end: end);

  @override
  Future<void> setLoopMode(LoopMode mode) => _player.setLoopMode(mode);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}

/// Puerto del reproductor principal. Se inyecta en pruebas para poder
/// observar el stream real de `just_audio` sin plataforma nativa y reproducir
/// fallos de `play()` de forma determinista.
abstract class MainPlayerPort {
  Stream<PlayerState> get playerStateStream;
  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;
  Duration? get duration;
  Duration get position;
  bool get playing;

  Future<void> setFilePath(String path);

  /// Buffer en memoria: la fuente es una URI temporal, sin archivo.
  Future<void> setUri(Uri uri, {Map<String, String>? headers});
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setVolume(double volume);
  Future<void> setSpeed(double speed);
  Future<void> dispose();
}

/// Adaptador real sobre `just_audio`; no añade lógica de estado.
class JustAudioMainPlayer implements MainPlayerPort {
  JustAudioMainPlayer(this._player);

  final AudioPlayer _player;

  @override
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  @override
  Stream<Duration> get positionStream => _player.positionStream;
  @override
  Stream<Duration?> get durationStream => _player.durationStream;
  @override
  Duration? get duration => _player.duration;
  @override
  Duration get position => _player.position;
  @override
  bool get playing => _player.playing;

  @override
  Future<void> setFilePath(String path) async {
    await _player.setFilePath(path);
  }

  @override
  Future<void> setUri(Uri uri, {Map<String, String>? headers}) async {
    await _player.setAudioSource(AudioSource.uri(uri, headers: headers));
  }

  @override
  Future<void> play() => _player.play();
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);
  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);
  @override
  Future<void> dispose() => _player.dispose();
}

/// Segundo `AudioPlayer` para preescuchar el empalme sin tocar la pista
/// principal ni la cola. Baja el volumen principal a 0,3 y lo restaura.
class AudioPreviewController {
  AudioPreviewController({
    required PreviewPlayerPort Function() playerFactory,
    required this.setMainVolume,
    required this.mainVolume,
    this.onFailure,
  }) : _player = playerFactory() {
    _sub = _player.playerStateStream.listen(_onPlayerState);
  }

  final PreviewPlayerPort _player;
  final Future<void> Function(double volume) setMainVolume;
  final double Function() mainVolume;
  final void Function(AudioFailure failure)? onFailure;

  final StreamController<AudioPreviewState> _stateController =
      StreamController<AudioPreviewState>.broadcast();
  StreamSubscription<PlayerState>? _sub;

  AudioPreviewState _state = AudioPreviewState.idle;
  String? _outgoing;
  String? _incoming;
  Duration _from = Duration.zero;
  Duration _to = Duration.zero;
  int _generation = 0;
  bool _incomingTurn = false;
  double _baseVolume = 1.0;
  bool _disposed = false;

  Stream<AudioPreviewState> get state => _stateController.stream;
  AudioPreviewState get status => _state;
  bool get isPreviewing => _state == AudioPreviewState.playing;

  void _emit(AudioPreviewState next) {
    if (_disposed || _stateController.isClosed || _state == next) return;
    _state = next;
    _stateController.add(next);
  }

  Future<void> start({
    required String outgoingPath,
    required String incomingPath,
    required Duration outro,
    required Duration nextIntro,
  }) async {
    if (_disposed) return;
    final out = File(outgoingPath);
    final inc = File(incomingPath);
    if (!out.existsSync() ||
        out.lengthSync() <= 0 ||
        !inc.existsSync() ||
        inc.lengthSync() <= 0) {
      _emit(AudioPreviewState.unavailable);
      onFailure?.call(AudioFailure.previewUnavailable());
      return;
    }

    final generation = ++_generation;
    _outgoing = outgoingPath;
    _incoming = incomingPath;
    _from = TransitionAnchors.outroStart(outro);
    _to = TransitionAnchors.introEnd(nextIntro);
    _incomingTurn = false;
    _baseVolume = mainVolume();
    _emit(AudioPreviewState.preparing);
    try {
      await setMainVolume(_baseVolume * 0.3);
      await _player.setLoopMode(LoopMode.off);
      await _playOutgoing(generation);
      if (generation == _generation) _emit(AudioPreviewState.playing);
    } catch (error) {
      _emit(AudioPreviewState.unavailable);
      onFailure?.call(AudioFailure.previewUnavailable());
      await _restoreVolume();
    }
  }

  void _onPlayerState(PlayerState state) {
    if (_disposed || state.processingState != ProcessingState.completed) return;
    unawaited(_advance(_generation));
  }

  Future<void> _advance(int generation) async {
    if (generation != _generation) return;
    try {
      if (_incomingTurn) {
        await _playOutgoing(generation);
      } else {
        await _playIncoming(generation);
      }
    } catch (error) {
      _emit(AudioPreviewState.unavailable);
      onFailure?.call(AudioFailure.previewUnavailable());
      await _restoreVolume();
    }
  }

  Future<void> _playOutgoing(int generation) async {
    final path = _outgoing;
    if (path == null || generation != _generation) return;
    await _player.setFilePath(path);
    await _tryBounds(start: _from, end: null);
    await _player.play();
    _incomingTurn = false;
  }

  Future<void> _playIncoming(int generation) async {
    final path = _incoming;
    if (path == null || generation != _generation) return;
    await _player.setFilePath(path);
    await _tryBounds(start: Duration.zero, end: _to);
    await _player.play();
    _incomingTurn = true;
  }

  /// `setClip` no está disponible en todas las plataformas; si falla se
  /// reproduce el archivo completo (recuperación documentada).
  Future<void> _tryBounds({Duration? start, Duration? end}) async {
    try {
      await _player.setClip(start: start, end: end);
    } catch (error) {
      // Aviso interno: la preescucha sigue siendo útil sin límites exactos.
      _boundsUnsupported = true;
    }
  }

  bool _boundsUnsupported = false;
  bool get boundsUnsupported => _boundsUnsupported;

  Future<void> _restoreVolume() async {
    try {
      await setMainVolume(_baseVolume);
    } catch (error) {
      onFailure?.call(AudioFailure.metadata(source: 'preview'));
    }
  }

  Future<void> stop() async {
    if (_disposed) return;
    _generation++;
    try {
      await _player.stop();
    } catch (error) {
      onFailure?.call(AudioFailure.previewUnavailable());
    }
    await _restoreVolume();
    _emit(AudioPreviewState.idle);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    await _sub?.cancel();
    await _player.dispose();
    await _stateController.close();
  }
}

/// Reproductor 100% local: una sola pista suena desde disco apenas hay archivo.
/// La red es enriquecimiento en segundo plano, nunca prerrequisito del tap.
///
/// API estable para wave 2 (agente 10): ver `docs/f2/wave1-09-repro.md`.
class LocalAudio {
  LocalAudio(
    this.settings, {
    AudioPersistence? persistence,
    AudioSourceResolver? resolver,
    PreviewPlayerPort Function()? previewPlayerFactory,
    MainPlayerPort? player,
    this._streamSpooler,
  })  :        _persistence = persistence ?? SharedPrefsAudioPersistence(),
        _resolverOverride = resolver,
        _player = player ?? JustAudioMainPlayer(AudioPlayer()) {
    _playerStateSub = _player.playerStateStream.listen(_onPlayerState);
    preview = AudioPreviewController(
      playerFactory: previewPlayerFactory ??
          (() => JustAudioPreviewPlayer(AudioPlayer())),
      setMainVolume: setVolume,
      mainVolume: () => _volume,
      onFailure: _emitNotice,
    );
  }

  static const Duration uiFeedback = Duration(milliseconds: 100);
  static const Duration trackInfoTimeout = Duration(seconds: 12);
  static const Duration downloadRequestTimeout = Duration(seconds: 10);
  static const Duration downloadTotalTimeout = Duration(seconds: 20);
  static const Duration preparingTimeout = Duration(seconds: 60);
  static const Duration openTimeout = Duration(seconds: 5);
  static const int maxAttempts = 6;
  static const String resumeKey = 'juicy_audio_resume_v1';

  final AppSettings settings;
  final MainPlayerPort _player;
  final StreamSpooler? _streamSpooler;

  /// Búfer temporal en disco de la pista actual (sólo streaming).
  File? _bufferFile;

  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<PlayerState>? _subscription;
  StreamSubscription<String>? _errorSub;

  final List<Map<String, dynamic>> _queue = <Map<String, dynamic>>[];
  final Map<String, File> _downloaded = <String, File>{};

  final StreamController<int> _indexController = StreamController<int>.broadcast();
  final StreamController<AudioRepeatMode> _repeatController =
      StreamController<AudioRepeatMode>.broadcast();
  final StreamController<bool> _shuffleController =
      StreamController<bool>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();
  final StreamController<AudioStateEvent> _stateController =
      StreamController<AudioStateEvent>.broadcast();
  final StreamController<AudioFailure> _failureController =
      StreamController<AudioFailure>.broadcast();

  final AudioPersistence _persistence;
  final AudioSourceResolver? _resolverOverride;
  AudioSourceResolver? _resolver;

  /// Segundo reproductor, propiedad exclusiva de la preescucha.
  late final AudioPreviewController preview;

  int _index = -1;
  int _generation = 0;
  bool _disposed = false;
  File? _current;

  /// URI en buffer de la pista actual cuando no hay archivo local.
  Uri? _currentStream;

  /// Última instantánea del stream real de `just_audio`: es la única fuente
  /// de verdad para publicar `playing` (nunca se publica de forma optimista).
  PlayerState? _playerState;

  AudioPlaybackState _status = AudioPlaybackState.idle;
  AudioSourceKind? _currentSource;

  AudioRepeatMode _repeat = AudioRepeatMode.off;
  bool _shuffle = false;
  double _volume = 1.0;
  double _speed = 1.0;

  // ---------------------------------------------------------------------
  // Streams públicos
  // ---------------------------------------------------------------------

  /// Posición real del archivo en reproducción.
  Stream<Duration> get position => _player.positionStream;

  /// Posición real y actual, sin suscribirse (para la sesión nativa).
  Duration get currentPosition => _player.position;
  Stream<Duration> get positionStream => position;

  /// Duración del archivo cargado (nullable mientras no hay fuente).
  Stream<Duration?> get durationStream => _player.durationStream;
  Duration? get duration => _player.duration;

  /// Estado del reproductor de `just_audio`, normalizado: `playing` sólo es
  /// `true` cuando el stream confirma `ProcessingState.ready`. Así `ready`
  /// (o `buffering`) nunca aparece como «reproduciendo» en la interfaz.
  Stream<PlayerState> get playerState =>
      _player.playerStateStream.map(_publicPlayerState);
  Stream<PlayerState> get playerStateStream => playerState;

  /// Alias histórico usado por la pantalla «Ahora suena».
  Stream<PlayerState> get state => playerState;

  /// Índice de la pista actual en la cola (-1 cuando no hay ninguna).
  Stream<int> get indexStream => _indexController.stream;
  Stream<int> get currentIndexStream => indexStream;

  Stream<AudioRepeatMode> get repeatStream => _repeatController.stream;
  Stream<bool> get shuffleStream => _shuffleController.stream;

  /// Fallos con código, mensaje humano y procedencia.
  Stream<AudioFailure> get failures => _failureController.stream;

  /// Mensajes humanos (alias histórico de `failures`).
  Stream<String> get errors => _failureController.stream.map((f) => f.message);
  Stream<String> get errorStream => errors;

  /// Máquina de estados con `trackId`, `code` y `source` en cada evento.
  Stream<AudioStateEvent> get stateEvents => _stateController.stream;
  Stream<AudioPlaybackState> get statusStream =>
      _stateController.stream.map((event) => event.state);

  // ---------------------------------------------------------------------
  // Estado público
  // ---------------------------------------------------------------------

  int get index => _index;
  int get currentIndex => _index;

  Map<String, dynamic>? get currentTrack =>
      _index >= 0 && _index < _queue.length ? _queue[_index] : null;

  List<Map<String, dynamic>> get queue => List.unmodifiable(_queue);

  AudioRepeatMode get repeat => _repeat;
  bool get shuffle => _shuffle;
  double get volume => _volume;
  double get speed => _speed;

  /// Sólo es cierto cuando el stream real confirma reproducción en `ready`.
  bool get isPlaying => _confirmedPlaying;

  /// Estado actual de la máquina (sin el subestado de preescucha).
  AudioPlaybackState get status => _status;

  /// Procedencia del archivo que suena; sirve para etiquetar «Copia local».
  AudioSourceKind? get currentSource => _currentSource;

  /// Ruta del archivo local en reproducción, para análisis de espectro real.
  String? get currentFilePath => _current?.path;

  /// `true` mientras se espera red. Nunca se activa para fuentes locales.
  bool get isPreparing => _status == AudioPlaybackState.preparing;

  /// Hay fuente cargada (archivo o buffer); sin ella no se permite seek.
  bool get hasSource => _current != null || _currentStream != null;

  // ---------------------------------------------------------------------
  // Cola y arranque
  // ---------------------------------------------------------------------

  /// Reemplaza la cola. Si la pista en reproducción sigue presente se
  /// conserva su índice (buscando por id), para no interrumpir la música.
  void setQueue(List<Map<String, dynamic>> tracks) {
    final next = tracks
        .where((track) => (track['id']?.toString() ?? '').isNotEmpty)
        .toList();
    final currentId = currentTrack?['id']?.toString();
    _queue
      ..clear()
      ..addAll(next);
    _index = -1;
    if (currentId != null && currentId.isNotEmpty) {
      final found =
          _queue.indexWhere((track) => track['id']?.toString() == currentId);
      if (found >= 0) _index = found;
    }
    _indexController.add(_index);
    unawaited(_persistResume());
  }

  /// Tap = sonar. Publica `selected` de forma síncrona (≤100 ms) y resuelve
  /// la fuente en segundo plano; un archivo local nunca espera a la red.
  /// Un índice fuera de rango se sujeta a la cola, nunca lanza.
  Future<void> playIndex(int index) =>
      _guarded(() => _startAt(index), 'queue');

  /// Compatibilidad: si la pista ya está en la cola salta a ella; si no,
  /// crea una cola con esa única pista.
  Future<void> playTrack(Map<String, dynamic> track) async {
    final id = track['id']?.toString() ?? '';
    if (id.isEmpty) {
      _emitFailure(AudioFailure.localMissing(trackId: id));
      return;
    }
    var target = _queue.indexWhere((item) => item['id']?.toString() == id);
    if (target < 0) {
      setQueue(<Map<String, dynamic>>[track]);
      target = 0;
    }
    await playIndex(target);
  }

  /// Siguiente pista, respetando aleatorio y repetición de toda la cola.
  /// Cola vacía, generación obsoleta y cancelaciones se absorben con aviso.
  Future<void> next() => _guarded(_next, 'queue');

  Future<void> _next() async {
    if (_disposed) return;
    if (_queue.isEmpty) {
      _emitFailure(AudioFailure.queueEmpty());
      return;
    }
    final target = _nextIndex(_index < 0 ? -1 : _index);
    if (target < 0) {
      // Fin de la cola sin repetición: se detiene, con aviso visible.
      try {
        await _player.pause();
      } catch (error) {
        _emitNotice(AudioFailure.openFailed(
          trackId: currentTrack?['id']?.toString(),
        ));
      }
      await seek(Duration.zero);
      _emitState(AudioPlaybackState.completed);
      return;
    }
    await _startAt(target);
  }

  /// Pista anterior (o reinicio de la actual si lleva más de 3 segundos).
  Future<void> previous() => _guarded(_previous, 'queue');

  Future<void> _previous() async {
    if (_disposed) return;
    if (_queue.isEmpty) {
      _emitFailure(AudioFailure.queueEmpty());
      return;
    }
    if (_current != null && _player.position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    final base = _index < 0 ? 0 : _index;
    final target = base <= 0 ? _queue.length - 1 : base - 1;
    await _startAt(target);
  }

  /// Ningún control de transporte propaga excepciones de plataforma: el fallo
  /// se publica con código y el reproductor queda en un estado consistente.
  Future<void> _guarded(Future<void> Function() body, String source) async {
    try {
      await body();
    } catch (error) {
      if (_disposed) return;
      _emitNotice(AudioFailure(
        AudioErrorCode.audioOpenFailed,
        'No pudimos cambiar de pista. Puedes reintentar.',
        source: source,
        trackId: currentTrack?['id']?.toString(),
      ));
    }
  }

  bool _isStale(int generation) => _disposed || generation != _generation;

  /// El stream real de `just_audio` es la única fuente de verdad de `playing`.
  bool get _confirmedPlaying =>
      _playerState?.playing == true &&
      _playerState?.processingState == ProcessingState.ready;

  PlayerState _publicPlayerState(PlayerState state) => PlayerState(
        state.playing && state.processingState == ProcessingState.ready,
        state.processingState,
      );

  /// Índice siguiente calculado con las reglas de shuffle / repeat.
  int _nextIndex(int from) {
    final length = _queue.length;
    if (length == 0) return -1;
    if (_shuffle && length > 1) {
      final random = math.Random();
      var candidate = random.nextInt(from < 0 ? length : length - 1);
      if (from >= 0 && candidate >= from) candidate++;
      return candidate;
    }
    if (from + 1 < length) return from + 1;
    return _repeat == AudioRepeatMode.all ? 0 : -1;
  }

  Future<void> _startAt(int index) async {
    if (_disposed) return;
    if (_queue.isEmpty) {
      _emitFailure(AudioFailure.queueEmpty());
      return;
    }
    final generation = ++_generation;
    _pendingSeek = null;
    final target = index < 0
        ? 0
        : (index >= _queue.length ? _queue.length - 1 : index);
    final track = _queue[target];
    final id = track['id']?.toString() ?? '';

    // Sin await antes de este punto: la selección es inmediata.
    _emitState(AudioPlaybackState.selected, trackId: id);
    if (id.isEmpty) {
      _emitFailure(AudioFailure.localMissing(trackId: id));
      return;
    }

    // Misma pista en buffer ya cargada: se reproduce sin pedir otro manifiesto.
    if (target == _index &&
        _currentStream != null &&
        _currentSource == AudioSourceKind.streaming) {
      final opened =
          await _openStreamAndPlay(_currentStream!, target, id, generation);
      if (opened || _isStale(generation)) return;
      // La URI caducó o ya no abre: se re-resuelve abajo (manifiesto/spool).
    }

    // Pausa → play sin re-resolver si el archivo sigue siendo válido.
    if (target == _index && _current != null && _fileValid(_current!)) {
      await _openAndPlay(_current!, target, _currentSource, id, generation);
      return;
    }

    _emitState(AudioPlaybackState.resolving, trackId: id);
    final AudioSourceResolver resolver;
    try {
      resolver = await _getResolver();
    } catch (error) {
      if (_isStale(generation)) return;
      _emitFailure(AudioFailure.timeout(trackId: id, source: 'resolve'));
      return;
    }
    if (_isStale(generation)) return;

    late final AudioSourceResolution resolution;
    try {
      resolution = await resolver
          .resolve(
        track,
        onPreparing: () => _emitState(
          AudioPlaybackState.preparing,
          trackId: id,
        ),
      )
          .timeout(preparingTimeout);
    } on TimeoutException {
      if (_isStale(generation)) return;
      _emitFailure(AudioFailure.timeout(trackId: id, source: 'resolve'));
      return;
    } on AudioFailure catch (failure) {
      if (_isStale(generation)) return;
      _emitFailure(failure.withTrackId(id));
      return;
    } catch (error) {
      if (_isStale(generation)) return;
      _emitFailure(AudioFailure(
        AudioErrorCode.sourceTimeout,
        'No pudimos preparar esta canción. Puedes reintentar.',
        source: 'resolve',
        trackId: id,
      ));
      return;
    }
    if (_isStale(generation)) return;

    if (resolution.isStream) {
      final opened = await _openStreamAndPlay(
        resolution.streamUri!,
        target,
        id,
        generation,
        headers: resolution.streamHeaders,
      );
      if (opened || _isStale(generation)) return;
      if (resolution.path.isNotEmpty) {
        // El stream del motor no abrió: copia completa a caché y a sonar.
        try {
          final downloaded = await resolver.downloadServerFile(
            resolution.path,
            juicyAudioFileName(id),
            id,
          );
          if (!_isStale(generation) && _fileValid(File(downloaded))) {
            await _openAndPlay(
              File(downloaded),
              target,
              AudioSourceKind.server,
              id,
              generation,
            );
            return;
          }
        } catch (_) {
          // Se cae al spool honesto de abajo.
        }
      }
      await _spoolAndPlay(track, target, id, generation);
      return;
    }
    final file = File(resolution.path);
    if (!_fileValid(file)) {
      _emitFailure(AudioFailure.corrupt(trackId: id, source: resolution.kind.name));
      return;
    }
    await _openAndPlay(file, target, resolution.kind, id, generation);
  }

  /// Buffer en memoria: carga la URI temporal SIN escribir ningún archivo.
  /// Devuelve false sin emitir fallo cuando la URI ya no abre, para que el
  /// llamador pueda caer al spool temporal de respaldo.
  Future<bool> _openStreamAndPlay(
    Uri uri,
    int target,
    String id,
    int generation, {
    Map<String, String>? headers,
  }) async {
    try {
      await _player.setUri(uri, headers: headers).timeout(openTimeout);
    } catch (_) {
      return false;
    }
    if (_isStale(generation)) return false;

    final previousBuffer = _bufferFile;
    _current = null;
    _currentStream = uri;
    _bufferFile = null;
    _downloaded.remove(id);
    _index = target;
    _indexController.add(_index);
    if (previousBuffer != null) {
      unawaited(_deleteBufferFile(previousBuffer));
    }
    _emitState(
      AudioPlaybackState.ready,
      trackId: id,
      source: AudioSourceKind.streaming,
    );
    try {
      await _player.play().timeout(openTimeout);
    } catch (_) {
      return false;
    }
    if (_isStale(generation)) return false;
    if (_confirmedPlaying) {
      _emitState(
        AudioPlaybackState.playing,
        trackId: id,
        source: AudioSourceKind.streaming,
      );
    }
    await _persistResume();
    return true;
  }

  /// Respaldo del buffer: vuelca el audio a un temporal reproducible
  /// (`spool`), lo abre como archivo y lo borra al cambiar de pista. La
  /// pista sigue sin descargarse: nada entra en Music Lake ni en el índice.
  Future<void> _spoolAndPlay(
    Map<String, dynamic> track,
    int target,
    String id,
    int generation,
  ) async {
    final spooler = _streamSpooler ?? _spoolToBufferFile;
    final rawUrl = track['url']?.toString().trim() ?? '';
    final targetRef = rawUrl.isNotEmpty ? rawUrl : id;
    await DownloadNotifications.showProgress(
      title: 'Descargando canción',
      body: track['title']?.toString() ?? id,
      percent: 0,
    );
    var ok = false;
    var failureBody = 'No pudimos abrir el audio descargado. Inténtalo otra vez.';
    try {
      final destination = await _bufferDestination(targetRef);
      final path =
          await spooler(targetRef, destination).timeout(preparingTimeout);
      if (_isStale(generation)) return;
      final file = File(path);
      if (!_fileValid(file)) {
        _emitFailure(
          AudioFailure.corrupt(trackId: id, source: 'streaming'),
        );
        return;
      }
      ok = true;
      await _openAndPlay(
        file,
        target,
        AudioSourceKind.streaming,
        id,
        generation,
      );
    } catch (error) {
      failureBody = spoolFailureReason(error);
      if (!_isStale(generation)) {
        _emitFailure(AudioFailure.openFailed(trackId: id));
      }
    } finally {
      spoolProgress.value = null;
      await DownloadNotifications.showDone(
        ok: ok,
        body: ok ? (track['title']?.toString() ?? id) : failureBody,
      );
    }
  }

  Future<String> _bufferDestination(String key) async {
    Directory dir;
    try {
      final docs = await getApplicationDocumentsDirectory();
      dir = Directory('${docs.path}/juicy-crush/stream-buffer');
    } catch (_) {
      // Sin plugin de rutas (tests): el temporal del sistema basta para un búfer.
      dir = Directory('${Directory.systemTemp.path}/juicy-crush/stream-buffer');
    }
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final safe = juicyAudioFileName(key).replaceAll('.mp3', '.audio');
    return '${dir.path}/$safe';
  }

  /// Único dueño del progreso de descarga: convierte bytes reales en %.
  void _reportSpoolProgress(int done, int total) {
    if (total <= 0) return;
    spoolProgress.value = (done / total).clamp(0.0, 1.0);
    final percent = (done * 100 / total).clamp(0, 100).round();
    unawaited(
      DownloadNotifications.showProgress(
        title: 'Descargando canción · $percent %',
        body: '$percent %',
        percent: percent,
      ),
    );
  }

  Future<String> _spoolToBufferFile(
    String urlOrId,
    String destination,
  ) async {
    final engine = LocalYouTube();
    try {
      return await engine.spoolToBuffer(
        urlOrId,
        destination,
        onProgress: _reportSpoolProgress,
      );
    } finally {
      engine.close();
    }
  }

  Future<void> _deleteBufferFile(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Búfer volátil: si no se pudo borrar, no afecta a la biblioteca.
    }
  }

  Future<void> _openAndPlay(
    File file,
    int target,
    AudioSourceKind? kind,
    String id,
    int generation,
  ) async {
    try {
      await _player.setFilePath(file.path).timeout(openTimeout);
    } on TimeoutException {
      if (!_isStale(generation)) _emitFailure(AudioFailure.openFailed(trackId: id));
      return;
    } catch (error) {
      if (!_isStale(generation)) _emitFailure(AudioFailure.openFailed(trackId: id));
      return;
    }
    if (_isStale(generation)) return;

    final previousBuffer = _bufferFile;
    _current = file;
    _currentStream = null;
    if (kind == AudioSourceKind.streaming) {
      _bufferFile = file;
      _downloaded.remove(id);
    } else {
      _bufferFile = null;
      _downloaded[id] = file;
    }
    if (previousBuffer != null && previousBuffer.path != file.path) {
      unawaited(_deleteBufferFile(previousBuffer));
    }
    _index = target;
    _indexController.add(_index);
    _emitState(
      kind == AudioSourceKind.title
          ? AudioPlaybackState.degradedLocal
          : AudioPlaybackState.ready,
      trackId: id,
      source: kind,
    );
    if (kind != AudioSourceKind.streaming) {
      unawaited(_maybeAnalyze(id, file, target));
    }
    try {
      await _player.play().timeout(openTimeout);
    } on TimeoutException {
      if (!_isStale(generation)) _emitFailure(AudioFailure.openFailed(trackId: id));
      return;
    } catch (error) {
      // `play()` puede fallar: no se publica `playing` bajo ningún concepto.
      if (!_isStale(generation)) _emitFailure(AudioFailure.openFailed(trackId: id));
      return;
    }
    if (_isStale(generation)) return;
    // Sólo el stream real de `just_audio` confirma la reproducción; `ready`
    // sigue siendo el estado honesto hasta que ese evento llegue.
    if (_confirmedPlaying) {
      _emitState(AudioPlaybackState.playing, trackId: id, source: kind);
    }
    await _persistResume();
  }

  bool _fileValid(File file) {
    try {
      if (!file.existsSync() || file.lengthSync() <= 0) return false;
      // just_audio no abre Opus/WebM en Android: fuerza una nueva descarga
      // con conversión local a MP3 (LocalYouTube ya la aplica).
      final path = file.path.toLowerCase();
      return !path.endsWith('.webm') && !path.endsWith('.opus');
    } on FileSystemException catch (error) {
      _emitNotice(AudioFailure.metadata(source: 'local:${error.runtimeType}'));
      return false;
    }
  }

  Future<void> _maybeAnalyze(String id, File file, int target) async {
    if (!settings.autoAnalyzeOnDownload || _disposed) return;
    final track = target >= 0 && target < _queue.length
        ? _queue[target]
        : <String, dynamic>{};
    if (track['bpm'] != null || track['musical_key'] != null) return;
    final durationSecs = track['duration_secs'];
    final analyzer = AudioAnalyzer(
      maxDurationSec: settings.analysisMaxDurationSec,
      minConfidence: settings.analysisConfidenceMin,
    );
    final result = await analyzer.analyze(
      file,
      durationSecs: durationSecs is int ? durationSecs : null,
    );
    if (!result.analyzed || _disposed) return;
    try {
      await settings.api.updateTrack(id, result.toPatch());
    } catch (error) {
      _emitNotice(AudioFailure.metadata(
        source: 'analysis:${error.runtimeType}',
      ));
    }
  }

  Future<AudioSourceResolver> _getResolver() async {
    final existing = _resolverOverride;
    if (existing != null) return existing;
    final cached = _resolver;
    if (cached != null) return cached;
    final docs = await getApplicationDocumentsDirectory();
    final created = AudioSourceResolver(
      cacheDirectory: '${docs.path}/juicy-crush/offline',
      trackInfo: (id) => settings.api.trackInfo(id),
      downloadServer: (serverPath, name) async {
        final file =
            await settings.api.downloadAudioFile(serverPath, name);
        return file.path;
      },
      streamManifest: (urlOrId) async {
        final engine = LocalYouTube();
        try {
          return await engine.streamManifest(urlOrId);
        } finally {
          engine.close();
        }
      },
      serverStream: (serverPath) => settings.api.serverFileStream(serverPath),
      streamSpooler: (urlOrId, destination) async {
        final engine = LocalYouTube();
        try {
          return await engine.spoolToBuffer(
            urlOrId,
            destination,
            onProgress: _reportSpoolProgress,
          );
        } finally {
          engine.close();
        }
      },
      // Tap rápido: el manifiesto que tarda >8s cae al spool en vez de
      // bloquear la primera sílaba durante 25s (el spool sigue teniendo 60s).
      manifestTimeout: const Duration(seconds: 8),
      trackInfoTimeout: trackInfoTimeout,
      requestTimeout: downloadRequestTimeout,
      totalTimeout: downloadTotalTimeout,
      preparingTimeout: preparingTimeout,
      maxAttempts: maxAttempts,
      onSpoolProgress: _reportSpoolProgress,
    );
    _resolver = created;
    return created;
  }

  void _onPlayerState(PlayerState state) {
    if (_disposed) return;
    // Fuente de verdad: se guarda el evento real antes de cualquier decisión.
    _playerState = state;
    if (state.processingState == ProcessingState.completed) {
      _emitState(AudioPlaybackState.completed);
      unawaited(_handleCompletion(_generation));
      return;
    }
    if (_current == null && _currentStream == null) return;
    // `loading`/`buffering` no son reproducción: si suena en buffering el
    // estado honesto es `preparing` (nunca congelar el estado anterior).
    if (state.processingState == ProcessingState.buffering ||
        state.processingState == ProcessingState.loading) {
      if (state.playing) {
        _emitState(AudioPlaybackState.preparing);
      }
      return;
    }
    if (state.processingState != ProcessingState.ready) return;
    if (state.playing) {
      _emitState(AudioPlaybackState.playing);
    } else {
      _emitState(AudioPlaybackState.paused);
      unawaited(_persistResume());
    }
    final pending = _pendingSeek;
    if (pending != null) {
      _pendingSeek = null;
      unawaited(seek(pending));
    }
  }

  Future<void> _handleCompletion(int generation) async {
    if (_repeat == AudioRepeatMode.one) {
      await seek(Duration.zero);
      if (!_isStale(generation)) {
        await _player.play();
        if (_confirmedPlaying) _emitState(AudioPlaybackState.playing);
      }
      return;
    }
    if (generation != _generation) return;
    await next();
  }

  // ---------------------------------------------------------------------
  // Reanudación sin autoplay
  // ---------------------------------------------------------------------

  /// Posición y cola persistidas en cambios discretos (nunca por tick).
  AudioResumeSnapshot resumeSnapshot() => AudioResumeSnapshot(
        trackId: currentTrack?['id']?.toString(),
        positionMs: _player.position.inMilliseconds,
        queueIds: _queue
            .map((track) => track['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toList(growable: false),
        repeat: _repeat,
        shuffle: _shuffle,
        speed: _speed,
        volume: _volume,
      );

  Future<void> persistResume() => _persistResume();

  Future<AudioResumeSnapshot?> readResume() async {
    try {
      final raw = await _persistence.read(resumeKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return AudioResumeSnapshot.fromJson(decoded);
    } catch (error) {
      // Aviso no bloqueante: la música en curso no se detiene por esto.
      _emitNotice(AudioFailure.metadata(source: 'prefs'));
      return null;
    }
  }

  /// Restaura `MediaItem`, posición y preferencias **sin autoplay**. Si el
  /// archivo local desapareció, publica `source.localMissing` (nunca muda).
  Future<void> restoreResume({bool autoplay = false}) async {
    final snapshot = await readResume();
    if (snapshot == null || _disposed) return;

    setRepeat(snapshot.repeat);
    _shuffle = snapshot.shuffle;
    if (!_shuffleController.isClosed) _shuffleController.add(_shuffle);
    await setSpeed(snapshot.speed);
    await setVolume(snapshot.volume);

    final id = snapshot.trackId;
    if (id == null || id.isEmpty) return;
    final target = _queue.indexWhere((track) => track['id']?.toString() == id);
    if (target < 0) {
      _emitFailure(AudioFailure.localMissing(trackId: id));
      return;
    }
    final resolver = await _getResolver();
    final local = await resolver.resolveLocal(_queue[target]);
    if (local == null || !_fileValid(File(local.path))) {
      _emitFailure(AudioFailure.localMissing(trackId: id));
      return;
    }
    final file = File(local.path);
    try {
      await _player.setFilePath(file.path).timeout(openTimeout);
      await _player.seek(Duration(milliseconds: snapshot.positionMs));
    } on TimeoutException {
      _emitFailure(AudioFailure.openFailed(trackId: id));
      return;
    } catch (error) {
      _emitFailure(AudioFailure.openFailed(trackId: id));
      return;
    }
    _current = file;
    _currentStream = null;
    _downloaded[id] = file;
    _index = target;
    _indexController.add(_index);
    _emitState(
      local.isDegraded ? AudioPlaybackState.degradedLocal : AudioPlaybackState.ready,
      trackId: id,
      source: local.kind,
    );
    if (autoplay) {
      try {
        await _player.play().timeout(openTimeout);
        // Sin confirmación del stream real no se anuncia reproducción.
        if (_confirmedPlaying) {
          _emitState(AudioPlaybackState.playing, trackId: id, source: local.kind);
        }
      } catch (error) {
        _emitFailure(AudioFailure.openFailed(trackId: id));
      }
    }
  }

  Future<void> _persistResume() async {
    if (_disposed) return;
    try {
      await _persistence.write(resumeKey, jsonEncode(resumeSnapshot().toJson()));
    } catch (error) {
      _emitNotice(AudioFailure.metadata(source: 'prefs'));
    }
  }

  // ---------------------------------------------------------------------
  // Controles
  // ---------------------------------------------------------------------

  /// Mueve el cabezal sin propagar errores de plataforma si el archivo
  /// todavía no está listo; el aviso se publica con código `audio.openFailed`.
  Duration? _pendingSeek;

  Future<void> seek(Duration position) async {
    if (_disposed) return;
    // En buffering el seek se guarda y se aplica al pasar a ready: pedirlo
    // en loading lo traga just_audio en silencio (devuelve ok sin mover).
    if (_playerState?.processingState == ProcessingState.loading) {
      _pendingSeek = position;
      return;
    }
    if (_current == null && _currentStream == null) {
      _emitNotice(AudioFailure(
        AudioErrorCode.audioOpenFailed,
        'Carga el audio antes de mover el cabezal.',
        source: 'player',
        trackId: currentTrack?['id']?.toString(),
      ));
      return;
    }
    try {
      await _player.seek(position);
      unawaited(_persistResume());
    } catch (error) {
      _emitNotice(AudioFailure(
        AudioErrorCode.audioOpenFailed,
        'No pudimos mover el cabezal en esta pista.',
        source: 'player',
        trackId: currentTrack?['id']?.toString(),
      ));
    }
  }

  /// Play/pausa. Reanuda con el archivo ya cargado, sin red ni resolución.
  Future<void> toggle() async {
    if (_disposed) return;
    if (isPlaying) {
      await pausePlayback();
    } else {
      await resume();
    }
  }

  /// Pausa el archivo cargado: no resuelve, no descarga, no toca la red.
  Future<void> pausePlayback() async {
    if (_disposed || !isPlaying) return;
    try {
      await _player.pause();
    } catch (error) {
      _emitFailure(AudioFailure.openFailed(
        trackId: currentTrack?['id']?.toString(),
      ));
      return;
    }
    // `paused` nunca afirma reproducción; el stream real lo confirma después.
    _emitState(AudioPlaybackState.paused);
    await _persistResume();
  }

  /// Reanuda **sin re-resolver** el archivo mientras siga siendo válido.
  /// Sólo si el archivo desapareció (o nunca se cargó) se vuelve a la cola;
  /// la propia resolución es local-first y no depende de la red para un
  /// archivo local. `playing` se publica únicamente si el stream lo confirma.
  Future<void> resume() async {
    if (_disposed || isPlaying) return;
    if (_currentStream != null) {
      // Buffer ya cargado: reproducir sin re-resolver ni tocar disco.
      try {
        await _player.play();
      } catch (error) {
        _emitFailure(AudioFailure.openFailed(
          trackId: currentTrack?['id']?.toString(),
        ));
        return;
      }
      if (_confirmedPlaying) _emitState(AudioPlaybackState.playing);
      await _persistResume();
      return;
    }
    final current = _current;
    if (current == null || !_fileValid(current)) {
      if (_queue.isEmpty) {
        _emitFailure(AudioFailure.queueEmpty());
        return;
      }
      await playIndex(_index < 0 ? 0 : _index);
      return;
    }
    try {
      await _player.play();
    } catch (error) {
      _emitFailure(AudioFailure.openFailed(
        trackId: currentTrack?['id']?.toString(),
      ));
      return;
    }
    if (_confirmedPlaying) _emitState(AudioPlaybackState.playing);
    await _persistResume();
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    if (!_disposed) {
      await _player.setVolume(_volume);
      unawaited(_persistResume());
    }
  }

  Future<void> setSpeed(double value) async {
    _speed = value.clamp(0.5, 3.0);
    if (!_disposed) {
      await _player.setSpeed(_speed);
      unawaited(_persistResume());
    }
  }

  void setRepeat(AudioRepeatMode mode) {
    if (_repeat == mode) return;
    _repeat = mode;
    if (!_repeatController.isClosed) _repeatController.add(_repeat);
    unawaited(_persistResume());
  }

  /// Cicla: desactivado → toda la cola → una pista → desactivado.
  void toggleRepeat() {
    final next = switch (_repeat) {
      AudioRepeatMode.off => AudioRepeatMode.all,
      AudioRepeatMode.all => AudioRepeatMode.one,
      AudioRepeatMode.one => AudioRepeatMode.off,
    };
    setRepeat(next);
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    if (!_shuffleController.isClosed) _shuffleController.add(_shuffle);
    unawaited(_persistResume());
  }

  // ---------------------------------------------------------------------
  // Publicación de estado y sucesiones heredadas
  // ---------------------------------------------------------------------

  void _emitState(
    AudioPlaybackState next, {
    String? trackId,
    AudioSourceKind? source,
    AudioErrorCode? code,
  }) {
    if (_disposed || _stateController.isClosed) return;
    // Nunca se publica `playing` sin confirmación del stream real: en ese
    // caso el estado honesto es `ready` (o `idle` si no hay archivo cargado).
    final effective = next == AudioPlaybackState.playing && !_confirmedPlaying
        ? (_current != null
            ? AudioPlaybackState.ready
            : AudioPlaybackState.idle)
        : next;
    // Los eventos derivados del reproductor no se repiten; los explícitos
    // (selected/resolving/preparing/ready/playing) sí marcan la transición.
    if (effective == _status && code == null) return;
    _status = effective;
    _currentSource = source ?? _currentSource;
    _stateController.add(AudioStateEvent(
      effective,
      trackId: trackId ?? currentTrack?['id']?.toString(),
      source: source,
      code: code,
      at: DateTime.now(),
    ));
  }

  /// Fallo que detiene la pista y cambia el estado a `error`.
  void _emitFailure(AudioFailure failure) {
    if (_disposed) return;
    _status = AudioPlaybackState.error;
    _stateController.add(AudioStateEvent.failure(failure));
    _failureController.add(failure);
  }

  /// Aviso no bloqueante: no cambia la pista ni el estado principal.
  void _emitNotice(AudioFailure failure) {
    if (_disposed) return;
    _failureController.add(failure);
  }

  void onStateChanged(void Function(PlayerState state) listener) {
    _subscription?.cancel();
    _subscription = state.listen(listener);
  }

  void onError(void Function(String message) listener) {
    _errorSub?.cancel();
    _errorSub = errors.listen(listener);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    await _playerStateSub?.cancel();
    await _subscription?.cancel();
    await _errorSub?.cancel();
    await preview.dispose();
    await _deleteBufferFile(_bufferFile);
    _bufferFile = null;
    await _indexController.close();
    await _repeatController.close();
    await _shuffleController.close();
    await _errorController.close();
    await _stateController.close();
    await _failureController.close();
    await _player.dispose();
  }
}
