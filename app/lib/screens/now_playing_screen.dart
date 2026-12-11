import '../analysis/stem_separator.dart';

import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../app_state.dart';
import '../audio_handler.dart';
import '../data/library_index.dart';
import '../local_audio.dart';
import '../local_library.dart' show LocalLibrary;
import '../theme.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/juicy_chip_rail.dart';
import '../widgets/local_status_chip.dart' show LocalStatusChip;
import '../widgets/local_status_dot.dart';
import '../widgets/spectrogram_painter.dart';
import '../track_edits.dart';
import '../widgets/cue_pad.dart';
import '../widgets/juicy_haptics.dart';
import '../widgets/mini_player.dart';
import '../widgets/now_playing_hero.dart';
import '../widgets/selected_track.dart';
import '../widgets/track_details_sheet.dart';
import '../widgets/track_editor_sheet.dart';
import '../widgets/track_options_sheet.dart';

enum _SheetKind { lyrics, tags, metrics }

/// Matiz cálido (granate/vino) y brillo bajo del fondo cuando la portada no
/// se puede leer: sólo componentes HSV, nunca un color literal.
const double _warmHue = 348.0;
const double _warmSaturation = 0.62;
const double _darkValue = 0.20;

/// Puente entre la sesión multimedia (`audio_service`) y el único
/// `LocalAudio` real, que sigue siendo propiedad de esta pantalla.
class _ScreenTransport extends JuicyTransport {
  const _ScreenTransport(this._audio);

  final LocalAudio _audio;

  @override
  Future<void> play() async {
    if (_audio.isPlaying) return;
    if (_audio.hasSource) {
      await _audio.toggle();
    } else {
      await _audio.playIndex(_audio.index < 0 ? 0 : _audio.index);
    }
  }

  @override
  Future<void> pause() async {
    if (_audio.isPlaying) await _audio.toggle();
  }

  @override
  Future<void> stop() async {
    if (_audio.isPlaying) await _audio.toggle();
    await _audio.seek(Duration.zero);
  }

  @override
  Future<void> skipNext() => _audio.next();

  @override
  Future<void> skipPrevious() => _audio.previous();

  @override
  Future<void> seek(Duration position) => _audio.seek(position);

  @override
  Future<void> playQueueIndex(int index) => _audio.playIndex(index);

  @override
  Future<void> setRating(Rating rating) async {
    // La valoración ya se publica en la sesión; todavía no hay persistencia.
  }
}

