// Indicador mínimo y persistente del estado del archivo de audio de una pista.
//
// Un punto de color en TODAS las superficies donde aparece una canción:
// gris = sin descargar, ámbar/terciario = importación autorizada en curso,
// violeta/primario = en el dispositivo. Sin animaciones (reduced motion) y sin
// colores literales: todo sale del ColorScheme del tema.
library;

import 'package:flutter/material.dart';

import '../data/library_index.dart';
import '../theme.dart';

class LocalStatusDot extends StatelessWidget {
  const LocalStatusDot({
    super.key,
    required this.status,
    this.trackId = '',
    this.size,
    this.tooltip = true,
  });

  /// Constructor de conveniencia desde las señales reales de la biblioteca.
  factory LocalStatusDot.fromFacts(
    LocalTrackStatusFacts facts, {
    Key? key,
    String trackId = '',
    double? size,
  }) =>
      LocalStatusDot(
        key: key,
        status: localTrackStatus(facts),
        trackId: trackId,
        size: size,
      );

  final LocalTrackStatus status;
  final String trackId;
  final double? size;
  final bool tooltip;

  static String labelOf(LocalTrackStatus status) => switch (status) {
        LocalTrackStatus.missing => 'Sin descargar',
        LocalTrackStatus.importing => 'Importando…',
        LocalTrackStatus.available => 'En el dispositivo',
      };

  Color _color(ColorScheme scheme) => switch (status) {
        LocalTrackStatus.missing => scheme.outlineVariant,
        LocalTrackStatus.importing => scheme.tertiary,
        LocalTrackStatus.available => scheme.primary,
      };

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final diameter = size ?? m.grid;
    final label = labelOf(status);
    final dot = Semantics(
      label: 'Estado del archivo de audio: $label',
      child: ExcludeSemantics(
        child: Container(
          width: diameter,
          height: diameter,
          decoration: BoxDecoration(
            color: _color(context.colors),
            shape: BoxShape.circle,
            border: status == LocalTrackStatus.importing
                ? Border.all(color: context.colors.onSurfaceVariant, width: 1)
                : null,
          ),
        ),
      ),
    );
    return KeyedSubtree(
      key: ValueKey<String>('local-status-dot-$trackId'),
      child: tooltip ? Tooltip(message: label, child: dot) : dot,
    );
  }
}
