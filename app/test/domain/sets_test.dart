/// Pruebas del dominio de sets (F2 · wave 1 · agente 8).
///
/// Los 19 casos de compatibilidad reproducen la tabla de
/// `docs/f1/08-contrato-sets.md:219-239` con la rueda canónica D-F1-13
/// (`DECISIONS.md:90-108`). TC-17 usa el adaptador sombra `camelotOfLegacy`
/// porque la etiqueta `8A` del contrato pertenecía a la rueda rotada.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/domain/sets.dart';
import 'package:juicy_crush_app/screens/sets_screen.dart';

CompatibilityEval _emptyEval() =>
    CompatibilityEval.fromJson(const <String, dynamic>{});

TrackFacts _facts(
  String id, {
  double? bpm,
  String? key,
  double? energy,
  String? scale,
  String title = '',
  bool sidecar = false,
}) =>
    TrackFacts(
      trackId: id,
      bpm: bpm,
      key: key,
      scale: scale,
      energy: energy,
      energyFromSidecar: sidecar,
      source: 'analizado',
      title: title.isEmpty ? id : title,
      file: '$id.mp3',
    );

SetEntry _entry(
  int order,
  String id, {
  double inSec = 0,
  double outSec = 200,
  double? energy,
  double? energyOverride,
  double? durationSecs = 200,
  String? file = 'max/pista.mp3',
  String? notes,
  double? bpm = 120,
  String? key = '8A',
}) =>
    SetEntry(
      order: order,
      trackId: id,
      inSec: inSec,
      outSec: outSec,
      energy: energy,
      energyOverride: energyOverride,
      durationSecs: durationSecs,
      file: file,
      notes: notes,
      bpm: bpm,
      key: key,
    );

Set _twoTrackSet({double overlap = 15, String kind = 'crossfade'}) => Set(
      id: 's1',
      title: 'Viernes',
      createdAt: 1000,
      updatedAt: 2000,
      entries: <SetEntry>[
        _entry(1, 't1', outSec: 200, energy: 6.0),
        _entry(2, 't2', inSec: 15, outSec: 220, energy: 6.6),
      ],
      transitions: <Transition>[
        Transition(
          fromOrder: 1,
          toOrder: 2,
          kind: kind,
          overlapSec: overlap,
          eval: _emptyEval(),
        ),
      ],
    );

class _Case {
  const _Case(
    this.id, {
    this.bpmA,
    required this.bpmB,
    this.keyA = '8A',
    this.keyB = '8A',
    this.eA,
    required this.eB,
    required this.status,
    required this.compatible,
    required this.codes,
    this.exact = false,
    this.gatesExact = false,
    this.isLast = false,
    this.legacyB = false,
  });

  final String id;
  final double? bpmA;
  final double bpmB;
  final String? keyA;
  final String? keyB;
  final double? eA;
  final double eB;
  final String status;
  final bool compatible;
  final List<String> codes;
  final bool exact;
  final bool gatesExact;
  final bool isLast;
  final bool legacyB;
}

