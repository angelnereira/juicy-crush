/// Dominio puro de sets y compatibilidad (F2 · wave 1 · agente 8).
///
/// Sin red, sin base de datos y sin reloj: todas las funciones son
/// deterministas. La rueda Camelot canónica es la de `src/db.rs:268-294`
/// (Am=1A, C=1B) según D-F1-13 (`DECISIONS.md:90-108`) y D-F2-03
/// (`DECISIONS.md:41`). El mapa rotado +7 de `src/recommend.rs:68-74` queda
/// como adaptador de compatibilidad en modo sombra [camelotOfLegacy].
///
/// Toda regla de energía y el salto +7 llevan la puerta humana D8: se marcan
/// como `warn`/`gates:["D8"]`, nunca como verdad aprobada. Este módulo no
/// aplica planes ni escribe nada: devuelve descripciones inmutables.
library;

import 'dart:convert';

/// Identificador del esquema portable (`docs/f1/08-contrato-sets.md:265`).
const String kSetFormat = 'juicy-crush-set-v1';

/// Versión de la política de compatibilidad.
const String kSetPolicyVersion = 'set-compat-v1';

/// Versión de la rueda canónica (D-F1-13).
const String kCamelotPolicyVersion = 'camelot-v1';

/// Puerta humana aún abierta (+7 y escala de energía 1–10).
const String kGateD8 = 'D8';

const double _kBpmWarn = 0.03;
const double _kBpmBlock = 0.06;
const double _kEnergyStep = 1.5;
const double _kEnergyFlat = 0.3;
const double _kEps = 1e-9;

// ---------------------------------------------------------------------------
// Rueda Camelot
// ---------------------------------------------------------------------------

/// Par (número 1..12, letra 'A'|'B') de la rueda canónica.
class CamelotKey {
  const CamelotKey(this.number, this.letter);

  final int number;
  final String letter;

  String get label => '$number$letter';

  @override
  bool operator ==(Object other) =>
      other is CamelotKey && other.number == number && other.letter == letter;

  @override
  int get hashCode => Object.hash(number, letter);

  @override
  String toString() => label;
}

const Map<String, int> _pitchClass = <String, int>{
  'c': 0,
  'c#': 1,
  'db': 1,
  'd': 2,
  'd#': 3,
  'eb': 3,
  'e': 4,
  'f': 5,
  'f#': 6,
  'gb': 6,
  'g': 7,
  'g#': 8,
  'ab': 8,
  'a': 9,
  'a#': 10,
  'bb': 10,
  'b': 11,
};

/// Canónica `src/db.rs:268-294`: C=1B, A menor=1A.
const List<int> _majorCanonical = <int>[1, 8, 3, 10, 5, 11, 7, 2, 9, 4, 12, 6];
const List<int> _minorCanonical = <int>[10, 5, 12, 7, 2, 9, 4, 11, 6, 1, 8, 3];

/// Adaptador `src/recommend.rs:68-74`: C=8B, A menor=8A (rotado +7).
const List<int> _majorLegacy = <int>[8, 3, 10, 5, 12, 7, 2, 9, 4, 11, 6, 1];
const List<int> _minorLegacy = <int>[5, 12, 7, 2, 9, 4, 11, 6, 1, 8, 3, 10];

int _mod12(int value) => ((value - 1) % 12) + 1;

String _stripKeySuffix(String value) {
  for (final suffix in <String>['minor', 'major', 'min', 'maj', 'm']) {
    if (value.endsWith(suffix) && value.length > suffix.length) {
      return value.substring(0, value.length - suffix.length);
    }
  }
  return value;
}

CamelotKey? _camelotOf(
  String? raw, {
  String? scale,
  required List<int> majorByPc,
  required List<int> minorByPc,
  required bool rotateLegacy,
}) {
  if (raw == null) return null;
  final compact = raw.trim().replaceAll(RegExp(r'\s+'), '');
  if (compact.isEmpty) return null;

  final numeric = RegExp(r'^([1-9]|1[0-2])([AaBb])$').firstMatch(compact);
  if (numeric != null) {
    final number = int.parse(numeric.group(1)!);
    final letter = numeric.group(2)!.toUpperCase();
    return CamelotKey(rotateLegacy ? _mod12(number - 7) : number, letter);
  }

  final original = compact;
  final lower = compact.toLowerCase();
  final explicitScale = scale?.trim().toLowerCase() ?? '';
  late final bool minor;
  late final String root;
  if (explicitScale.isNotEmpty) {
    minor = explicitScale.startsWith('m');
    root = _stripKeySuffix(lower);
  } else if (lower.endsWith('minor') || lower.endsWith('min')) {
    minor = true;
    root = _stripKeySuffix(lower);
  } else if (lower.endsWith('m')) {
    minor = true;
    root = _stripKeySuffix(lower);
  } else if (original.endsWith('M')) {
    minor = false;
    root = _stripKeySuffix(lower);
  } else if (lower.endsWith('major') || lower.endsWith('maj')) {
    minor = false;
    root = _stripKeySuffix(lower);
  } else {
    minor = false;
    root = lower;
  }

  final pc = _pitchClass[root];
  if (pc == null) return null;
  final number = minor ? minorByPc[pc] : majorByPc[pc];
  return CamelotKey(
    rotateLegacy ? _mod12(number - 7) : number,
    minor ? 'A' : 'B',
  );
}

/// Canoniza una key a la rueda canónica `camelot-v1`.
///
/// Acepta etiquetas Camelot (`8A`, `1B`) y notación de nota
/// (`A minor`, `Am`, `C`, `CM`, `F# major`). Devuelve `null` si no es
/// interpretable; nunca lanza.
CamelotKey? camelotOf(String? key, {String? scale}) => _camelotOf(
      key,
      scale: scale,
      majorByPc: _majorCanonical,
      minorByPc: _minorCanonical,
      rotateLegacy: false,
    );

/// Adaptador en modo sombra del mapa antiguo (`recommend.rs`).
///
/// Parsea con la rueda rotada y resta 7 módulo 12 para convertir a la rueda
/// canónica. Uso migratorio, con `gates:["D8"]`; NO es la rueda canónica.
CamelotKey? camelotOfLegacy(String? key, {String? scale}) => _camelotOf(
      key,
      scale: scale,
      majorByPc: _majorLegacy,
      minorByPc: _minorLegacy,
      rotateLegacy: true,
    );

/// Convierte energía del sidecar 0–1 a la escala canónica 1–10 (gate D8).
double energyFrom01(double energy01) => 1 + 9 * energy01;

// ---------------------------------------------------------------------------
// Razones y evaluación
// ---------------------------------------------------------------------------

