// Estado de persistencia local por pista: sin descargar / importando / en el
// dispositivo. «Importando…» es una importación autorizada en curso: ADR-00Y
// retiró la descarga de audio desde YouTube. Sin colores, radios ni fontSize
// literales: todo sale de `context.colors`, `context.type` y `context.metrics`.
import 'package:flutter/material.dart';

import '../data/library_index.dart';
import '../theme.dart';

// El contrato público del chip incluye el estado que pinta: las pantallas y
// las filas de lista importan sólo este archivo.
export '../data/library_index.dart'
    show
        LocalTrackStatus,
        LocalTrackStatusFacts,
        LocalTrackStatusEvent,
        localTrackStatus;

/// Chip pasivo, apto para filas de lista y para el reproductor.
/// Un único nodo semántico con el estado completo.
class LocalStatusChip extends StatelessWidget {
  const LocalStatusChip({
    super.key,
    this.trackId = '',
    required this.status,
    this.compact = false,
  });

  /// Identificador de la pista a la que pertenece este estado (verificable).
  final String trackId;

  final LocalTrackStatus status;

  /// Reduce el padding en filas densas; mantiene icono y texto.
  final bool compact;

  static String labelOf(LocalTrackStatus status) => switch (status) {
        LocalTrackStatus.missing => 'Sin descargar',
        LocalTrackStatus.importing => 'Importando…',
        LocalTrackStatus.available => 'En el dispositivo',
      };

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    final label = labelOf(status);
    final color = switch (status) {
      LocalTrackStatus.missing => scheme.onSurfaceVariant,
      LocalTrackStatus.importing => scheme.primary,
      LocalTrackStatus.available => scheme.primary,
    };

    return KeyedSubtree(
      key: ValueKey<String>('local-status-$trackId'),
      child: Semantics(
        container: true,
        liveRegion: status == LocalTrackStatus.importing,
        label: 'Estado local: $label',
        child: ExcludeSemantics(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? m.xs : m.sm,
              vertical: compact ? m.grid / 2 : m.xs,
            ),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(m.buttonRadius),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _leading(scheme, m),
                SizedBox(width: m.grid / 2),
                Text(
                  label,
                  style: context.type.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _leading(ColorScheme scheme, JuicyMetrics m) {
    final size = m.sm;
    return switch (status) {
      LocalTrackStatus.missing => Icon(
          Icons.cloud_off,
          size: size,
          color: scheme.onSurfaceVariant,
        ),
      LocalTrackStatus.importing => SizedBox.square(
          dimension: size,
          child: CircularProgressIndicator(
            strokeWidth: m.grid / 4,
            color: scheme.primary,
          ),
        ),
      LocalTrackStatus.available => Icon(
          Icons.check_circle,
          size: size,
          color: scheme.primary,
        ),
    };
  }
}