const List<_Case> _cases = <_Case>[
  _Case('01', bpmA: 120, bpmB: 121, eA: 6.0, eB: 6.6, status: 'ok', compatible: true, exact: true, codes: <String>['BPM_WITHIN_3_PERCENT', 'SET_KEY_SAME', 'SET_ENERGY_UP']),
  _Case('02', bpmA: 124, bpmB: 126, keyB: '9A', eA: 6.4, eB: 6.4, status: 'ok', compatible: true, exact: true, codes: <String>['BPM_WITHIN_3_PERCENT', 'SET_KEY_ADJACENT', 'SET_ENERGY_FLAT']),
  _Case('03', bpmA: 120, bpmB: 118, keyB: '7A', eA: 5.5, eB: 6.1, status: 'ok', compatible: true, exact: true, codes: <String>['BPM_WITHIN_3_PERCENT', 'SET_KEY_ADJACENT', 'SET_ENERGY_UP']),
  _Case('04', bpmA: 122, bpmB: 122, keyB: '8B', eA: 7.3, eB: 7.2, status: 'ok', compatible: true, exact: true, codes: <String>['BPM_WITHIN_3_PERCENT', 'SET_KEY_RELATIVE', 'SET_ENERGY_FLAT']),
  _Case('05', bpmA: 120, bpmB: 120, keyB: '3B', eA: 6.4, eB: 6.9, status: 'warn', compatible: true, gatesExact: true, codes: <String>['SET_KEY_PLUS7', 'SET_ENERGY_UP']),
  _Case('06', bpmA: 120, bpmB: 120, keyB: '2A', eA: 6.0, eB: 6.2, status: 'block', compatible: false, codes: <String>['SET_KEY_REJECT', 'SET_ENERGY_FLAT']),
  _Case('07', bpmA: 100, bpmB: 110, eA: 5.5, eB: 6.0, status: 'block', compatible: false, exact: true, codes: <String>['SET_BPM_REJECT', 'SET_KEY_SAME', 'SET_ENERGY_UP']),
  _Case('08', bpmA: 120, bpmB: 124, eA: 6.0, eB: 6.2, status: 'warn', compatible: true, exact: true, codes: <String>['SET_BPM_WARN', 'SET_KEY_SAME', 'SET_ENERGY_FLAT']),
  _Case('09', bpmA: 120, bpmB: 120, eA: 2.8, eB: 9.1, status: 'block', compatible: false, codes: <String>['SET_ENERGY_REJECT', 'SET_KEY_SAME']),
  _Case('10', bpmA: 120, bpmB: 120, keyA: null, eA: null, eB: 6.4, status: 'unknown', compatible: false, codes: <String>['SET_MISSING_KEY', 'SET_MISSING_ENERGY']),
  _Case('11', bpmA: 120, bpmB: 123.6, eA: 6.0, eB: 6.0, status: 'ok', compatible: true, exact: true, codes: <String>['BPM_WITHIN_3_PERCENT', 'SET_KEY_SAME', 'SET_ENERGY_FLAT']),
  _Case('12', bpmA: 120, bpmB: 123.61, eA: 6.0, eB: 6.0, status: 'warn', compatible: true, exact: true, codes: <String>['SET_BPM_WARN', 'SET_KEY_SAME', 'SET_ENERGY_FLAT']),
  _Case('13', bpmA: 120, bpmB: 127.2, eA: 6.0, eB: 6.0, status: 'warn', compatible: true, exact: true, codes: <String>['SET_BPM_WARN', 'SET_KEY_SAME', 'SET_ENERGY_FLAT']),
  _Case('14', bpmA: 120, bpmB: 127.21, eA: 6.0, eB: 6.0, status: 'block', compatible: false, exact: true, codes: <String>['SET_BPM_REJECT', 'SET_KEY_SAME', 'SET_ENERGY_FLAT']),
  _Case('15', bpmA: 120, bpmB: 120, eA: 7.0, eB: 5.8, status: 'ok', compatible: true, isLast: true, codes: <String>['SET_KEY_SAME', 'SET_ENERGY_DOWN_OK']),
  _Case('16', bpmA: 120, bpmB: 120, eA: 6.0, eB: 7.5, status: 'ok', compatible: true, codes: <String>['SET_KEY_SAME', 'SET_ENERGY_UP']),
  _Case('17', bpmA: 120, bpmB: 120, keyA: 'A minor', keyB: '8A', legacyB: true, eA: 6.4, eB: 6.4, status: 'ok', compatible: true, codes: <String>['SET_KEY_SAME']),
  _Case('18', bpmA: 0, bpmB: 120, eA: 6.0, eB: 6.0, status: 'unknown', compatible: false, codes: <String>['SET_MISSING_BPM', 'SET_KEY_SAME']),
  _Case('19', bpmA: 120, bpmB: 120, keyA: 'no-es-una-nota', eA: 6.0, eB: 6.0, status: 'unknown', compatible: false, codes: <String>['SET_MISSING_KEY', 'SET_ENERGY_FLAT']),
];