/// Una de las 16 razones del catálogo (`docs/f1/08-contrato-sets.md:99-114`).
class ReasonCode {
  const ReasonCode({
    required this.code,
    required this.status,
    required this.score,
    required this.explanation,
    this.evidenceRefs = const <String>[],
    this.policyVersion = kSetPolicyVersion,
    this.gate,
  });

  final String code;
  final String status; // ok | warn | block | unknown
  final double score;
  final String explanation;
  final List<String> evidenceRefs;
  final String policyVersion;
  final String? gate;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'status': status,
        'score': score,
        'explanation': explanation,
        'evidence_refs': evidenceRefs,
        'policy_version': policyVersion,
        if (gate != null) 'gate': gate,
      };

  factory ReasonCode.fromJson(Map<String, dynamic> json) => ReasonCode(
        code: json['code']?.toString() ?? '',
        status: json['status']?.toString() ?? 'unknown',
        score: (json['score'] as num?)?.toDouble() ?? 0.0,
        explanation: json['explanation']?.toString() ?? '',
        evidenceRefs: (json['evidence_refs'] as List? ?? const <dynamic>[])
            .map((value) => value.toString())
            .toList(),
        policyVersion: json['policy_version']?.toString() ?? kSetPolicyVersion,
        gate: json['gate']?.toString(),
      );
}

/// Catálogo completo de las 16 razones con estado, peso y explicación.
List<ReasonCode> buildReasonCatalog({
  List<String> evidenceRefs = const <String>[],
  String policyVersion = kSetPolicyVersion,
}) {
  ReasonCode r(String code, String status, double score, String text,
          {String? gate}) =>
      ReasonCode(
        code: code,
        status: status,
        score: score,
        explanation: text,
        evidenceRefs: evidenceRefs,
        policyVersion: policyVersion,
        gate: gate,
      );
  return <ReasonCode>[
    r('BPM_WITHIN_3_PERCENT', 'ok', 1.0, 'BPM del par dentro del 3 %'),
    r('SET_BPM_WARN', 'warn', 0.5, '3–6 %: requiere pitch o empalme corto'),
    r('SET_BPM_REJECT', 'block', 0.0, '>6 %: salto de tempo excesivo'),
    r('SET_KEY_SAME', 'ok', 1.0, 'misma key Camelot'),
    r('SET_KEY_RELATIVE', 'ok', 0.6, 'mismo número Camelot, distinta letra'),
    r('SET_KEY_ADJACENT', 'ok', 0.75, '±1 en el círculo, misma letra'),
    r('SET_KEY_PLUS7', 'warn', 0.0, '+7: regla pendiente de aprobación humana',
        gate: kGateD8),
    r('SET_KEY_REJECT', 'block', 0.0, 'tonalidad lejana'),
    r('SET_ENERGY_UP', 'ok', 1.0, 'subida suave', gate: kGateD8),
    r('SET_ENERGY_FLAT', 'ok', 1.0, 'energía estable', gate: kGateD8),
    r('SET_ENERGY_DOWN_OK', 'ok', 0.7, 'bajada permitida al cierre',
        gate: kGateD8),
    r('SET_ENERGY_DOWN_WARN', 'warn', 0.4, 'bajada en mitad del set',
        gate: kGateD8),
    r('SET_ENERGY_REJECT', 'block', 0.0, 'salto de energía >1,5',
        gate: kGateD8),
    r('SET_MISSING_KEY', 'unknown', 0.0, 'sin key: no verificable'),
    r('SET_MISSING_BPM', 'unknown', 0.0, 'sin BPM: no verificable'),
    r('SET_MISSING_ENERGY', 'unknown', 0.0, 'sin energía: no verificable'),
  ];
}

const Map<String, double> _signalWeights = <String, double>{
  'key': 0.5,
  'bpm': 0.3,
  'energy': 0.2,
};

/// Resultado derivado de `evaluatePair`; nunca se edita a mano (I6).
class CompatibilityEval {
  const CompatibilityEval({
    required this.status,
    required this.compatible,
    required this.score,
    required this.reasonCodes,
    required this.explanation,
    required this.evidenceRefs,
    required this.policyVersion,
    required this.gates,
    this.reasons = const <ReasonCode>[],
  });

  final String status;
  final bool compatible;
  final double score;
  final List<String> reasonCodes;
  final String explanation;
  final List<String> evidenceRefs;
  final String policyVersion;
  final List<String> gates;
  final List<ReasonCode> reasons;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'status': status,
        'compatible': compatible,
        'score': score,
        'reason_codes': reasonCodes,
        'explanation': explanation,
        'evidence_refs': evidenceRefs,
        'policy_version': policyVersion,
        'gates': gates,
        'reasons': reasons.map((reason) => reason.toJson()).toList(),
      };

  factory CompatibilityEval.fromJson(Map<String, dynamic> json) {
    final reasons = (json['reasons'] as List? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(ReasonCode.fromJson)
        .toList();
    final catalog = buildReasonCatalog();
    final byCode = <String, ReasonCode>{
      for (final reason in catalog) reason.code: reason,
    };
    if (reasons.isEmpty) {
      for (final code in (json['reason_codes'] as List? ?? const <dynamic>[])) {
        final known = byCode[code.toString()];
        if (known != null) reasons.add(known);
      }
    }
    return CompatibilityEval(
      status: json['status']?.toString() ?? 'unknown',
      compatible: json['compatible'] as bool? ?? false,
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      reasonCodes: (json['reason_codes'] as List? ?? const <dynamic>[])
          .map((value) => value.toString())
          .toList(),
      explanation: json['explanation']?.toString() ?? '',
      evidenceRefs: (json['evidence_refs'] as List? ?? const <dynamic>[])
          .map((value) => value.toString())
          .toList(),
      policyVersion: json['policy_version']?.toString() ?? kSetPolicyVersion,
      gates: (json['gates'] as List? ?? const <dynamic>[])
          .map((value) => value.toString())
          .toList(),
      reasons: reasons,
    );
  }
}

double _round3(double value) => (value * 1000).round() / 1000;

