import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:juicy_crush_app/app_state.dart';
import 'package:juicy_crush_app/local_audio.dart';

/// Reproductor principal inyectable: emite en `sync: true` los mismos
/// `PlayerState` que el stream real de `just_audio`, y permite simular fallos
/// de `play()`/`setFilePath()` sin plataforma nativa.
class FakeMainPlayer implements MainPlayerPort {
  final StreamController<PlayerState> states =
      StreamController<PlayerState>.broadcast(sync: true);
  final StreamController<Duration> positions =
      StreamController<Duration>.broadcast(sync: true);
  final StreamController<Duration?> durations =
      StreamController<Duration?>.broadcast(sync: true);

  bool failPlay = false;
  bool failSetFilePath = false;
  bool failSetUri = false;
  int streamCalls = 0;
  Uri? lastStreamUri;
  bool emitOnPlay = true;
  PlayerState current = PlayerState(false, ProcessingState.idle);
  int playCalls = 0;
  int pauseCalls = 0;
  int openCalls = 0;
  int seekCalls = 0;
  int disposeCalls = 0;
  Duration positionValue = Duration.zero;

  void emit(PlayerState state) {
    current = state;
    states.add(state);
  }

  @override
  Stream<PlayerState> get playerStateStream => states.stream;
  @override
  Stream<Duration> get positionStream => positions.stream;
  @override
  Stream<Duration?> get durationStream => durations.stream;
  @override
  Duration? get duration => const Duration(seconds: 30);
  @override
  Duration get position => positionValue;
  @override
  bool get playing => current.playing;

  @override
  Future<void> setFilePath(String path) async {
    openCalls++;
    if (failSetFilePath) throw StateError('apertura simulada');
    emit(PlayerState(false, ProcessingState.ready));
  }

  Map<String, String>? lastStreamHeaders;

  @override
  Future<void> setUri(Uri uri, {Map<String, String>? headers}) async {
    streamCalls++;
    lastStreamHeaders = headers;
    lastStreamUri = uri;
    if (failSetUri) throw StateError('buffer simulado');
    emit(PlayerState(false, ProcessingState.ready));
  }

  @override
  Future<void> play() async {
    playCalls++;
    if (failPlay) throw StateError('play simulado');
    if (emitOnPlay) emit(PlayerState(true, ProcessingState.ready));
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    emit(PlayerState(false, ProcessingState.ready));
  }

  @override
  Future<void> seek(Duration position) async {
    seekCalls++;
    positionValue = position;
    positions.add(position);
  }

  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await states.close();
    await positions.close();
    await durations.close();
  }
}

/// Segundo reproductor (preescucha) sin plugin de plataforma.
class FakePreviewPlayer implements PreviewPlayerPort {
  final StreamController<PlayerState> _states =
      StreamController<PlayerState>.broadcast(sync: true);

  @override
  Stream<PlayerState> get playerStateStream => _states.stream;
  @override
  Future<void> setFilePath(String path) async {}
  @override
  Future<Duration?> setClip({Duration? start, Duration? end}) async => null;
  @override
  Future<void> setLoopMode(LoopMode mode) async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async => _states.close();
}

class MemoryAudioPersistence implements AudioPersistence {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class FakeProbe implements AudioFileProbe {
  FakeProbe(this.files);

  final Map<String, int> files;

  @override
  bool exists(String path) => files.containsKey(path);

  @override
  int length(String path) => files[path] ?? 0;

  @override
  List<String> list(String directory) => files.keys
      .where((path) => path.startsWith('$directory/'))
      .toList(growable: false);
}

Never networkMustNotBeCalled() => throw StateError('la red no debió llamarse');

/// Resolver que cuenta cuántas veces se pide resolver (para detectar
/// re-resoluciones innecesarias en pausa/reanudación).
class CountingResolver extends AudioSourceResolver {
  CountingResolver({
    required AudioFileProbe probe,
    Future<Map<String, dynamic>> Function(String id)? info,
    Future<String> Function(String path, String name)? download,
    Future<Uri> Function(String urlOrId)? stream,
    Future<String> Function(String urlOrId, String destination)? spool,
  }) : super(
          cacheDirectory: '/offline',
          probe: probe,
          trackInfo: info ?? (id) async => networkMustNotBeCalled(),
          downloadServer: download ?? (path, name) async => networkMustNotBeCalled(),
          streamManifest: stream,
          streamSpooler: spool,
          maxAttempts: 1,
        );

  int resolveCalls = 0;
  Completer<AudioSourceResolution>? pending;

  @override
  Future<AudioSourceResolution> resolve(
    Map<String, dynamic> track, {
    void Function()? onPreparing,
  }) {
    resolveCalls++;
    final waiting = pending;
    if (waiting != null) return waiting.future;
    return super.resolve(track, onPreparing: onPreparing);
  }
}

LocalAudio makeAudio({
  required FakeMainPlayer player,
  required AudioSourceResolver resolver,
  StreamSpooler? streamSpooler,
}) =>
    LocalAudio(
      AppSettings(autoAnalyzeOnDownload: false),
      persistence: MemoryAudioPersistence(),
      resolver: resolver,
      previewPlayerFactory: FakePreviewPlayer.new,
      player: player,
      streamSpooler: streamSpooler,
    );

Directory? _tempDir;

/// Archivo real pequeño: `_fileValid` comprueba disco, así que el fake de
/// reproductor necesita rutas que existan de verdad.
String tempAudioFile(String name) {
  final directory = _tempDir ??=
      Directory.systemTemp.createTempSync('juicy_audio_test_');
  final file = File('${directory.path}/$name.mp3')
    ..writeAsBytesSync(List<int>.filled(16, 1));
  return file.path;
}

Map<String, dynamic> localTrack(String id, String path) => <String, dynamic>{
      'id': id,
      'title': 'Pista $id',
      'localPath': path,
      'duration_secs': 30,
    };

void cleanupTempFiles() {
  _tempDir?.deleteSync(recursive: true);
  _tempDir = null;
}
