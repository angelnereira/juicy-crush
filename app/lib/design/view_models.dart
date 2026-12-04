// Modelos de vista planos, sin BD ni red: los componentes `dj_*` sólo leen
// estos tipos y los agentes 7 y 10 los construyen desde sus propias entidades.
// Fuentes: docs/f1/03-sistema-diseno.md:52-181; docs/f1/08-contrato-sets.md:25-48.
import 'package:flutter/foundation.dart';

import 'tokens.g.dart';

/// Procedencia visible por campo (`docs/f0/04-datos.md:255-275`).
enum ProvenanceKind { manual, archivo, analizado, online }

extension ProvenanceKindX on ProvenanceKind {
  String get label => switch (this) {
        ProvenanceKind.manual => 'Manual',
        ProvenanceKind.archivo => 'Archivo',
        ProvenanceKind.analizado => 'Analizado',
        ProvenanceKind.online => 'Online',
      };
}

class Provenance {
  const Provenance(this.kind, {this.date, this.confidence});

  final ProvenanceKind kind;
  final DateTime? date;
  final double? confidence;

  /// `Manual · 01 dic` / `Analizado · 0,72`.
  String get label {
    final buffer = StringBuffer(kind.label);
    if (confidence != null) {
      buffer.write(' · ${_decimal(confidence!)}');
    } else if (date != null) {
      buffer.write(' · ${_shortDate(date!)}');
    }
    return buffer.toString();
  }

  bool get isManual => kind == ProvenanceKind.manual;
  bool get lowConfidence =>
      confidence != null && confidence! < GeneratedTokens.confidenceWarnBelow;
}

String _decimal(double value) => value.toStringAsFixed(2).replaceFirst('.', ',');

String shortDate(DateTime date) => _shortDate(date);

String _shortDate(DateTime date) {
  const months = <String>[
    'ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
  ];
  return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]}';
}

/// Código + nombre musical. El texto es obligatorio; el tono es decorativo.
class CamelotKey {
  const CamelotKey(this.code, this.name);

  final String code;
  final String? name;

  /// `8A · Am`; si no hay nombre: `8A · tonalidad sin nombre`.
  String get display => '$code · ${name ?? 'tonalidad sin nombre'}';

  @override
  String toString() => display;
}

enum MetricKind { bpm, key, energy, duration }

/// Valor tipado de un chip. `null` en el campo relevante = «Por completar».
class MetricValue {
  const MetricValue._({
    required this.kind,
    this.number,
    this.camelotKey,
    this.duration,
  });

  factory MetricValue.bpm(int value) =>
      MetricValue._(kind: MetricKind.bpm, number: value.toDouble());
  factory MetricValue.key(CamelotKey key) =>
      MetricValue._(kind: MetricKind.key, camelotKey: key);
  factory MetricValue.energy(int value0to100) =>
      MetricValue._(kind: MetricKind.energy, number: value0to100.toDouble());
  factory MetricValue.duration(Duration value) =>
      MetricValue._(kind: MetricKind.duration, duration: value);

  factory MetricValue.missing(MetricKind kind) => MetricValue._(kind: kind);

  final MetricKind kind;
  final double? number;
  final CamelotKey? camelotKey;
  final Duration? duration;

  bool get isMissing => switch (kind) {
        MetricKind.bpm || MetricKind.energy => number == null,
        MetricKind.key => camelotKey == null,
        MetricKind.duration => duration == null,
      };

  /// Texto completo, siempre con unidad o contexto (AC-11).
  String get display {
    if (isMissing) return 'Por completar';
    return switch (kind) {
      MetricKind.bpm => '${number!.toInt()} BPM',
      MetricKind.key => camelotKey!.display,
      MetricKind.energy => 'Energía ${number!.toInt()}/100',
      MetricKind.duration => _clock(duration!),
    };
  }
}

