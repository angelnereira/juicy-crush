// Chip de dato denso: BPM / key / energía / duración.
// Estados: valor | sin dato | analizado (confidence<0,8 ⇒ «≈») | manual | desactivado.
// Interacción: pasivo (0 acciones); la procedencia se abre en el editor.
// Semántica: un único nodo con etiqueta «BPM 124, Analizado · 0,72».
// Sin colores, radios ni fontSize literales: todo viene de `context.juicy`.
import 'package:flutter/material.dart';

import '../design/design.dart';

class MetricChip extends StatelessWidget {
  const MetricChip({
    super.key,
    required this.kind,
    required this.value,
    this.provenance,
    this.confidence,
    this.missing = false,
    this.compact = false,
    this.disabled = false,
  });

  final MetricKind kind;
  final MetricValue value;
  final Provenance? provenance;
  final double? confidence;
  final bool missing;
  final bool compact;
  final bool disabled;

  static String kindLabel(MetricKind kind) => switch (kind) {
        MetricKind.bpm => 'BPM',
        MetricKind.key => 'Tonalidad',
        MetricKind.energy => 'Energía',
        MetricKind.duration => 'Duración',
      };

  bool get _lowConfidence =>
      (confidence ?? provenance?.confidence) != null &&
      (confidence ?? provenance!.confidence!) <
          GeneratedTokens.confidenceWarnBelow;

  @override
  Widget build(BuildContext context) {
    final t = context.juicy;
    final isMissing = missing || value.isMissing;
    final text = isMissing
        ? 'Por completar'
        : '${_lowConfidence ? '≈ ' : ''}${value.display}';
    final textStyle = t.type.numeric(
      compact ? t.type.label : t.type.body,
    );
    final color = disabled
        ? t.colors.onSurfaceVariant
        : _lowConfidence && !isMissing
            ? t.colors.accentConfidence
            : t.colors.onSurface;
    final key = value.camelotKey;

    return Semantics(
      container: true,
      enabled: !disabled,
      label: isMissing
          ? '${kindLabel(kind)}: Por completar'
          : '${kindLabel(kind)}: ${value.display}'
              '${_lowConfidence ? ', confianza baja' : ''}'
              '${provenance != null ? ', ${provenance!.label}' : ''}',
      child: Container(
        height: t.metrics.chipH,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? t.metrics.s0 : t.metrics.s1,
          vertical: t.metrics.s0,
        ),
        decoration: BoxDecoration(
          color: t.colors.surfaceContainerHigh,
          borderRadius: t.metrics.chipRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (kind == MetricKind.key && !isMissing && key != null) ...<Widget>[
              Container(
                width: t.metrics.cueDot,
                height: t.metrics.cueDot,
                decoration: BoxDecoration(
                  color: t.colors.camelotTone(key.code),
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: t.metrics.s1),
            ],
            Text(text, style: textStyle.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}
