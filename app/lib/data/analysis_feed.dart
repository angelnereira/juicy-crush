// F2 wave 2 · feed de análisis 100 % local (sin red).
// Los picos de onda se guardan como aserciones append-only del campo v2
// `waveform` (no se materializa en `field_effective`). La UI debe mostrar
// «Ilustrativa» cuando `waveformIsReal == false`; nunca inventar picos.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'api.dart';
import 'assertions.dart' show applyAssertionInTx;
import 'db/database.dart';
import 'models.dart';

/// Contrato expuesto al editor/onda. `analysis-feed/v1` es texto abierto.
const String kAnalysisFeedContract = 'analysis-feed/v1';

/// Extensión v2 del esquema v1: campo append-only, sin `field_effective`.
const String kWaveformField = 'waveform';

class FeedValue<T> {
  const FeedValue({
    this.value,
    required this.origin,
    required this.confidence,
  });

  final T? value;
  final String origin;
  final double confidence;

  bool get isUser => origin == 'user';
  bool get isTrustworthy => value != null && (origin == 'user' || confidence >= 0.6);
}

class FeedMarker {
  const FeedMarker({
    required this.markerId,
    required this.positionMs,
    this.slot,
    this.label,
    required this.origin,
    required this.confidence,
  });

  final String markerId;
  final int positionMs;
  final int? slot;
  final String? label;
  final String? origin;
  final double? confidence;
}

class TrackAnalysis {
  const TrackAnalysis({
    required this.trackId,
    required this.bpm,
    required this.musicalKey,
    required this.energy,
    required this.notes,
    required this.cuePoints,
    required this.peaks,
    required this.waveformConfidence,
    required this.waveformOrigin,
    required this.waveformIsReal,
    required this.markers,
    required this.localReady,
    required this.downloadedSha256,
  });

  final String trackId;
  final FeedValue<num> bpm;
  final FeedValue<String> musicalKey;
  final FeedValue<num> energy;
  final FeedValue<String> notes;
  final FeedValue<List<dynamic>> cuePoints;
  /// Pairs `[min, max]` normalizados a `[-1, 1]`. Vacío = onda ilustrativa.
  final List<List<double>> peaks;
  final double waveformConfidence;
  final String waveformOrigin;
  final bool waveformIsReal;
  final List<FeedMarker> markers;
  final bool localReady;
  final String? downloadedSha256;

  String get waveformLabel => waveformIsReal ? 'real' : 'Ilustrativa';
}

class AnalysisFeed {
  const AnalysisFeed({
    required this.contract,
    required this.generatedAt,
    required this.tracks,
  });

  final String contract;
  final int generatedAt;
  final List<TrackAnalysis> tracks;

  int get realPeaksCount => tracks.where((t) => t.waveformIsReal).length;
  int get illustrativeCount => tracks.length - realPeaksCount;
}

class SidecarImportResult {
  const SidecarImportResult({
    required this.appliedFields,
    required this.appliedPeaks,
    required this.skipped,
    required this.manualWins,
  });

  final int appliedFields;
  final int appliedPeaks;
  final int skipped;
  final int manualWins;
}

/// Extensiones de análisis sobre la fachada wave 1. Importar este archivo
/// explícitamente (`data.dart` no se modifica en esta ola).
extension AnalysisFeedApi on LocalDataApi {
  Future<AnalysisFeed> analysisFeed(List<String> trackIds) =>
      readAnalysisFeed(db, trackIds);

  /// Persiste sidecars `analysis-contract/v1` ya leídos del dispositivo.
  Future<SidecarImportResult> ingestSidecars(
    Map<String, String> sidecars, {
    String origin = 'analysis',
  }) =>
      ingestSidecarsInto(db, sidecars, origin: origin);

  /// Guarda picos reales. Con `origin='user'` gana siempre; con otro origen,
  /// si ya hay picos manuales se registra `conflict_event` y no se sobrescribe.
  Future<int> storeWaveformPeaks({
    required String trackId,
    required List<List<double>> peaks,
    required int observedAt,
    String origin = 'analysis',
    double confidence = 1.0,
    int? buckets,
    int? sampleRate,
    String? inputSha256,
  }) =>
      storeWaveformPeaksInto(
        db,
        trackId: trackId,
        peaks: peaks,
        observedAt: observedAt,
        origin: origin,
        confidence: confidence,
        buckets: buckets,
        sampleRate: sampleRate,
        inputSha256: inputSha256,
      );
}

