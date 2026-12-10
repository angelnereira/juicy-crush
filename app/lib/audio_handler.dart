// ADR-004 exige `ConcatenatingAudioSource` para la cola gapless. just_audio
// 0.10.6 marca el constructor como obsoleto en favor de
// `AudioPlayer.setAudioSources`, que pertenece al reproductor (propiedad de la
// pantalla «Ahora suena», fuera de este archivo). Se mantiene la API exigida
// mientras ese propietario decide la migración.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart'
    show AudioSource, ConcatenatingAudioSource, ProcessingState;
import 'package:path_provider/path_provider.dart';

import 'local_audio.dart';

/// Instantánea del estado real del reproductor que el handler publica en la
/// sesión nativa. Viaja por stream: con la app minimizada no hay widgets
/// montados que llamen a `publishTrack`.
class JuicyTransportSnapshot {
  const JuicyTransportSnapshot({
    required this.playing,
    this.processingState = AudioProcessingState.ready,
    this.position = Duration.zero,
    this.queueIndex,
  });

  final bool playing;
  final AudioProcessingState processingState;
  final Duration position;
  final int? queueIndex;
}

/// Contrato mínimo que el reproductor local (`LocalAudio`, propiedad de la
/// pantalla «Ahora suena») expone al handler de la sesión multimedia.
///
/// El handler **no posee** un `AudioPlayer`: delega en este transporte para no
/// crear un segundo reproductor. Tampoco hace red ni consulta la DB.
abstract class JuicyTransport {
  const JuicyTransport();

  /// Estado real del transporte. El handler se suscribe al acoplarlo para que
  /// `play`/`pause`/`skip` de la notificación sigan respondiendo sin widgets.
  /// `null` en transportes que sólo aceptan comandos.
  Stream<JuicyTransportSnapshot>? get snapshots => null;

  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> skipNext();
  Future<void> skipPrevious();
  Future<void> seek(Duration position);
  Future<void> playQueueIndex(int index);

  /// La valoración se publica en la sesión; la persistencia, si algún día se
  /// decide, es responsabilidad del transporte (nunca del handler).
  Future<void> setRating(Rating rating);
}

/// Configuración canónica de la sesión nativa (F1 §6).
///
/// `androidStopForegroundOnPause: false` es obligatorio: al pausar debe
/// conservarse el servicio en primer plano para que los controles de la
/// notificación sigan respondiendo. El agente 10 debe usar esta fábrica en
/// `main.dart` en lugar de la configuración inline actual.
AudioServiceConfig juicyAudioServiceConfig() => AudioServiceConfig(
      androidNotificationChannelId: 'com.juicycrush.juicy_crush_app.audio',
      androidNotificationChannelName: 'Reproducción',
      androidNotificationChannelDescription:
          'Controles de la pista que está sonando',
      androidNotificationIcon: 'mipmap/ic_launcher',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
      androidResumeOnClick: true,
      preloadArtwork: false,
      artDownscaleWidth: 256,
      artDownscaleHeight: 256,
    );

/// Inicializa la sesión de forma explícita: si la plataforma la rechaza se
/// publica `notification.denied` y el audio en primer plano sigue funcionando.
/// Devuelve `true` cuando la sesión nativa quedó registrada.
///
/// [sessionTransport] es opcional y **persistente**: se acopla antes del
/// registro para que los controles de la notificación funcionen con la app
/// minimizada o con la pantalla «Ahora suena» desmontada. La fábrica canónica
/// [juicyAudioServiceConfig] conserva `androidStopForegroundOnPause: false`.
Future<bool> initJuicyAudioService({
  AudioServiceConfig? config,
  JuicyTransport? sessionTransport,
}) async {
  if (sessionTransport != null) {
    juicyAudioHandler.attachSessionTransport(sessionTransport);
  }
  try {
    await AudioService.init(
      builder: () => juicyAudioHandler,
      config: config ?? juicyAudioServiceConfig(),
    );
    juicyAudioHandler.publishIdle();
    return true;
  } catch (error) {
    juicyAudioHandler.publishFailure(AudioFailure.notificationDenied());
    return false;
  }
}

/// Transporte acoplable en el arranque de la app (no sólo desde «Ahora suena»).
/// Sustituye al `_ScreenTransport` privado de la pantalla.
class LocalAudioTransport extends JuicyTransport {
  const LocalAudioTransport(this.audio);

  final LocalAudio audio;

