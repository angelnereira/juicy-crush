// F2 wave 1 · núcleo de precedencia por campo (docs/f1/04-esquema-drift.md §4).
// Todas las escrituras de `field_effective` pasan por `applyAssertionInTx`.
// `origin=user` gana siempre; los perdedores se conservan como auditoría.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'db/database.dart';
import 'models.dart';

/// Aplica una aserción DENTRO de una transacción ya abierta.
///
/// Lanza [ArgumentError] si el campo/origen/confianza no son válidos y
/// [StateError] (`track_not_found`) si el track no existe.
Future<AssertionOutcome> applyAssertionInTx(
  LocalDatabase db,
  AssertionInput input,
) async {
  if (!kAssertionFields.contains(input.field)) {
    throw ArgumentError.value(input.field, 'field', 'campo fuera de whitelist');
  }
  if (!kAssertionOrigins.contains(input.origin)) {
    throw ArgumentError.value(input.origin, 'origin', 'origen no permitido');
  }
  if (input.confidence < 0 || input.confidence > 1) {
    throw ArgumentError.value(input.confidence, 'confidence', 'debe estar en 0..1');
  }

  final track = await (db.select(db.tracks)
        ..where((t) => t.trackId.equals(input.trackId)))
      .getSingleOrNull();
  if (track == null) {
    throw StateError('track_not_found: ${input.trackId}');
  }

  final duplicate = await (db.select(db.fieldAssertion)
        ..where((a) => a.assertionId.equals(input.assertionId)))
      .getSingleOrNull();
  if (duplicate != null) {
    return AssertionOutcome(
      assertionId: input.assertionId,
      applied: false,
      reason: 'duplicate',
    );
  }

  final now = DateTime.now().millisecondsSinceEpoch;
  final effectiveConfidence = input.origin == 'user' ? 1.0 : input.confidence;
  final previous = await (db.select(db.fieldEffective)
        ..where((e) => e.trackId.equals(input.trackId) & e.field.equals(input.field)))
      .getSingleOrNull();
  final snapshot = previous == null
      ? null
      : EffectiveSnapshot(
          assertionId: previous.assertionId,
          valueJson: previous.valueJson,
          origin: previous.origin,
          confidence: previous.confidence,
        );

  FieldAssertionData? previousAssertion;
  if (previous?.assertionId != null) {
    previousAssertion = await (db.select(db.fieldAssertion)
          ..where((a) => a.assertionId.equals(previous!.assertionId!)))
        .getSingleOrNull();
  }

  String? outcomeReason;
  Map<String, Object?>? suggestion;
  var applyToEffective = false;
  var newSuperseded = 0;

  if (input.origin == 'user') {
    applyToEffective = true;
    outcomeReason = previous == null ? 'manual_wins' : 'manual_wins';
  } else if (previous?.origin == 'user' ||
      (input.origin == 'analysis' && kUserDomainFields.contains(input.field))) {
    // Manual gana siempre; notes/cue_points son dominio usuario.
    newSuperseded = 1;
    outcomeReason = 'manual_wins';
    suggestion = <String, Object?>{
      'value': jsonDecode(input.valueJson),
      'origin': input.origin,
      'confidence': input.confidence,
    };
  } else if (input.baseVersion != null &&
      previousAssertion?.baseVersion != null &&
      input.baseVersion != previousAssertion!.baseVersion) {
    newSuperseded = 1;
    outcomeReason = 'version_mismatch';
  } else if (previous == null) {
    applyToEffective = true;
  } else {
    final newPriority = originPriority(input.origin, input.confidence);
    final oldPriority = originPriority(previous.origin, previous.confidence);
    final wins = newPriority < oldPriority ||
        (newPriority == oldPriority &&
            input.observedAt > (previousAssertion?.observedAt ?? 0));
    if (wins) {
      applyToEffective = true;
    } else {
      newSuperseded = 1;
    }
    outcomeReason = _reasonFor(
      winnerOrigin: wins ? input.origin : previous.origin,
      winnerConfidence: wins ? input.confidence : previous.confidence,
      loserOrigin: wins ? previous.origin : input.origin,
      loserConfidence: wins ? previous.confidence : input.confidence,
    );
  }

  await db.into(db.fieldAssertion).insert(
        FieldAssertionCompanion.insert(
          assertionId: input.assertionId,
          trackId: input.trackId,
          field: input.field,
          valueJson: Value(input.valueJson),
          origin: input.origin,
          confidence: effectiveConfidence,
          observedAt: input.observedAt,
          deviceId: Value(input.deviceId),
          baseVersion: Value(input.baseVersion),
          superseded: Value(newSuperseded),
          createdAt: now,
        ),
      );

  if (previous != null && outcomeReason != null) {
    await _writeConflict(
      db,
      trackId: input.trackId,
      field: input.field,
      winnerAssertionId:
          applyToEffective ? input.assertionId : previous.assertionId,
      loserAssertionId:
          applyToEffective ? previous.assertionId : input.assertionId,
      loserValueJson: applyToEffective ? previous.valueJson : input.valueJson,
      reason: outcomeReason,
      detectedAt: now,
      resolvedBy: outcomeReason == 'manual_wins' ? 'user' : null,
    );
  }

  if (applyToEffective) {
    if (previous?.assertionId != null) {
      await (db.update(db.fieldAssertion)
            ..where((a) => a.assertionId.equals(previous!.assertionId!)))
          .write(const FieldAssertionCompanion(superseded: Value(1)));
    }
    await db.into(db.fieldEffective).insert(
          FieldEffectiveData(
            trackId: input.trackId,
            field: input.field,
            valueJson: input.valueJson,
            origin: input.origin,
            confidence: effectiveConfidence,
            assertionId: input.assertionId,
            updatedAt: now,
          ),
          mode: InsertMode.insertOrReplace,
        );
    await (db.update(db.tracks)..where((t) => t.trackId.equals(input.trackId)))
        .write(TracksCompanion(
      ftsDirty: const Value(1),
      completenessDirty: const Value(1),
      updatedAt: Value(now),
      userEditedAt: input.origin == 'user' ? Value(now) : const Value.absent(),
    ));
  }

  return AssertionOutcome(
    assertionId: input.assertionId,
    applied: applyToEffective,
    reason: outcomeReason ?? (applyToEffective ? 'applied' : 'superseded'),
    suggestion: suggestion,
    previous: snapshot,
  );
}

