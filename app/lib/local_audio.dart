import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'app_state.dart';
import 'local_youtube.dart';

/// Modo de repetición de la cola de reproducción.
enum AudioRepeatMode {
  off,
  all,
  one,
}

/// Reproductor 100% local: el audio se descarga una vez al dispositivo y
/// después se reproduce desde disco, sin depender de la red.
///
/// La cola se gestiona en Dart (no con `ConcatenatingAudioSource`) porque cada
/// pista se resuelve y descarga bajo demanda: así `setQueue` es instantáneo y
/// sólo se toca la red cuando una pista entra en reproducción.
class LocalAudio {
  LocalAudio(this.settings) {
    _playerStateSub = _player.playerStateStream.listen(_onPlayerState);
  }

  final AppSettings settings;
  final AudioPlayer _player = AudioPlayer();

  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<PlayerState>? _subscription;
  StreamSubscription<String>? _errorSub;

  final List<Map<String, dynamic>> _queue = <Map<String, dynamic>>[];
  final Map<String, File> _downloaded = <String, File>{};
  final Map<String, Future<File?>> _pending = <String, Future<File?>>{};

  final StreamController<int> _indexController = StreamController<int>.broadcast();
  final StreamController<AudioRepeatMode> _repeatController =
      StreamController<AudioRepeatMode>.broadcast();
  final StreamController<bool> _shuffleController =
      StreamController<bool>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  int _index = -1;
  int _generation = 0;
  bool _disposed = false;
  File? _current;

  AudioRepeatMode _repeat = AudioRepeatMode.off;
  bool _shuffle = false;
  double _volume = 1.0;
  double _speed = 1.0;

  // ---------------------------------------------------------------------
  // Streams públicos
  // ---------------------------------------------------------------------

  /// Posición real del archivo en reproducción.
  Stream<Duration> get position => _player.positionStream;
  Stream<Duration> get positionStream => position;

  /// Duración del archivo cargado (nullable mientras no hay fuente).
  Stream<Duration?> get durationStream => _player.durationStream;
  Duration? get duration => _player.duration;

  /// Estado del reproductor de `just_audio`.
  Stream<PlayerState> get playerState => _player.playerStateStream;
  Stream<PlayerState> get playerStateStream => playerState;

  /// Alias histórico usado por la pantalla «Ahora suena».
  Stream<PlayerState> get state => playerState;

  /// Índice de la pista actual en la cola (-1 cuando no hay ninguna).
  Stream<int> get indexStream => _indexController.stream;
  Stream<int> get currentIndexStream => indexStream;

  Stream<AudioRepeatMode> get repeatStream => _repeatController.stream;
  Stream<bool> get shuffleStream => _shuffleController.stream;

  /// Errores en lenguaje humano (por ejemplo, pistas sin archivo local).
  Stream<String> get errors => _errorController.stream;
  Stream<String> get errorStream => errors;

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
  bool get isPlaying => _player.playing;

  /// Sólo se permite hacer seek cuando ya hay un archivo cargado.
  bool get hasSource => _current != null;