void main() {
  group('19 casos de compatibilidad (docs/f1/08 §8)', () {
    for (final testCase in _cases) {
      test('TC-${testCase.id} → ${testCase.status}', () {
        var keyB = testCase.keyB;
        if (testCase.legacyB) {
          keyB = camelotOfLegacy(keyB)!.label;
        }
        final a = _facts('a', bpm: testCase.bpmA, key: testCase.keyA, energy: testCase.eA);
        final b = _facts('b', bpm: testCase.bpmB, key: keyB, energy: testCase.eB);
        final eval = evaluatePair(a, b, isLast: testCase.isLast);

        expect(eval.status, testCase.status, reason: 'TC-${testCase.id}');
        expect(eval.compatible, testCase.compatible, reason: 'TC-${testCase.id}');
        final expected = testCase.codes.toList()..sort();
        if (testCase.exact) {
          expect(eval.reasonCodes, expected, reason: 'TC-${testCase.id}');
        } else {
          expect(eval.reasonCodes, containsAll(expected),
              reason: 'TC-${testCase.id}');
        }
        final hasGatedReason = eval.reasonCodes.any(
          (code) => code == 'SET_KEY_PLUS7' || code.startsWith('SET_ENERGY_'),
        );
        if (hasGatedReason) {
          expect(eval.gates, contains(kGateD8), reason: 'TC-${testCase.id}');
        } else {
          expect(eval.gates, isEmpty, reason: 'TC-${testCase.id}');
        }
        if (testCase.gatesExact) {
          expect(eval.gates, <String>[kGateD8]);
        }
        expect(eval.explanation, isNotEmpty, reason: 'TC-${testCase.id}');
        expect(eval.policyVersion, kSetPolicyVersion);
        expect(eval.evidenceRefs, isNotEmpty);
      });
    }

    test('TC-15b · la misma bajada en mitad del set es warn', () {
      final eval = evaluatePair(
        _facts('a', bpm: 120, key: '8A', energy: 7.0),
        _facts('b', bpm: 120, key: '8A', energy: 5.8),
        isLast: false,
      );
      expect(eval.status, 'warn');
      expect(eval.reasonCodes, contains('SET_ENERGY_DOWN_WARN'));
    });

    test('determinismo: mismo input, mismo CompatibilityEval', () {
      final a = _facts('a', bpm: 120, key: '8A', energy: 6.0);
      final b = _facts('b', bpm: 121, key: '9A', energy: 6.6);
      expect(evaluatePair(a, b).toJson(), evaluatePair(a, b).toJson());
    });
  });

  group('rueda canónica y catálogo', () {
    test('Am=1A y C=1B (db.rs:268-294, D-F1-13)', () {
      expect(camelotOf('A minor'), CamelotKey(1, 'A'));
      expect(camelotOf('Am'), CamelotKey(1, 'A'));
      expect(camelotOf('C'), CamelotKey(1, 'B'));
      expect(camelotOf('C major'), CamelotKey(1, 'B'));
      expect(camelotOf('8A'), CamelotKey(8, 'A'));
      expect(camelotOf('no-es-una-nota'), isNull);
    });

    test('adaptador sombra: 8A del mapa antiguo → 1A canónico', () {
      expect(camelotOfLegacy('8A'), CamelotKey(1, 'A'));
      expect(camelotOfLegacy('8B'), CamelotKey(1, 'B'));
      expect(camelotOf('8A'), isNot(camelotOfLegacy('8A')));
    });

    test('catálogo tiene 16 razones con status/score/refs/policy_version', () {
      final catalog = buildReasonCatalog();
      expect(catalog, hasLength(16));
      for (final reason in catalog) {
        final json = reason.toJson();
        expect(json['status'], isIn(<String>['ok', 'warn', 'block', 'unknown']));
        expect(json['score'], isA<double>());
        expect(json['evidence_refs'], isA<List>());
        expect(json['policy_version'], kSetPolicyVersion);
      }
      expect(catalog.where((reason) => reason.gate == kGateD8).length, 6);
    });

    test('conversión 0–1 a 1–10 es explícita', () {
      expect(energyFrom01(0.55), closeTo(5.95, 1e-9));
    });
  });

  group('F3 · invariantes y validación', () {
    test('I2: in>out produce SetIssue, no excepción', () {
      final set = _twoTrackSet().copyWith(entries: <SetEntry>[
        _entry(1, 't1', inSec: 120, outSec: 90),
        _entry(2, 't2', inSec: 15, outSec: 220),
      ]);
      expect(validateSet(set).map((issue) => issue.code), contains('BAD_IN_OUT'));
    });

    test('I1: track duplicado y order no contiguo', () {
      final set = _twoTrackSet().copyWith(entries: <SetEntry>[
        _entry(1, 't1'),
        _entry(3, 't1', inSec: 15, outSec: 220),
      ]);
      final codes = validateSet(set).map((issue) => issue.code).toList();
      expect(codes, contains('DUPLICATE_TRACK'));
      expect(codes, contains('NON_CONTIGUOUS_ORDER'));
    });

    test('I3: crossfade mayor que el segmento avisa OVERLAP_TOO_LONG', () {
      final set = Set(
        id: 's',
        title: 't',
        createdAt: 0,
        updatedAt: 0,
        entries: <SetEntry>[
          _entry(1, 't1', outSec: 200),
          _entry(2, 't2', outSec: 20, durationSecs: 20),
        ],
        transitions: <Transition>[
          Transition(fromOrder: 1, toOrder: 2, kind: 'crossfade', overlapSec: 40, eval: _emptyEval()),
        ],
      );
      expect(validateSet(set).map((issue) => issue.code), contains('OVERLAP_TOO_LONG'));
    });

    test('I4: una transición por vecindad y from+1==to', () {
      final set = _twoTrackSet().copyWith(transitions: <Transition>[
        Transition(fromOrder: 1, toOrder: 3, eval: _emptyEval()),
      ]);
      final codes = validateSet(set).map((issue) => issue.code).toList();
      expect(codes, contains('BAD_TRANSITION_ORDER'));
    });

    test('I5: recalcular eval no sobrescribe notas, puntos ni override', () {
      final set = _twoTrackSet().copyWith(entries: <SetEntry>[
        _entry(1, 't1', inSec: 5, outSec: 190, energy: 6.0, energyOverride: 7.1, notes: 'intro'),
        _entry(2, 't2', inSec: 15, outSec: 220, energy: 6.6),
      ], transitions: <Transition>[
        Transition(fromOrder: 1, toOrder: 2, kind: 'crossfade', overlapSec: 15, notes: 'cortar antes del drop', eval: _emptyEval()),
      ]);
      final facts = <String, TrackFacts>{
        't1': _facts('t1', bpm: 999, key: '3B', energy: 1.0),
        't2': _facts('t2', bpm: 999, key: '3B', energy: 10.0),
      };
      final next = recomputeEvals(set, facts: facts);
      final first = next.entries.first;
      expect(first.inSec, 5);
      expect(first.outSec, 190);
      expect(first.energyOverride, 7.1);
      expect(first.notes, 'intro');
      expect(next.transitions.single.notes, 'cortar antes del drop');
      expect(next.transitions.single.eval.status, isNot('ok'));
    });

    test('I6: eval se recalcula con la política indicada', () {
      final set = _twoTrackSet();
      final next = recomputeEvals(set, policyVersion: 'politica-nueva');
      expect(next.policyVersion, 'politica-nueva');
      expect(next.transitions.single.eval.policyVersion, 'politica-nueva');
    });
  });

  group('F4/F5 · duración y curva', () {
    test('duración con crossfade 390 s y con cut 405 s', () {
      expect(setDuration(_twoTrackSet()), 390.0);
      expect(setDuration(_twoTrackSet(kind: 'cut', overlap: 0)), 405.0);
    });

    test('curva lineal: 6,0 plana, subida en el crossfade, 6,6 plana', () {
      final curve = energyCurve(_twoTrackSet(), samples: 4);
      expect(curve.map((sample) => sample.tSec).toList(), <double>[0.0, 130.0, 260.0, 390.0]);
      expect(curve.first.energy, 6.0);
      expect(curve.last.energy, 6.6);
    });

    test('curva con hueco explícito cuando falta energía', () {
      final set = _twoTrackSet().copyWith(entries: <SetEntry>[
        _entry(1, 't1', outSec: 200, energy: null),
        _entry(2, 't2', inSec: 15, outSec: 220, energy: 6.6),
      ]);
      expect(energyCurve(set, samples: 3).first.energy, isNull);
    });
  });

  group('F6/F7/F8/F9 · acciones explícitas', () {
    test('suggest_next ordena por score y track_id y respeta limit', () {
      final current = _facts('cur', bpm: 120, key: '8A', energy: 6.0);
      final candidates = <TrackFacts>[
        _facts('c2', bpm: 120, key: '8A', energy: 6.0),
        _facts('c3', bpm: 200, key: '2A', energy: 1.0),
        _facts('c1', bpm: 120, key: '8A', energy: 6.0),
      ];
      final result = suggestNext(current, candidates, limit: 2);
      expect(result.map((item) => item.trackId).toList(), <String>['c1', 'c2']);
      expect(result.first.reasonCodes, contains('SET_KEY_SAME'));
      expect(result.first.evidenceRefs, isNotEmpty);
      expect(suggestNext(current, candidates, existingIds: <String>['c1', 'c2']).map((item) => item.trackId), isEmpty);
    });

    test('plan armónico elige C1 sobre C4 y NO aplica el orden', () {
      final set = Set(
        id: 's',
        title: 't',
        createdAt: 0,
        updatedAt: 0,
        entries: <SetEntry>[
          _entry(1, 't1', notes: 'nota A'),
          _entry(2, 't2', key: '2A', notes: 'nota B'),
          _entry(3, 't3', key: '8A', notes: 'nota C'),
        ],
        transitions: <Transition>[
          Transition(fromOrder: 1, toOrder: 2, eval: _emptyEval()),
          Transition(fromOrder: 2, toOrder: 3, eval: _emptyEval()),
        ],
      );
      final plan = planHarmonicOrder(set);
      expect(plan.after, <String>['t1', 't3', 't2']);
      expect(plan.moves, isNotEmpty);
      expect(plan.undoSnapshot.entries.map((entry) => entry.trackId).toList(), <String>['t1', 't2', 't3']);
      expect(set.entries.first.order, 1, reason: 'el plan no muta el set');
      final applied = applyOrderPlan(set, plan);
      expect(applied.entries.map((entry) => entry.trackId).toList(), plan.after);
      expect(applied.entries.first.notes, 'nota A');
      expect(applied.entries.toList()[1].notes, 'nota C');
    });

    test('plan por energía ascendente con deshacer atómico', () {
      final set = Set(
        id: 's',
        title: 't',
        createdAt: 0,
        updatedAt: 0,
        entries: <SetEntry>[
          _entry(1, 'a', energy: 7.0),
          _entry(2, 'b', energy: 5.0),
          _entry(3, 'c', energy: 6.0),
        ],
        transitions: <Transition>[
          Transition(fromOrder: 1, toOrder: 2, eval: _emptyEval()),
          Transition(fromOrder: 2, toOrder: 3, eval: _emptyEval()),
        ],
      );
      final plan = planEnergyOrder(set, direction: 'up');
      expect(plan.after, <String>['b', 'c', 'a']);
      expect(plan.undoSnapshot.entries.map((entry) => entry.order).toList(), <int>[1, 2, 3]);
      expect(applyOrderPlan(set, plan).entries.map((entry) => entry.trackId).toList(), plan.after);
    });

    test('preview_transition sin archivo local da mensaje inline', () {
      final set = _twoTrackSet().copyWith(entries: <SetEntry>[
        _entry(1, 't1', file: null, notes: null, durationSecs: 200),
        _entry(2, 't2', file: null, notes: null, durationSecs: 200),
      ]);
      final preview = previewTransition(set, fromOrder: 1);
      expect(preview.available, isFalse);
      expect(preview.message, 'Sin archivo local para preescuchar');
      expect(preview.offline, isTrue);
    });

    test('preview_transition con archivos locales es offline y sin red', () {
      final preview =
          previewTransition(recomputeEvals(_twoTrackSet()), fromOrder: 1);
      expect(preview.available, isTrue);
      expect(preview.sourceA, 'max/pista.mp3');
      expect(preview.fadeSec, 15.0);
      expect(preview.gainCurve, 'equal-power');
      expect(preview.reason, isNotEmpty);
    });
  });

  group('§9 · exportación y round-trip', () {
    test('M3U vainilla sin rutas absolutas ni tokens', () {
      final m3u = exportSetM3u(_twoTrackSet());
      expect(m3u, startsWith('#EXTM3U\n#PLAYLIST:Viernes'));
      expect(m3u, contains('#EXTINF:200,'));
      expect(m3u, isNot(contains('://')));
      expect(m3u, isNot(contains('/max/')));
    });

    test('JSON juicy-crush-set-v1 con eval, puntos y rutas relativas', () {
      final json = exportSetJson(_twoTrackSet());
      expect(json['format'], kSetFormat);
      expect(json['total_duration_sec'], 390.0);
      final entry = (json['entries'] as List).first as Map<String, dynamic>;
      expect(entry['file'], 'max/pista.mp3');
      final eval = ((json['transitions'] as List).first as Map<String, dynamic>)['eval'] as Map<String, dynamic>;
      expect(eval['reason_codes'], isA<List>());
      expect(eval['policy_version'], kSetPolicyVersion);
    });

    test('round-trip exportar→importar→exportar es idempotente salvo updated_at', () {
      final original = exportSetJson(_twoTrackSet());
      final imported = importSetJson(jsonEncode(original));
      final second = exportSetJson(imported)
        ..remove('updated_at');
      final comparable = Map<String, dynamic>.from(original)
        ..remove('updated_at');
      expect(second, comparable);
    });

    test('formato desconocido no importa nada', () {
      expect(
        () => importSetJson('{"format":"otro"}'),
        throwsA(isA<FormatException>()),
      );
    });

    test('campos desconocidos se ignoran con aviso', () {
      final json = exportSetJson(_twoTrackSet());
      json['campo_futuro'] = 'x';
      final result = importSetResult(jsonEncode(json));
      expect(result.warnings, contains('campo desconocido ignorado: campo_futuro'));
      expect(result.set.entries, hasLength(2));
    });
  });

  group('pantalla · un solo botón primario y acciones no automáticas', () {
    testWidgets(' línea de tiempo vertical, botón único y plan→confirmar→deshacer', (tester) async {
      final set = _twoTrackSet();
      final before = set.entries.map((entry) => entry.trackId).toList();
      await tester.pumpWidget(MaterialApp(home: SetsScreen(initialSet: set)));
      await tester.pump();

      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Pista 1: t1')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Pista 2: t2')), findsOneWidget);
      expect(set.entries.map((entry) => entry.trackId).toList(), before,
          reason: 'construir la pantalla no reordena');

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(find.text('Confirmar plan'), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(find.text('Deshacer'), findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(find.text('Siguiente compatible'), findsOneWidget);
    });
  });
}