String _fmt1(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

List<String> _sortedUnique(Iterable<String> values) {
  final seen = <String, bool>{};
  for (final value in values) {
    seen[value] = true;
  }
  final out = seen.keys.toList()..sort();
  return out;
}

/// Hechos efectivos de una pista para la evaluación pura.
class TrackFacts {
  const TrackFacts({
    required this.trackId,
    this.bpm,
    this.key,
    this.scale,
    this.energy,
    this.energyFromSidecar = false,
    this.source = 'analizado',
    this.durationSecs,
    this.title,
    this.file,
    this.sha256,
    this.evidenceRefs = const <String>[],
  });

  final String trackId;
  final double? bpm;
  final String? key;
  final String? scale;
  final double? energy; // escala canónica 1–10
  final bool energyFromSidecar; // conversión explícita desde 0–1 → gate D8
  final String source;
  final double? durationSecs;
  final String? title;
  final String? file;
  final String? sha256;
  final List<String> evidenceRefs;
}

class _Signal {
  const _Signal(this.reason, this.weight, this.detail);

  final ReasonCode reason;
  final double weight;
  final String detail;
}

bool _validBpm(double? bpm) => bpm != null && bpm.isFinite && bpm > 0;

List<String> _refsOf(TrackFacts facts) {
  if (facts.evidenceRefs.isNotEmpty) return facts.evidenceRefs;
  final prefix = facts.source == 'manual' ? 'manual' : 'analysis';
  return <String>['$prefix:${facts.trackId}'];
}

String _keyCode(CamelotKey from, CamelotKey to) {
  if (from == to) return 'SET_KEY_SAME';
  if (from.number == to.number) return 'SET_KEY_RELATIVE';
  if (from.letter == to.letter &&
      (_mod12(from.number + 1) == to.number ||
          _mod12(to.number + 1) == from.number)) {
    return 'SET_KEY_ADJACENT';
  }
  if (to.number == _mod12(from.number + 7) && to.letter != from.letter) {
    return 'SET_KEY_PLUS7';
  }
  return 'SET_KEY_REJECT';
}

/// F2 · Aplica la política `set-compat-v1` a un par vecino.
///
/// `isLast=true` habilita la bajada al cerrar (E3). Sin reloj, sin red y sin
/// mutación: el mismo input produce siempre el mismo `CompatibilityEval`.
CompatibilityEval evaluatePair(
  TrackFacts a,
  TrackFacts b, {
  bool isLast = false,
  String policyVersion = kSetPolicyVersion,
}) {
  final catalog = <String, ReasonCode>{
    for (final reason in buildReasonCatalog(policyVersion: policyVersion))
      reason.code: reason,
  };
  final refs = _sortedUnique(<String>[..._refsOf(a), ..._refsOf(b)]);
  ReasonCode code(String name) => ReasonCode(
        code: name,
        status: catalog[name]!.status,
        score: catalog[name]!.score,
        explanation: catalog[name]!.explanation,
        evidenceRefs: refs,
        policyVersion: policyVersion,
        gate: catalog[name]!.gate,
      );

  final signals = <_Signal>[];

  final keyA = camelotOf(a.key, scale: a.scale);
  final keyB = camelotOf(b.key, scale: b.scale);
  if (keyA == null || keyB == null) {
    signals.add(_Signal(code('SET_MISSING_KEY'), _signalWeights['key']!,
        'sin key: compatibilidad no verificable'));
  } else {
    final keyCode = _keyCode(keyA, keyB);
    signals.add(_Signal(code(keyCode), _signalWeights['key']!,
        '${keyA.label} → ${keyB.label}: ${catalog[keyCode]!.explanation}'));
  }

  if (!_validBpm(a.bpm) || !_validBpm(b.bpm)) {
    signals.add(_Signal(code('SET_MISSING_BPM'), _signalWeights['bpm']!,
        'sin BPM válido: compatibilidad no verificable'));
  } else {
    final from = a.bpm!;
    final to = b.bpm!;
    final delta = (to - from).abs() / from;
    final bpmCode = delta > _kBpmBlock + _kEps
        ? 'SET_BPM_REJECT'
        : delta > _kBpmWarn + _kEps
            ? 'SET_BPM_WARN'
            : 'BPM_WITHIN_3_PERCENT';
    signals.add(_Signal(code(bpmCode), _signalWeights['bpm']!,
        'BPM ${_fmt1(from)} → ${_fmt1(to)} (${(delta * 100).toStringAsFixed(2)} %)'));
  }

  final energyA = a.energy;
  final energyB = b.energy;
  if (energyA == null || energyB == null ||
      !energyA.isFinite || !energyB.isFinite) {
    signals.add(_Signal(code('SET_MISSING_ENERGY'), _signalWeights['energy']!,
        'sin energía: compatibilidad no verificable'));
  } else {
    final delta = energyB - energyA;
    final energyCode = delta.abs() > _kEnergyStep + _kEps
        ? 'SET_ENERGY_REJECT'
        : delta > _kEnergyFlat + _kEps
            ? 'SET_ENERGY_UP'
            : delta < -_kEnergyFlat - _kEps
                ? (isLast ? 'SET_ENERGY_DOWN_OK' : 'SET_ENERGY_DOWN_WARN')
                : 'SET_ENERGY_FLAT';
    signals.add(_Signal(code(energyCode), _signalWeights['energy']!,
        'energía ${_fmt1(energyA)} → ${_fmt1(energyB)}: ${catalog[energyCode]!.explanation}'));
  }

  final weightTotal = signals.fold<double>(
      0.0, (sum, signal) => sum + signal.weight);
  final score = weightTotal == 0
      ? 0.0
      : signals.fold<double>(
             0.0, (sum, signal) => sum + signal.weight * signal.reason.score) /
          weightTotal;

  final reasons = signals.map((signal) => signal.reason).toList();
  final hasBlock = reasons.any((reason) => reason.status == 'block');
  final hasWarn = reasons.any((reason) => reason.status == 'warn');
  final hasUnknown = reasons.any((reason) => reason.status == 'unknown');
  final status = hasBlock
      ? 'block'
      : hasWarn
          ? 'warn'
          : hasUnknown
              ? 'unknown'
              : 'ok';

  return CompatibilityEval(
    status: status,
    compatible: status == 'ok' || status == 'warn',
    score: _round3(score),
    reasonCodes: _sortedUnique(reasons.map((reason) => reason.code)),
    explanation: signals.map((signal) => signal.detail).join('; '),
    evidenceRefs: refs,
    policyVersion: policyVersion,
    gates: _sortedUnique(reasons
        .where((reason) => reason.gate != null)
        .map((reason) => reason.gate!)),
    reasons: reasons,
  );
}

// ---------------------------------------------------------------------------
// Entidades
// ---------------------------------------------------------------------------

/// Entrada de un set. `in_sec`/`out_sec` sobre el archivo local (I2).
class SetEntry {
  const SetEntry({
    required this.trackId,
    required this.order,
    this.inSec = 0,
    this.outSec = 0,
    this.energyOverride, // escrito por el DJ (I5)
    this.energy, // valor analizado en escala 1–10
    this.energyFromSidecar = false,
    this.notes,
    this.source = 'manual',
    this.title,
    this.file, // ruta relativa
    this.sha256,
    this.durationSecs,
    this.bpm,
    this.key,
    this.scale,
  });

  final String trackId;
  final int order;
  final double inSec;
  final double outSec;
  final double? energyOverride;
  final double? energy;
  final bool energyFromSidecar;
  final String? notes;
  final String source; // manual | file | analizado | online
  final String? title;
  final String? file;
  final String? sha256;
  final double? durationSecs;
  final double? bpm;
  final String? key;
  final String? scale;

  /// Manual gana siempre al analizado (D-F1-03 / I5).
  double? get effectiveEnergy => energyOverride ?? energy;

  double get segmentSecs => outSec - inSec;

  SetEntry copyWith({
    String? trackId,
    int? order,
    double? inSec,
    double? outSec,
    double? energyOverride,
    double? energy,
    bool? energyFromSidecar,
    String? notes,
    String? source,
    String? title,
    String? file,
    String? sha256,
    double? durationSecs,
    double? bpm,
    String? key,
    String? scale,
    bool clearNotes = false,
    bool clearEnergyOverride = false,
  }) =>
      SetEntry(
        trackId: trackId ?? this.trackId,
        order: order ?? this.order,
        inSec: inSec ?? this.inSec,
        outSec: outSec ?? this.outSec,
        energyOverride:
            clearEnergyOverride ? null : energyOverride ?? this.energyOverride,
        energy: energy ?? this.energy,
        energyFromSidecar: energyFromSidecar ?? this.energyFromSidecar,
        notes: clearNotes ? null : notes ?? this.notes,
        source: source ?? this.source,
        title: title ?? this.title,
        file: file ?? this.file,
        sha256: sha256 ?? this.sha256,
        durationSecs: durationSecs ?? this.durationSecs,
        bpm: bpm ?? this.bpm,
        key: key ?? this.key,
        scale: scale ?? this.scale,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'order': order,
        'track_id': trackId,
        if (title != null) 'title': title,
        if (file != null) 'file': file,
        'in_sec': inSec,
        'out_sec': outSec,
        if (energyOverride != null) 'energy_override': energyOverride,
        if (energy != null) 'energy': energy,
        if (energyFromSidecar) 'energy_from_sidecar': true,
        if (bpm != null) 'bpm': bpm,
        if (key != null) 'key': key,
        if (scale != null) 'scale': scale,
        if (notes != null) 'notes': notes,
        'source': source,
        if (sha256 != null) 'sha256': sha256,
        if (durationSecs != null) 'duration_secs': durationSecs,
      };

  factory SetEntry.fromJson(Map<String, dynamic> json) => SetEntry(
        trackId: json['track_id']?.toString() ?? '',
        order: (json['order'] as num?)?.toInt() ?? 0,
        inSec: (json['in_sec'] as num?)?.toDouble() ?? 0.0,
        outSec: (json['out_sec'] as num?)?.toDouble() ?? 0.0,
        energyOverride: (json['energy_override'] as num?)?.toDouble(),
        energy: (json['energy'] as num?)?.toDouble(),
        energyFromSidecar: json['energy_from_sidecar'] as bool? ?? false,
        notes: json['notes']?.toString(),
        source: json['source']?.toString() ?? 'manual',
        title: json['title']?.toString(),
        file: json['file']?.toString(),
        sha256: json['sha256']?.toString(),
        durationSecs: (json['duration_secs'] as num?)?.toDouble(),
        bpm: (json['bpm'] as num?)?.toDouble(),
        key: json['key']?.toString(),
        scale: json['scale']?.toString(),
      );
}

/// Vecindad derivada; `notes` es manual, `eval` se recalcula (I5/I6).
class Transition {
  const Transition({
    required this.fromOrder,
    required this.toOrder,
    this.kind = 'cut',
    this.overlapSec = 0,
    this.notes,
    required this.eval,
  });

  final int fromOrder;
  final int toOrder;
  final String kind; // cut | crossfade
  final double overlapSec;
  final String? notes;
  final CompatibilityEval eval;

  Transition copyWith({
    int? fromOrder,
    int? toOrder,
    String? kind,
    double? overlapSec,
    String? notes,
    CompatibilityEval? eval,
    bool clearNotes = false,
  }) =>
      Transition(
        fromOrder: fromOrder ?? this.fromOrder,
        toOrder: toOrder ?? this.toOrder,
        kind: kind ?? this.kind,
        overlapSec: overlapSec ?? this.overlapSec,
        notes: clearNotes ? null : notes ?? this.notes,
        eval: eval ?? this.eval,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'from_order': fromOrder,
        'to_order': toOrder,
        'kind': kind,
        'overlap_sec': overlapSec,
        if (notes != null) 'notes': notes,
        'eval': eval.toJson(),
      };

  factory Transition.fromJson(Map<String, dynamic> json) => Transition(
        fromOrder: (json['from_order'] as num?)?.toInt() ?? 0,
        toOrder: (json['to_order'] as num?)?.toInt() ?? 0,
        kind: json['kind']?.toString() ?? 'cut',
        overlapSec: (json['overlap_sec'] as num?)?.toDouble() ?? 0.0,
        notes: json['notes']?.toString(),
        eval: json['eval'] is Map<String, dynamic>
            ? CompatibilityEval.fromJson(json['eval'] as Map<String, dynamic>)
            : CompatibilityEval.fromJson(const <String, dynamic>{}),
      );
}

/// Hallazgo de validación; nunca se lanza como excepción hacia la UI (F3).
class SetIssue {
  const SetIssue(this.code, this.message, {this.order});

  final String code;
  final String message;
  final int? order;

  @override
  String toString() => '$code${order == null ? '' : '@$order'}: $message';
}

/// Entidad Set: nueva, no sustituye Playlist (D-F0-10 / I7).
class Set {
  Set({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    List<SetEntry>? entries,
    List<Transition>? transitions,
    this.notes,
    this.policyVersion = kSetPolicyVersion,
  })  : entries = List<SetEntry>.unmodifiable(entries ?? const <SetEntry>[]),
        transitions =
            List<Transition>.unmodifiable(transitions ?? const <Transition>[]);

  final String id;
  final String title;
  final int createdAt;
  final int updatedAt;
  final List<SetEntry> entries;
  final List<Transition> transitions;
  final String? notes;
  final String policyVersion;

  Set copyWith({
    String? id,
    String? title,
    int? createdAt,
    int? updatedAt,
    List<SetEntry>? entries,
    List<Transition>? transitions,
    String? notes,
    String? policyVersion,
    bool clearNotes = false,
  }) =>
      Set(
        id: id ?? this.id,
        title: title ?? this.title,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        entries: entries ?? this.entries,
        transitions: transitions ?? this.transitions,
        notes: clearNotes ? null : notes ?? this.notes,
        policyVersion: policyVersion ?? this.policyVersion,
      );

  Map<String, dynamic> toJson() => exportSetJson(this);
}

/// Alias legible para evitar sombrear `Set<E>` de dart:core en callers.
typedef DjSet = Set;

// ---------------------------------------------------------------------------
// F3 · validación (I1–I4)
// ---------------------------------------------------------------------------

List<SetIssue> validateSet(Set set) {
  final issues = <SetIssue>[];
  final entries = set.entries;

  final seenOrders = <int, bool>{};
  final seenTracks = <String, bool>{};
  for (final entry in entries) {
    if (seenOrders.containsKey(entry.order)) {
      issues.add(SetIssue('NON_CONTIGUOUS_ORDER',
          'order ${entry.order} repetido', order: entry.order));
    }
    seenOrders[entry.order] = true;
    if (seenTracks.containsKey(entry.trackId)) {
      issues.add(SetIssue('DUPLICATE_TRACK',
          'pista ${entry.trackId} repetida en el set', order: entry.order));
    }
    seenTracks[entry.trackId] = true;

    if (entry.durationSecs == null) {
      issues.add(SetIssue('UNKNOWN_DURATION',
          'duración desconocida: fija in/out manualmente',
          order: entry.order));
    } else if (entry.inSec < 0 ||
        entry.outSec <= entry.inSec ||
        entry.outSec > entry.durationSecs! + _kEps) {
      issues.add(SetIssue('BAD_IN_OUT',
          'in_sec y out_sec deben cumplir 0 ≤ in < out ≤ duración',
          order: entry.order));
    }
    if (entry.file == null || entry.file!.trim().isEmpty) {
      issues.add(SetIssue('MISSING_LOCAL_FILE',
          'sin archivo local: no se puede preescuchar este empalme',
          order: entry.order));
    }
  }

  final ordered = entries.toList()..sort((a, b) => a.order.compareTo(b.order));
  for (var i = 0; i < ordered.length; i++) {
    if (ordered[i].order != i + 1) {
      issues.add(SetIssue('NON_CONTIGUOUS_ORDER',
          'order debe ser contiguo desde 1', order: ordered[i].order));
      break;
    }
  }

  final transitionsByPair = <String, List<Transition>>{};
  for (final transition in set.transitions) {
    final key = '${transition.fromOrder}>${transition.toOrder}';
    transitionsByPair.putIfAbsent(key, () => <Transition>[]).add(transition);
  }
  for (var i = 0; i + 1 < ordered.length; i++) {
    final a = ordered[i];
    final b = ordered[i + 1];
    final key = '${a.order}>${b.order}';
    final candidates = transitionsByPair[key] ?? const <Transition>[];
    if (candidates.length != 1) {
      issues.add(SetIssue('BAD_TRANSITION_ORDER',
          'debe existir una sola transición entre ${a.order} y ${b.order}',
          order: a.order));
      continue;
    }
    final transition = candidates.single;
    if (transition.fromOrder + 1 != transition.toOrder) {
      issues.add(SetIssue('BAD_TRANSITION_ORDER',
          'from_order + 1 debe igualar to_order', order: a.order));
    }
    final minSegment =
        a.segmentSecs < b.segmentSecs ? a.segmentSecs : b.segmentSecs;
    if (transition.kind == 'cut') {
      if (transition.overlapSec.abs() > _kEps) {
        issues.add(SetIssue('BAD_OVERLAP',
            'cut exige overlap_sec = 0', order: a.order));
      }
    } else if (transition.kind == 'crossfade') {
      if (transition.overlapSec <= _kEps ||
          transition.overlapSec > minSegment + _kEps) {
        issues.add(SetIssue('OVERLAP_TOO_LONG',
            'crossfade debe estar en (0, min(salida A, entrada B))',
            order: a.order));
      }
    } else {
      issues.add(SetIssue('BAD_OVERLAP',
          'kind debe ser cut o crossfade', order: a.order));
    }
  }
  return issues;
}

// ---------------------------------------------------------------------------
// F5 · duración y F4 · curva de energía
// ---------------------------------------------------------------------------

/// `Σ(out−in) − Σoverlap` (`docs/f1/08-contrato-sets.md:143`).
double setDuration(Set set) {
  var total = 0.0;
  for (final entry in set.entries) {
    total += entry.segmentSecs;
  }
  for (final transition in set.transitions) {
    total -= transition.overlapSec;
  }
  return _round3(total);
}

/// Muestra de la curva; `energy == null` es un hueco explícito (nunca 0).
class EnergySample {
  const EnergySample(this.tSec, this.energy);

  final double tSec;
  final double? energy;
}

List<EnergySample> energyCurve(Set set, {int samples = 100}) {
  final entries = set.entries.toList()..sort((a, b) => a.order.compareTo(b.order));
  if (entries.isEmpty) return const <EnergySample>[];
  final count = samples < 2 ? 2 : samples;

  final overlaps = <double>[];
  for (var i = 0; i + 1 < entries.length; i++) {
    final transition = set.transitions.firstWhere(
      (item) =>
          item.fromOrder == entries[i].order &&
          item.toOrder == entries[i + 1].order,
      orElse: () => Transition(
          fromOrder: entries[i].order,
          toOrder: entries[i + 1].order,
          eval: CompatibilityEval.fromJson(const <String, dynamic>{})),
    );
    overlaps.add(transition.overlapSec);
  }

  final starts = <double>[0.0];
  for (var i = 0; i + 1 < entries.length; i++) {
    starts.add(starts[i] + entries[i].segmentSecs - overlaps[i]);
  }
  final total = starts.last + entries.last.segmentSecs;
  if (total <= 0) {
    return List<EnergySample>.generate(
        count, (index) => EnergySample(0.0, entries.first.effectiveEnergy));
  }

  final pieces = <_CurvePiece>[];
  for (var i = 0; i < entries.length; i++) {
    final soloStart = starts[i] + (i == 0 ? 0.0 : overlaps[i - 1]);
    final soloEnd = starts[i] +
        entries[i].segmentSecs -
        (i + 1 < entries.length ? overlaps[i] : 0.0);
    if (soloEnd > soloStart) {
      pieces.add(_CurvePiece(soloStart, soloEnd,
          entries[i].effectiveEnergy, entries[i].effectiveEnergy));
    }
    if (i + 1 < entries.length && overlaps[i] > 0) {
      pieces.add(_CurvePiece(
        soloEnd,
        starts[i + 1] + overlaps[i],
        entries[i].effectiveEnergy,
        entries[i + 1].effectiveEnergy,
      ));
    }
  }

  return List<EnergySample>.generate(count, (index) {
    final t = total * index / (count - 1);
    for (final piece in pieces) {
      if (t >= piece.from - _kEps && t <= piece.to + _kEps) {
        final span = piece.to - piece.from;
        final ratio = span <= 0 ? 0.0 : ((t - piece.from) / span).clamp(0.0, 1.0);
        final from = piece.fromEnergy;
        final to = piece.toEnergy;
        final energy = from == null || to == null
            ? null
            : from + (to - from) * ratio;
        return EnergySample(_round3(t), energy == null ? null : _round3(energy));
      }
    }
    return EnergySample(_round3(t), null);
  });
}

class _CurvePiece {
  const _CurvePiece(this.from, this.to, this.fromEnergy, this.toEnergy);

  final double from;
  final double to;
  final double? fromEnergy;
  final double? toEnergy;
}

// ---------------------------------------------------------------------------
// Hechos, recálculo I5/I6 y aplicaciones explícitas
// ---------------------------------------------------------------------------

TrackFacts factsFromEntry(SetEntry entry) => TrackFacts(
      trackId: entry.trackId,
      bpm: entry.bpm,
      key: entry.key,
      scale: entry.scale,
      energy: entry.effectiveEnergy,
      energyFromSidecar:
          entry.energyFromSidecar || entry.effectiveEnergy != null &&
              entry.effectiveEnergy! <= 1.0,
      source: entry.source,
      durationSecs: entry.durationSecs,
      title: entry.title,
      file: entry.file,
      sha256: entry.sha256,
    );

String _trackPairKey(Set set, int fromOrder, int toOrder) {
  String trackAt(int order) {
    for (final entry in set.entries) {
      if (entry.order == order) return entry.trackId;
    }
    return '';
  }

  return '${trackAt(fromOrder)}>${trackAt(toOrder)}';
}

/// Recalcula `eval` y la versión de política; no toca notas ni puntos (I5/I6).
Set recomputeEvals(
  Set set, {
  Map<String, TrackFacts>? facts,
  String policyVersion = kSetPolicyVersion,
}) {
  final byId = <String, TrackFacts>{
    for (final entry in set.entries) entry.trackId: factsFromEntry(entry),
    ...?facts,
  };
  final sorted = set.entries.toList()..sort((a, b) => a.order.compareTo(b.order));
  final byOrder = <int, SetEntry>{for (final entry in sorted) entry.order: entry};
  final rebuilt = set.transitions.map((transition) {
    final from = byOrder[transition.fromOrder];
    final to = byOrder[transition.toOrder];
    final eval = from == null || to == null
        ? CompatibilityEval.fromJson(const <String, dynamic>{})
        : evaluatePair(
            byId[from.trackId] ?? factsFromEntry(from),
            byId[to.trackId] ?? factsFromEntry(to),
            isLast: transition.toOrder ==
                (sorted.isEmpty ? 0 : sorted.last.order),
            policyVersion: policyVersion,
          );
    return transition.copyWith(eval: eval);
  }).toList();
  return set.copyWith(
      transitions: rebuilt, policyVersion: policyVersion);
}

/// F6 · Sugerencia opt-in; el sistema nunca añade pistas por su cuenta.
class Suggestion {
  const Suggestion({
    required this.trackId,
    required this.title,
    required this.eval,
  });

  final String trackId;
  final String title;
  final CompatibilityEval eval;

  List<String> get reasonCodes => eval.reasonCodes;
  String get explanation => eval.explanation;
  List<String> get evidenceRefs => eval.evidenceRefs;
  double get score => eval.score;
}

/// Sugerencias «siguiente compatible». `unknown` se devuelve aparte.
List<Suggestion> suggestNext(
  TrackFacts current,
  Iterable<TrackFacts> candidates, {
  List<String> existingIds = const <String>[],
  int limit = 10,
  String policyVersion = kSetPolicyVersion,
  List<Suggestion>? unknownOut,
}) {
  final taken = <String, bool>{current.trackId: true};
  for (final id in existingIds) {
    taken[id] = true;
  }
  final suggestions = <Suggestion>[];
  final unknown = <Suggestion>[];
  for (final candidate in candidates) {
    if (taken.containsKey(candidate.trackId)) continue;
    final eval = evaluatePair(current, candidate,
        policyVersion: policyVersion, isLast: false);
    final suggestion = Suggestion(
      trackId: candidate.trackId,
      title: candidate.title ?? candidate.trackId,
      eval: eval,
    );
    if (eval.status == 'unknown') {
      unknown.add(suggestion);
    } else if (eval.compatible) {
      suggestions.add(suggestion);
    }
  }
  suggestions.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : a.trackId.compareTo(b.trackId);
  });
  unknownOut?.addAll(unknown);
  final capped = limit < 1 ? 1 : limit > 100 ? 100 : limit;
  if (suggestions.length > capped) {
    return suggestions.sublist(0, capped);
  }
  return suggestions;
}

