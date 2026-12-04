// Línea de tiempo de sets: tarjetas de pista + transiciones evaluadas.
// Cada tarjeta: carátula, título, in/out tabulares, flecha de energía y
// <2 acciones (play + ⋮); el arrastre es gesto, no contador de acciones.
// Estados de transición: compatible | advertencia | incompatible |
// sin dato (SET_MISSING_DATA, no bloquea) | policy pendiente (+7, D8).
// +7 NUNCA se muestra como «compatible» (DECISIONS.md D-F1-13).
import 'package:flutter/material.dart';

import '../design/design.dart';

class SetTimeline extends StatelessWidget {
  const SetTimeline({
    super.key,
    required this.set,
    required this.transitions,
    this.onReorder,
    this.onEditEntry,
    this.onEditTransition,
    this.onExport,
    this.onPlayEntry,
  });

  final SetView set;
  final List<TransitionEvalView> transitions;
  final ValueChanged<int>? onReorder;
  final ValueChanged<String>? onEditEntry;
  final ValueChanged<int>? onEditTransition;
  final VoidCallback? onExport;
  final ValueChanged<String>? onPlayEntry;

  @override
  Widget build(BuildContext context) {
    final t = context.juicy;
    return Semantics(
      label: 'Línea de tiempo del set ${set.title}, ${set.entries.length} pistas',
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: set.entries.length,
        separatorBuilder: (BuildContext context, int index) =>
            index < transitions.length
                ? _transition(t, transitions[index], index)
                : SizedBox(height: t.metrics.s1),
        itemBuilder: (BuildContext context, int index) =>
            _entry(t, set.entries[index], index),
      ),
    );
  }

  Widget _entry(JuicyTokens t, SetEntryView entry, int index) => Semantics(
        container: true,
        label: 'Pista ${entry.order + 1}: ${entry.title}. '
            'Entrada ${_clock(entry.inSec)}, salida ${_clock(entry.outSec)}',
        child: Container(
          padding: EdgeInsets.all(t.metrics.s1),
          decoration: BoxDecoration(
            color: t.colors.surfaceContainerLow,
            borderRadius: t.metrics.cardRadius,
          ),
          child: Row(
            children: <Widget>[
              Semantics(
                label: 'Arrastrar para reordenar ${entry.title}',
                child: GestureDetector(
                  onVerticalDragEnd: (_) => onReorder?.call(index),
                  child: SizedBox(
                    width: t.metrics.touchMin,
                    height: t.metrics.touchMin,
                    child: Icon(
                      Icons.drag_indicator,
                      size: t.metrics.icon,
                      color: t.colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              Container(
                width: t.metrics.touchMin,
                height: t.metrics.touchMin,
                decoration: BoxDecoration(
                  color: t.colors.surfaceContainerHigh,
                  borderRadius: t.metrics.chipRadius,
                ),
                child: entry.artworkPath == null
                    ? Icon(
                        Icons.music_note_rounded,
                        size: t.metrics.icon,
                        color: t.colors.onSurfaceVariant,
                      )
                    : ClipRRect(
                        borderRadius: t.metrics.chipRadius,
                        child: Image.asset(
                          entry.artworkPath!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.music_note_rounded,
                            size: t.metrics.icon,
                            color: t.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
              ),
              SizedBox(width: t.metrics.s1),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.title,
                      style: t.type.title.copyWith(color: t.colors.onSurface),
                    ),
                    Text(
                      '${_clock(entry.inSec)} → ${_clock(entry.outSec)}'
                      '${entry.energy == null ? '' : ' · Energía ${_one(entry.energy!)}'}',
                      style: t.type.numeric(t.type.label).copyWith(
                            color: t.colors.onSurfaceVariant,
                          ),
                    ),
                    if (entry.camelotKey != null)
                      Text(
                        entry.camelotKey!.display,
                        style: t.type.label.copyWith(
                          color: t.colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('settimeline-play-$index'),
                tooltip: 'Reproducir ${entry.title}',
                icon: Icon(Icons.play_arrow_rounded, size: t.metrics.icon),
                onPressed: () => onPlayEntry?.call(entry.trackId),
              ),
              PopupMenuButton<String>(
                key: ValueKey('settimeline-more-$index'),
                tooltip: 'Más acciones de ${entry.title}',
                onSelected: (value) {
                  if (value == 'edit') onEditEntry?.call(entry.trackId);
                  if (value == 'export') onExport?.call();
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Text('Editar entrada'),
                  ),
                  const PopupMenuItem<String>(
                    value: 'export',
                    child: Text('Exportar M3U/JSON'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _transition(
    JuicyTokens t,
    TransitionEvalView eval,
    int index,
  ) {
    final color = eval.pendingHumanGate
        ? t.colors.accentAlert
        : switch (eval.status) {
            SetCompatStatus.ok => t.colors.primary,
            SetCompatStatus.warn => t.colors.accentAlert,
            SetCompatStatus.block => t.colors.error,
            SetCompatStatus.unknown => t.colors.onSurfaceVariant,
          };
    final reasons = eval.reasonCodes.isEmpty
        ? 'sin razones registradas'
        : eval.reasonCodes
            .map((code) => code.replaceAll('_', ' ').toLowerCase())
            .join(' · ');
    return Semantics(
      button: true,
      label: 'Transición ${index + 1}: ${eval.headline}. $reasons',
      child: GestureDetector(
        onTap: () => onEditTransition?.call(index),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: t.metrics.s2,
            vertical: t.metrics.s1,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                eval.headline,
                style: t.type.label.copyWith(color: color),
              ),
              Text(
                'ΔBPM ${eval.deltaBpm == null ? 'sin dato' : _one(eval.deltaBpm!)}'
                ' · ${eval.keyFrom?.display ?? 'sin dato'} → '
                '${eval.keyTo?.display ?? 'sin dato'}'
                ' · Energía ${_energyArrow(eval)}',
                style: t.type.numeric(t.type.label).copyWith(
                      color: t.colors.onSurfaceVariant,
                    ),
              ),
              Text(
                'Razones: $reasons · Política ${eval.policyVersion}',
                style: t.type.label.copyWith(color: t.colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _energyArrow(TransitionEvalView eval) {
    if (eval.energyFrom == null || eval.energyTo == null) return 'sin dato';
    final from = _one(eval.energyFrom!);
    final to = _one(eval.energyTo!);
    final arrow = eval.energyTo! > eval.energyFrom!
        ? '↑'
        : eval.energyTo! < eval.energyFrom!
            ? '↓'
            : '→';
    return '$from $arrow $to';
  }

  String _one(double value) =>
      value.toStringAsFixed(1).replaceFirst(RegExp(r'\.'), ',');

  String _clock(int seconds) {
    final minutes = (seconds ~/ 60).toString();
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$rest';
  }
}