  /// Estado real del reproductor: `audio.playerState` ya normaliza `playing`
  /// para que sólo sea `true` en `ProcessingState.ready`.
  @override
  Stream<JuicyTransportSnapshot>? get snapshots =>
      audio.playerState.map((state) => JuicyTransportSnapshot(
            playing: state.playing,
            processingState: switch (state.processingState) {
              ProcessingState.idle => AudioProcessingState.idle,
              ProcessingState.loading => AudioProcessingState.loading,
              ProcessingState.buffering => AudioProcessingState.buffering,
              ProcessingState.ready => AudioProcessingState.ready,
              ProcessingState.completed => AudioProcessingState.completed,
            },
            position: audio.currentPosition,
            queueIndex: audio.index >= 0 ? audio.index : null,
          ));

  @override
  Future<void> play() => audio.resume();

  @override
  Future<void> pause() => audio.pausePlayback();

  @override
  Future<void> stop() async {
    await audio.pausePlayback();
    await audio.seek(Duration.zero);
  }

  @override
  Future<void> skipNext() => audio.next();

  @override
  Future<void> skipPrevious() => audio.previous();

  @override
  Future<void> seek(Duration position) => audio.seek(position);

  @override
  Future<void> playQueueIndex(int index) => audio.playIndex(index);

  @override
  Future<void> setRating(Rating rating) async {
    // La valoración ya se publica en la sesión; no hay persistencia aún.
  }
}

Uri? _localArtUri;

/// Último motivo por el que no se pudo materializar el arte local. Se expone
/// para que el diagnóstico no dependa de un catch silencioso.
String? _lastArtworkError;
String? get lastArtworkError => _lastArtworkError;

/// Arte local de la notificación: se extrae **una sola vez** desde el asset
/// incluido en el paquete. No hay fetch remoto de arte (ADR-004 / D7).
///
/// Devuelve `null` si el asset no se puede materializar: en ese caso la
/// notificación usa únicamente el icono de la app y el `MediaItem` viaja sin
/// `artUri` (evita que `audio_service` intente descargar una URI).
Future<Uri?> prepareLocalArtwork() async {
  final existing = _localArtUri;
  if (existing != null) return existing;
  try {
    final directory = await getTemporaryDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}juicy_crush_notification_art.png',
    );
    if (!file.existsSync()) {
      final loaded = await rootBundle.load('assets/images/logo.png');
      final bytes = loaded.buffer.asUint8List(
        loaded.offsetInBytes,
        loaded.lengthInBytes,
      );
      await file.writeAsBytes(bytes, flush: true);
    }
    _localArtUri = Uri.file(file.path);
    return _localArtUri;
  } catch (error) {
    // Recuperación documentada: sin arte local es mejor no publicar `artUri`
    // que dejar que `audio_service` intente descargar una URI de red.
    _lastArtworkError = error.toString();
    return null;
  }
}

/// Construye un [MediaItem] para la sesión nativa usando sólo metadatos ya
/// disponibles en memoria y, como máximo, el arte local extraído arriba.
MediaItem juicyMediaItem({
  required String id,
  required String title,
  String? artist,
  Duration? duration,
  Rating? rating,
  String? artworkUrl,
}) {
  // Carátula real de la pista cuando es una URI http(s); si no, el arte
  // local de la app. Nunca una ruta local inventada.
  final parsed = artworkUrl == null ? null : Uri.tryParse(artworkUrl);
  final art =
      (parsed != null && (parsed.scheme == 'http' || parsed.scheme == 'https'))
          ? parsed
          : _localArtUri;
  return MediaItem(
    id: id,
    title: title,
    artist: artist,
    duration: duration,
    artUri: art,
    rating: rating,
    playable: true,
  );
}