/// Un movimiento del plan; `from`/`to` son posiciones 1-based.
class OrderMove {
  const OrderMove(this.trackId, this.from, this.to);

  final String trackId;
  final int from;
  final int to;
}

/// Plan inmutable: antes, después, movimientos, evaluaciones y deshacer.
class OrderPlan {
  const OrderPlan({
    required this.before,
    required this.after,
    required this.moves,
    required this.evalAfter,
    required this.undoSnapshot,
    this.notice,
  });

  final List<String> before; // track ids en orden
  final List<String> after;
  final List<OrderMove> moves;
  final List<CompatibilityEval> evalAfter;
  final Set undoSnapshot;
  final String? notice;

  bool get isNoOp => before.join('|') == after.join('|');
}

List<CompatibilityEval> _evalsForOrder(
  Set set,
  List<String> order,
  Map<String, TrackFacts> byId,
  String policyVersion,
) {
  final out = <CompatibilityEval>[];
  for (var i = 0; i + 1 < order.length; i++) {
    out.add(evaluatePair(
      byId[order[i]] ?? TrackFacts(trackId: order[i]),
      byId[order[i + 1]] ?? TrackFacts(trackId: order[i + 1]),
      policyVersion: policyVersion,
      isLast: i + 2 == order.length,
    ));
  }
  return out;
}