/// Lee todo lo que la onda/editor necesita de drift. Sin HTTP, sin `stat`.
Future<AnalysisFeed> readAnalysisFeed(
  LocalDatabase db,
  List<String> trackIds,
) async {
  final unique = trackIds.toSet().toList();
  if (unique.isEmpty) {
    return AnalysisFeed(
        contract: kAnalysisFeedContract,
        generatedAt: DateTime.now().millisecondsSinceEpoch,
        tracks: const <TrackAnalysis>[]);
  }

  final effective = await (db.select(db.fieldEffective)
        ..where((e) => e.trackId.isIn(unique)))
    .get();
  final markers = await (db.select(db.markers)
        ..where((m) => m.trackId.isIn(unique))
        ..orderBy([(m) => OrderingTerm.asc(m.positionMs)]))
    .get();
  final downloads = await (db.select(db.downloadedFile)
        ..where((d) => d.trackId.isIn(unique)))
    .get();
  final waveforms = await (db.select(db.fieldAssertion)
        ..where((a) =>
            a.field.equals(kWaveformField) &
            a.superseded.equals(0) &
            a.trackId.isIn(unique))
        ..orderBy([(a) => OrderingTerm.desc(a.observedAt)]))
    .get();

  final effByTrack = <String, Map<String, dynamic>>{};
  for (final row in effective) {
    final map = effByTrack.putIfAbsent(row.trackId, () => <String, dynamic>{});
    map[row.field] = row;
  }
  final markerByTrack = <String, List<FeedMarker>>{};
  for (final m in markers) {
    markerByTrack.putIfAbsent(m.trackId, () => <FeedMarker>[]).add(FeedMarker(
          markerId: m.markerId,
          positionMs: m.positionMs,
          slot: m.slot,
          label: m.label,
          origin: m.origin,
          confidence: m.confidence,
        ));
  }
  final downloadByTrack = {
    for (final d in downloads) d.trackId: d,
  };
  final waveformByTrack = <String, dynamic>{};
  for (final a in waveforms) {
    // Ya vienen ordenados por observed_at DESC; el primero es el vigente.
    waveformByTrack.putIfAbsent(a.trackId, () => a);
  }

  final tracks = <TrackAnalysis>[];
  for (final id in unique) {
    final eff = effByTrack[id] ?? const <String, dynamic>{};
    final wave = waveformByTrack[id] as FieldAssertionData?;
    final peaks = wave == null ? <List<double>>[] : _decodePeaks(wave.valueJson);
    final waveConfidence = wave?.confidence ?? 0.0;
    final download = downloadByTrack[id];
    tracks.add(TrackAnalysis(
      trackId: id,
      bpm: _numValue(eff['bpm'] as FieldEffectiveData?),
      musicalKey: _stringValue(eff['musical_key'] as FieldEffectiveData?),
      energy: _numValue(eff['energy'] as FieldEffectiveData?),
      notes: _stringValue(eff['notes'] as FieldEffectiveData?),
      cuePoints: _listValue(eff['cue_points'] as FieldEffectiveData?),
      peaks: peaks,
      waveformConfidence: waveConfidence,
      waveformOrigin: wave?.origin ?? 'none',
      waveformIsReal: peaks.isNotEmpty && waveConfidence > 0,
      markers: markerByTrack[id] ?? const <FeedMarker>[],
      localReady: download != null &&
          download.status == 'present' &&
          download.sha256 != null,
      downloadedSha256: download?.sha256,
    ));
  }

  return AnalysisFeed(
    contract: kAnalysisFeedContract,
    generatedAt: DateTime.now().millisecondsSinceEpoch,
    tracks: tracks,
  );
}

FeedValue<num> _numValue(FieldEffectiveData? row) {
  if (row == null || row.valueJson == null) {
    return FeedValue(origin: 'none', confidence: 0);
  }
  final decoded = jsonDecode(row.valueJson!);
  if (decoded is! num) return FeedValue(origin: row.origin, confidence: row.confidence);
  return FeedValue(value: decoded, origin: row.origin, confidence: row.confidence);
}

FeedValue<String> _stringValue(FieldEffectiveData? row) {
  if (row == null || row.valueJson == null) {
    return FeedValue(origin: 'none', confidence: 0);
  }
  final decoded = jsonDecode(row.valueJson!);
  if (decoded is! String) {
    return FeedValue(origin: row.origin, confidence: row.confidence);
  }
  return FeedValue(value: decoded, origin: row.origin, confidence: row.confidence);
}

