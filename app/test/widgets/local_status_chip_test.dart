// Chip de estado local: texto accesible por estado, icono y progreso.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/widgets/local_status_chip.dart';

Widget _host(LocalTrackStatus status, {bool compact = false}) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: LocalStatusChip(status: status, compact: compact),
        ),
      ),
    );

void main() {
  const labels = <LocalTrackStatus, String>{
    LocalTrackStatus.missing: 'Sin descargar',
    LocalTrackStatus.importing: 'Importando…',
    LocalTrackStatus.available: 'En el dispositivo',
  };

  for (final entry in labels.entries) {
    testWidgets('muestra «${entry.value}» con etiqueta accesible', (tester) async {
      await tester.pumpWidget(_host(entry.key));
      expect(find.text(entry.value), findsOneWidget);
      expect(find.bySemanticsLabel('Estado local: ${entry.value}'), findsOneWidget);
    });
  }

  testWidgets('importando pinta indicador de progreso e icono en los demás',
      (tester) async {
    await tester.pumpWidget(_host(LocalTrackStatus.importing));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    for (final status in <LocalTrackStatus>[
      LocalTrackStatus.missing,
      LocalTrackStatus.available,
    ]) {
      await tester.pumpWidget(_host(status));
      expect(find.byType(Icon), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    }
  });

  testWidgets('compacto conserva texto y semántica para filas y reproductor',
      (tester) async {
    await tester.pumpWidget(_host(LocalTrackStatus.available, compact: true));
    expect(find.text('En el dispositivo'), findsOneWidget);
    expect(find.bySemanticsLabel('Estado local: En el dispositivo'), findsOneWidget);
    await tester.pumpWidget(_host(LocalTrackStatus.available));
    expect(find.text('En el dispositivo'), findsOneWidget);
  });
}