OrderPlan _buildPlan(
  Set set,
  List<String> after,
  Map<String, TrackFacts> byId,
  String policyVersion, {
  String? notice,
}) {
  final before = set.entries.toList()
    ..sort((a, b) => a.order.compareTo(b.order));
  final beforeIds = before.map((entry) => entry.trackId).toList();
  final moves = <OrderMove>[];
  for (var i = 0; i < after.length; i++) {
    final original = beforeIds.indexOf(after[i]);
    if (original != i && original >= 0) {
      moves.add(OrderMove(after[i], original + 1, i + 1));
    }
  }
  return OrderPlan(
    before: beforeIds,
    after: after,
    moves: moves,
    evalAfter: _evalsForOrder(set, after, byId, policyVersion),
    undoSnapshot: set,
    notice: notice,
  );
}

int _keyRank(String code) => switch (code) {
      'SET_KEY_SAME' => 4,
      'SET_KEY_RELATIVE' => 3,
      'SET_KEY_ADJACENT' => 2,
      'SET_KEY_PLUS7' => 1,
      _ => 0,
    };

/// F7 · Orden armónico greedy y estable. Devuelve un plan; NO lo aplica.
OrderPlan planHarmonicOrder(
  Set set, {
  Map<String, TrackFacts>? facts,
  String policyVersion = kSetPolicyVersion,
}) {
  final sorted = set.entries.toList()..sort((a, b) => a.order.compareTo(b.order));
  final byId = <String, TrackFacts>{
    for (final entry in sorted) entry.trackId: factsFromEntry(entry),
    ...?facts,
  };
  final ordered = sorted.map((entry) => entry.trackId).toList();
  if (ordered.length < 3) {
    return _buildPlan(set, ordered, byId, policyVersion);
  }
  final remaining = ordered.toList();
  final result = <String>[remaining.removeAt(0)];
  var notice = '';
  while (remaining.isNotEmpty) {
    final current = byId[result.last] ?? TrackFacts(trackId: result.last);
    var bestIndex = 0;
    var bestRank = -1;
    var bestBpm = double.negativeInfinity;
    for (var i = 0; i < remaining.length; i++) {
      final candidate = byId[remaining[i]] ?? TrackFacts(trackId: remaining[i]);
      final keyRank = _keyRank(_keyCodeOrReject(current, candidate));
      final bpmClose = current.bpm != null &&
              candidate.bpm != null &&
              current.bpm! > 0
          ? -(candidate.bpm! - current.bpm!).abs() / current.bpm!
          : double.negativeInfinity;
      final better = keyRank > bestRank ||
          (keyRank == bestRank && bpmClose > bestBpm) ||
          (keyRank == bestRank &&
              bpmClose == bestBpm &&
              ordered.indexOf(remaining[i]) < ordered.indexOf(remaining[bestIndex]));
      if (better || (bestRank == -1 && i == 0)) {
        bestRank = keyRank;
        bestBpm = bpmClose;
        bestIndex = i;
      }
    }
    if (bestRank == 0) {
      notice = 'Todas las vecindades son block: se conserva el orden original.';
      result.add(remaining.removeAt(0));
    } else {
      result.add(remaining.removeAt(bestIndex));
    }
  }
  return _buildPlan(set, result, byId, policyVersion, notice: notice.isEmpty ? null : notice);
}

