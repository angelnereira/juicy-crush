import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/track_edits.dart';
import 'package:juicy_crush_app/widgets/bpm_dial.dart';
import 'package:juicy_crush_app/widgets/track_details_sheet.dart';
import 'package:juicy_crush_app/widgets/waveform_strip.dart';

void main() {
  group('payload enviado a PATCH /tracks/{id}', () {
    test('BPM viaja como double y una key vacía se limpia', () {
      final patch = buildDetailsPatch(bpm: 128, key: '   ');

      expect(patch['bpm'], isA<double>());
      expect(patch['bpm'], 128.0);
      expect(patch['musical_key'], isNull);
    });

    test('la key se recorta antes de persistirse', () {
      final patch = buildDetailsPatch(bpm: 120, key: '  Am  ');

      expect(patch['musical_key'], 'Am');
    });

    test('setCue conserva los otros slots y ordena por slot', () {
      final cues = <Map<String, dynamic>>[
        {'slot': 3, 'position_secs': 90.0, 'label': 'Cue C'},
      ];

      final result = setCue(cues, 1, 12.5, 'Cue A');

      expect(result.map((cue) => cue['slot']).toList(), [1, 3]);
      expect(result.first['position_secs'], 12.5);
      expect(result.first['hot_cue'], isTrue);
      expect(cues, hasLength(1), reason: 'no mutar la lista de entrada');
    });

    test('setCue reemplaza el slot existente sin duplicarlo', () {
      final cues = <Map<String, dynamic>>[
        {'slot': 2, 'position_secs': 10.0, 'label': 'Cue B'},
        {'slot': 4, 'position_secs': 40.0, 'label': 'Cue D'},
      ];

      final result = setCue(cues, 2, 25.0, 'Cue B');

      expect(result.where((cue) => cue['slot'] == 2), hasLength(1));
      expect(cueAt(result, 2)?['position_secs'], 25.0);
    });

    test('clearCue quita sólo el slot pedido', () {
      final cues = <Map<String, dynamic>>[
        {'slot': 1, 'position_secs': 1.0, 'label': 'A'},
        {'slot': 3, 'position_secs': 3.0, 'label': 'C'},
      ];

      final result = clearCue(cues, 1);

      expect(result, hasLength(1));
      expect(result.single['slot'], 3);
    });

    test('cuesFromTrack tolera pistas sin cue_points', () {
      expect(cuesFromTrack(null), isEmpty);
      expect(cuesFromTrack({'id': 'x'}), isEmpty);
      expect(cuesFromTrack({'cue_points': 'no-es-lista'}), isEmpty);
    });
  });

  testWidgets('el dial de BPM vive en la hoja Editar detalles',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const Scaffold(
          body: TrackDetailsSheet(
            title: 'Boi Listen',
            initialBpm: 120,
            initialKey: 'Am',
          ),
        ),
      ),
    );

    expect(find.byType(BpmDial), findsOneWidget);
    expect(find.text('Key musical'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
  });

  testWidgets('la forma de onda expone el progreso al accesorio',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const Scaffold(
          body: WaveformStrip(
            position: Duration(seconds: 30),
            duration: Duration(seconds: 60),
            seed: 'CoaeRQCfK2Q',
          ),
        ),
      ),
    );

    expect(find.byType(WaveformStrip), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Progreso de la pista')),
      findsOneWidget,
    );
  });

  testWidgets('la onda mueve el cabezal con acciones del lector',
      (tester) async {
    Duration? seeked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WaveformStrip(
            position: const Duration(seconds: 30),
            duration: const Duration(seconds: 60),
            seed: 'abc',
            onSeek: (value) => seeked = value,
          ),
        ),
      ),
    );

    final node = tester.getSemantics(
      find.bySemanticsLabel(RegExp('Progreso de la pista')),
    );
    // Flutter exige increasedValue/decreasedValue cuando hay acciones
    // increase/decrease: su presencia confirma que el lector puede operar.
    expect(node.label, 'Progreso de la pista');
    expect(node.value, '0:30 de 1:00');
    expect(node.increasedValue, '0:35');
    expect(node.decreasedValue, '0:25');
    expect(seeked, isNull, reason: 'las acciones no se ejecutan solas');
  });
}
