// Indicador mínimo y persistente del estado del archivo de audio.
// Pruebas de widget + guarda de literales: un punto por pista, tres estados,
// colores derivados del ColorScheme y semántica accesible.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/library_index.dart';
import 'package:juicy_crush_app/theme.dart';
import 'package:juicy_crush_app/widgets/local_status_dot.dart';

Widget _host(Widget child, {ThemeData? theme}) => MaterialApp(
      theme: theme ?? AppTheme.dark,
      home: Scaffold(body: Center(child: child)),
    );

Finder _dotContainer(WidgetTester tester) => find.descendant(
      of: find.byType(LocalStatusDot),
      matching: find.byType(Container),
    );

Color _dotColor(WidgetTester tester) =>
    (tester.widget<Container>(_dotContainer(tester)).decoration! as BoxDecoration)
        .color!;

ColorScheme _scheme(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(LocalStatusDot))).colorScheme;

void main() {
  const labels = <LocalTrackStatus, String>{
    LocalTrackStatus.missing: 'Sin descargar',
    LocalTrackStatus.importing: 'Importando…',
    LocalTrackStatus.available: 'En el dispositivo',
  };

  testWidgets('los tres estados pintan colores distintos del ColorScheme',
      (tester) async {
    for (final theme in <ThemeData>[AppTheme.dark, AppTheme.light]) {
      final painted = <Color>{};
      for (final status in LocalTrackStatus.values) {
        await tester.pumpWidget(_host(
          LocalStatusDot(status: status, tooltip: false),
          theme: theme,
        ));
        final scheme = _scheme(tester);
        final expected = switch (status) {
          LocalTrackStatus.missing => scheme.outlineVariant,
          LocalTrackStatus.importing => scheme.tertiary,
          LocalTrackStatus.available => scheme.primary,
        };
        expect(_dotColor(tester), expected, reason: '$status / ${theme.brightness}');
        painted.add(_dotColor(tester));
      }
      expect(painted, hasLength(3), reason: 'estados indistinguibles en $theme');
    }
  });

  testWidgets('la etiqueta semántica nombra el estado del archivo de audio',
      (tester) async {
    for (final status in LocalTrackStatus.values) {
      await tester.pumpWidget(_host(LocalStatusDot(status: status)));
      final label = 'Estado del archivo de audio: ${LocalStatusDot.labelOf(status)}';
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('fromFacts deriva el estado de las señales reales', (tester) async {
    final cases = <(LocalTrackStatusFacts, LocalTrackStatus)>[
      (const LocalTrackStatusFacts(trackId: 't'), LocalTrackStatus.missing),
      (
        const LocalTrackStatusFacts(trackId: 't', localSourceRef: true),
        LocalTrackStatus.available
      ),
      (
        const LocalTrackStatusFacts(trackId: 't', downloadedStatus: 'present'),
        LocalTrackStatus.available
      ),
      (
        const LocalTrackStatusFacts(trackId: 't', importInProgress: true),
        LocalTrackStatus.importing
      ),
      (
        const LocalTrackStatusFacts(
          trackId: 't',
          downloadedStatus: 'absent',
          localSourceRef: true,
        ),
        LocalTrackStatus.missing
      ),
      (
        const LocalTrackStatusFacts(
          trackId: 't',
          downloadedStatus: 'present',
          importInProgress: true,
        ),
        LocalTrackStatus.available
      ),
    ];
    for (final entry in cases) {
      final facts = entry.$1;
      final expected = entry.$2;
      await tester.pumpWidget(_host(LocalStatusDot.fromFacts(
        facts,
        trackId: facts.trackId,
      )));
      final dot = tester.widget<LocalStatusDot>(find.byType(LocalStatusDot));
      expect(dot.status, expected, reason: '$facts');
      expect(dot.trackId, facts.trackId);
      expect(
        find.byKey(ValueKey<String>('local-status-dot-${facts.trackId}')),
        findsOneWidget,
      );
      final scheme = _scheme(tester);
      expect(_dotColor(tester), switch (expected) {
            LocalTrackStatus.missing => scheme.outlineVariant,
            LocalTrackStatus.importing => scheme.tertiary,
            LocalTrackStatus.available => scheme.primary,
          });
      expect(
        find.bySemanticsLabel('Estado del archivo de audio: ${labels[expected]}'),
        findsWidgets,
      );
    }
  });

  testWidgets('el tooltip existe por defecto y se puede desactivar',
      (tester) async {
    await tester.pumpWidget(
        _host(const LocalStatusDot(status: LocalTrackStatus.available)));
    final tooltip = find.byType(Tooltip);
    expect(tooltip, findsOneWidget);
    expect(tester.widget<Tooltip>(tooltip).message, 'En el dispositivo');

    await tester.pumpWidget(_host(const LocalStatusDot(
      status: LocalTrackStatus.available,
      tooltip: false,
    )));
    expect(find.byType(Tooltip), findsNothing);
    expect(
      find.bySemanticsLabel('Estado del archivo de audio: En el dispositivo'),
      findsOneWidget,
    );
  });

  test('el componente no usa colores literales', () {
    final source = File('lib/widgets/local_status_dot.dart').readAsStringSync();
    expect(source, isNot(contains('Color(0x')));
    expect(source, contains('ColorScheme'));
  });

  testWidgets('el diámetro por defecto es la unidad de rejilla', (tester) async {
    await tester.pumpWidget(
        _host(const LocalStatusDot(status: LocalTrackStatus.missing)));
    final metrics =
        Theme.of(tester.element(find.byType(LocalStatusDot))).extension<JuicyMetrics>()!;
    expect(tester.getSize(_dotContainer(tester)), Size(metrics.grid, metrics.grid));
    expect(metrics.grid, 8);

    await tester.pumpWidget(_host(const LocalStatusDot(
      status: LocalTrackStatus.missing,
      size: 16,
    )));
    expect(tester.getSize(_dotContainer(tester)), const Size(16, 16));
  });
}