String _keyCodeOrReject(TrackFacts a, TrackFacts b) {
  final keyA = camelotOf(a.key, scale: a.scale);
  final keyB = camelotOf(b.key, scale: b.scale);
  if (keyA == null || keyB == null) return 'SET_KEY_REJECT';
  return _keyCode(keyA, keyB);
}

/// F8 · Orden por energía (`up` por defecto, `down` explícito). No aplica.
OrderPlan planEnergyOrder(
  Set set, {
  String direction = 'up',
  Map<String, TrackFacts>? facts,
  String policyVersion = kSetPolicyVersion,
}) {
  final sorted = set.entries.toList()..sort((a, b) => a.order.compareTo(b.order));
  final byId = <String, TrackFacts>{
    for (final entry in sorted) entry.trackId: factsFromEntry(entry),
    ...?facts,
  };
  final descending = direction == 'down';
  final ordered = sorted.toList()
    ..sort((a, b) {
      final ea = byId[a.trackId]!.energy;
      final eb = byId[b.trackId]!.energy;
      if (ea == null && eb == null) return a.order.compareTo(b.order);
      if (ea == null) return 1;
      if (eb == null) return -1;
      final compared = descending ? eb.compareTo(ea) : ea.compareTo(eb);
      return compared != 0 ? compared : a.order.compareTo(b.order);
    });
  return _buildPlan(
      set, ordered.map((entry) => entry.trackId).toList(), byId, policyVersion);
}