/// Pantalla «Ahora suena». Los cues viven aquí; el dial de BPM/key está en
/// la hoja modal «Editar detalles».
class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({
    super.key,
    required this.settings,
    this.onCollapse,
  });

  final AppSettings settings;

  /// Cierre solicitado por el chevron o el swipe-down. Si no se inyecta
  /// (pantalla aislada en tests), se mantiene el fallback histórico.
  final VoidCallback? onCollapse;

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  int? _bpm;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _audioDuration = Duration.zero;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<int>? _indexSub;
  StreamSubscription<AudioRepeatMode>? _repeatSub;
  StreamSubscription<bool>? _shuffleSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<AudioPlaybackState>? _statusSub;
  StreamSubscription<PlaybackRequest>? _playbackSub;
  StreamSubscription<LocalTrackStatusEvent>? _libraryStatusSub;
  AudioPlaybackState _status = AudioPlaybackState.idle;

  /// Fachada única de la biblioteca local: `statusFacts`/`statusOf` consultan
  /// las señales reales del índice, sin descargas ni datos inventados.
  final LocalLibrary _library = LocalLibrary();

  /// Estado leído del índice por `trackId`, para el punto de cada pista.
  final Map<String, LocalTrackStatus> _localStatuses =
      <String, LocalTrackStatus>{};

  /// Dedupe del arranque: un mismo toque emite selección y petición.
  String? _startingTrackId;
  int? _handledSequence;

  final Set<int> _clearedCues = <int>{};
  String? _loadedTrackId;
  SpectrogramData? _spectrogram;
  String? _spectrogramPath;

  /// Paleta derivada de la portada (`ColorScheme.fromImageProvider`). Si no
  /// hay imagen legible, el fondo usa el matiz cálido de `_warmHue` con HSV.
  ColorScheme? _coverScheme;
  String? _schemeUrl;
  late final LocalAudio _audio;
  late final _ScreenTransport _transport;

  List<Map<String, dynamic>> _queue = <Map<String, dynamic>>[];
  int _queueIndex = -1;
  AudioRepeatMode _repeat = AudioRepeatMode.off;
  bool _shuffle = false;
  double _speed = 1.0;
  double _volume = 1.0;
  bool _cueAssignMode = false;

  /// Instantánea de métricas (con `fetched_at`) leída del API local-first.
  Map<String, dynamic> _metrics = <String, dynamic>{};

  /// Evita que un `setQueue` (que emite un índice) sobrescriba la selección
  /// que el usuario acaba de hacer en Biblioteca/Búsqueda.
  bool _suppressQueueSelection = false;

  @override
  void initState() {
    super.initState();
    selectedTrack.addListener(_onTrackChanged);
    _audio = LocalAudio(widget.settings);
    _transport = _ScreenTransport(_audio);
    juicyAudioHandler.attach(_transport);
    _audio.onStateChanged((state) {
      miniPlayerPlaying.value = state.playing;
      if (!mounted) return;
      setState(() => _playing = state.playing);
      _publishSession();
    });
    _audio.onError(_message);
    _statusSub = _audio.statusStream.listen((value) {
      if (!mounted) return;
      if (value != AudioPlaybackState.selected &&
          value != AudioPlaybackState.resolving &&
          value != AudioPlaybackState.preparing) {
        _startingTrackId = null;
      }
      setState(() => _status = value);
      if (value == AudioPlaybackState.ready ||
          value == AudioPlaybackState.playing) {
        unawaited(_loadSpectrogram());
        unawaited(_loadStatuses());
      }
    });
    _positionSub = _audio.position.listen((value) {
      if (!mounted) return;
      setState(() => _position = value);
      _updateMiniProgress();
    });
    _durationSub = _audio.durationStream.listen((value) {
      if (!mounted) return;
      setState(() => _audioDuration = value ?? Duration.zero);
      _updateMiniProgress();
    });
    _indexSub = _audio.indexStream.listen((index) {
      if (!mounted) return;
      setState(() => _queueIndex = index);
      if (!_suppressQueueSelection) _syncSelectionFromQueue(index);
    });
    _repeatSub = _audio.repeatStream.listen((mode) {
      if (!mounted) return;
      setState(() => _repeat = mode);
    });
    _shuffleSub = _audio.shuffleStream.listen((value) {
      if (!mounted) return;
      setState(() => _shuffle = value);
    });
    miniPlayerToggle.value = _togglePlay;
    miniPlayerNext.value = _next;
    miniPlayerPrevious.value = _previous;
    _bpm = _initialBpm();
    _seedQueueFromSelection();
    _loadLibraryQueue();
    _loadMetrics();
    unawaited(_loadStatuses());
    unawaited(_subscribeStatusChanges());
    _publishSession();
    // Contrato de un solo toque: la pantalla, dueña de `LocalAudio`, atiende
    // las peticiones de `requestPlayback` y también la última emitida antes
    // de montarse. `selectTrack` por sí sola no reproduce.
    _playbackSub = playbackRequests.listen(
      (request) => unawaited(_onPlaybackRequest(request)),
    );
    final pending = playbackRequest.value;
    if (pending != null) unawaited(_onPlaybackRequest(pending));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadCoverScheme();
  }

  /// Una sola extracción de paleta por carátula. Sin portada o sin red se
  /// conserva el granate cálido derivado de HSV, nunca una paleta fingida.
  void _loadCoverScheme() {
    final url = _artworkUrl?.trim() ?? '';
    if (url == _schemeUrl) return;
    _schemeUrl = url;
    final ImageProvider? provider = url.isEmpty
        ? null
        : url.startsWith('http://') || url.startsWith('https://')
        ? NetworkImage(url)
        : AssetImage(url);
    if (provider == null) {
      if (_coverScheme != null) setState(() => _coverScheme = null);
      return;
    }
    unawaited(_resolveCoverScheme(provider, url));
  }

  Future<void> _resolveCoverScheme(ImageProvider provider, String url) async {
    final brightness = Theme.of(context).colorScheme.brightness;
    try {
      final scheme = await ColorScheme.fromImageProvider(
        provider: provider,
        brightness: brightness,
      ).timeout(const Duration(seconds: 4));
      if (!mounted || url != _schemeUrl) return;
      setState(() => _coverScheme = scheme);
    } catch (_) {
      // Portada remota sin red o imagen ilegible: fondo HSV cálido.
    }
  }

  /// Granate oscuro: mismo matiz que la portada (o cálido por defecto), con
  /// el brillo bajado en HSV. Cubre toda la pantalla, no sólo la carátula.
  Color _darkTone(ColorScheme colors) {
    final tone = _coverScheme == null
        ? HSVColor.fromAHSV(1.0, _warmHue, _warmSaturation, 1.0)
        : HSVColor.fromColor(_coverScheme!.primaryContainer);
    return tone.withValue(_darkValue).toColor();
  }

  LinearGradient _background(ColorScheme colors) {
    final tone = HSVColor.fromColor(_darkTone(colors));
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        tone.toColor(),
        tone.withValue(_darkValue * 0.65).toColor(),
      ],
    );
  }

  @override
  void dispose() {
    selectedTrack.removeListener(_onTrackChanged);
    juicyAudioHandler.detach(_transport);
    unawaited(juicyAudioHandler.stop());
    _positionSub?.cancel();
    _durationSub?.cancel();
    _indexSub?.cancel();
    _repeatSub?.cancel();
    _shuffleSub?.cancel();
    _errorSub?.cancel();
    _statusSub?.cancel();
    _playbackSub?.cancel();
    unawaited(_libraryStatusSub?.cancel());
    miniPlayerToggle.value = null;
    miniPlayerNext.value = null;
    miniPlayerPrevious.value = null;
    miniPlayerPlaying.value = false;
    miniPlayerProgress.value = 0.0;
    unawaited(_audio.dispose());
    super.dispose();
  }

  void _updateMiniProgress() {
    final fallback = _audioDuration.inMilliseconds > 0
        ? _audioDuration
        : _durationValue;
    final total = (_audio.duration ?? fallback).inMilliseconds;
    miniPlayerProgress.value = total <= 0
        ? 0.0
        : (_position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  /// Publica la cola ordenada en la sesión nativa. Sólo metadatos en memoria:
  /// ni red ni DB dentro del handler. Las rutas locales se resuelven bajo
  /// demanda en `LocalAudio`, por eso no se construye aquí una fuente
  /// concatenada (ver informe de entrega).
  void _publishQueue(List<Map<String, dynamic>> tracks) {
    final items = <MediaItem>[];
    for (final track in tracks) {
      final id = track['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final isCurrent = id == _id;
      items.add(
        juicyMediaItem(
          id: id,
          title: _titleOf(track),
          artist: _artistOf(track),
          duration: isCurrent
              ? (_audio.duration ?? _durationOf(track))
              : _durationOf(track),
          artworkUrl: _artworkOf(track),
        ),
      );
    }
    final index = items.indexWhere((item) => item.id == _id);
    unawaited(
      juicyAudioHandler.updateQueue(
        items,
        initialIndex: index >= 0 ? index : null,
      ),
    );
  }

  /// Estado discreto de la sesión: se llama en cambios de pista, play/pausa y
  /// seek, nunca en cada tick del reproductor.
  void _publishSession() {
    final track = _track;
    final id = track?['id']?.toString() ?? '';
    if (id.isEmpty) return;
    juicyAudioHandler.publishTrack(
      item: juicyMediaItem(
        id: id,
        title: _titleOf(track),
        artist: _artistOf(track),
        duration: _audio.duration ?? _durationOf(track),
        artworkUrl: _artworkUrl,
      ),
      playing: _audio.isPlaying,
      position: _position,
      processingState: _audio.hasSource
          ? AudioProcessingState.ready
          : AudioProcessingState.idle,
      queueIndex: _audio.index,
    );
  }

  Future<void> _togglePlay() async {
    JuicyHaptics.light();
    final track = selectedTrack.value;
    if (track == null) {
      _message('Elige una canción en tu biblioteca');
      return;
    }
    _seedQueueFromSelection();
    try {
      if (_audio.isPlaying) {
        await _audio.toggle();
      } else {
        final id = _id;
        final found = _queue.indexWhere((item) => item['id']?.toString() == id);
        await _audio.playIndex(found >= 0 ? found : 0);
      }
    } catch (_) {
      _message('No pudimos reproducir esta canción');
    }
    _publishSession();
  }

  Future<void> _next() async {
    JuicyHaptics.light();
    try {
      await _audio.next();
    } catch (_) {
      _message('No pudimos avanzar a la siguiente canción');
    }
    _publishSession();
  }

  Future<void> _previous() async {
    JuicyHaptics.light();
    try {
      await _audio.previous();
    } catch (_) {
      _message('No pudimos volver a la canción anterior');
    }
    _publishSession();
  }

  Future<void> _jumpTo(int index) async {
    if (index < 0 || index >= _queue.length) return;
    try {
      await _audio.playIndex(index);
    } catch (_) {
      _message('No pudimos reproducir esta canción');
    }
    _publishSession();
  }

  void _reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex < 0 || newIndex >= _queue.length || newIndex == oldIndex) {
      return;
    }
    final next = List<Map<String, dynamic>>.of(_queue);
    final track = next.removeAt(oldIndex);
    next.insert(newIndex, track);
    setState(() => _applyQueue(next));
  }

  Future<void> _setVolume(double value) async {
    if (!mounted) return;
    setState(() => _volume = value);
    await _audio.setVolume(value);
  }

  Future<void> _setSpeed(double value) async {
    if (!mounted) return;
    setState(() => _speed = value);
    await _audio.setSpeed(value);
  }

  /// Publica una cola nueva sin dejar que el evento de índice cambie la
  /// pista seleccionada por el usuario.
  void _applyQueue(List<Map<String, dynamic>> tracks) {
    _suppressQueueSelection = true;
    _queue = tracks;
    _audio.setQueue(tracks);
    _suppressQueueSelection = false;
    _publishQueue(tracks);
    unawaited(_loadStatuses());
  }

  void _seedQueueFromSelection() {
    final track = selectedTrack.value;
    final id = track?['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final updated = _queue
        .map((item) => item['id']?.toString() == id ? track! : item)
        .toList();
    if (!updated.any((item) => item['id']?.toString() == id)) {
      updated.add(track!);
    }
    _applyQueue(updated);
  }

  /// Si el reproductor avanza de pista, el mini-player global sigue la
  /// selección para mostrar siempre el título y el artista correctos.
  void _syncSelectionFromQueue(int index) {
    if (index < 0 || index >= _queue.length) return;
    final track = _queue[index];
    final currentId = selectedTrack.value?['id']?.toString() ?? '';
    if (currentId == track['id']?.toString()) return;
    selectTrack(track);
  }

  /// Carga la biblioteca del servidor como cola inicial. Si no hay servidor
  /// (modo local-first sin red), la cola se queda con la pista seleccionada.
  Future<void> _loadLibraryQueue() async {
    try {
      final playlists = await widget.settings.api.playlists();
      final lists = (playlists['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .toList();
      final collected = <Map<String, dynamic>>[];
      final seen = <String>{};
      for (final playlist in lists.take(8)) {
        final id = playlist['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final detail = await widget.settings.api.playlist(id);
        for (final track
            in (detail['tracks'] as List? ?? const <dynamic>[])
                .whereType<Map<String, dynamic>>()) {
          final trackId = track['id']?.toString() ?? '';
          if (trackId.isEmpty || !seen.add(trackId)) continue;
          collected.add(track);
        }
      }
      if (collected.isEmpty) {
        final data = await widget.settings.api.search('');
        for (final track
            in (data['tracks'] as List? ?? const <dynamic>[])
                .whereType<Map<String, dynamic>>()) {
          final trackId = track['id']?.toString() ?? '';
          if (trackId.isEmpty || !seen.add(trackId)) continue;
          collected.add(track);
        }
      }
      if (!mounted || collected.isEmpty) return;
      // La pista en reproducción y la seleccionada deben estar siempre en la
      // cola: así el índice no se pierde al cargar la biblioteca.
      final playing = _audio.currentTrack;
      final playingId = playing?['id']?.toString() ?? '';
      if (playing != null && playingId.isNotEmpty && seen.add(playingId)) {
        collected.insert(0, playing);
      }
      final current = selectedTrack.value;
      final currentId = current?['id']?.toString() ?? '';
      if (current != null && currentId.isNotEmpty && seen.add(currentId)) {
        collected.insert(0, current);
      }
      _applyQueue(collected);
      // Lote 6: restaurar posición y preferencias de la sesión anterior, sin
      // autoplay. Sólo si el usuario todavía no eligió ninguna pista: la
      // restauración nunca debe pisar una intención explícita. `restoreResume`
      // exige archivo local, así que no hace red.
      if (_audio.currentTrack == null && selectedTrack.value == null) {
        unawaited(_audio.restoreResume());
      }
      if (mounted) setState(() {});
    } catch (_) {
      // Sin biblioteca remota la cola local ya es suficiente.
    }
  }

  void _onTrackChanged() {
    if (!mounted) return;
    final changed = _id != _loadedTrackId;
    _loadedTrackId = _id;
    setState(() {
      _bpm = _initialBpm();
      if (changed) {
        _position = Duration.zero;
        _audioDuration = _durationValue;
        _clearedCues.clear();
        miniPlayerProgress.value = 0.0;
      }
    });
    _seedQueueFromSelection();
    _loadCoverScheme();
    if (changed) _loadMetrics();
    if (changed) unawaited(_loadStatuses());
    _publishSession();
    if (changed) unawaited(_playSelectedTrack());
  }

  int? _initialBpm() {
    final raw = selectedTrack.value?['bpm'];
    if (raw is num) return raw.round();
    return int.tryParse(raw?.toString() ?? '');
  }

  Map<String, dynamic>? get _track => selectedTrack.value;

  String get _id => _track?['id']?.toString() ?? '';

  String get _title => _titleOf(_track);

  String get _artist => _artistOf(_track);

  String? get _artworkUrl => _artworkOf(_track);

  String? _artworkOf(Map<String, dynamic>? track) {
    final value =
        track?['thumbnail'] ?? track?['artwork'] ?? track?['cover'];
    final url = value?.toString().trim() ?? '';
    return url.isEmpty ? null : url;
  }

  String _titleOf(Map<String, dynamic>? track) {
    final value = track?['title']?.toString().trim() ?? '';
    return value.isEmpty ? 'Nada sonando ahora' : value;
  }

  String _artistOf(Map<String, dynamic>? track) {
    if (track == null) return 'Elige una canción en Buscar o Biblioteca';
    for (final key in [
      'artist',
      'channel',
      'channel_title',
      'playlist_title',
      'author',
    ]) {
      final value = track[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return 'Artista desconocido';
  }

  String get _key {
    final track = _track;
    final value =
        (track?['musical_key'] ?? track?['key'])?.toString().trim() ?? '';
    return value.isEmpty ? '—' : value;
  }

  String get _duration {
    final raw = _track?['duration_secs'] ?? _track?['duration'];
    if (raw is num) {
      final seconds = raw.round();
      final minutes = seconds ~/ 60;
      final rest = seconds % 60;
      return '${minutes.toString().padLeft(2, '0')}:${rest.toString().padLeft(2, '0')}';
    }
    final text = raw?.toString().trim() ?? '';
    return text.isEmpty ? '--:--' : text;
  }

  Duration get _durationValue => _durationOf(_track);

  Duration get _effectiveDuration {
    if (_audioDuration > Duration.zero) return _audioDuration;
    return _audio.duration ?? _durationValue;
  }

  double get _progress {
    final total = _effectiveDuration.inMilliseconds;
    if (total <= 0) return 0;
    return (_position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  /// Valor pintado mientras se arrastra: el stream de posición no pelea
  /// con el pulgar; el seek real va una sola vez al soltar.
  double? _dragProgress;

  Future<void> _seekTo(double progress) async {
    final total = _effectiveDuration;
    if (!_audio.hasSource || total <= Duration.zero) return;
    final target = Duration(
      milliseconds: (progress.clamp(0.0, 1.0) * total.inMilliseconds).round(),
    );
    await _audio.seek(target);
    _publishSession();
  }

  Duration _shiftedPosition(int milliseconds) {
    final total = _effectiveDuration.inMilliseconds;
    final value = (_position.inMilliseconds + milliseconds).clamp(
      0,
      total > 0 ? total : 0,
    );
    return Duration(milliseconds: value);
  }

  Duration _durationOf(Map<String, dynamic>? track) {
    final raw = track?['duration_secs'] ?? track?['duration'];
    final seconds = raw is num
        ? raw.toInt()
        : int.tryParse(raw?.toString() ?? '') ?? 0;
    return Duration(seconds: seconds < 0 ? 0 : seconds);
  }

  List<String> get _cueLabels {
    final labels = List<String>.filled(4, '');
    for (final cue in cuesFromTrack(_track)) {
      final raw = cue['slot'];
      final slot = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
      if (slot == null || slot < 1 || slot > 4) continue;
      final label = cue['label']?.toString().trim() ?? '';
      if (label.isNotEmpty) labels[slot - 1] = label;
    }
    for (final slot in _clearedCues) {
      if (slot >= 0 && slot < labels.length) labels[slot] = '';
    }
    return labels;
  }

  /// Segundos de un cue, tolerando valores ausentes o no numéricos.
  double _cueSeconds(Map<String, dynamic> cue) {
    final raw = cue['position_secs'];
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _clock(double seconds) {
    final value = seconds < 0 ? 0 : seconds.round();
    return '${value ~/ 60}:${(value % 60).toString().padLeft(2, '0')}';
  }

  /// El cue existe: saltar a su posición. No existe (o modo fijar activo):
  /// conservar el comportamiento original de marcarlo donde está el cabezal.
  Future<void> _onCueTap(int index) async {
    if (_id.isEmpty) {
      _message('Selecciona una canción en Buscar o Biblioteca');
      return;
    }
    final letter = 'ABCD'[index];
    final previousCues = cuesFromTrack(_track);
    final existing = cueAt(previousCues, index + 1);
    final seconds = existing == null ? null : _cueSeconds(existing);
    if (!_cueAssignMode && seconds != null) {
      if (!_audio.hasSource) {
        _message('Reproduce la pista para saltar al cue $letter');
        return;
      }
      await _audio.seek(Duration(milliseconds: (seconds * 1000).round()));
      _publishSession();
      _message('Cue $letter → ${_clock(seconds)}');
      return;
    }
    final currentSeconds = _position.inMilliseconds / 1000.0;
    final previousCleared = Set<int>.from(_clearedCues);
    final cues = setCue(previousCues, index + 1, currentSeconds, 'Cue $letter');
    if (mounted) setState(() => _clearedCues.remove(index));
    if (await _persistCues(
      cues,
      previousCues: previousCues,
      previousCleared: previousCleared,
    )) {
      _message('Cue $letter fijado en ${_clock(currentSeconds)}');
    }
  }

  /// Long-press en un pad: limpia el cue, ofrece deshacer y persiste.
  Future<void> _onCueClear(int index) async {
    if (_id.isEmpty) return;
    final letter = 'ABCD'[index];
    if (!_clearedCues.add(index)) return;
    setState(() {});
    final previousCleared = Set<int>.from(_clearedCues)..remove(index);
    final previousCues = cuesFromTrack(_track);
    final previous = cueAt(previousCues, index + 1);
    final cues = clearCue(previousCues, index + 1);
    if (!await _persistCues(
      cues,
      previousCues: previousCues,
      previousCleared: previousCleared,
    )) {
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cue $letter limpiado'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () => _restoreCue(index, cues, previous),
        ),
      ),
    );
  }

  /// Restaura el cue con su posición y etiqueta originales.
  Future<void> _restoreCue(
    int index,
    List<Map<String, dynamic>> cuesAfterClear,
    Map<String, dynamic>? previous,
  ) async {
    if (previous == null) return;
    final previousCleared = Set<int>.from(_clearedCues);
    final restored = setCue(
      cuesAfterClear,
      index + 1,
      _cueSeconds(previous),
      previous['label']?.toString() ?? 'Cue ${'ABCD'[index]}',
    );
    if (mounted) setState(() => _clearedCues.remove(index));
    await _persistCues(
      restored,
      previousCues: cuesAfterClear,
      previousCleared: previousCleared,
    );
  }

  /// Guarda `cue_points` en el backend y refleja el cambio en la selección.
  /// Si falla, devuelve la UI al estado anterior para no mostrar un cambio
  /// que el servidor no tiene guardado.
  Future<bool> _persistCues(
    List<Map<String, dynamic>> cues, {
    required List<Map<String, dynamic>> previousCues,
    required Set<int> previousCleared,
  }) async {
    try {
      await widget.settings.api.updateTrack(_id, <String, dynamic>{
        'cue_points': cues.isEmpty ? null : cues,
      });
      final updated = Map<String, dynamic>.from(
        _track ?? const <String, dynamic>{},
      );
      updated['cue_points'] = cues;
      selectTrack(updated);
      if (mounted) setState(() => _clearedCues.clear());
      return true;
    } catch (_) {
      final rolled = Map<String, dynamic>.from(
        _track ?? const <String, dynamic>{},
      );
      rolled['cue_points'] = previousCues;
      selectTrack(rolled);
      if (mounted) {
        setState(() {
          _clearedCues
            ..clear()
            ..addAll(previousCleared);
        });
        _message('No pudimos guardar el cue');
      }
      return false;
    }
  }

  /// El dial de BPM y la key se editan sólo en esta hoja modal.
  Future<void> _openDetails() async {
    final id = _id;
    if (id.isEmpty) {
      _message('Selecciona una canción en Buscar o Biblioteca');
      return;
    }
    if (!mounted) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TrackDetailsSheet(
        title: _title,
        initialBpm: _bpm,
        initialKey: _key == '—' ? '' : _key,
      ),
    );
    if (result == null || !mounted) return;
    final bpm = result['bpm'] as int?;
    final key = result['musical_key']?.toString().trim() ?? '';
    try {
      await widget.settings.api.updateTrack(
        id,
        bpm != null
            ? buildDetailsPatch(bpm: bpm, key: key)
            : <String, dynamic>{
                'musical_key': key.isEmpty ? null : key,
              },
      );
      final updated = Map<String, dynamic>.from(
        _track ?? const <String, dynamic>{},
      );
      updated['bpm'] = bpm;
      updated['musical_key'] = key.isEmpty ? null : key;
      selectTrack(updated);
      _message('Detalles guardados');
    } catch (_) {
      _message('No pudimos guardar los detalles');
    }
  }

  Future<void> _openEditor() async {
    final track = _track;
    if (_id.isEmpty || track == null) {
      _message('Selecciona una canción en Buscar o Biblioteca');
      return;
    }
    final saved = await TrackEditorSheet.show(
      context: context,
      api: widget.settings.api,
      track: track,
    );
    if (saved == null || !mounted) return;
    final nextQueue = _queue
        .map((item) => item['id']?.toString() == _id ? saved : item)
        .toList();
    selectTrack(saved);
    setState(() => _applyQueue(nextQueue));
    _message('Pista guardada');
  }

  Future<void> _openSheet(_SheetKind kind) async {
    final id = _id;
    if (id.isEmpty) {
      _message('Selecciona una canción en Buscar o Biblioteca');
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _InfoSheet(
        kind: kind,
        api: widget.settings.api,
        id: id,
        title: _title,
      ),
    );
  }

  /// Lee la instantánea de métricas del API local-first. Sin red, el API
  /// devuelve `current: null` y los chips muestran sólo las cifras que ya
  /// existen en la biblioteca local; nunca se inventan valores.
  bool _metricsRefreshing = false;
  String? _metricsRefreshForId;

  Future<void> _loadMetrics() async {
    final id = _id;
    if (id.isEmpty) {
      if (mounted) setState(() => _metrics = <String, dynamic>{});
      return;
    }
    try {
      final data = await widget.settings.api.trackMetrics(id);
      if (!mounted || id != _id) return;
      final current = data['current'];
      setState(() {
        _metrics = current is Map
            ? Map<String, dynamic>.from(current)
            : <String, dynamic>{};
      });
      // Frescura honesta sin martillear: si no hay cifra o la última
      // consulta supera la hora, se piden métricas nuevas y se recarga.
      final fetchedAt = current is Map
          ? (current['fetched_at'] as num?)?.toInt()
          : null;
      final nowSecs = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final stale = fetchedAt == null || nowSecs - fetchedAt > 3600;
      if (stale && !_metricsRefreshing && _metricsRefreshForId != id) {
        _metricsRefreshing = true;
        _metricsRefreshForId = id;
        unawaited(() async {
          try {
            await widget.settings.api.refreshMetrics(ids: <String>[id]);
          } catch (_) {
            // Sin motor/caída de fuente: se quedan las cifras locales.
          } finally {
            _metricsRefreshing = false;
          }
          if (mounted && id == _id) unawaited(_loadMetrics());
        }());
      }
    } catch (_) {
      // Sin métricas remotas se conservan las cifras locales, si las hay.
    }
  }

  dynamic _metric(String key) {
    final current = _metrics[key];
    if (current != null) return current;
    return _track?[key];
  }

  /// Compacta una cifra real (46M, 447K, 2.3K). Devuelve `null` si el dato no
  /// existe: el chip se muestra entonces sin número.
  String? _compactCount(dynamic value) {
    final number = value is num
        ? value
        : num.tryParse(value?.toString().replaceAll(',', '').trim() ?? '');
    if (number == null || number <= 0) return null;
    String one(double scalar) {
      final text = scalar.toStringAsFixed(1);
      return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
    }

    if (number >= 1000000000) return '${one(number / 1000000000)}B';
    if (number >= 1000000) return '${one(number / 1000000)}M';
    if (number >= 1000) return '${one(number / 1000)}K';
    return number.round().toString();
  }

  /// `fetched_at` puede venir como epoch (segundos/milisegundos) o ISO.
  String? _formatFetchedAt(dynamic value) {
    if (value == null) return null;
    DateTime? date;
    if (value is num) {
      date = DateTime.fromMillisecondsSinceEpoch(
        (value >= 1000000000000 ? value : value * 1000).round(),
      );
    } else {
      final text = value.toString().trim();
      if (text.isEmpty) return null;
      final asNumber = num.tryParse(text);
      if (asNumber != null) {
        date = DateTime.fromMillisecondsSinceEpoch(
          (asNumber >= 1000000000000 ? asNumber : asNumber * 1000).round(),
        );
      } else {
        date = DateTime.tryParse(text);
      }
    }
    if (date == null) return null;
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  /// Dos familias separadas (D-MET-01): métricas públicas con procedencia y
  /// fecha de corte, y posición en lista configurada cuando la fuente la
  /// declara. La posición nunca se deriva de las vistas.
  String get _metricsCaption {
    final date = _formatFetchedAt(
      _metrics['fetched_at'] ?? _track?['fetched_at'],
    );
    // Sólo etiquetas conocidas: ninguna URL, host, puerto o token del motor
    // llega nunca a la interfaz.
    final rawSource =
        (_metrics['source'] ?? _track?['source'])
            ?.toString()
            .trim()
            .toLowerCase() ??
        '';
    final source = rawSource == 'youtube' || rawSource == 'youtube_metadata'
        ? 'YouTube (sólo metadatos)'
        : 'biblioteca local';
    final publicPart = date == null
        ? 'Métricas públicas: $source · sin fecha de consulta · sin sincronizar'
        : 'Métricas públicas: $source · consultado el $date · '
              'sin sincronización automática';
    final chartTitle = _metric('chart_title')?.toString().trim() ?? '';
    final chartRank = _metric('chart_rank');
    if (chartTitle.isEmpty || chartRank == null) return publicPart;
    final frequency = _metric('chart_frequency')?.toString().trim() ?? '';
    final chartPart =
        'Posición en lista configurada: $chartTitle #$chartRank'
        '${frequency.isEmpty ? '' : ' · $frequency'}';
    return '$publicPart · $chartPart';
  }

  /// Procedencia del archivo que suena: siempre local/offline-first.
  String get _sourceLabel {
    final source = _audio.currentSource;
    if (source == null) return 'Sin fuente cargada';
    return switch (source) {
      AudioSourceKind.localPath => 'Archivo del usuario (copia local)',
      AudioSourceKind.cache => 'Caché local del dispositivo',
      AudioSourceKind.title => 'Coincidencia local por título',
      AudioSourceKind.server => 'Archivo del motor local',
      AudioSourceKind.youtube => 'Enlace sin audio descargado',
      AudioSourceKind.streaming => 'En línea (buffer, sin descargar)',
    };
  }

  String get _queueTitle => _id.isEmpty ? 'Tu Mix' : '$_title Mix';

  void _collapse() {
    final callback = widget.onCollapse;
    if (callback != null) {
      callback();
      return;
    }
    // Pantalla aislada (tests/capturas): no hay ruta de app que cerrar.
    unawaited(Navigator.of(context).maybePop());
  }

  /// Estado real del archivo de audio de [trackId], compartido por el punto y
  /// el chip: señales del índice Drift (vía `LocalLibrary`) y del único
  /// `LocalAudio`. Nunca un valor constante: cada `setState` lo vuelve a leer.
  LocalTrackStatus _statusOf(String trackId) {
    if (trackId.isEmpty) return LocalTrackStatus.missing;
    // Un archivo local cargado por el reproductor es evidencia directa.
    final source = _audio.currentSource;
    final onDevice = source == AudioSourceKind.localPath ||
        source == AudioSourceKind.cache ||
        source == AudioSourceKind.title;
    if (_audio.hasSource &&
        onDevice &&
        (_audio.currentTrack?['id']?.toString() ?? '') == trackId) {
      return LocalTrackStatus.available;
    }
    final indexed = _localStatuses[trackId];
    if (indexed != null) return indexed;
    if ((_status == AudioPlaybackState.preparing ||
            _status == AudioPlaybackState.resolving) &&
        (_audio.currentTrack?['id']?.toString() ?? '') == trackId) {
      return LocalTrackStatus.importing;
    }
    return LocalTrackStatus.missing;
  }

  /// El chip de la cabecera y el punto consultan la misma señal.
  LocalTrackStatus _localStatus(String trackId) => _statusOf(trackId);

  /// Punto de estado con el identificador real de la pista. El nodo propio
  /// conserva su etiqueta accesible dentro de filas y cabeceras con semántica.
  Widget _statusDot(String trackId) => Semantics(
    container: true,
    child: LocalStatusDot(status: _statusOf(trackId), trackId: trackId),
  );

  /// Hueco fijo y alineado en la esquina de la miniatura: no cambia el ancho
  /// de `artista · duración` ni la altura de ninguna fila de la cola.
  Widget _statusSlot(String trackId) {
    final m = context.metrics;
    final colors = context.colors;
    return SizedBox.square(
      dimension: m.sm,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          shape: BoxShape.circle,
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Center(child: _statusDot(trackId)),
      ),
    );
  }

  /// Señal honesta que ya trae el mapa de la pista cuando el índice no está
  /// disponible (offline/pruebas): `files` o `downloaded` verdaderos.
  LocalTrackStatus _derivedStatus(Map<String, dynamic>? track) =>
      derivedLocalTrackStatus(track);

  /// Lee el estado de la pista actual y de TODA la cola desde el índice local.
  /// `statusFacts` -> `factsOf` -> `localTrackStatus`: sin descargas ni red.
  Future<void> _loadStatuses() async {
    final byId = <String, Map<String, dynamic>>{
      for (final track in _queue)
        if ((track['id']?.toString() ?? '').isNotEmpty)
          track['id']!.toString(): track,
    };
    final track = _track;
    if (_id.isNotEmpty && track != null) byId[_id] = track;
    if (byId.isEmpty) return;
    final next = <String, LocalTrackStatus>{};
    for (final id in byId.keys) {
      var status = LocalTrackStatus.missing;
      try {
        status = localTrackStatus(await _library.statusFacts(id));
      } catch (_) {
        // Sin índice local: el estado lo sostienen el mapa y `_audio`.
      }
      if (status == LocalTrackStatus.missing) {
        status = _derivedStatus(byId[id]);
      }
      next[id] = status;
    }
    if (!mounted) return;
    setState(() => _localStatuses.addAll(next));
  }

  /// El punto sigue los cambios publicados por el índice, sin sondeo.
  Future<void> _subscribeStatusChanges() async {
    try {
      final index = await LocalLibraryIndex.instance();
      if (!mounted) return;
      unawaited(_libraryStatusSub?.cancel());
      _libraryStatusSub = index.statusChanges.listen((event) {
        if (!mounted) return;
        setState(() => _localStatuses[event.trackId] = event.status);
      });
    } catch (_) {
      // Sin índice Drift: el reproductor sigue siendo la fuente del estado.
    }
  }

  /// Modal de opciones por pista (lo implementa la escuadra de opciones).
  Future<void> _openOptions(Map<String, dynamic> track) async {
    if (!mounted) return;
    await TrackOptionsSheet.show(
      context,
      api: widget.settings.api,
      track: track,
    );
  }

  void _openCurrentOptions() {
    final track = _track;
    if (track == null) return;
    unawaited(_openOptions(track));
  }

  /// Un solo toque = sonar. El cambio de `id` y las peticiones de
  /// `requestPlayback` convergen aquí: se arranca la reproducción real desde
  /// la cola local, sin relanzar la pista que ya suena (incluida la selección
  /// que sincroniza la propia cola) y sin interrumpir el segundo plano.
  Future<void> _startPlayback(Map<String, dynamic> track) async {
    if (!mounted) return;
    final id = track['id']?.toString() ?? '';
    if (id.isEmpty || _startingTrackId == id) return;
    final currentId = _audio.currentTrack?['id']?.toString() ?? '';
    if (currentId == id && (_audio.isPlaying || _audio.hasSource)) return;
    var index = _queue.indexWhere((item) => item['id']?.toString() == id);
    if (index < 0) {
      final next = <Map<String, dynamic>>[..._queue, track];
      _applyQueue(next);
      index = next.indexWhere((item) => item['id']?.toString() == id);
    }
    if (index < 0) return;
    _startingTrackId = id;
    try {
      await _audio.playIndex(index);
      _publishSession();
    } catch (_) {
      // Sin archivo local, la cola y la UI siguen siendo válidas (offline-first).
    } finally {
      // Siempre liberar: si falló, el siguiente tap debe poder reintentar.
      if (_startingTrackId == id) _startingTrackId = null;
    }
  }

  Future<void> _playSelectedTrack() async {
    final track = _track;
    if (track != null) await _startPlayback(track);
  }

  Future<void> _onPlaybackRequest(PlaybackRequest request) async {
    if (_handledSequence == request.sequence) return;
    _handledSequence = request.sequence;
    await _startPlayback(request.track);
  }

  List<NowPlayingHeroAction> _heroActions() => <NowPlayingHeroAction>[
    NowPlayingHeroAction(
      icon: Icons.more_horiz,
      label: 'Opciones de la pista',
      onTap: _openCurrentOptions,
    ),
    NowPlayingHeroAction(
      icon: Icons.info_outline,
      label: 'Detalles (BPM / key)',
      onTap: () => unawaited(_openDetails()),
    ),
    NowPlayingHeroAction(
      icon: Icons.edit_outlined,
      label: 'Editar pista',
      onTap: () => unawaited(_openEditor()),
    ),
    NowPlayingHeroAction(
      icon: Icons.lyrics_outlined,
      label: 'Letra',
      onTap: () => unawaited(_openSheet(_SheetKind.lyrics)),
    ),
    NowPlayingHeroAction(
      icon: Icons.label_outline,
      label: 'Etiquetas',
      onTap: () => unawaited(_openSheet(_SheetKind.tags)),
    ),
    NowPlayingHeroAction(
      icon: Icons.query_stats,
      label: 'Métricas',
      onTap: () => unawaited(_openSheet(_SheetKind.metrics)),
    ),
    NowPlayingHeroAction(
      icon: Icons.grid_view,
      label: 'Stems (aprox.)',
      onTap: () => unawaited(_separateStems()),
    ),
  ];

  /// Auriculares/cast: explican la salida y la procedencia sin fingir un
  /// dispositivo remoto ni exponer ajustes de red.
  Future<void> _openOutputSheet() async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final m = sheetContext.metrics;
        final colors = sheetContext.colors;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(m.margin, m.xs, m.margin, m.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Salida y procedencia',
                  style: sheetContext.type.titleLarge,
                ),
                SizedBox(height: m.sm),
                _outputRow(
                  sheetContext,
                  Icons.folder_outlined,
                  'Fuente de audio',
                  _sourceLabel,
                ),
                _outputRow(
                  sheetContext,
                  Icons.headphones,
                  'Dispositivos',
                  'Sólo este dispositivo · sin transmisión remota',
                ),
                _outputRow(
                  sheetContext,
                  Icons.cloud_off_outlined,
                  'Sincronización',
                  'sin sincronizar · la música local no depende de la red',
                ),
                SizedBox(height: m.sm),
                Text(
                  'El audio se reproduce desde archivos de tu biblioteca. '
                  'YouTube sólo aporta metadatos y descubrimiento; no se '
                  'descarga audio desde YouTube.',
                  style: sheetContext.type.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _outputRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final m = context.metrics;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: m.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: m.lg, color: context.colors.primary),
          SizedBox(width: m.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: context.type.labelLarge),
                Text(
                  value,
                  style: context.type.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Captura 5 en el primer viewport (cabecera, carátula cuadrada, título,
  /// chips, progreso, transporte y tirador); al desplazar aparece la cola de
  /// la captura 6 y, después, la preparación DJ. El granate derivado de la
  /// portada cubre toda la pantalla.
  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: _background(colors)),
        // Los chips M3 pintan sobre `Material` de tipo canvas: con el canvas
        // transparente, su relleno translúcido se ve sobre el granate real.
        child: Theme(
          data: Theme.of(context)
              .copyWith(canvasColor: colors.surface.withValues(alpha: 0)),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: <Widget>[
                NowPlayingHero(
                  url: _artworkUrl,
                  title: _title,
                  artist: _artist,
                  onCollapse: _collapse,
                  onSwipeDown: _collapse,
                  onOutput: _openOutputSheet,
                  onCast: _openOutputSheet,
                  onSparkle: () => unawaited(_openSheet(_SheetKind.metrics)),
                  onDetails: () => unawaited(_openDetails()),
                  onOptions: _openCurrentOptions,
                  status: Align(
                    alignment: Alignment.centerLeft,
                    child: LocalStatusChip(
                      status: _localStatus(_id),
                      trackId: _id,
                      compact: true,
                    ),
                  ),
                  statusDot: _statusDot(_id),
                  menuActions: _heroActions(),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      m.margin,
                      m.xs,
                      m.margin,
                      m.xl + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _metricsRow(m),
                        SizedBox(height: m.sm),
                        _progressBar(m),
                        SizedBox(height: m.xs),
                        _transportControls(m),
                        if ((_status == AudioPlaybackState.resolving ||
                                _status == AudioPlaybackState.preparing) &&
                            !_playing &&
                            _position == Duration.zero)
                          Padding(
                            padding: EdgeInsets.only(top: m.xxs),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                'Preparando audio…',
                                textAlign: TextAlign.center,
                                style: context.type.bodySmall?.copyWith(
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ),
                        SizedBox(height: m.sm),
                        _queueHandle(m),
                        if (_queueExpanded) ...<Widget>[
                          SizedBox(height: m.sm),
                          _queueCard(m),
                        ],
                        SizedBox(height: m.sm),
                        _djSection(m),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _queueExpanded = true;

  /// Tirador horizontal pequeño y nombre del mix, como pie de la captura 5.
  /// Tocar pliega/despliega la tarjeta de cola (antes era solo decorativo).
  Widget _queueHandle(JuicyMetrics m) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: _queueExpanded
          ? 'Contraer la cola $_queueTitle'
          : 'Despliega la cola $_queueTitle',
      child: InkWell(
        onTap: () => setState(() => _queueExpanded = !_queueExpanded),
        customBorder: const StadiumBorder(),
        child: Column(
        children: <Widget>[
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(m.buttonRadius),
              ),
              child: SizedBox(width: m.xl * 2, height: m.xxs / 4),
            ),
          ),
          SizedBox(height: m.xs),
          Text(
            _queueTitle,
            textAlign: TextAlign.center,
            style: context.type.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        ),
      ),
    );
  }

  /// Chips translúcidos pequeños de la captura 5: cifras reales cuando
  /// existen y chip sin número cuando no. La fecha de consulta nunca finge
  /// tiempo real.
  Widget _metricsRow(JuicyMetrics m) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Una sola fila deslizable con altura constante y barra invisible.
        JuicyChipRail(
          spacing: m.xs,
          // El scroll exterior ya aplica el margen lateral del tema.
          padding: EdgeInsets.zero,
          semanticsLabel: 'Métricas y acciones de la pista',
          children: <Widget>[
            JuicyRailItem(
              child: _metricChip(
                Icons.thumb_up_outlined,
                'Me gusta',
                _compactCount(_metric('like_count')),
                () => unawaited(_openSheet(_SheetKind.metrics)),
              ),
            ),
            JuicyRailItem(
              child: _metricChip(
                Icons.thumb_down_outlined,
                'No me gusta',
                null,
                () => unawaited(_openSheet(_SheetKind.metrics)),
              ),
            ),
            JuicyRailItem(
              child: _metricChip(
                Icons.lyrics_outlined,
                'Lyrics',
                null,
                () => unawaited(_openSheet(_SheetKind.lyrics)),
                text: 'Lyrics',
              ),
            ),
            JuicyRailItem(
              child: _metricChip(
                Icons.chat_bubble_outline,
                'Comentarios',
                _compactCount(_metric('comment_count')),
                () => unawaited(_openSheet(_SheetKind.metrics)),
              ),
            ),
            JuicyRailItem(
              child: _metricChip(
                Icons.playlist_add,
                'Save',
                null,
                () => unawaited(_openEditor()),
                text: 'Save',
              ),
            ),
          ],
        ),
        SizedBox(height: m.xxs),
        Text(
          _metricsCaption,
          style: context.type.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// `text` es la etiqueta visible (una cifra compacta o un nombre fijo);
  /// `null` deja el chip sólo con el icono, sin inventar números.
  Widget _metricChip(
    IconData icon,
    String label,
    String? count,
    VoidCallback onPressed, {
    String? text,
  }) {
    final m = context.metrics;
    final colors = context.colors;
    final visible = text ?? count;
    return Semantics(
      button: true,
      label: visible == null ? label : '$label: $visible',
      child: ActionChip(
        avatar: ExcludeSemantics(
          child: Icon(icon, size: m.lg, color: colors.onSurface),
        ),
        label: Text(visible ?? ''),
        color: WidgetStatePropertyAll<Color?>(
          colors.onSurface.withValues(alpha: 0.10),
        ),
        backgroundColor: colors.onSurface.withValues(alpha: 0.10),
        side: BorderSide(color: colors.onSurface.withValues(alpha: 0.16)),
        labelStyle: context.type.labelSmall?.copyWith(color: colors.onSurface),
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.symmetric(horizontal: m.xs / 2),
        onPressed: onPressed,
      ),
    );
  }

  /// Barra de progreso fina con tiempos, separada del espectrograma real.
  Widget _progressBar(JuicyMetrics m) {
    final colors = context.colors;
    final total = _effectiveDuration;
    final canSeek = _audio.hasSource && total > Duration.zero;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: m.xxs / 4,
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: m.xs / 2),
            overlayShape: RoundSliderOverlayShape(overlayRadius: m.xs),
          ),
          child: Semantics(
            slider: true,
            label: 'Progreso de $_title',
            value:
                '${_clock(_position.inMilliseconds / 1000)} de '
                '${_clock(total.inMilliseconds / 1000)}',
            enabled: canSeek,
            child: Slider(
              value: _dragProgress ?? _progress,
              onChangeStart: canSeek
                  ? (value) => setState(() => _dragProgress = value)
                  : null,
              onChanged: canSeek
                  ? (value) => setState(() => _dragProgress = value)
                  : null,
              onChangeEnd: canSeek
                  ? (value) async {
                      await _seekTo(value);
                      if (mounted) setState(() => _dragProgress = null);
                    }
                  : null,
              activeColor: colors.onSurface,
              inactiveColor: colors.onSurface.withValues(alpha: 0.24),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: m.xs),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                _clock(
                  (_dragProgress != null
                          ? _dragProgress! * total.inMilliseconds
                          : _position.inMilliseconds) /
                      1000,
                ),
                style: context.type.labelLarge,
              ),
              Text(
                _clock(total.inMilliseconds / 1000),
                style: context.type.labelLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// BPM/key, cues, espectrograma real, stems, edición y procedencia: todo lo
  /// que ya existía, reubicado debajo del primer scroll.
  Widget _djSection(JuicyMetrics m) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            'Preparación DJ y procedencia',
            style: context.type.titleMedium,
          ),
        ),
        SizedBox(height: m.xs),
        // Decisión de producto: se retiran `_statusChip` y el chip de
        // `_sourceLabel` de esta fila por redundantes: el `LocalStatusChip` de
        // la cabecera (`NowPlayingHero.status`) ya muestra el estado local
        // honesto de la pista, y la procedencia se consulta con detalle en la
        // hoja «Salida y procedencia» (`_openOutputSheet`), donde `_sourceLabel`
        // sigue vivo. Quedan sólo los datos útiles para preparar la sesión DJ.
        JuicyChipRail(
          spacing: m.xs,
          // El scroll exterior ya aplica el margen lateral del tema.
          padding: EdgeInsets.zero,
          semanticsLabel: 'Datos de preparación DJ',
          children: <Widget>[
            JuicyRailItem(child: _infoChip(Icons.speed, _bpm == null ? '— BPM' : '$_bpm BPM')),
            JuicyRailItem(child: _infoChip(Icons.music_note, _key)),
            JuicyRailItem(child: _infoChip(Icons.schedule, _duration)),
          ],
        ),
        SizedBox(height: m.sm),
        _spectrumCard(m),
        SizedBox(height: m.sm),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: EdgeInsets.all(m.sm),
            child: Column(
              children: <Widget>[
                _volumeControl(m),
                SizedBox(height: m.sm),
                _speedControl(m),
              ],
            ),
          ),
        ),
        SizedBox(height: m.sm),
        _metadataActions(m),
        SizedBox(height: m.sm),
        _cueCard(m),
        SizedBox(height: m.xxs),
        Text(
          'Stems aproximados por bandas · espectrograma del archivo real · '
          'edición y cues en esta misma pantalla.',
          style: context.type.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// Espectrograma calculado del archivo de audio real (no una simulación).
  Widget _spectrumCard(JuicyMetrics m) {
    final colors = context.colors;
    final total = _effectiveDuration;
    final canSeek = _audio.hasSource && total > Duration.zero;
    final hasSpectrum = _spectrogram?.hasPixels == true;
    return Card(
      margin: EdgeInsets.zero,
      color: colors.surfaceContainer.withValues(alpha: 0.88),
      child: Padding(
        padding: EdgeInsets.fromLTRB(m.sm, m.xs, m.sm, m.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.graphic_eq,
                    size: m.lg,
                    color: colors.primary,
                  ),
                ),
                SizedBox(width: m.xs),
                Expanded(
                  child: Text('Espectro RGB', style: context.type.titleSmall),
                ),
                Text(
                  hasSpectrum ? 'Audio real' : 'Sin espectro disponible',
                  style: context.type.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            SizedBox(height: m.xs),
            Builder(
              builder: (waveContext) {
                return Semantics(
                  slider: true,
                  label: 'Espectro y posición de reproducción',
                  value: '${(_progress * 100).round()} por ciento',
                  increasedValue: '+5 segundos',
                  decreasedValue: '-5 segundos',
                  onIncrease: canSeek
                      ? () => unawaited(_audio.seek(_shiftedPosition(5000)))
                      : null,
                  onDecrease: canSeek
                      ? () => unawaited(_audio.seek(_shiftedPosition(-5000)))
                      : null,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: canSeek
                        ? (details) {
                            final box =
                                waveContext.findRenderObject() as RenderBox?;
                            if (box == null || box.size.width <= 0) return;
                            unawaited(
                              _seekTo(
                                details.localPosition.dx / box.size.width,
                              ),
                            );
                          }
                        : null,
                    onHorizontalDragUpdate: canSeek
                        ? (details) {
                            final box =
                                waveContext.findRenderObject() as RenderBox?;
                            if (box == null || box.size.width <= 0) return;
                            unawaited(
                              _seekTo(
                                details.localPosition.dx / box.size.width,
                              ),
                            );
                          }
                        : null,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(m.xs),
                      child: SizedBox(
                        height: m.touchTarget * 1.5,
                        width: double.infinity,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: SpectrogramPainter(
                              data: _spectrogram,
                              progress: _progress,
                              backgroundColor: colors.surfaceContainerHighest,
                              foregroundColor: colors.onSurface,
                              cursorColor: colors.primary,
                              textSize: context.type.bodySmall!.fontSize!,
                              textScaler: MediaQuery.textScalerOf(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _metadataActions(JuicyMetrics m) {
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: JuicyChipRail(
        spacing: m.xs,
        // El scroll exterior ya aplica el margen lateral del tema.
        padding: EdgeInsets.zero,
        semanticsLabel: 'Acciones de metadata, edición y stems',
        children: <Widget>[
          JuicyRailItem(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(1),
              child: FilledButton.tonalIcon(
                onPressed: _openDetails,
                icon: const Icon(Icons.info_outline),
                label: const Text('Metadata'),
              ),
            ),
          ),
          JuicyRailItem(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(2),
              child: FilledButton.tonalIcon(
                onPressed: _openEditor,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar pista'),
              ),
            ),
          ),
          JuicyRailItem(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(3),
              child: OutlinedButton.icon(
                onPressed: () => _openSheet(_SheetKind.lyrics),
                icon: const Icon(Icons.lyrics_outlined),
                label: const Text('Letra'),
              ),
            ),
          ),
          JuicyRailItem(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(4),
              child: OutlinedButton.icon(
                onPressed: () => _openSheet(_SheetKind.tags),
                icon: const Icon(Icons.label_outline),
                label: const Text('Etiquetas'),
              ),
            ),
          ),
          JuicyRailItem(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(5),
              child: OutlinedButton.icon(
                onPressed: () => _openSheet(_SheetKind.metrics),
                icon: const Icon(Icons.query_stats),
                label: const Text('Métricas'),
              ),
            ),
          ),
          JuicyRailItem(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(6),
              child: OutlinedButton.icon(
                onPressed: _separateStems,
                icon: const Icon(Icons.grid_view),
                label: const Text('Stems (aprox.)'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cueCard(JuicyMetrics m) {
    final colors = context.colors;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.fromLTRB(m.sm, m.sm, m.sm, m.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('Cues', style: context.type.titleMedium),
                  ),
                ),
                Semantics(
                  button: true,
                  selected: _cueAssignMode,
                  label: 'Fijar cues en la posición actual',
                  value: _cueAssignMode ? 'Activado' : 'Desactivado',
                  child: IconButton(
                    tooltip: _cueAssignMode
                        ? 'Toca un cue para reubicarlo'
                        : 'Fijar cue en la posición actual',
                    onPressed: () =>
                        setState(() => _cueAssignMode = !_cueAssignMode),
                    icon: Icon(
                      _cueAssignMode
                          ? Icons.bookmark_add
                          : Icons.bookmark_add_outlined,
                    ),
                    color: _cueAssignMode
                        ? colors.primary
                        : colors.onSurfaceVariant,
                    style: IconButton.styleFrom(
                      minimumSize: Size(m.touchTarget, m.touchTarget),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: m.xs),
            CuePad(
              labels: _cueLabels,
              onTap: _onCueTap,
              onClear: _onCueClear,
              tapHint: _cueAssignMode
                  ? 'Toca para fijar el cue aquí'
                  : 'Toca para saltar a la posición del cue',
            ),
            SizedBox(height: m.xs),
            Text(
              _cueAssignMode
                  ? 'Toca un cue para guardarlo donde está el cabezal.'
                  : 'Toca un cue para saltar; mantén pulsado para limpiarlo.',
              textAlign: TextAlign.center,
              style: context.type.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _transportControls(JuicyMetrics m) {
    final colors = context.colors;
    final motion = context.motion;
    final repeatLabel = switch (_repeat) {
      AudioRepeatMode.off => 'desactivada',
      AudioRepeatMode.all => 'toda la cola',
      AudioRepeatMode.one => 'una pista',
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Semantics(
          button: true,
          selected: _shuffle,
          enabled: _queue.isNotEmpty,
          label: 'Reproducción aleatoria',
          value: _shuffle ? 'Activada' : 'Desactivada',
          child: IconButton(
            tooltip: 'Aleatorio: ${_shuffle ? 'activado' : 'desactivado'}',
            onPressed: _queue.isEmpty ? null : _audio.toggleShuffle,
            icon: const Icon(Icons.shuffle),
            color: _shuffle ? colors.primary : colors.onSurfaceVariant,
            style: IconButton.styleFrom(
              minimumSize: Size(m.touchTarget, m.touchTarget),
            ),
          ),
        ),
        Semantics(
          button: true,
          label: 'Pista anterior',
          hint: 'Vuelve al inicio o a la pista anterior',
          enabled: _queue.isNotEmpty,
          child: IconButton(
            tooltip: 'Anterior',
            onPressed: _queue.isEmpty ? null : _previous,
            icon: const Icon(Icons.skip_previous),
            iconSize: m.xl,
            color: colors.onSurface,
            style: IconButton.styleFrom(
              minimumSize: Size(m.touchTarget, m.touchTarget),
            ),
          ),
        ),
        Semantics(
          button: true,
          label: _playing ? 'Pausar' : 'Reproducir',
          hint: 'Toca para ${_playing ? 'pausar' : 'reproducir'} la pista',
          child: IconButton(
            tooltip: _playing ? 'Pausar' : 'Reproducir',
            onPressed: _togglePlay,
            icon: AnimatedSwitcher(
              duration: context.motionDuration(motion.fast),
              switchInCurve: motion.easeOut,
              switchOutCurve: motion.easeInOut,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(scale: animation, child: child),
              ),
              child: Icon(
                _playing ? Icons.pause : Icons.play_arrow,
                key: ValueKey<bool>(_playing),
                size: m.xl * 1.6,
              ),
            ),
            // Blanco del tema (sin literal): círculo claro con icono oscuro.
            color: colors.surface,
            style: IconButton.styleFrom(
              backgroundColor: colors.onSurface,
              minimumSize: Size(m.touchTarget * 1.8, m.touchTarget * 1.8),
            ),
          ),
        ),
        Semantics(
          button: true,
          label: 'Pista siguiente',
          hint: 'Avanza a la siguiente pista de la cola',
          enabled: _queue.isNotEmpty,
          child: IconButton(
            tooltip: 'Siguiente',
            onPressed: _queue.isEmpty ? null : _next,
            icon: const Icon(Icons.skip_next),
            iconSize: m.xl,
            color: colors.onSurface,
            style: IconButton.styleFrom(
              minimumSize: Size(m.touchTarget, m.touchTarget),
            ),
          ),
        ),
        Semantics(
          button: true,
          selected: _repeat != AudioRepeatMode.off,
          enabled: _queue.isNotEmpty,
          label: 'Repetición',
          value: repeatLabel,
          child: IconButton(
            tooltip: 'Repetición: $repeatLabel',
            onPressed: _queue.isEmpty ? null : _audio.toggleRepeat,
            icon: Icon(
              _repeat == AudioRepeatMode.one ? Icons.repeat_one : Icons.repeat,
            ),
            color: _repeat == AudioRepeatMode.off
                ? colors.onSurfaceVariant
                : colors.primary,
            style: IconButton.styleFrom(
              minimumSize: Size(m.touchTarget, m.touchTarget),
            ),
          ),
        ),
      ],
    );
  }

  Widget _volumeControl(JuicyMetrics m) {
    final colors = context.colors;
    return Row(
      children: [
        ExcludeSemantics(
          child: Icon(
            Icons.volume_down,
            size: m.lg,
            color: colors.onSurfaceVariant,
          ),
        ),
        SizedBox(width: m.xs),
        Expanded(
          child: Semantics(
            label: 'Volumen',
            value: '${(_volume * 100).round()} %',
            child: Slider(
              value: _volume,
              onChanged: _setVolume,
              activeColor: colors.primary,
            ),
          ),
        ),
        ExcludeSemantics(
          child: Icon(
            Icons.volume_up,
            size: m.lg,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _speedControl(JuicyMetrics m) {
    const speeds = <double>[0.75, 1.0, 1.25, 1.5];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Velocidad', style: context.type.labelLarge),
        ),
        SizedBox(height: m.xxs),
        JuicyChipRail(
          spacing: m.xs,
          // La tarjeta ya aplica su propio margen interior.
          padding: EdgeInsets.zero,
          semanticsLabel: 'Velocidad de reproducción',
          children: <Widget>[
            for (final speed in speeds)
              JuicyRailItem(
                child: Semantics(
                  button: true,
                  selected: _speed == speed,
                  label: 'Velocidad $speed veces',
                  child: ChoiceChip(
                    label: Text('${speed}x'),
                    selected: _speed == speed,
                    onSelected: (_) => _setSpeed(speed),
                    backgroundColor: context.colors.surfaceContainerHighest,
                    selectedColor: context.colors.primaryContainer,
                    side: BorderSide(color: context.colors.outlineVariant),
                    labelStyle: context.type.labelLarge?.copyWith(
                      color: context.colors.onSurface,
                    ),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Ajustes de la cola de la captura 6: sólo controles reales de `_audio`,
  /// sin ajustes técnicos de servidor/red ni descargas.
  Future<void> _openQueueSettings() async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final m = sheetContext.metrics;
        final colors = sheetContext.colors;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(m.margin, m.xs, m.margin, m.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Ajustes de $_queueTitle',
                  style: sheetContext.type.titleLarge,
                ),
                SizedBox(height: m.sm),
                StreamBuilder<bool>(
                  stream: _audio.shuffleStream,
                  initialData: _shuffle,
                  builder: (context, snapshot) => SwitchListTile(
                    title: const Text('Reproducción aleatoria'),
                    value: snapshot.data ?? false,
                    onChanged: _queue.isEmpty
                        ? null
                        : (_) => _audio.toggleShuffle(),
                  ),
                ),
                StreamBuilder<AudioRepeatMode>(
                  stream: _audio.repeatStream,
                  initialData: _repeat,
                  builder: (context, snapshot) {
                    final mode = snapshot.data ?? AudioRepeatMode.off;
                    final label = switch (mode) {
                      AudioRepeatMode.off => 'desactivada',
                      AudioRepeatMode.all => 'toda la cola',
                      AudioRepeatMode.one => 'una pista',
                    };
                    return ListTile(
                      title: const Text('Repetición'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(label),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: _queue.isEmpty
                          ? null
                          : () => _audio.toggleRepeat(),
                    );
                  },
                ),
                SizedBox(height: m.sm),
                Text(
                  'Cola local y ordenable · estos ajustes cambian la '
                  'reproducción, no tu biblioteca.',
                  style: sheetContext.type.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _queueCard(JuicyMetrics m) {
    final colors = context.colors;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: m.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.only(left: m.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        _queueTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Ajustes de $_queueTitle',
                    child: IconButton(
                      tooltip: 'Ajustes de la cola',
                      onPressed: () => unawaited(_openQueueSettings()),
                      icon: Icon(
                        Icons.tune,
                        color: colors.onSurfaceVariant,
                        size: m.lg,
                      ),
                      style: IconButton.styleFrom(
                        minimumSize: Size(m.touchTarget, m.touchTarget),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(m.sm, m.xxs, m.sm, m.xs),
              child: Text(
                'Tu cola real · toca para reproducir o arrastra para ordenar',
                style: context.type.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            if (_queue.isEmpty)
              Padding(
                padding: EdgeInsets.all(m.sm),
                child: Text(
                  'Todavía no hay pistas en la cola. Elige una en Buscar o Biblioteca.',
                  style: context.type.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              )
            else
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: _queue.length,
                onReorderItem: _reorderQueue,
                itemBuilder: (context, index) =>
                    _queueItem(_queue[index], index, m),
              ),
          ],
        ),
      ),
    );
  }

  Widget _queueItem(Map<String, dynamic> track, int position, JuicyMetrics m) {
    final colors = context.colors;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final lines = scale > 1.3 ? 2 : 1;
    final active = position == _queueIndex;
    final title = _titleOf(track);
    final id = track['id']?.toString() ?? '';
    final artwork = (track['thumbnail'] ?? track['artwork'] ?? track['cover'])
        ?.toString();
    final artSize = m.touchTarget + m.xs;

    return Container(
      key: ValueKey('queue-$id-$position-$title'),
      margin: EdgeInsets.fromLTRB(m.xs, m.xxs / 2, m.xs, m.xxs / 2),
      decoration: BoxDecoration(
        color: active ? colors.primaryContainer : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(m.cardRadius),
        border: active ? Border.all(color: colors.primary, width: 1.5) : null,
      ),
      child: Semantics(
        button: true,
        selected: active,
        label: '${position + 1}. $title, ${_artistOf(track)}',
        hint: 'Toca para reproducir; usa el tirador para cambiar el orden',
        child: Material(
          type: MaterialType.transparency,
          child: ListTile(
            contentPadding: EdgeInsets.only(left: m.xs),
            leading: SizedBox(
              width: artSize,
              height: artSize,
              child: Stack(
                children: <Widget>[
                  JuicyArtwork(
                    url: artwork,
                    size: artSize,
                    borderRadius: BorderRadius.circular(m.xs),
                  ),
                  // Un punto por pista de la cola, en hueco fijo y alineado:
                  // el subtítulo `artista · duración` conserva todo su ancho.
                  Positioned(right: 0, bottom: 0, child: _statusSlot(id)),
                ],
              ),
            ),
            title: Text(
              title,
              maxLines: lines,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodyLarge?.copyWith(
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${_artistOf(track)} · '
              '${_clock(_durationOf(track).inMilliseconds / 1000)}',
              maxLines: lines,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            trailing: ReorderableDragStartListener(
              index: position,
              child: Semantics(
                button: true,
                label: 'Reordenar $title',
                hint: 'Arrastra hacia arriba o abajo para cambiar su posición',
                child: SizedBox(
                  width: m.touchTarget,
                  height: m.touchTarget,
                  child: Icon(Icons.dehaze, color: colors.onSurfaceVariant),
                ),
              ),
            ),
            onTap: () => _jumpTo(position),
            onLongPress: () => unawaited(_openOptions(track)),
          ),
        ),
      ),
    );
  }

  Future<void> _separateStems() async {
    final path = _audio.currentFilePath;
    if (path == null || path.isEmpty) {
      _message('Descarga la canción antes de separar stems.');
      return;
    }
    final separator = const ApproxStemSeparator();
    try {
      final stems = await separator.separate(
        path,
        _id.isEmpty ? 'track' : _id,
        onProgress: (stage, progress) {
          if (!mounted) return;
          _message('$stage · ${(progress * 100).toStringAsFixed(0)}%');
        },
      );
      if (!mounted) return;
      _message(
        '4 stems guardados (aproximación por bandas): '
        '${stems.map((s) => s.name).join(', ')}',
      );
    } catch (_) {
      if (mounted) _message('No se pudo separar esta canción.');
    }
  }

  Future<void> _loadSpectrogram() async {
    final path = _audio.currentFilePath;
    if (path == null || path.isEmpty) return;
    if (path == _spectrogramPath && _spectrogram != null) return;
    final data = await computeSpectrogram(
      path,
      width: widget.settings.spectrogramResolution,
      height: 64,
    );
    if (!mounted) return;
    setState(() {
      _spectrogramPath = path;
      _spectrogram = data;
    });
  }

  Widget _infoChip(IconData icon, String label) {
    final m = context.metrics;
    final colors = context.colors;
    return Chip(
      avatar: ExcludeSemantics(
        child: Icon(icon, size: m.lg, color: colors.primary),
      ),
      label: Text(label),
      backgroundColor: colors.surfaceContainerHighest,
      side: BorderSide(color: colors.outlineVariant),
      labelStyle: context.type.labelLarge?.copyWith(color: colors.onSurface),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _InfoSheet extends StatefulWidget {
  const _InfoSheet({
    required this.kind,
    required this.api,
    required this.id,
    required this.title,
  });

  final _SheetKind kind;
  final JuicyApi api;
  final String id;
  final String title;

  @override
  State<_InfoSheet> createState() => _InfoSheetState();
}

class _InfoSheetState extends State<_InfoSheet> {
  late final Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.kind == _SheetKind.metrics
        ? widget.api.trackMetrics(widget.id)
        : widget.api.trackInfo(widget.id);
  }

  String get _heading => switch (widget.kind) {
    _SheetKind.lyrics => 'Letra',
    _SheetKind.tags => 'Etiquetas',
    _SheetKind.metrics => 'Métricas',
  };

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(m.margin, m.xs, m.margin, m.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$_heading · ${widget.title}', style: context.type.titleLarge),
            SizedBox(height: m.sm),
            FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError || !snapshot.hasData) {
                  return Text('No se pudo cargar: ${snapshot.error}');
                }
                return SingleChildScrollView(child: _data(snapshot.data!));
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _data(Map<String, dynamic> data) {
    final m = context.metrics;
    final colors = context.colors;

    switch (widget.kind) {
      case _SheetKind.lyrics:
        final raw = data['lyrics'];
        final text = raw is List
            ? raw.map((line) => line.toString()).join('\n')
            : raw?.toString() ?? '';
        return text.trim().isEmpty
            ? Text(
                'Sin letra disponible',
                style: context.type.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              )
            : SelectableText(text, style: context.type.bodyMedium);

      case _SheetKind.tags:
        final tags = (data['tags'] as List? ?? const <dynamic>[])
            .map((tag) => tag.toString())
            .where((tag) => tag.isNotEmpty)
            .toList();
        return tags.isEmpty
            ? Text(
                'Sin etiquetas',
                style: context.type.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              )
            : JuicyChipRail(
                spacing: m.xs,
                // La hoja ya aplica el margen lateral del tema.
                padding: EdgeInsets.zero,
                semanticsLabel: 'Etiquetas de ${widget.title}',
                children: <Widget>[
                  for (final tag in tags)
                    JuicyRailItem(child: Chip(label: Text(tag))),
                ],
              );

      case _SheetKind.metrics:
        final current = data['current'];
        if (current is! Map || current.isEmpty) {
          return Text(
            'Sin métricas disponibles',
            style: context.type.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final entry in current.entries)
              Padding(
                padding: EdgeInsets.symmetric(vertical: m.xxs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: m.touchTarget * 3,
                      child: Text(
                        entry.key.toString(),
                        style: context.type.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        entry.value.toString(),
                        style: context.type.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
    }
  }
}
