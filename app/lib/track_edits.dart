/// Funciones puras para construir el payload de edición de una pista.
///
/// Se mantienen fuera de la UI para poder verificar con pruebas unitarias
/// exactamente qué se envía a `PATCH /tracks/{id}` (BPM, key y cue points).
library;

int _slotOf(Map<String, dynamic> cue) {
  final raw = cue['slot'];
  return raw is int ? raw : int.tryParse(raw?.toString() ?? '') ?? 0;
}

/// Normaliza BPM y key antes de persistirlos. `bpm` viaja como doble porque
/// el backend lo deserializa como `Option<f64>`; una key vacía se limpia con
/// `null`.
Map<String, dynamic> buildDetailsPatch({
  required int bpm,
  required String key,
}) {
  final cleanKey = key.trim();
  return <String, dynamic>{
    'bpm': bpm.toDouble(),
    'musical_key': cleanKey.isEmpty ? null : cleanKey,
  };
}

/// Cue points tal como vienen del servidor; tolera pistas sin el campo.
List<Map<String, dynamic>> cuesFromTrack(Map<String, dynamic>? track) {
  final raw = track?['cue_points'];
  if (raw is! List) return const <Map<String, dynamic>>[];
  return raw.whereType<Map<String, dynamic>>().toList();
}

/// Devuelve el cue del [slot] indicado (1..4), o `null`.
Map<String, dynamic>? cueAt(List<Map<String, dynamic>> cues, int slot) {
  for (final cue in cues) {
    if (_slotOf(cue) == slot) return cue;
  }
  return null;
}

/// Fija o reemplaza el cue de [slot] en [positionSecs] y conserva los demás,
/// devolviendo siempre la lista ordenada por slot.
List<Map<String, dynamic>> setCue(
  List<Map<String, dynamic>> cues,
  int slot,
  double positionSecs,
  String label,
) {
  final safeSlot = slot < 1 ? 1 : slot > 4 ? 4 : slot;
  final cleanLabel = label.trim();
  final result = cues.where((cue) => _slotOf(cue) != safeSlot).toList();
  result.add(<String, dynamic>{
    'slot': safeSlot,
    'position_secs': positionSecs < 0 ? 0.0 : positionSecs,
    'label': cleanLabel.isEmpty ? 'Cue ${'ABCD'[safeSlot - 1]}' : cleanLabel,
    'hot_cue': true,
    'color': null,
  });
  result.sort((a, b) => _slotOf(a).compareTo(_slotOf(b)));
  return result;
}

/// Quita el cue de [slot]. Si no queda ninguno, el caller envía `null` para
/// limpiar el campo en el backend.
List<Map<String, dynamic>> clearCue(
  List<Map<String, dynamic>> cues,
  int slot,
) =>
    cues.where((cue) => _slotOf(cue) != slot).toList();
