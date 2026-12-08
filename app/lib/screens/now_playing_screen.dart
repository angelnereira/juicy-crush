import '../analysis/stem_separator.dart';

import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../app_state.dart';
import '../audio_handler.dart';
import '../local_audio.dart';
import '../theme.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/spectrogram_painter.dart';
import '../track_edits.dart';
import '../widgets/cue_pad.dart';
import '../widgets/mini_player.dart';
import '../widgets/selected_track.dart';
import '../widgets/track_details_sheet.dart';
import '../widgets/track_editor_sheet.dart';

enum _SheetKind { lyrics, tags, metrics }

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
  const NowPlayingScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  int _bpm = 120;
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
  AudioPlaybackState _status = AudioPlaybackState.idle;

  final Set<int> _clearedCues = <int>{};
  String? _loadedTrackId;
  SpectrogramData? _spectrogram;
  String? _spectrogramPath;
  late final LocalAudio _audio;
  late final _ScreenTransport _transport;

  List<Map<String, dynamic>> _queue = <Map<String, dynamic>>[];
  int _queueIndex = -1;
  AudioRepeatMode _repeat = AudioRepeatMode.off;
  bool _shuffle = false;
  double _speed = 1.0;
  double _volume = 1.0;
  bool _cueAssignMode = false;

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
      setState(() => _status = value);
      if (value == AudioPlaybackState.ready ||
          value == AudioPlaybackState.playing) {
        unawaited(_loadSpectrogram());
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
    _bpm = _initialBpm();
    _seedQueueFromSelection();
    _loadLibraryQueue();
    _publishSession();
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
    miniPlayerToggle.value = null;
    miniPlayerNext.value = null;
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
    try {
      await _audio.next();
    } catch (_) {
      _message('No pudimos avanzar a la siguiente canción');
    }
    _publishSession();
  }

  Future<void> _previous() async {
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
    _publishSession();
  }

  int _initialBpm() {
    final raw = selectedTrack.value?['bpm'];
    final parsed = raw is num
        ? raw.round()
        : int.tryParse(raw?.toString() ?? '');
    return parsed ?? 120;
  }

  Map<String, dynamic>? get _track => selectedTrack.value;

  String get _id => _track?['id']?.toString() ?? '';

  String get _title => _titleOf(_track);

  String get _artist => _artistOf(_track);

  String? get _artworkUrl {
    final value =
        _track?['thumbnail'] ?? _track?['artwork'] ?? _track?['cover'];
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
    final bpm = result['bpm'] is int ? result['bpm'] as int : _bpm;
    final key = result['musical_key']?.toString().trim() ?? '';
    try {
      await widget.settings.api.updateTrack(
        id,
        buildDetailsPatch(bpm: bpm, key: key),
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

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.48, 1],
            colors: [
              colors.primaryContainer.withValues(alpha: 0.72),
              colors.surface,
              colors.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(m.margin, m.xs, m.margin, m.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.graphic_eq,
                        color: colors.primary,
                        size: m.xl,
                      ),
                    ),
                    SizedBox(width: m.xs),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Ahora suena',
                          style: context.type.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Editar pista actual',
                      child: IconButton(
                        tooltip: 'Editar pista',
                        onPressed: _openEditor,
                        icon: const Icon(Icons.more_vert),
                        style: IconButton.styleFrom(
                          minimumSize: Size(m.touchTarget, m.touchTarget),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: m.xs),
                _artworkHero(m, colors),
                SizedBox(height: m.md),
                Text(
                  _title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: m.xxs),
                Text(
                  _artist,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: m.sm),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: m.xs,
                  runSpacing: m.xs,
                  children: [
                    _statusChip(),
                    _infoChip(Icons.speed, '$_bpm BPM'),
                    _infoChip(Icons.music_note, _key),
                    _infoChip(Icons.schedule, _duration),
                  ],
                ),
                SizedBox(height: m.sm),
                _progressAndSpectrum(m),
                SizedBox(height: m.xs),
                _transportControls(m),
                SizedBox(height: m.sm),
                _metadataActions(m),
                SizedBox(height: m.sm),
                _queueCard(m),
                SizedBox(height: m.sm),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: EdgeInsets.all(m.sm),
                    child: Column(
                      children: [
                        _volumeControl(m),
                        SizedBox(height: m.sm),
                        _speedControl(m),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: m.sm),
                _cueCard(m),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _artworkHero(JuicyMetrics m, ColorScheme colors) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.maxWidth < 380 ? constraints.maxWidth : 380.0;
        return Center(
          child: Semantics(
            image: true,
            label: 'Carátula de $_title, $_artist',
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(m.cardRadius + m.xs),
                boxShadow: [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: 0.24),
                    blurRadius: m.xl,
                    offset: Offset(0, m.sm),
                  ),
                ],
              ),
              child: JuicyArtwork(
                url: _artworkUrl,
                size: size,
                borderRadius: BorderRadius.circular(m.cardRadius + m.xs),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _progressAndSpectrum(JuicyMetrics m) {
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
            Semantics(
              slider: true,
              label: 'Progreso de $_title',
              value:
                  '${_clock(_position.inMilliseconds / 1000)} de '
                  '${_clock(total.inMilliseconds / 1000)}',
              enabled: canSeek,
              child: Slider(
                value: _progress,
                onChanged: canSeek
                    ? (value) => unawaited(_seekTo(value))
                    : null,
                activeColor: colors.primary,
                inactiveColor: colors.surfaceContainerHighest,
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: m.xs),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _clock(_position.inMilliseconds / 1000),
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
            SizedBox(height: m.xs),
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
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: m.xs,
        runSpacing: m.xs,
        children: [
          FocusTraversalOrder(
            order: const NumericFocusOrder(1),
            child: FilledButton.tonalIcon(
              onPressed: _openDetails,
              icon: const Icon(Icons.info_outline),
              label: const Text('Metadata'),
            ),
          ),
          FocusTraversalOrder(
            order: const NumericFocusOrder(2),
            child: FilledButton.tonalIcon(
              onPressed: _openEditor,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar pista'),
            ),
          ),
          FocusTraversalOrder(
            order: const NumericFocusOrder(3),
            child: OutlinedButton.icon(
              onPressed: () => _openSheet(_SheetKind.lyrics),
              icon: const Icon(Icons.lyrics_outlined),
              label: const Text('Letra'),
            ),
          ),
          FocusTraversalOrder(
            order: const NumericFocusOrder(4),
            child: OutlinedButton.icon(
              onPressed: () => _openSheet(_SheetKind.tags),
              icon: const Icon(Icons.label_outline),
              label: const Text('Etiquetas'),
            ),
          ),
          FocusTraversalOrder(
            order: const NumericFocusOrder(5),
            child: OutlinedButton.icon(
              onPressed: () => _openSheet(_SheetKind.metrics),
              icon: const Icon(Icons.query_stats),
              label: const Text('Métricas'),
            ),
          ),
          FocusTraversalOrder(
            order: const NumericFocusOrder(6),
            child: OutlinedButton.icon(
              onPressed: _separateStems,
              icon: const Icon(Icons.grid_view),
              label: const Text('Stems (aprox.)'),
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
                size: m.xl * 1.35,
              ),
            ),
            color: colors.onPrimary,
            style: IconButton.styleFrom(
              backgroundColor: colors.primary,
              minimumSize: Size(m.touchTarget * 1.5, m.touchTarget * 1.5),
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
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final speed in speeds)
                Padding(
                  padding: EdgeInsets.only(right: m.xs),
                  child: SizedBox(
                    height: m.touchTarget,
                    child: Semantics(
                      button: true,
                      selected: _speed == speed,
                      label: 'Velocidad $speed veces',
                      child: ChoiceChip(
                        label: Text('${speed}x'),
                        selected: _speed == speed,
                        onSelected: (_) => _setSpeed(speed),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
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
              padding: EdgeInsets.symmetric(horizontal: m.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Top2026',
                        style: context.type.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    '${_queue.length} pistas',
                    style: context.type.labelLarge?.copyWith(
                      color: colors.onSurfaceVariant,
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
        child: ListTile(
          contentPadding: EdgeInsets.only(left: m.xs),
          leading: JuicyArtwork(
            url: artwork,
            size: m.touchTarget + m.xs,
            borderRadius: BorderRadius.circular(m.xs),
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
            '${position + 1} · ${_artistOf(track)}',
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
                child: Icon(Icons.drag_handle, color: colors.onSurfaceVariant),
              ),
            ),
          ),
          onTap: () => _jumpTo(position),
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

  Widget _statusChip() {
    final label = switch (_status) {
      AudioPlaybackState.idle => 'Sin reproducir',
      AudioPlaybackState.selected => 'Seleccionada',
      AudioPlaybackState.resolving => 'Buscando fuente…',
      AudioPlaybackState.preparing => 'Descargando…',
      AudioPlaybackState.ready => 'Lista',
      AudioPlaybackState.playing => 'Sonando',
      AudioPlaybackState.paused => 'En pausa',
      AudioPlaybackState.completed => 'Terminada',
      AudioPlaybackState.degradedLocal => 'Modo local',
      AudioPlaybackState.error => 'Error',
    };
    final color = _status == AudioPlaybackState.error
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Chip(
      avatar: Icon(Icons.circle, size: 8, color: color),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _infoChip(IconData icon, String label) {
    final m = context.metrics;
    return Chip(
      avatar: ExcludeSemantics(child: Icon(icon, size: m.lg)),
      label: Text(label),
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
            : Wrap(
                spacing: m.xs,
                children: tags.map((tag) => Chip(label: Text(tag))).toList(),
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