FeedValue<List<dynamic>> _listValue(FieldEffectiveData? row) {
  if (row == null || row.valueJson == null) {
    return FeedValue(origin: 'none', confidence: 0);
  }
  final decoded = jsonDecode(row.valueJson!);
  if (decoded is! List) {
    return FeedValue(origin: row.origin, confidence: row.confidence);
  }
  return FeedValue(value: decoded, origin: row.origin, confidence: row.confidence);
}

List<List<double>> _decodePeaks(String? raw) {
  if (raw == null) return const <List<double>>[];
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return const <List<double>>[];
  }
  final source = decoded is Map<String, dynamic> ? decoded['peaks'] : decoded;
  if (source is! List) return const <List<double>>[];
  final out = <List<double>>[];
  for (final pair in source) {
    if (pair is! List || pair.length < 2) continue;
    final min = (pair[0] as num).toDouble().clamp(-1.0, 1.0);
    final max = (pair[1] as num).toDouble().clamp(-1.0, 1.0);
    out.add(<double>[min, max]);
  }
  return out;
}

/// Inserta o actualiza picos. Devuelve 1 si se aplicó, 0 si manual ganó.
Future<int> storeWaveformPeaksInto(
  LocalDatabase db, {
  required String trackId,
  required List<List<double>> peaks,
  required int observedAt,
  String origin = 'analysis',
  double confidence = 1.0,
  int? buckets,
  int? sampleRate,
  String? inputSha256,
}) async {
  return db.transaction(() async {
    final track = await (db.select(db.tracks)
          ..where((t) => t.trackId.equals(trackId)))
        .getSingleOrNull();
    if (track == null) throw StateError('track_not_found: $trackId');
    if (!kAssertionOrigins.contains(origin)) {
      throw ArgumentError.value(origin, 'origin', 'origen no permitido');
    }
    if (confidence < 0 || confidence > 1) {
      throw ArgumentError.value(confidence, 'confidence', 'debe estar en 0..1');
    }
    if (peaks.isEmpty) return 0;

    final payload = <String, Object?>{
      'peaks': peaks,
      'buckets': buckets ?? peaks.length,
      'sample_rate': sampleRate,
      'input_sha256': inputSha256,
    };
    final payloadJson = jsonEncode(payload);
    final assertionId = sha256.convert(utf8.encode(
      '$trackId|$kWaveformField|$origin|$observedAt|$payloadJson|null',
    )).toString();

    final duplicate = await (db.select(db.fieldAssertion)
          ..where((a) => a.assertionId.equals(assertionId)))
        .getSingleOrNull();
    if (duplicate != null) return 0;

    final manual = await (db.select(db.fieldAssertion)
          ..where((a) =>
              a.trackId.equals(trackId) &
              a.field.equals(kWaveformField) &
              a.origin.equals('user') &
              a.superseded.equals(0)))
      .get();
    final now = DateTime.now().millisecondsSinceEpoch;
    var applied = 0;
    var superseded = 0;
    if (manual.isNotEmpty && origin != 'user') {
      superseded = 1;
      await _waveformConflict(
        db,
        trackId: trackId,
        winnerIds: manual.map((m) => m.assertionId).toList(),
        loserId: assertionId,
        detectedAt: now,
      );
    } else {
      applied = 1;
      if (origin == 'user') {
        for (final old in manual) {
          await (db.update(db.fieldAssertion)
                ..where((a) => a.assertionId.equals(old.assertionId)))
              .write(const FieldAssertionCompanion(superseded: Value(1)));
        }
        if (manual.isNotEmpty) {
          await _waveformConflict(
            db,
            trackId: trackId,
            winnerIds: [assertionId],
            loserIds: manual.map((m) => m.assertionId).toList(),
            detectedAt: now,
          );
        }
      }
    }

    await db.into(db.fieldAssertion).insert(FieldAssertionCompanion.insert(
          assertionId: assertionId,
          trackId: trackId,
          field: kWaveformField,
          valueJson: Value(payloadJson),
          origin: origin,
          confidence: origin == 'user' ? 1.0 : confidence,
          observedAt: observedAt,
          superseded: Value(superseded),
          createdAt: now,
        ));
    return applied;
  });
}

