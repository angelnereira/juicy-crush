// AC-12: 1 editor, 6 secciones, procedencia en 100 % de campos; 1 primaria.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_widgets.dart';

import 'support.dart';

List<FieldAssertion> _fields() => <FieldAssertion>[
      FieldAssertion(
        section: EditorSection.identity,
        label: 'Título',
        value: 'Pista de prueba',
        provenance: Provenance(ProvenanceKind.manual, date: DateTime(2026, 12, 1)),
      ),
      FieldAssertion(
        section: EditorSection.dj,
        label: 'BPM',
        value: '124 BPM',
        provenance: const Provenance(ProvenanceKind.analizado, confidence: 0.72),
      ),
      FieldAssertion(
        section: EditorSection.tags,
        label: 'Etiqueta',
        value: 'Energía',
        provenance: Provenance(ProvenanceKind.archivo, date: DateTime(2026, 11, 29)),
      ),
    ];

void main() {
  testWidgets('6 secciones, una sola abierta, procedencia visible', (tester) async {
    await tester.pumpWidget(designTestApp(
      SizedBox(
        height: 800,
        child: CollapsibleTrackEditor(
          id: 't1',
          fields: _fields(),
          cues: const <CueMarker>[],
          wave: const WaveformData(),
        ),
      ),
    ));

    for (final section in EditorSection.values) {
      expect(
        find.byKey(ValueKey('editor-section-${section.name}')),
        findsOneWidget,
      );
    }
    bool isOpen(Widget w) =>
        w is Semantics &&
        (w.properties.expanded ?? false) &&
        (w.properties.label ?? '').contains('Sección');
    expect(find.byWidgetPredicate(isOpen), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => isOpen(w) &&
            ((w as Semantics).properties.label ?? '').contains('Identidad'),
      ),
      findsOneWidget,
    );
    expect(find.text('Manual · 01 dic'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('editor-section-dj')));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate(isOpen), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => isOpen(w) && ((w as Semantics).properties.label ?? '').contains('DJ'),
      ),
      findsOneWidget,
    );
    expect(find.text('124 BPM'), findsOneWidget);
    expect(find.text('≈ 124 BPM'), findsNothing);
    expect(find.textContaining('Analizado · 0,72'), findsOneWidget);
    expect(find.text('corregir'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
  });

  testWidgets('estados saved y error conservan las 6 secciones', (tester) async {
    await tester.pumpWidget(designTestApp(
      SizedBox(
        height: 800,
        child: CollapsibleTrackEditor(
          id: 't1',
          fields: _fields(),
          cues: const <CueMarker>[],
          wave: const WaveformData(),
          state: EditorState.saved,
          savedAt: DateTime(2026, 12, 1),
        ),
      ),
    ));
    expect(find.text('Guardado en este dispositivo · 01 dic'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsNWidgets(6));

    await tester.pumpWidget(designTestApp(
      SizedBox(
        height: 800,
        child: CollapsibleTrackEditor(
          id: 't1',
          fields: _fields(),
          cues: const <CueMarker>[],
          wave: const WaveformData(),
          state: EditorState.error,
          errorMessage: 'No se pudo guardar',
        ),
      ),
    ));
    expect(find.text('No se pudo guardar'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsNWidgets(6));
  });

  testWidgets('deshacer se ofrece como secundaria', (tester) async {
    await tester.pumpWidget(designTestApp(
      SizedBox(
        height: 800,
        child: CollapsibleTrackEditor(
          id: 't1',
          fields: _fields(),
          cues: const <CueMarker>[],
          wave: const WaveformData(),
          undo: UndoStack(canUndo: true, onUndo: () {}),
        ),
      ),
    ));
    expect(find.byKey(const ValueKey('editor-undo')), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
  });
}
