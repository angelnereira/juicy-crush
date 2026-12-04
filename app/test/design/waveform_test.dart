// AC-14: 1 onda; onTap = seek posicional; ±5 s por teclado/semántica;
// borrado de cue por teclado y menú equivalente al long-press.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_widgets.dart';

import 'support.dart';

void main() {
  testWidgets('sin análisis muestra barra etiquetada, nunca onda real', (tester) async {
    await tester.pumpWidget(designTestApp(
      WaveformWithMarkers(duration: const Duration(minutes: 3)),
    ));
    expect(find.text('Onda ilustrativa'), findsOneWidget);
    expect(find.text('Onda analizada'), findsNothing);
  });

  testWidgets('picos reales muestran estado analizado', (tester) async {
    await tester.pumpWidget(designTestApp(
      WaveformWithMarkers(
        duration: const Duration(minutes: 3),
        peaks: const WaveformData(
          peaks: <double>[0.1, -0.4, 0.7, -0.2],
          illustrative: false,
        ),
      ),
    ));
    expect(find.text('Onda analizada'), findsOneWidget);
  });

  testWidgets('tap posicional hace seek a la mitad', (tester) async {
    Duration? sought;
    await tester.pumpWidget(designTestApp(
      WaveformWithMarkers(
        duration: const Duration(minutes: 3),
        position: Duration.zero,
        onSeek: (value) => sought = value,
      ),
    ));
    final rect = tester.getRect(find.byKey(const ValueKey('waveform-gesture')));
    await tester.tapAt(Offset(rect.left + rect.width / 2, rect.top + rect.height / 2));
    expect(sought, isNotNull);
    expect(sought!.inSeconds, closeTo(90, 2));
  });

  testWidgets('flechas ±5 s y Supr borra el cue seleccionado', (tester) async {
    final sought = <Duration>[];
    final cleared = <int>[];
    await tester.pumpWidget(designTestApp(
      WaveformWithMarkers(
        duration: const Duration(minutes: 3),
        position: const Duration(seconds: 10),
        cues: const <CueMarker>[
          CueMarker(index: 1, position: Duration(seconds: 15), name: 'Intro'),
        ],
        onSeek: sought.add,
        onCueClear: cleared.add,
      ),
    ));

    final rect = tester.getRect(find.byKey(const ValueKey('waveform-gesture')));
    await tester.tapAt(Offset(rect.left + rect.width / 2, rect.top + rect.height / 2));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(sought.last.inSeconds, 15);

    await tester.tap(
      find.ancestor(
        of: find.text('A'),
        matching: find.byType(GestureDetector),
      ).first,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    expect(cleared, <int>[0]);
  });

  testWidgets('cue lleva letra, etiqueta semántica y menú de borrado', (tester) async {
    await tester.pumpWidget(designTestApp(
      WaveformWithMarkers(
        duration: const Duration(minutes: 3),
        cues: const <CueMarker>[
          CueMarker(index: 1, position: Duration(seconds: 15), name: 'Intro'),
        ],
      ),
    ));
    expect(find.text('A'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && (w.properties.label ?? '').contains('A · Intro ·'),
      ),
      findsWidgets,
    );
    expect(find.byTooltip('Quitar cue'), findsOneWidget);
  });

  testWidgets('analizando muestra progreso determinado con acento', (tester) async {
    await tester.pumpWidget(designTestApp(
      WaveformWithMarkers(
        duration: const Duration(minutes: 3),
        peaks: const WaveformData(illustrative: false, progress: 0.5, analyzing: true),
      ),
    ));
    expect(find.text('Analizando onda · 50 %'), findsOneWidget);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(progress.color, GeneratedTokens.accentOrange);
  });
}
