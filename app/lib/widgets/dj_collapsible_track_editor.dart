// Editor único: 6 secciones colapsables con una sola abierta a la vez.
// Estados: collapsed/expanded | clean/dirty | saving (local primero) |
// saved («Guardado en este dispositivo · 01 dic») | conflict (gana manual) |
// error (inline, sin cerrar la hoja) | undo disponible.
// Procedencia por campo siempre visible; confidence <0,8 ⇒ «≈» y «corregir».
// Un solo FilledButton «Guardar»; BpmDial se inyecta una vez vía `bpmDial`.
import 'package:flutter/material.dart';

import '../design/design.dart';
import 'dj_inline_banner.dart';
import 'waveform_with_markers.dart';

class CollapsibleTrackEditor extends StatefulWidget {
  const CollapsibleTrackEditor({
    super.key,
    required this.id,
    required this.fields,
    required this.cues,
    required this.wave,
    this.duration = Duration.zero,
    this.initial = EditorSection.identity,
    this.undo,
    this.state = EditorState.clean,
    this.savedAt,
    this.errorMessage,
    this.bpmDial,
    this.onSave,
    this.onCancel,
    this.onFieldChanged,
    this.onCueTap,
    this.onCueClear,
    this.onSeek,
  });

  final String id;
  final List<FieldAssertion> fields;
  final List<CueMarker> cues;
  final WaveformData wave;
  final Duration duration;
  final EditorSection initial;
  final UndoStack? undo;
  final EditorState state;
  final DateTime? savedAt;
  final String? errorMessage;

  /// El llamador inyecta aquí su `BpmDial` exactamente una vez.
  final Widget? bpmDial;

  final VoidCallback? onSave;
  final VoidCallback? onCancel;
  final ValueChanged<FieldAssertion>? onFieldChanged;
  final ValueChanged<int>? onCueTap;
  final ValueChanged<int>? onCueClear;
  final ValueChanged<Duration>? onSeek;

  @override
  State<CollapsibleTrackEditor> createState() =>
      _CollapsibleTrackEditorState();
}

class _CollapsibleTrackEditorState extends State<CollapsibleTrackEditor> {
  late int _openIndex = EditorSection.values.indexOf(widget.initial);

