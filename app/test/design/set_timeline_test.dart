// AC-13: cada par muestra ΔBPM + key + energía + razón + policy_version;
// +7 queda warn con gate D8, nunca «compatible» (D-F1-13).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_widgets.dart';

import 'support.dart';

SetView _set() => SetView(
      id: 's1',
      title: 'Viernes',
      entries: <SetEntryView>[
        SetEntryView(
          trackId: 'a',
          title: 'Pista A',
          order: 0,
          inSec: 0,
          outSec: 200,
          bpm: 120,
          camelotKey: const CamelotKey('8A', 'Am'),
          energy: 6.0,
        ),
        SetEntryView(
          trackId: 'b',
          title: 'Pista B',
          order: 1,
          inSec: 15,
          outSec: 220,
          bpm: 121,
          camelotKey: const CamelotKey('9A', 'Bm'),
          energy: 6.6,
        ),
      ],
    );

TransitionEvalView _transition() => const TransitionEvalView(
      status: SetCompatStatus.ok,
      deltaBpm: 1.0,
      keyFrom: CamelotKey('8A', 'Am'),
      keyTo: CamelotKey('9A', 'Bm'),
      energyFrom: 6.0,
      energyTo: 6.6,
      reasonCodes: <String>[
        'BPM_WITHIN_3_PERCENT',
        'SET_KEY_ADJACENT',
        'SET_ENERGY_UP',
      ],
      explanation: 'BPM cercano y tonalidad vecina',
      policyVersion: 'set-compat-v1',
    );

void main() {
  testWidgets('transición expone ΔBPM, key, energía y razones legibles', (tester) async {
    await tester.pumpWidget(designTestApp(
      SetTimeline(set: _set(), transitions: <TransitionEvalView>[_transition()]),
    ));

    expect(find.textContaining('ΔBPM 1,0'), findsOneWidget);
    expect(find.textContaining('8A · Am → 9A · Bm'), findsOneWidget);
    expect(find.textContaining('Energía 6,0 ↑ 6,6'), findsOneWidget);
    expect(
      find.textContaining('Razones: bpm within 3 percent · set key adjacent'),
      findsOneWidget,
    );
    expect(find.textContaining('Política set-compat-v1'), findsOneWidget);
    expect(find.text('compatible'), findsOneWidget);
    expect(find.byType(IconButton), findsNWidgets(4));
    expect(find.byType(PopupMenuButton<String>), findsNWidgets(2));
  });

  testWidgets('números de entrada/salida usan cifras tabulares', (tester) async {
    await tester.pumpWidget(designTestApp(
      SetTimeline(set: _set(), transitions: <TransitionEvalView>[_transition()]),
    ));
    final text = tester.widget<Text>(find.textContaining('0:00 → 3:20'));
    expect(text.style?.fontFeatures, contains(FontFeature('tnum')));
  });

  testWidgets('+7 con gate D8 nunca se muestra compatible', (tester) async {
    final plus7 = TransitionEvalView(
      status: SetCompatStatus.warn,
      deltaBpm: 0,
      keyFrom: const CamelotKey('8A', 'Am'),
      keyTo: const CamelotKey('3B', 'G#m'),
      energyFrom: 6.4,
      energyTo: 6.9,
      reasonCodes: const <String>['SET_KEY_PLUS7', 'SET_ENERGY_UP'],
      explanation: 'Regla +7 pendiente de decisión humana',
      policyVersion: 'set-compat-v1',
      gates: const <String>['D8'],
    );
    await tester.pumpWidget(designTestApp(
      SetTimeline(set: _set(), transitions: <TransitionEvalView>[plus7]),
    ));

    expect(
      find.text('Revisar auditivamente · pendiente de D8'),
      findsOneWidget,
    );
    expect(find.text('compatible'), findsNothing);
    expect(find.text('advertencia'), findsNothing);
  });
}
