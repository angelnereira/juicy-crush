// F2 wave 1 · API de lotes atómicos y deshacer por lote (docs/f1/04 §7).
// Un lote = UNA transacción drift. Si falla una fila, se revierte entero.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'assertions.dart';
import 'db/database.dart';
import 'models.dart';

String _batchId(String kind, String origin, List<String> ids, Object? value) {
  return sha256.convert(utf8.encode(
    '$kind|$origin|${ids.join(',')}|${jsonEncode(value)}|'
    '${DateTime.now().microsecondsSinceEpoch}',
  )).toString();
}

Future<void> _logBatch(
  LocalDatabase db, {
  required String batchId,
  required String kind,
  required String origin,
  required bool undoable,
}) async {
  await db.into(db.batchLog).insert(BatchLogData(
        batchId: batchId,
        kind: kind,
        origin: origin,
        undoable: undoable ? 1 : 0,
        status: 'open',
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ));
}

Future<void> _logUndo(
  LocalDatabase db, {
  required String batchId,
  required int seq,
  required String trackId,
  required String field,
  EffectiveSnapshot? previous,
  required String newAssertionId,
}) async {
  await db.into(db.undoLog).insert(UndoLogCompanion.insert(
        batchId: batchId,
        seq: seq,
        trackId: trackId,
        field: field,
        previousAssertionId: Value(previous?.assertionId),
        previousValueJson: Value(previous?.valueJson),
        previousOrigin: Value(previous?.origin),
        previousConfidence: Value(previous?.confidence),
        newAssertionId: newAssertionId,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ));
}

/// Lote atómico de aserciones. Con `origin='user'` cada fila es deshacible.
Future<BatchOutcome> batchUpsert(
  LocalDatabase db, {
  required List<String> trackIds,
  required String field,
  required Object? value,
  required String origin,
  double confidence = 1.0,
  int? observedAt,
  String kind = 'upsert',
}) async {
  final batchId = _batchId(kind, origin, trackIds, value);
  final originValue = origin == 'user' ? 1.0 : confidence;
  return db.transaction(() async {
    await _logBatch(db,
        batchId: batchId, kind: kind, origin: origin, undoable: origin == 'user');
    var applied = 0;
    var skipped = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < trackIds.length; i++) {
      final outcome = await applyAssertionInTx(
        db,
        AssertionInput(
          trackId: trackIds[i],
          field: field,
          value: value,
          origin: origin,
          confidence: originValue,
          observedAt: observedAt ?? now + i,
        ),
      );
      if (outcome.applied) {
        applied++;
        if (origin == 'user') {
          await _logUndo(db,
              batchId: batchId,
              seq: i,
              trackId: trackIds[i],
              field: field,
              previous: outcome.previous,
              newAssertionId: outcome.assertionId);
        }
      } else {
        skipped++;
      }
    }
    return BatchOutcome(
      batchId: batchId,
      applied: applied,
      skipped: skipped,
      undoable: origin == 'user',
    );
  });
}

/// Análisis con confianza por campo. No deshacible (origen no usuario).
Future<BatchOutcome> batchApplyAnalysis(
  LocalDatabase db, {
  required Map<String, Map<String, Object?>> items,
}) async {
  final batchId = _batchId('apply_analysis', 'analysis', items.keys.toList(), items);
  return db.transaction(() async {
    await _logBatch(db,
        batchId: batchId, kind: 'apply_analysis', origin: 'analysis', undoable: false);
    var applied = 0;
    var skipped = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    var seq = 0;
    for (final entry in items.entries) {
      for (final fieldEntry in entry.value.entries) {
        final parts = fieldEntry.key.split(':');
        final field = parts.first;
        final confidence = parts.length > 1 ? double.tryParse(parts.last) ?? 0.5 : 0.5;
        final outcome = await applyAssertionInTx(
          db,
          AssertionInput(
            trackId: entry.key,
            field: field,
            value: fieldEntry.value,
            origin: 'analysis',
            confidence: confidence,
            observedAt: now + seq,
          ),
        );
        outcome.applied ? applied++ : skipped++;
        seq++;
      }
    }
    return BatchOutcome(
      batchId: batchId,
      applied: applied,
      skipped: skipped,
      undoable: false,
    );
  });
}