  // ---------------------------------------------------------------------
  // Cola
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
  }

  /// Reproduce la pista [index] de la cola, descargándola si hace falta.
  Future<void> playIndex(int index) => _startAt(index);

  /// Compatibilidad con el reproductor de una sola pista: si la pista ya está
  /// en la cola salta a ella; si no, crea una cola con esa única pista.
  Future<void> playTrack(Map<String, dynamic> track) async {
    final id = track['id']?.toString() ?? '';
    if (id.isEmpty) return;
    var target = _queue.indexWhere((item) => item['id']?.toString() == id);
    if (target < 0) {
      setQueue(<Map<String, dynamic>>[track]);
      target = 0;
    }
    await playIndex(target);
  }

  /// Siguiente pista, respetando aleatorio y repetición de toda la cola.
  Future<void> next() async {
    if (_disposed || _queue.isEmpty) return;
    final target = _nextIndex(_index < 0 ? -1 : _index);
    if (target < 0) {
      // Fin de la cola sin repetición: se detiene y deja el cabezal al inicio.
      await _player.pause();
      await seek(Duration.zero);
      return;
    }
    await _startAt(target);
  }

  /// Pista anterior (o reinicio de la actual si lleva más de 3 segundos).
  Future<void> previous() async {
    if (_disposed || _queue.isEmpty) return;
    if (_current != null && _player.position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    final base = _index < 0 ? 0 : _index;
    final target = base <= 0 ? _queue.length - 1 : base - 1;
    await _startAt(target);
  }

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

  Future<void> _startAt(int index, {int tried = 0}) async {
    if (_disposed || _queue.isEmpty) return;
    final generation = ++_generation;
    final target = index < 0
        ? 0
        : (index >= _queue.length ? _queue.length - 1 : index);
    final track = _queue[target];
    final id = track['id']?.toString() ?? '';

    File? file;
    if (id.isEmpty) {
      _errorController.add('Esta pista no está disponible. Saltamos a la siguiente.');
    } else {
      try {
        file = await _resolve(id);
      } catch (_) {
        _errorController.add('No pudimos descargar esta pista. Saltamos a la siguiente.');
      }
    }
    if (_disposed || generation != _generation) return;

    if (file == null) {
      // Sin archivo local (o descarga fallida): se omite y se avanza. El
      // contador evita un bucle infinito cuando ninguna pista tiene audio.
      if (tried + 1 >= _queue.length) {
        await _player.pause();
        return;
      }
      var skip = _nextIndex(target);
      if (skip < 0 || skip == target) {
        skip = target + 1 < _queue.length ? target + 1 : 0;
      }
      await _startAt(skip, tried: tried + 1);
      return;
    }

    try {
      await _player.setFilePath(file.path);
    } catch (_) {
      _errorController.add('No pudimos abrir el audio de esta pista.');
      return;
    }
    if (_disposed || generation != _generation) return;

    _current = file;
    _index = target;
    _indexController.add(_index);
    try {
      await _player.play();
    } catch (_) {
      _errorController.add('No pudimos reproducir esta pista.');
    }
  }

  /// Descarga (una sola vez) el MP3 de [id] usando la API existente.
  Future<File?> _resolve(String id) {
    final cached = _downloaded[id];
    if (cached != null && cached.existsSync() && cached.lengthSync() > 0) {
      return Future<File?>.value(cached);
    }
    final pending = _pending[id];
    if (pending != null) return pending;
    final future = _download(id);
    _pending[id] = future;
    return future.whenComplete(() => _pending.remove(id));
  }

  Future<File?> _download(String id) async {
    final safeName = '${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.mp3';
    final docs = await getApplicationDocumentsDirectory();
    final localPath = '${docs.path}/juicy-crush/offline/$safeName';
    final existing = File(localPath);
    if (existing.existsSync() && existing.lengthSync() > 0) {
      _downloaded[id] = existing;
      return existing;
    }

    // 1) Intenta el servidor/local engine de escritorio.
    try {
      final info = await settings.api.trackInfo(id);
      final files = (info['files'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (files.isNotEmpty) {
        final chosen = files.firstWhere(
          (file) => file['kind'] == 'optimized',
          orElse: () => files.first,
        );
        final serverPath = chosen['path']?.toString() ?? '';
        if (serverPath.isNotEmpty) {
          final file = await settings.api.downloadAudioFile(serverPath, safeName);
          if (file.existsSync() && file.lengthSync() > 0) {
            _downloaded[id] = file;
            return file;
          }
        }
      }
    } catch (_) {
      // Sin servidor: se usa el motor embebido.
    }

    // 2) Motor YouTube 100% local, sin servidor central.
    final track = _queue.firstWhere(
      (item) => item['id']?.toString() == id,
      orElse: () => const <String, dynamic>{},
    );
    final url = track['url']?.toString() ?? '';
    if (url.isEmpty) return null;
    try {
      final engine = LocalYouTube();
      try {
        final file = await engine.downloadAudio(url, localPath);
        if (file.existsSync() && file.lengthSync() > 0) {
          _downloaded[id] = file;
          return file;
        }
      } finally {
        engine.close();
      }
    } catch (_) {}
    return null;
  }

  void _onPlayerState(PlayerState state) {
    if (_disposed || state.processingState != ProcessingState.completed) return;
    if (_queue.isEmpty) return;
    final generation = _generation;
    _handleCompletion(generation);
  }

  Future<void> _handleCompletion(int generation) async {
    if (_repeat == AudioRepeatMode.one) {
      await seek(Duration.zero);
      if (!_disposed && generation == _generation) await _player.play();
      return;
    }
    if (generation != _generation) return;
    await next();
  }

  // ---------------------------------------------------------------------
  // Controles
  // ---------------------------------------------------------------------

  /// Mueve el cabezal sin propagar errores de plataforma si el archivo
  /// todavía no está listo.
  Future<void> seek(Duration position) async {
    if (_disposed || _current == null) return;
    try {
      await _player.seek(position);
    } catch (_) {
      // Un seek fallido no debe tumbar «Ahora suena».
    }
  }

  /// Play/pausa. Si aún no hay fuente pero hay cola, arranca la pista actual.
  Future<void> toggle() async {
    if (_disposed) return;
    if (_current == null) {
      if (_queue.isEmpty) return;
      await playIndex(_index < 0 ? 0 : _index);
      return;
    }
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    if (!_disposed) await _player.setVolume(_volume);
  }

  Future<void> setSpeed(double value) async {
    _speed = value.clamp(0.5, 3.0);
    if (!_disposed) await _player.setSpeed(_speed);
  }

  void setRepeat(AudioRepeatMode mode) {
    if (_repeat == mode) return;
    _repeat = mode;
    if (!_repeatController.isClosed) _repeatController.add(_repeat);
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
  }

  // ---------------------------------------------------------------------
  // Suscripciones heredadas y limpieza
  // ---------------------------------------------------------------------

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
    await _indexController.close();
    await _repeatController.close();
    await _shuffleController.close();
    await _errorController.close();
    await _player.dispose();
  }
}