/// Única escritura permitida: sustituye `entries` por `after` del plan.
///
/// Las notas de transición se reasocian por `track_id`, nunca por posición;
/// `in/out`, `energy_override` y notas de pista quedan intactos (I5).
Set applyOrderPlan(Set set, OrderPlan plan) {
  final byId = <String, SetEntry>{for (final entry in set.entries) entry.trackId: entry};
  final newEntries = <SetEntry>[];
  for (var i = 0; i < plan.after.length; i++) {
    final entry = byId[plan.after[i]];
    if (entry != null) newEntries.add(entry.copyWith(order: i + 1));
  }
  final notesByPair = <String, String>{};
  for (final transition in set.transitions) {
    final key = _trackPairKey(set, transition.fromOrder, transition.toOrder);
    if (transition.notes != null) notesByPair[key] = transition.notes!;
  }
  final overlapByPair = <String, Transition>{};
  for (final transition in set.transitions) {
    final key = _trackPairKey(set, transition.fromOrder, transition.toOrder);
    overlapByPair[key] = transition;
  }
  final newTransitions = <Transition>[];
  for (var i = 0; i + 1 < newEntries.length; i++) {
    final a = newEntries[i];
    final b = newEntries[i + 1];
    final key = '${a.trackId}>${b.trackId}';
    final old = overlapByPair[key];
    newTransitions.add(Transition(
      fromOrder: a.order,
      toOrder: b.order,
      kind: old?.kind ?? 'cut',
      overlapSec: old?.overlapSec ?? 0.0,
      notes: notesByPair[key],
      eval: plan.evalAfter.length > i
          ? plan.evalAfter[i]
          : CompatibilityEval.fromJson(const <String, dynamic>{}),
    ));
  }
  return set.copyWith(entries: newEntries, transitions: newTransitions);
}

// ---------------------------------------------------------------------------
// F9 · preescucha offline
// ---------------------------------------------------------------------------