/// Etiquetas: cada track recibe la misma lista. Lote deshacible.
Future<BatchOutcome> batchSetTags(
  LocalDatabase db, {
  required List<String> trackIds,
  required List<String> tags,
  String origin = 'user',
}) async {
  final batchId = _batchId('set_tags', origin, trackIds, tags);
  final now = DateTime.now().millisecondsSinceEpoch;
  return db.transaction(() async {
    await _logBatch(db,
        batchId: batchId, kind: 'set_tags', origin: origin, undoable: origin == 'user');
    for (var i = 0; i < trackIds.length; i++) {
      final trackId = trackIds[i];
      for (final label in tags) {
        final tagId = sha256.convert(utf8.encode('user|$label')).toString();
        await db.into(db.tags).insert(
              TagsCompanion.insert(
                  tagId: tagId, namespace: 'user', label: label),
              mode: InsertMode.insertOrIgnore,
            );
        await db.into(db.trackTag).insert(
              TrackTagCompanion.insert(
                trackId: trackId,
                tagId: tagId,
                origin: Value(origin),
                confidence: Value(origin == 'user' ? 1.0 : 0.5),
                createdAt: now,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      if (origin == 'user') {
        final previous = await (db.select(db.trackTag)
              ..where((t) => t.trackId.equals(trackId)))
            .get();
        await _logUndo(db,
            batchId: batchId,
            seq: i,
            trackId: trackId,
            field: 'tags',
            previous: EffectiveSnapshot(
              valueJson: jsonEncode(previous.map((e) => e.tagId).toList()),
              origin: 'user',
              confidence: 1.0,
            ),
            newAssertionId: 'set_tags:$batchId:$i');
      }
    }
    return BatchOutcome(
      batchId: batchId,
      applied: trackIds.length,
      skipped: 0,
      undoable: origin == 'user',
    );
  });
}

/// Mover tracks a una carpeta jerárquica. Lote deshacible.
Future<BatchOutcome> batchMoveToFolder(
  LocalDatabase db, {
  required List<String> trackIds,
  required int? folderId,
}) async {
  final batchId = _batchId('move_folder', 'user', trackIds, folderId);
  final now = DateTime.now().millisecondsSinceEpoch;
  return db.transaction(() async {
    await _logBatch(db,
        batchId: batchId, kind: 'move_folder', origin: 'user', undoable: true);
    for (var i = 0; i < trackIds.length; i++) {
      final track = await (db.select(db.tracks)
            ..where((t) => t.trackId.equals(trackIds[i])))
          .getSingleOrNull();
      if (track == null) throw StateError('track_not_found: ${trackIds[i]}');
      await _logUndo(db,
          batchId: batchId,
          seq: i,
          trackId: trackIds[i],
          field: 'folder_id',
          previous: EffectiveSnapshot(valueJson: jsonEncode(track.folderId)),
          newAssertionId: 'move_folder:$batchId:$i');
      await (db.update(db.tracks)..where((t) => t.trackId.equals(trackIds[i])))
          .write(TracksCompanion(
        folderId: Value(folderId),
        ftsDirty: const Value(1),
        updatedAt: Value(now),
      ));
    }
    return BatchOutcome(
        batchId: batchId,
        applied: trackIds.length,
        skipped: 0,
        undoable: true);
  });
}

/// Añadir tracks a un set. Lote deshacible.
Future<BatchOutcome> batchAddToSet(
  LocalDatabase db, {
  required List<String> trackIds,
  required String setId,
}) async {
  final batchId = _batchId('add_set', 'user', trackIds, setId);
  final now = DateTime.now().millisecondsSinceEpoch;
  return db.transaction(() async {
    await _logBatch(db,
        batchId: batchId, kind: 'add_set', origin: 'user', undoable: true);
    for (var i = 0; i < trackIds.length; i++) {
      final old = await (db.select(db.setTracks)
            ..where((s) =>
                s.setId.equals(setId) & s.trackId.equals(trackIds[i])))
          .getSingleOrNull();
      await _logUndo(db,
          batchId: batchId,
          seq: i,
          trackId: trackIds[i],
          field: 'set_track',
          previous: EffectiveSnapshot(
            valueJson: jsonEncode(<String, Object?>{
              'setId': setId,
              'position': old?.position,
            }),
          ),
          newAssertionId: 'add_set:$batchId:$i');
      await db.into(db.setTracks).insert(
            SetTracksCompanion.insert(
              setId: setId,
              trackId: trackIds[i],
              position: i,
              addedAt: Value(now),
            ),
            mode: InsertMode.insertOrReplace,
          );
    }
    return BatchOutcome(
        batchId: batchId,
        applied: trackIds.length,
        skipped: 0,
        undoable: true);
  });
}

/// Deshace un lote completo. Rechaza lotes no deshacibles (origen mixto).
Future<UndoOutcome> undoByBatch(LocalDatabase db, String batchId) async {
  return db.transaction(() async {
    final batch = await (db.select(db.batchLog)
          ..where((b) => b.batchId.equals(batchId)))
        .getSingleOrNull();
    if (batch == null) {
      return UndoOutcome(
          batchId: batchId, restored: 0, blockedReason: 'batch_not_found');
    }
    if (batch.undoable != 1) {
      return UndoOutcome(
          batchId: batchId, restored: 0, blockedReason: 'non_user_or_mixed');
    }
    final already = await (db.select(db.undoEvent)
          ..where((e) =>
              e.batchId.equals(batchId) & e.kind.equals('undo_batch')))
      .getSingleOrNull();
    if (already != null) {
      return UndoOutcome(batchId: batchId, restored: 0);
    }

    final rows = await (db.select(db.undoLog)
          ..where((u) => u.batchId.equals(batchId))
          ..orderBy([(u) => OrderingTerm.desc(u.seq)]))
        .get();
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final row in rows) {
      switch (row.field) {
        case 'tags':
          await (db.delete(db.trackTag)
                ..where((t) => t.trackId.equals(row.trackId)))
            .go();
          final ids = _decodeList(row.previousValueJson);
          for (final tagId in ids) {
            await db.into(db.trackTag).insert(TrackTagCompanion.insert(
                  trackId: row.trackId,
                  tagId: tagId,
                  origin: const Value('user'),
                  createdAt: now,
                ));
          }
          break;
        case 'folder_id':
          final folderId = _decodeInt(row.previousValueJson);
          await (db.update(db.tracks)..where((t) => t.trackId.equals(row.trackId)))
              .write(TracksCompanion(
                  folderId: Value(folderId), updatedAt: Value(now)));
          break;
        case 'set_track':
          final detail = jsonDecode(row.previousValueJson ?? '{}') as Map<dynamic, dynamic>;
          final setId = detail['setId'] as String? ?? '';
          await (db.delete(db.setTracks)
                ..where((s) =>
                    s.setId.equals(setId) & s.trackId.equals(row.trackId)))
            .go();
          break;
        default:
          await (db.update(db.fieldAssertion)
                ..where((a) => a.assertionId.equals(row.newAssertionId)))
              .write(const FieldAssertionCompanion(superseded: Value(1)));
          if (row.previousAssertionId == null) {
            await (db.delete(db.fieldEffective)
                  ..where((e) =>
                      e.trackId.equals(row.trackId) & e.field.equals(row.field)))
              .go();
          } else {
            await db.into(db.fieldEffective).insert(
                  FieldEffectiveData(
                    trackId: row.trackId,
                    field: row.field,
                    valueJson: row.previousValueJson,
                    origin: row.previousOrigin ?? 'user',
                    confidence: row.previousConfidence ?? 1.0,
                    assertionId: row.previousAssertionId,
                    updatedAt: now,
                  ),
                  mode: InsertMode.insertOrReplace,
                );
          }
      }
      await (db.update(db.tracks)..where((t) => t.trackId.equals(row.trackId)))
          .write(TracksCompanion(
              ftsDirty: const Value(1),
              completenessDirty: const Value(1),
              updatedAt: Value(now)));
    }
    await db.into(db.undoEvent).insert(UndoEventCompanion.insert(
          eventId: sha256.convert(utf8.encode('undo|$batchId|$now')).toString(),
          batchId: batchId,
          kind: 'undo_batch',
          detail: Value(jsonEncode({'restored': rows.length})),
          createdAt: now,
        ));
    await (db.update(db.batchLog)..where((b) => b.batchId.equals(batchId)))
        .write(const BatchLogCompanion(status: Value('undone')));
    return UndoOutcome(batchId: batchId, restored: rows.length);
  });
}

/// Deshace los últimos `n` lotes deshacibles que sigan abiertos.
Future<List<UndoOutcome>> undoLast(LocalDatabase db, int n) async {
  if (n <= 0) return const <UndoOutcome>[];
  final batches = await (db.select(db.batchLog)
        ..where((b) => b.undoable.equals(1) & b.status.equals('open'))
        ..orderBy([(b) => OrderingTerm.desc(b.createdAt)])
        ..limit(n))
    .get();
  final out = <UndoOutcome>[];
  for (final batch in batches) {
    out.add(await undoByBatch(db, batch.batchId));
  }
  return out;
}

List<String> _decodeList(String? raw) {
  if (raw == null) return const <String>[];
  final decoded = jsonDecode(raw);
  if (decoded is! List) return const <String>[];
  return decoded.map((e) => e.toString()).toList();
}

int? _decodeInt(String? raw) {
  if (raw == null || raw == 'null') return null;
  return int.tryParse(raw);
}
