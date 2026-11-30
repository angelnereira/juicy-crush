import 'package:flutter/foundation.dart';

import '../models.dart';

/// Pista seleccionada en el resto de la app. `Ahora suena` escucha este
/// notificador; biblioteca y búsqueda pueden publicar aquí su selección.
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
