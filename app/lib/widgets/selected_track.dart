import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models.dart';

/// Pista seleccionada en el resto de la app. `Ahora suena` escucha este
/// notificador; biblioteca y búsqueda pueden publicar aquí su selección.
///
/// Importante: [selectedTrack] **sólo anuncia una selección**, no reproduce.
/// Para el contrato de «un solo toque» existe [requestPlayback] (ver abajo).
final ValueNotifier<Map<String, dynamic>?> selectedTrack =
    ValueNotifier<Map<String, dynamic>?>(null);

void selectTrack(Map<String, dynamic> track) => selectedTrack.value = track;

void selectTrackModel(Track track) => selectedTrack.value = <String, dynamic>{
      'id': track.id,
      'title': track.title,
      'channel': track.channel,
      'duration_secs': track.durationSecs,
    };

void clearSelectedTrack() => selectedTrack.value = null;

// ---------------------------------------------------------------------------
// Contrato de un solo toque (reproducción inmediata)
// ---------------------------------------------------------------------------

/// Petición explícita e inmutable de reproducción inmediata.
///
/// [sequence] distingue dos toques sobre la misma pista: un `ValueNotifier`
/// coalescería valores iguales y perdería el segundo toque. [at] permite a la
/// UI descartar peticiones antiguas sincronizadas antes de montarse.
class PlaybackRequest {
  const PlaybackRequest(this.track, this.sequence, this.at);

  /// Fila completa de la pista, igual a la publicada en [selectedTrack].
  final Map<String, dynamic> track;

  /// Contador monótono de peticiones en este proceso.
  final int sequence;

  final DateTime at;

  String? get trackId => track['id']?.toString();
}

final StreamController<PlaybackRequest> _playbackRequests =
    StreamController<PlaybackRequest>.broadcast(sync: true);

/// Flujo de peticiones de reproducción inmediata. Cada toque produce un
/// evento, incluso si repite la pista. Es `broadcast`: puede haber más de un
/// suscriptor (pantalla, mini player, sesión nativa).
Stream<PlaybackRequest> get playbackRequests => _playbackRequests.stream;

/// Última petición, útil para una UI que se monte después del toque.
/// `null` cuando todavía no hubo peticiones o tras [clearPlaybackRequest].
final ValueNotifier<PlaybackRequest?> playbackRequest =
    ValueNotifier<PlaybackRequest?>(null);

int _sequence = 0;

/// Pide «suena ya» para [track] en un solo toque.
///
/// Publica la selección y emite la petición **sin await**: la intención queda
/// registrada en el mismo frame. Este archivo no posee el reproductor ni lo
/// cables a la UI: el propietario de `LocalAudio` debe escuchar
/// [playbackRequests] y llamar a `playTrack`/`playIndex` con [PlaybackRequest.track]
/// (la otra escuadra lo hará en la pantalla). No hay red ni plataforma aquí,
/// así que la API es testeable con `flutter test` sin plugins.
///
/// Devuelve la petición emitida para poder correlacionar tests y diagnóstico.
PlaybackRequest requestPlayback(Map<String, dynamic> track) {
  final request = PlaybackRequest(
    Map<String, dynamic>.unmodifiable(track),
    ++_sequence,
    DateTime.now(),
  );
  selectTrack(request.track);
  playbackRequest.value = request;
  if (!_playbackRequests.isClosed) _playbackRequests.add(request);
  return request;
}

/// Olvida la última petición sin cerrar [playbackRequests]; la selección
/// ([selectedTrack]) no se altera.
void clearPlaybackRequest() => playbackRequest.value = null;