Future<void> _waveformConflict(
  LocalDatabase db, {
  required String trackId,
  required List<String> winnerIds,
  String? loserId,
  List<String>? loserIds,
  required int detectedAt,
}) async {
  final losers = loserIds ?? (loserId == null ? <String>[] : <String>[loserId]);
  final id = sha256.convert(utf8.encode(
    '$trackId|$kWaveformField|${winnerIds.join(',')}|${losers.join(',')}|$detectedAt',
  )).toString();
  await db.into(db.conflictEvent).insert(ConflictEventCompanion.insert(
        conflictId: id,
        trackId: Value(trackId),
        field: const Value(kWaveformField),
        winnerAssertionId: Value(winnerIds.isEmpty ? null : winnerIds.first),
        loserAssertionIds: Value(jsonEncode(losers)),
        reason: 'manual_wins',
        detectedAt: detectedAt,
        resolved: const Value(1),
        resolution: const Value('kept_manual'),
        resolvedBy: const Value('user'),
        resolvedAt: Value(detectedAt),
      ));
}

/// Importa sidecars leídos del dispositivo, sin red. Aplica los campos
/// whitelist mediante `applyAssertionInTx` (manual gana siempre) y los picos
/// como aserción `waveform` append-only.
Future<SidecarImportResult> ingestSidecarsInto(
  LocalDatabase db,
  Map<String, String> sidecars, {
  String origin = 'analysis',
}) async {
  return db.transaction(() async {
    var appliedFields = 0;
    var appliedPeaks = 0;
    var skipped = 0;
    var manualWins = 0;
    final now = DateTime.now().millisecondsSinceEpoch;

    for (final entry in sidecars.entries) {
      Object? decoded;
      try {
        decoded = jsonDecode(entry.value);
      } on FormatException {
        skipped++;
        continue;
      }
      if (decoded is! Map<String, dynamic>) {
        skipped++;
        continue;
      }
      final trackId = (decoded['track_id'] ?? decoded['id'])?.toString();
      if (trackId == null || trackId.isEmpty) {
        skipped++;
        continue;
      }
      final exists = await (db.select(db.tracks)
            ..where((t) => t.trackId.equals(trackId)))
          .getSingleOrNull();
      if (exists == null) {
        skipped++;
        continue;
      }
      final fields = decoded['fields'];
      if (fields is! Map<String, dynamic>) {
        skipped++;
        continue;
      }
      final computedAt =
          (decoded['computed_at'] as num?)?.toInt() ?? now;
      final inputSha256 = decoded['input_sha256'] as String?;
      final observedAt =
          (decoded['provenance'] is Map<String, dynamic> &&
                  decoded['provenance']['observed_at'] is num)
              ? (decoded['provenance']['observed_at'] as num).toInt()
              : computedAt;

      for (final fieldName in const ['bpm', 'musical_key', 'energy']) {
        final raw = fields[fieldName];
        if (raw is! Map<String, dynamic> || raw['value'] == null) continue;
        var value = raw['value'];
        var field = fieldName;
        if (fieldName == 'musical_key' && value is Map<String, dynamic>) {
          value = value['camelot'] ?? value['musical'];
          field = 'musical_key';
        }
        final confidence = (raw['confidence'] as num?)?.toDouble() ?? 0.5;
        final outcome = await applyAssertionInTx(
          db,
          AssertionInput(
            trackId: trackId,
            field: field,
            value: value,
            origin: origin,
            confidence: confidence,
            observedAt: observedAt,
          ),
        );
        if (outcome.applied) {
          appliedFields++;
        } else if (outcome.reason == 'manual_wins') {
          manualWins++;
        }
      }

      final waveform = fields['waveform'];
      if (waveform is Map<String, dynamic> &&
          waveform['value'] is Map<String, dynamic>) {
        final waveValue = waveform['value'] as Map<String, dynamic>;
        final rawPeaks = waveValue['peaks'];
        if (rawPeaks is List && rawPeaks.isNotEmpty) {
          final peaks = <List<double>>[];
          for (final pair in rawPeaks) {
            if (pair is List && pair.length >= 2) {
              peaks.add(<double>[
                (pair[0] as num).toDouble().clamp(-1.0, 1.0),
                (pair[1] as num).toDouble().clamp(-1.0, 1.0),
              ]);
            }
          }
          final applied = await storeWaveformPeaksInto(
            db,
            trackId: trackId,
            peaks: peaks,
            observedAt: observedAt,
            origin: origin,
            confidence:
                (waveform['confidence'] as num?)?.toDouble() ?? 1.0,
            buckets: (waveValue['buckets'] as num?)?.toInt(),
            sampleRate: (waveValue['sample_rate'] as num?)?.toInt(),
            inputSha256: inputSha256,
          );
          applied == 1 ? appliedPeaks++ : manualWins++;
        }
      }
    }
    return SidecarImportResult(
      appliedFields: appliedFields,
      appliedPeaks: appliedPeaks,
      skipped: skipped,
      manualWins: manualWins,
    );
  });
}
