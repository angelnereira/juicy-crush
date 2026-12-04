// AC-01: 0 filas >2 acciones; semántica de play y ⋮; AC-06 táctiles ≥48.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_widgets.dart';

import 'support.dart';

void main() {
  testWidgets('fila normal tiene exactamente 2 acciones', (tester) async {
    await tester.pumpWidget(designTestApp(TrackRow(track: sampleTrack())));

    expect(find.byType(IconButton), findsNWidgets(2)); // play + ⋮ interno
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byTooltip('Reproducir Pista de prueba'), findsOneWidget);
    expect(find.byTooltip('Más acciones de Pista de prueba'), findsOneWidget);
    expect(find.text('124 BPM'), findsOneWidget);
    expect(find.text('8A · Am'), findsOneWidget);
    expect(find.text('Energía 62/100'), findsOneWidget);
  });

  testWidgets('selección sustituye play por checkbox (2 acciones)', (tester) async {
    bool? selected;
    await tester.pumpWidget(designTestApp(
      TrackRow(
        track: sampleTrack(),
        mode: SelectionMode.selection,
        selected: false,
        onSelectionChanged: (value) => selected = value,
      ),
    ));

    expect(find.byTooltip('Reproducir Pista de prueba'), findsNothing);
    expect(find.byType(IconButton), findsOneWidget); // sólo ⋮
    expect(find.byType(Checkbox), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    expect(selected, isTrue);
  });

  testWidgets('reproducción cambia el tooltip a pausa y dispara onPlay', (tester) async {
    var plays = 0;
    await tester.pumpWidget(designTestApp(
      TrackRow(
        track: sampleTrack(),
        playing: true,
        onPlay: () => plays++,
      ),
    ));
    await tester.tap(find.byTooltip('Pausar Pista de prueba'));
    expect(plays, 1);
  });

  testWidgets('reordenación usa tirador gestual, no controles extra', (tester) async {
    await tester.pumpWidget(designTestApp(
      TrackRow(track: sampleTrack(), mode: SelectionMode.reordering),
    ));
    expect(find.byType(IconButton), findsNWidgets(2)); // play + ⋮ interno
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics &&
            (w.properties.label ?? '').contains('Arrastrar para reordenar'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('metadatos cargando muestra … sin spinner infinito', (tester) async {
    await tester.pumpWidget(designTestApp(
      TrackRow(
        track: const TrackView(id: 't', title: 'Cargando', metadataLoading: true),
      ),
    ));
    expect(find.text('…'), findsNWidgets(4));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