/// `AudioHandler` que envuelve al reproductor local existente.
///
/// Expone a Android/iOS (notificación, auriculares, Bluetooth, lock screen)
/// las acciones `play`, `pause`, `stop`, `skipNext`, `skipPrevious`, `seek`,
/// `setRating` y `updateQueue`. Toda acción se delega al [JuicyTransport]
/// acoplado por la pantalla «Ahora suena».
class JuicyAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  JuicyAudioHandler({this.maxQueueLength = 200});

  /// Tope defensivo: la notificación no debe crecer sin límite.
  final int maxQueueLength;

  final StreamController<AudioFailure> _failures =
      StreamController<AudioFailure>.broadcast();

  /// Fallos publicados por la sesión (notificación denegada, transporte sin
  /// acoplar, cola vacía). Nunca se silencia una acción del sistema.
  Stream<AudioFailure> get failures => _failures.stream;

  /// Transporte acoplado por la pantalla (tiene prioridad mientras esté viva).
  JuicyTransport? _attachedTransport;

  /// Transporte de sesión, persistente aunque se desmonten los widgets.
  JuicyTransport? _sessionTransport;

  /// El handler observa el stream real del transporte efectivo, nunca la UI.
  StreamSubscription<JuicyTransportSnapshot>? _snapshotSub;
  Stream<JuicyTransportSnapshot>? _observedStream;

  JuicyTransport? get _transport => _attachedTransport ?? _sessionTransport;

  /// Fuente concatenada preparada a partir **sólo** de rutas locales ya
  /// resueltas. `null` significa que el reproductor resuelve cada pista bajo
  /// demanda (`LocalAudio` actual); se documenta en el informe de entrega.
  ConcatenatingAudioSource? _queueSource;
  ConcatenatingAudioSource? get queueSource => _queueSource;

  bool get hasTransport => _transport != null;

  /// Acopla el transporte de la pantalla. Sólo puede haber uno y tiene
  /// prioridad sobre el de sesión; reemplazarlo cancela la suscripción previa.
  void attach(JuicyTransport transport) {
    _attachedTransport = transport;
    _observe(_transport);
  }

  /// Acopla el transporte persistente de sesión (background). No sustituye
  /// al de la pantalla: se usa cuando éste se desacopla o nunca se montó.
  void attachSessionTransport(JuicyTransport transport) {
    _sessionTransport = transport;
    _observe(_transport);
  }

  /// Desacopla sin dejar suscripciones huérfanas ni `PlaybackState` engañoso.
  /// Sin argumento se retira el transporte de la pantalla y se conserva el de
  /// sesión (background); con [transport] se retira sólo ese, por identidad.
  void detach([JuicyTransport? transport]) {
    if (transport != null &&
        !identical(transport, _attachedTransport) &&
        !identical(transport, _sessionTransport)) {
      return;
    }
    if (transport == null || identical(transport, _attachedTransport)) {
      _attachedTransport = null;
    }
    if (transport != null && identical(transport, _sessionTransport)) {
      _sessionTransport = null;
    }
    _observe(_transport);
    if (_transport == null) publishIdle();
  }

  /// Retira ambos transportes (apagado explícito de la sesión).
  void detachAll() {
    _attachedTransport = null;
    _sessionTransport = null;
    _observe(null);
    publishIdle();
  }

  void _observe(JuicyTransport? transport) {
    final stream = transport?.snapshots;
    if (identical(stream, _observedStream)) return;
    unawaited(_snapshotSub?.cancel());
    _snapshotSub = null;
    _observedStream = stream;
    if (stream == null) return;
    _snapshotSub = stream.listen(
      _onSnapshot,
      onError: (Object error) {
        publishFailure(AudioFailure(
          AudioErrorCode.audioOpenFailed,
          'No pudimos actualizar la notificación. La música sigue sonando aquí.',
          source: 'session',
        ));
      },
    );
  }

  void _onSnapshot(JuicyTransportSnapshot snapshot) {
    final index = snapshot.queueIndex ?? playbackState.value.queueIndex;
    _syncMediaItem(index);
    _publishPlaybackState(
      playing: snapshot.playing,
      processingState: snapshot.processingState,
      position: snapshot.position,
      queueIndex: index,
    );
  }

  /// Publica un fallo de la sesión sin cambiar el estado del reproductor.
  void publishFailure(AudioFailure failure) {
    if (!_failures.isClosed) _failures.add(failure);
  }

  JuicyTransport? _requireTransport() {
    final transport = _transport;
    if (transport == null) publishFailure(AudioFailure.transportMissing());
    return transport;
  }

  /// Una acción de la notificación nunca propaga excepciones de plataforma.
  Future<bool> _delegate(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (error) {
      publishFailure(AudioFailure(
        AudioErrorCode.audioOpenFailed,
        'No pudimos ejecutar la acción de la notificación. Puedes reintentar.',
        source: 'session',
      ));
      _publishPlaybackState(playing: false);
      return false;
    }
  }

  @override
  Future<void> play() async {
    final transport = _requireTransport();
    if (transport == null) {
      publishIdle();
      return;
    }
    // No se anuncia `playing: true`: lo confirma el stream real del transporte
    // (o `publishTrack` cuando la UI está montada). Mientras tanto, buffering.
    _publishPlaybackState(
      playing: false,
      processingState: AudioProcessingState.buffering,
    );
    if (await _delegate(transport.play) && transport.snapshots == null) {
      _publishPlaybackState(playing: false);
    }
  }

  @override
  Future<void> pause() async {
    final transport = _requireTransport();
    if (transport == null) {
      publishIdle();
      return;
    }
    if (await _delegate(transport.pause)) {
      _publishPlaybackState(playing: false);
    }
  }

  @override
  Future<void> stop() async {
    final transport = _requireTransport();
    if (transport != null) await _delegate(transport.stop);
    publishIdle();
  }

  @override
  Future<void> skipToNext() => _skip(forward: true);

  @override
  Future<void> skipToPrevious() => _skip(forward: false);

  Future<void> _skip({required bool forward}) async {
    final transport = _requireTransport();
    if (transport == null) {
      publishIdle();
      return;
    }
    final items = queue.value;
    final current = playbackState.value.queueIndex;
    int? target;
    if (items.isNotEmpty && current != null) {
      final candidate = current + (forward ? 1 : -1);
      if (candidate >= 0 && candidate < items.length) target = candidate;
    }
    _publishPlaybackState(
      playing: false,
      processingState: AudioProcessingState.buffering,
      queueIndex: target,
    );
    if (target != null) _syncMediaItem(target);
    final delegated =
        await _delegate(forward ? transport.skipNext : transport.skipPrevious);
    if (delegated && transport.snapshots == null) {
      _publishPlaybackState(playing: false, queueIndex: target);
    }
  }

  @override
  Future<void> seek(Duration position) async {
    final transport = _requireTransport();
    if (transport == null) return;
    if (await _delegate(() => transport.seek(position))) {
      _publishPlaybackState(
        playing: playbackState.value.playing,
        position: position,
      );
    }
  }

  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) async {
    final index = queue.value.indexWhere((item) => item.id == mediaId);
    if (index >= 0) await skipToQueueItem(index);
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    final items = queue.value;
    if (index < 0 || index >= items.length) {
      publishFailure(AudioFailure.queueEmpty());
      return;
    }
    final transport = _requireTransport();
    if (transport == null) {
      publishIdle();
      return;
    }
    await _delegate(() => transport.playQueueIndex(index));
    mediaItem.add(items[index]);
    _publishPlaybackState(
      playing: false,
      processingState: transport.snapshots == null
          ? AudioProcessingState.ready
          : AudioProcessingState.buffering,
      position: Duration.zero,
      queueIndex: index,
    );
  }

  @override
  Future<void> setRating(Rating rating, [Map<String, dynamic>? extras]) async {
    ratingStyle.add(rating.getRatingStyle());
    final current = mediaItem.value;
    if (current != null) mediaItem.add(current.copyWith(rating: rating));
    final transport = _transport;
    if (transport != null) await transport.setRating(rating);
  }

  /// «Cerrar» (notificación/overlay): detiene y retira la sesión.
  @override
  Future<void> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'close') {
      await stop();
      mediaItem.add(null);
      queue.add(<MediaItem>[]);
      _queueSource = null;
    }
  }

  @override
  Future<void> onNotificationDeleted() => stop();

  /// Publica la cola ordenada en la sesión y prepara, cuando todas las rutas
  /// ya son locales, una [ConcatenatingAudioSource] (gapless, sin red).
  ///
  /// [localFilePaths] se alinea por índice con [items]; los archivos deben
  /// haber sido resueltos previamente por el propietario del reproductor.
  @override
  Future<void> updateQueue(
    List<MediaItem> items, {
    List<String>? localFilePaths,
    int? initialIndex,
    String queueTitleText = 'juicy-crush',
  }) async {
    final trimmed = items.take(maxQueueLength).toList(growable: false);
    final paths = localFilePaths ?? const <String>[];
    if (paths.isNotEmpty) {
      _queueSource = ConcatenatingAudioSource(
        children: <AudioSource>[
          for (var i = 0; i < trimmed.length && i < paths.length; i++)
            AudioSource.file(paths[i], tag: trimmed[i].id),
        ],
        useLazyPreparation: true,
      );
    } else {
      _queueSource = null;
    }

    queueTitle.add(queueTitleText);
    try {
      await super.updateQueue(trimmed);
    } catch (error) {
      // La cola se intentó publicar siempre. Si la sesión nativa la rechaza,
      // el audio en primer plano sigue y el fallo se hace visible.
      publishFailure(AudioFailure(
        AudioErrorCode.notificationDenied,
        'No pudimos publicar la cola en la notificación. La música sigue sonando aquí.',
        source: 'notification',
      ));
    }

    if (initialIndex != null &&
        initialIndex >= 0 &&
        initialIndex < trimmed.length) {
      mediaItem.add(trimmed[initialIndex]);
      _publishPlaybackState(
        playing: playbackState.value.playing,
        processingState: playbackState.value.processingState,
        position: Duration.zero,
        queueIndex: initialIndex,
      );
    }
  }

  /// Publica la cola desde las filas que ya tiene la interfaz.
  ///
  /// `localFilePaths` se envía **sólo** cuando todas las rutas están resueltas
  /// y existen; en caso contrario la sesión resuelve cada pista bajo demanda.
  /// `updateQueue` se llama siempre, incluso con la cola vacía.
  Future<void> updateQueueFromTracks({
    required List<Map<String, dynamic>> tracks,
    List<String>? resolvedLocalPaths,
    int? initialIndex,
    String queueTitleText = 'juicy-crush',
  }) async {
    final items = <MediaItem>[];
    for (final track in tracks) {
      final id = track['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final seconds = (track['duration_secs'] as num?)?.toInt();
      items.add(juicyMediaItem(
        id: id,
        title: track['title']?.toString() ?? 'Sin título',
        artist: track['channel']?.toString() ?? track['artist']?.toString(),
        duration: seconds == null ? null : Duration(seconds: seconds),
        artworkUrl: track['thumbnail']?.toString() ??
            track['artwork']?.toString() ??
            track['cover']?.toString(),
      ));
    }
    final paths = resolvedLocalPaths;
    final allResolved = paths != null &&
        paths.length == items.length &&
        paths.every((path) => path.isNotEmpty && File(path).existsSync());
    await updateQueue(
      items,
      localFilePaths: allResolved ? paths : null,
      initialIndex: initialIndex,
      queueTitleText: queueTitleText,
    );
  }

  /// Estado `buffering` de «Preparando…» mientras se resuelve la red.
  void publishBuffering({
    required MediaItem item,
    Duration position = Duration.zero,
    int? queueIndex,
  }) {
    publishTrack(
      item: item,
      playing: true,
      position: position,
      processingState: AudioProcessingState.buffering,
      queueIndex: queueIndex,
    );
  }

  /// Publica el estado de reproducción. La posición se envía sólo en cambios
  /// discretos (play/pause/seek/cambio de pista), no en cada tick.
  void publishTrack({
    required MediaItem item,
    required bool playing,
    required Duration position,
    AudioProcessingState processingState = AudioProcessingState.ready,
    int? queueIndex,
  }) {
    mediaItem.add(item);
    _publishPlaybackState(
      playing: playing,
      processingState: processingState,
      position: position,
      queueIndex: queueIndex,
    );
  }

  /// Sesión sin transporte o detenida: `idle`, sin controles activos.
  void publishIdle() => _publishPlaybackState(
        playing: false,
        processingState: AudioProcessingState.idle,
        controlsEnabled: false,
      );

  /// Mantiene `MediaItem` alineado con la cola publicada en la sesión.
  void _syncMediaItem([int? index]) {
    final items = queue.value;
    final i = index ?? playbackState.value.queueIndex;
    if (i == null || i < 0 || i >= items.length) return;
    final item = items[i];
    if (mediaItem.value?.id != item.id) mediaItem.add(item);
  }

  /// Único punto de publicación de `PlaybackState`: controles compactos,
  /// acciones de sistema, posición e índice salen siempre coherentes.
  void _publishPlaybackState({
    required bool playing,
    AudioProcessingState processingState = AudioProcessingState.ready,
    Duration position = Duration.zero,
    int? queueIndex,
    bool controlsEnabled = true,
  }) {
    final controls = controlsEnabled
        ? <MediaControl>[
            MediaControl.stop,
            MediaControl.skipToPrevious,
            playing ? MediaControl.pause : MediaControl.play,
            MediaControl.skipToNext,
          ]
        : const <MediaControl>[];
    playbackState.add(
      PlaybackState(
        processingState: processingState,
        playing: playing,
        controls: controls,
        androidCompactActionIndices:
            controlsEnabled ? const <int>[2, 3, 1] : null,
        systemActions: controlsEnabled
            ? const <MediaAction>{
                MediaAction.seek,
                MediaAction.setRating,
              }
            : const <MediaAction>{},
        updatePosition: position,
        bufferedPosition: position,
        speed: 1.0,
        queueIndex: queueIndex ?? playbackState.value.queueIndex,
      ),
    );
  }
}

/// Handler único de la app. Se crea aquí sin efectos de plataforma;
/// registrarlo es responsabilidad de `main()` mediante `AudioService.init`.
final JuicyAudioHandler juicyAudioHandler = JuicyAudioHandler();