  @override
  Widget build(BuildContext context) {
    final t = context.juicy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            'Editar pista',
            style: t.type.headline.copyWith(color: t.colors.onSurface),
          ),
        ),
        _status(t),
        Expanded(
          child: ListView(
            children: <Widget>[
              for (var i = 0; i < EditorSection.values.length; i++)
                Semantics(
                  key: ValueKey(
                    'editor-section-${EditorSection.values[i].name}',
                  ),
                  container: true,
                  expanded: i == _openIndex,
                  label: 'Sección ${EditorSection.values[i].label}',
                  child: ExpansionTile(
                    // La clave cambia con `_openIndex` para que sólo haya una
                    // sección abierta: se reconstruye el estado del tile.
                    key: ValueKey(
                      'editor-tile-${EditorSection.values[i].name}-$_openIndex',
                    ),
                    title: Text(
                      EditorSection.values[i].label,
                      style: t.type.title.copyWith(color: t.colors.onSurface),
                    ),
                    trailing: _sectionStatus(t, EditorSection.values[i]),
                    initiallyExpanded: i == _openIndex,
                    onExpansionChanged: (expanded) => setState(
                      () => _openIndex = expanded ? i : -1,
                    ),
                    children: <Widget>[
                      ..._fieldsFor(t, EditorSection.values[i]),
                      if (EditorSection.values[i] == EditorSection.dj &&
                          widget.bpmDial != null)
                        Padding(
                          padding: EdgeInsets.all(t.metrics.s1),
                          child: widget.bpmDial!,
                        ),
                      if (EditorSection.values[i] == EditorSection.markers)
                        _markers(t),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Row(
          children: <Widget>[
            if (widget.undo != null && widget.undo!.canUndo)
              TextButton(
                key: const ValueKey('editor-undo'),
                onPressed: widget.state == EditorState.saving
                    ? null
                    : widget.undo!.onUndo,
                child: const Text('Deshacer'),
              ),
            TextButton(
              key: const ValueKey('editor-cancel'),
              onPressed: widget.onCancel,
              child: const Text('Cancelar'),
            ),
            const Spacer(),
            FilledButton(
              key: const ValueKey('editor-save'),
              onPressed: widget.state == EditorState.saving ? null : widget.onSave,
              child: const Text('Guardar'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _status(JuicyTokens t) {
    return switch (widget.state) {
      EditorState.clean => const SizedBox.shrink(),
      EditorState.dirty => Padding(
          padding: EdgeInsets.symmetric(vertical: t.metrics.s0),
          child: Text(
            'Cambios sin guardar',
            style: t.type.label.copyWith(color: t.colors.onSurfaceVariant),
          ),
        ),
      EditorState.saving => LinearProgressIndicator(
          color: t.colors.accentProgress,
          backgroundColor: t.colors.surfaceContainerHigh,
        ),
      EditorState.saved => InlineBanner(
          kind: BannerKind.success,
          message: 'Guardado en este dispositivo · '
              '${shortDate(widget.savedAt ?? DateTime.now())}',
        ),
      EditorState.conflict => const InlineBanner(
          kind: BannerKind.warning,
          message: 'Conflicto: se conserva el valor manual. Revisa antes de guardar.',
        ),
      EditorState.error => InlineBanner(
          kind: BannerKind.error,
          message: widget.errorMessage ?? 'No se pudo guardar en este dispositivo.',
        ),
    };
  }

  Widget _sectionStatus(JuicyTokens t, EditorSection section) {
    final fields = _fieldsForData(section);
    if (fields.isEmpty) return const SizedBox.shrink();
    final low = fields.where((f) => f.provenance?.lowConfidence ?? false);
    if (low.isEmpty) return Icon(Icons.check, size: t.metrics.s2);
    return Semantics(
      label: 'Confianza baja en ${low.length} campos',
      child: Container(
        width: t.metrics.s2,
        height: t.metrics.s2,
        decoration: BoxDecoration(
          color: t.colors.accentConfidence,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  List<FieldAssertion> _fieldsForData(EditorSection section) => widget.fields
      .where((field) => field.section == section)
      .toList(growable: false);

  List<Widget> _fieldsFor(JuicyTokens t, EditorSection section) => [
        for (final field in _fieldsForData(section))
          Semantics(
            container: true,
            label: '${field.label}: ${field.value}. ${field.provenanceLabel}',
            child: ListTile(
              key: ValueKey('editor-field-${field.label}'),
              title: Text(
                field.value,
                style: t.type.numeric(t.type.body).copyWith(
                      color: field.provenance?.lowConfidence ?? false
                          ? t.colors.accentConfidence
                          : t.colors.onSurface,
                    ),
              ),
              subtitle: Text(
                '${field.provenance?.lowConfidence ?? false ? '≈ ' : ''}'
                '${field.provenanceLabel}',
                style: t.type.label.copyWith(
                  color: field.provenance?.lowConfidence ?? false
                      ? t.colors.accentConfidence
                      : t.colors.onSurfaceVariant,
                ),
              ),
              trailing: field.provenance?.lowConfidence ?? false
                  ? TextButton(
                      onPressed: () => widget.onFieldChanged?.call(field),
                      child: const Text('corregir'),
                    )
                  : null,
              enabled: field.editable,
            ),
          ),
      ];

  Widget _markers(JuicyTokens t) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          WaveformWithMarkers(
            duration: widget.duration,
            peaks: widget.wave,
            cues: widget.cues,
            onSeek: widget.onSeek,
            onCueTap: widget.onCueTap,
            onCueClear: widget.onCueClear,
          ),
          for (final cue in widget.cues)
            ListTile(
              key: ValueKey('editor-cue-${cue.index}'),
              leading: Text(
                cue.letter,
                style: t.type.numeric(t.type.title).copyWith(
                      color: t.colors.onSurface,
                    ),
              ),
              title: Text(
                cue.label,
                style: t.type.body.copyWith(color: t.colors.onSurface),
              ),
              subtitle: Text(
                cue.provenance?.label ?? 'Manual',
                style: t.type.label.copyWith(
                  color: t.colors.onSurfaceVariant,
                ),
              ),
              trailing: TextButton(
                onPressed: () => widget.onCueClear?.call(cue.index - 1),
                child: const Text('Quitar'),
              ),
            ),
        ],
      );
}