String _reasonFor({
  required String winnerOrigin,
  required double winnerConfidence,
  required String loserOrigin,
  required double loserConfidence,
}) {
  if (loserOrigin == 'analysis' && loserConfidence < 0.8) {
    return 'low_confidence_demoted';
  }
  if (winnerOrigin == 'user' || loserOrigin == 'user') return 'manual_wins';
  return 'higher_priority';
}

Future<void> _writeConflict(
  LocalDatabase db, {
  required String trackId,
  required String? field,
  required String? winnerAssertionId,
  required String? loserAssertionId,
  required String? loserValueJson,
  required String reason,
  required int detectedAt,
  String? resolvedBy,
}) async {
  final id = sha256.convert(utf8.encode(
    '$trackId|$field|$winnerAssertionId|$loserAssertionId|$reason|$detectedAt',
  )).toString();
  final resolved = resolvedBy != null ? 1 : 0;
  await db.into(db.conflictEvent).insert(ConflictEventCompanion.insert(
        conflictId: id,
        trackId: Value(trackId),
        field: Value(field),
        winnerAssertionId: Value(winnerAssertionId),
        loserAssertionIds: Value(
            loserAssertionId == null ? null : jsonEncode([loserAssertionId])),
        loserValues: Value(loserValueJson == null ? null : jsonEncode([loserValueJson])),
        reason: reason,
        detectedAt: detectedAt,
        resolved: Value(resolved),
        resolution: Value(resolved == 1 ? 'kept_manual' : null),
        resolvedBy: Value(resolvedBy),
        resolvedAt: Value(resolved == 1 ? detectedAt : null),
      ));
}