String _clock(Duration d) {
  final minutes = d.inMinutes.toString();
  final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

enum SelectionMode { normal, selection, reordering }

class TrackView {
  const TrackView({
    required this.id,
    required this.title,
    this.artist,
    this.duration,
    this.bpm,
    this.camelotKey,
    this.energy0to100,
    this.artworkPath,
    this.provenance = const <String, Provenance>{},
    this.metadataLoading = false,
  });

  final String id;
  final String title;
  final String? artist;
  final Duration? duration;
  final int? bpm;
  final CamelotKey? camelotKey;
  final int? energy0to100;
  final String? artworkPath;
  final Map<String, Provenance> provenance;
  final bool metadataLoading;

  List<MetricValue> get metrics => <MetricValue>[
        bpm == null ? MetricValue.missing(MetricKind.bpm) : MetricValue.bpm(bpm!),
        camelotKey == null
            ? MetricValue.missing(MetricKind.key)
            : MetricValue.key(camelotKey!),
        energy0to100 == null
            ? MetricValue.missing(MetricKind.energy)
            : MetricValue.energy(energy0to100!),
        duration == null
            ? MetricValue.missing(MetricKind.duration)
            : MetricValue.duration(duration!),
      ];
}

class CueMarker {
  const CueMarker({
    required this.index,
    required this.position,
    this.name,
    this.provenance,
  });

  /// 1..4 → A..D.
  final int index;
  final Duration position;
  final String? name;
  final Provenance? provenance;

  String get letter => String.fromCharCode('A'.codeUnitAt(0) + index - 1);
  String get label => name ?? 'Marcador $letter';
  String get semanticLabel => '$letter · $label · ${_clock(position)}';
}

class WaveformData {
  const WaveformData({
    this.peaks = const <double>[],
    this.illustrative = true,
    this.analyzing = false,
    this.progress = 0,
  });

  /// Valores -1..1. Vacío ⇒ barra ilustrativa etiquetada, nunca falsa onda.
  final List<double> peaks;
  final bool illustrative;
  final bool analyzing;
  final double progress;

  bool get hasRealPeaks => peaks.isNotEmpty && !illustrative;
}

class SetEntryView {
  const SetEntryView({
    required this.trackId,
    required this.title,
    required this.order,
    required this.inSec,
    required this.outSec,
    this.artist,
    this.bpm,
    this.camelotKey,
    this.energy,
    this.notes,
    this.artworkPath,
  });

  final String trackId;
  final String title;
  final String? artist;
  final int order;
  final int inSec;
  final int outSec;
  final int? bpm;
  final CamelotKey? camelotKey;

  /// Escala canónica del contrato de sets (1–10, bajo puerta D8).
  final double? energy;
  final String? notes;
  final String? artworkPath;
}

enum SetCompatStatus { ok, warn, block, unknown }

extension SetCompatStatusX on SetCompatStatus {
  String get label => switch (this) {
        SetCompatStatus.ok => 'compatible',
        SetCompatStatus.warn => 'advertencia',
        SetCompatStatus.block => 'incompatible',
        SetCompatStatus.unknown => 'sin verificar',
      };
}

class TransitionEvalView {
  const TransitionEvalView({
    required this.status,
    required this.reasonCodes,
    required this.explanation,
    required this.policyVersion,
    this.deltaBpm,
    this.keyFrom,
    this.keyTo,
    this.energyFrom,
    this.energyTo,
    this.gates = const <String>[],
  });

  final SetCompatStatus status;
  final double? deltaBpm;
  final CamelotKey? keyFrom;
  final CamelotKey? keyTo;
  final double? energyFrom;
  final double? energyTo;
  final List<String> reasonCodes;
  final String explanation;
  final String policyVersion;
  final List<String> gates;

  /// +7 queda `warn` con gate D8: nunca se muestra como compatible.
  bool get pendingHumanGate =>
      gates.contains('D8') || reasonCodes.contains('SET_KEY_PLUS7');

  String get headline {
    if (pendingHumanGate) return 'Revisar auditivamente · pendiente de D8';
    return status.label;
  }
}

class SetView {
  const SetView({
    required this.id,
    required this.title,
    required this.entries,
    this.policyVersion = 'set-compat-v1',
  });

  final String id;
  final String title;
  final List<SetEntryView> entries;
  final String policyVersion;
}

enum JobStatus { queued, running, partial, done, failed, cancelled }

extension JobStatusX on JobStatus {
  String get label => switch (this) {
        JobStatus.queued => 'En cola',
        JobStatus.running => 'Importando',
        JobStatus.partial => 'Progreso parcial',
        JobStatus.done => 'Importación terminada',
        JobStatus.failed => 'Importación con errores',
        JobStatus.cancelled => 'Importación cancelada',
      };
}

class JobView {
  const JobView({
    required this.id,
    required this.status,
    required this.completed,
    required this.total,
    this.title,
    this.reason,
    this.startedAt,
    this.conflict = false,
  });

  final String id;
  final JobStatus status;
  final int completed;
  final int total;
  final String? title;
  final String? reason;
  final DateTime? startedAt;

  /// El dato manual gana; se explica, no se sobrescribe.
  final bool conflict;

  /// «3 de 12», siempre determinado (AC-16).
  String get progressLabel => '$completed de $total';

  double get progress => total <= 0 ? 0 : completed / total;

  bool get isTerminal => switch (status) {
        JobStatus.done || JobStatus.failed || JobStatus.cancelled => true,
        _ => false,
      };

  /// Cancelación sólo después de 500 ms y nunca en estado terminal
  /// (`docs/f1/06-contrato-jobs.md:41-47`).
  bool get canCancel {
    if (isTerminal || status == JobStatus.queued || startedAt == null) {
      return false;
    }
    return DateTime.now().difference(startedAt!).inMilliseconds >=
        GeneratedTokens.jobCancelAfterMs;
  }
}

class BatchAction {
  const BatchAction({required this.id, required this.label});

  final String id;
  final String label;
}

class BannerAction {
  const BannerAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;
}

enum BannerKind { info, success, warning, error }

enum EditorSection { identity, dj, markers, tags, notes, file }

extension EditorSectionX on EditorSection {
  String get label => switch (this) {
        EditorSection.identity => 'Identidad',
        EditorSection.dj => 'DJ',
        EditorSection.markers => 'Marcadores',
        EditorSection.tags => 'Etiquetas',
        EditorSection.notes => 'Notas',
        EditorSection.file => 'Archivo',
      };
}

enum EditorState { clean, dirty, saving, saved, conflict, error }

class FieldAssertion {
  const FieldAssertion({
    required this.section,
    required this.label,
    required this.value,
    this.provenance,
    this.editable = true,
  });

  final EditorSection section;
  final String label;
  final String value;
  final Provenance? provenance;
  final bool editable;

  String get provenanceLabel => provenance?.label ?? 'Sin procedencia';
}

class UndoStack {
  UndoStack({this.onUndo, this.canUndo = false});

  final VoidCallback? onUndo;
  final bool canUndo;
}
