// AC-11: 100 % de chips Camelot con código · nombre; cero color-only.
// AC-10: números tabulares; AC-07: sin colores literales.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_widgets.dart';

import 'support.dart';

void main() {
  testWidgets('Camelot muestra código y nombre, punto decorativo', (tester) async {
    await tester.pumpWidget(designTestApp(
      MetricChip(
        kind: MetricKind.key,
        value: MetricValue.key(const CamelotKey('8A', 'Am')),
      ),
    ));

    expect(find.text('8A · Am'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && (w.properties.label ?? '').contains('8A · Am'),
      ),
      findsWidgets,
    );
  });

  testWidgets('sin nombre musical deja etiqueta textual explícita', (tester) async {
    await tester.pumpWidget(designTestApp(
      MetricChip(
        kind: MetricKind.key,
        value: MetricValue.key(const CamelotKey('1A', null)),
      ),
    ));
    expect(find.text('1A · tonalidad sin nombre'), findsOneWidget);
  });

  testWidgets('confidence <0,8 añade ≈ y usa acento de confianza', (tester) async {
    await tester.pumpWidget(designTestApp(
      MetricChip(
        kind: MetricKind.bpm,
        value: MetricValue.bpm(124),
        provenance: const Provenance(
          ProvenanceKind.analizado,
          confidence: 0.72,
        ),
      ),
    ));

    expect(find.text('≈ 124 BPM'), findsOneWidget);
    final text = tester.widget<Text>(find.text('≈ 124 BPM'));
    expect(text.style?.color, GeneratedTokens.accentOrange);
    expect(text.style?.fontFeatures, contains(FontFeature('tnum')));
    expect(
      find.text('Analizado · 0,72'),
      findsNothing,
      reason: 'la procedencia se abre en el editor, no se repite en la fila',
    );
  });

  testWidgets('manual no lleva ≈; sin dato dice Por completar', (tester) async {
    await tester.pumpWidget(designTestApp(
      Column(
        children: <Widget>[
          MetricChip(
            kind: MetricKind.bpm,
            value: MetricValue.bpm(124),
            provenance: Provenance(
              ProvenanceKind.manual,
              date: DateTime(2026, 12, 1),
            ),
          ),
          MetricChip(
            kind: MetricKind.energy,
            value: MetricValue.missing(MetricKind.energy),
          ),
        ],
      ),
    ));
    expect(find.text('124 BPM'), findsOneWidget);
    expect(find.text('Por completar'), findsOneWidget);
  });
}