/// Especificación pura de preescucha; la ejecución vive en el reproductor.
class PreviewSpec {
  const PreviewSpec({
    required this.available,
    required this.message,
    this.sourceA,
    this.fromA,
    this.toA,
    this.sourceB,
    this.fromB,
    this.durB,
    this.kind = 'cut',
    this.overlapSec = 0,
    this.fadeSec = 0.02,
    this.gainCurve = 'linear',
    this.reason = '',
    this.offline = true,
  });

  final bool available;
  final String message;
  final String? sourceA;
  final double? fromA;
  final double? toA;
  final String? sourceB;
  final double? fromB;
  final double? durB;
  final String kind;
  final double overlapSec;
  final double fadeSec;
  final String gainCurve;
  final String reason;
  final bool offline;
}

bool _isLocalPath(String path) =>
    path.isNotEmpty &&
    !path.contains('://') &&
    !path.startsWith('/') &&
    !path.split(RegExp(r'[/\\]')).contains('..');

PreviewSpec previewTransition(
  Set set, {
  required int fromOrder,
  double? tailSec,
  double? overlapOverride,
}) {
  final sorted = set.entries.toList()..sort((a, b) => a.order.compareTo(b.order));
  final index = sorted.indexWhere((entry) => entry.order == fromOrder);
  final transition = set.transitions.firstWhere(
    (item) => item.fromOrder == fromOrder,
    orElse: () => Transition(
      fromOrder: fromOrder,
      toOrder: fromOrder + 1,
      eval: CompatibilityEval.fromJson(const <String, dynamic>{}),
    ),
  );
  if (index < 0 || index + 1 >= sorted.length) {
    return const PreviewSpec(
        available: false, message: 'Sin vecino para preescuchar');
  }
  final a = sorted[index];
  final b = sorted[index + 1];
  if (a.file == null || b.file == null ||
      !_isLocalPath(a.file!) || !_isLocalPath(b.file!)) {
    return const PreviewSpec(
        available: false,
        message: 'Sin archivo local para preescuchar');
  }
  final overlap = overlapOverride ?? transition.overlapSec;
  final tail = tailSec ?? (overlap > 5 ? overlap : 5.0);
  final fade = transition.kind == 'crossfade' ? overlap : 0.02;
  return PreviewSpec(
    available: true,
    message: 'Preescucha offline del empalme',
    sourceA: a.file,
    fromA: a.outSec - tail < a.inSec ? a.inSec : a.outSec - tail,
    toA: a.outSec,
    sourceB: b.file,
    fromB: b.inSec,
    durB: overlap + fade,
    kind: transition.kind,
    overlapSec: overlap,
    fadeSec: fade,
    gainCurve: transition.kind == 'crossfade' ? 'equal-power' : 'linear',
    reason: transition.eval.explanation,
  );
}

// ---------------------------------------------------------------------------
// §9 · Exportación M3U / JSON y round-trip
// ---------------------------------------------------------------------------

String _safeRelativePath(String? path, String trackId) {
  if (path == null || path.isEmpty || !_isLocalPath(path)) {
    final clean = trackId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return '$clean.mp3';
  }
  return path;
}

/// M3U vainilla: una lista ordenada reproducible, sin directivas propias.
String exportSetM3u(Set set) {
  final buffer = StringBuffer()
    ..writeln('#EXTM3U')
    ..writeln('#PLAYLIST:${set.title}');
  final sorted = set.entries.toList()..sort((a, b) => a.order.compareTo(b.order));
  for (final entry in sorted) {
    buffer
      ..writeln('#EXTINF:${entry.segmentSecs.round()},${entry.title ?? entry.trackId}')
      ..writeln(_safeRelativePath(entry.file, entry.trackId));
  }
  return buffer.toString();
}

/// JSON `juicy-crush-set-v1`. Nunca modifica el set.
Map<String, dynamic> exportSetJson(Set set) {
  final entries = set.entries.toList()
    ..sort((a, b) => a.order.compareTo(b.order));
  final transitions = set.transitions.toList()
    ..sort((a, b) => a.fromOrder.compareTo(b.fromOrder));
  return <String, dynamic>{
    'format': kSetFormat,
    'id': set.id,
    'title': set.title,
    'policy_version': set.policyVersion,
    'created_at': set.createdAt,
    'updated_at': set.updatedAt,
    'entries': entries.map((entry) => entry.toJson()).toList(),
    'transitions': transitions.map((transition) => transition.toJson()).toList(),
    'total_duration_sec': setDuration(set),
    'notes': set.notes,
  };
}

/// Resultado de importación: set más avisos por campos desconocidos.
class SetImportResult {
  const SetImportResult(this.set, this.warnings);

  final Set set;
  final List<String> warnings;
}

const List<String> _knownTopLevelFields = <String>[
  'format',
  'id',
  'title',
  'policy_version',
  'created_at',
  'updated_at',
  'entries',
  'transitions',
  'total_duration_sec',
  'notes',
];

/// Importa JSON portable. Formato desconocido → excepción sin borrar nada.
SetImportResult importSetResult(String text) {
  final decoded = jsonDecode(text);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('No se puede importar este set');
  }
  if (decoded['format'] != kSetFormat) {
    throw const FormatException('No se puede importar este set');
  }
  final warnings = <String>[];
  for (final key in decoded.keys) {
    if (!_knownTopLevelFields.contains(key)) {
      warnings.add('campo desconocido ignorado: $key');
    }
  }
  final entries = (decoded['entries'] as List? ?? const <dynamic>[])
      .whereType<Map<String, dynamic>>()
      .map(SetEntry.fromJson)
      .toList();
  final transitions = (decoded['transitions'] as List? ?? const <dynamic>[])
      .whereType<Map<String, dynamic>>()
      .map(Transition.fromJson)
      .toList();
  var set = Set(
    id: decoded['id']?.toString() ?? '',
    title: decoded['title']?.toString() ?? 'Sin título',
    createdAt: (decoded['created_at'] as num?)?.toInt() ?? 0,
    updatedAt: (decoded['updated_at'] as num?)?.toInt() ?? 0,
    entries: entries,
    transitions: transitions,
    notes: decoded['notes']?.toString(),
    policyVersion:
        decoded['policy_version']?.toString() ?? kSetPolicyVersion,
  );
  if (set.policyVersion != kSetPolicyVersion) {
    // Política distinta: recalcular eval, conservar notas y puntos (I5/I6).
    warnings.add('política ${set.policyVersion} distinta: eval recalculada');
    set = recomputeEvals(set);
  }
  return SetImportResult(set, warnings);
}

/// Atajo sin avisos; para inspeccionarlos usa [importSetResult].
Set importSetJson(String text) => importSetResult(text).set;
