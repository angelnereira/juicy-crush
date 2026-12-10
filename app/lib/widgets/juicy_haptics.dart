// Respuesta táctil centralizada: respeta la preferencia del usuario y nunca
// rompe la UI si la plataforma no la ofrece.
library;

import 'dart:async';

import 'package:flutter/services.dart';

import 'appearance.dart';

abstract final class JuicyHaptics {
  /// Selección ligera: cambio de pestaña, apertura de opciones.
  static void selection() => _run(HapticFeedback.selectionClick);

  /// Toque suave: play/pausa, añadir/quitar de playlist.
  static void light() => _run(HapticFeedback.lightImpact);

  /// Confirmación: acción completada con éxito.
  static void success() => _run(HapticFeedback.mediumImpact);

  static void _run(Future<void> Function() action) {
    if (!JuicyAppearance.instance.hapticsEnabled) return;
    unawaited(action().catchError((_) {}));
  }
}
