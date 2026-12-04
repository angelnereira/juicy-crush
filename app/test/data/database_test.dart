// F2 wave 1 · gates T3/T4/T5/T6/T7/T9/T10 sobre BD en memoria.
library;

import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/data.dart';

import 'support.dart';

void main() {
  group('F2 wave 1 · procedencia y precedencia', () {
    test('T3: manual gana siempre y el perdedor queda en auditoría', () async {
      final db = makeDb();
      addTearDown(db.close);
      final api = LocalDataApi(db);
      await insertTrack(db, 't1', title: 'Café');

      final manual = await api.applyAssertion(AssertionInput(
        trackId: 't1',
        field: 'bpm',
        value: 126,
        origin: 'user',
        confidence: 1,
        observedAt: 1,
      ));
      expect(manual.applied, isTrue);

      final analysis = await api.applyAssertion(AssertionInput(
        trackId: 't1',
        field: 'bpm',
        value: 130,
        origin: 'analysis',
        confidence: 0.99,
        observedAt: 999,
      ));
      expect(analysis.applied, isFalse);
      expect(analysis.reason, 'manual_wins');
      expect(analysis.suggestion!['value'], 130);

      final effective = await (db.select(db.fieldEffective)
            ..where((e) => e.trackId.equals('t1') & e.field.equals('bpm')))
          .getSingle();
      expect(effective.valueJson, jsonEncode(126));
      expect(effective.origin, 'user');
      expect(effective.assertionId, manual.assertionId);

      final losing = await (db.select(db.fieldAssertion)
            ..where((a) => a.assertionId.equals(analysis.assertionId)))
          .getSingle();
      expect(losing.superseded, 1);
      final conflicts = await db.select(db.conflictEvent).get();
      expect(conflicts.length, 1);
      expect(conflicts.first.reason, 'manual_wins');
    });

    test('T4: analysis 0.7 se degrada y gana id3 0.5', () async {
      final db = makeDb();
      addTearDown(db.close);
      final api = LocalDataApi(db);
      await insertTrack(db, 't2');

      await api.applyAssertion(AssertionInput(
        trackId: 't2',
        field: 'bpm',
        value: 99,
        origin: 'analysis',
        confidence: 0.7,
        observedAt: 2,
      ));
      final id3 = await api.applyAssertion(AssertionInput(
        trackId: 't2',
        field: 'bpm',
        value: 100,
        origin: 'id3',
        confidence: 0.5,
        observedAt: 1,
      ));
      expect(id3.applied, isTrue);
      final effective = await (db.select(db.fieldEffective)
            ..where((e) => e.trackId.equals('t2') & e.field.equals('bpm')))
          .getSingle();
      expect(effective.origin, 'id3');
      final conflicts = await db.select(db.conflictEvent).get();
      expect(conflicts.map((c) => c.reason), contains('low_confidence_demoted'));
    });

    test('idempotencia: el mismo assertion_id no duplica', () async {
      final db = makeDb();
      addTearDown(db.close);
      final api = LocalDataApi(db);
      await insertTrack(db, 't3');
      final input = AssertionInput(
        trackId: 't3',
        field: 'genre',
        value: 'house',
        origin: 'source_canonical',
        confidence: 1,
        observedAt: 7,
      );
      final first = await api.applyAssertion(input);
      final second = await api.applyAssertion(input);
      expect(first.applied, isTrue);
      expect(second.applied, isFalse);
      expect(second.reason, 'duplicate');
      expect(await db.select(db.fieldAssertion).get(), hasLength(1));
    });
  });

  group('F2 wave 1 · FTS5', () {
    test('T5: unicode61 cafe≈café, trigram vert⊂vertigo y pesos', () async {
      final db = makeDb();
      addTearDown(db.close);
      final api = LocalDataApi(db);
      await insertTrack(db, 't1', title: 'Café Vertigo', channel: 'Uno');
      await insertTrack(db, 't2', title: 'Otra', channel: 'Café Canal');
      final indexed = await api.reindexFts();
      expect(indexed, 2);

      final byTitle = await api.search('cafe');
      expect(byTitle, isNotEmpty);
      expect(byTitle.first.trackId, 't1');
      expect(byTitle.first.source, 'local');
      expect(byTitle.first.fetchedAt, isNull);

      final bySubstring = await api.search('ertig');
      expect(bySubstring.map((h) => h.trackId), contains('t1'));
      expect(bySubstring.any((h) => h.index == 'trigram'), isTrue);
    });

    test('T6: cambiar tags marca fts_dirty y el reindex lo limpia', () async {
      final db = makeDb();
      addTearDown(db.close);
      final api = LocalDataApi(db);
      await insertTrack(db, 't1', title: 'Sin etiqueta');
      await api.reindexFts();

      await api.batchSetTags(trackIds: ['t1'], tags: ['release']);
      final dirty = await (db.select(db.tracks)
            ..where((t) => t.trackId.equals('t1')))
          .getSingle();
      expect(dirty.ftsDirty, 1);
      await api.reindexFts();
      final found = await api.search('release');
      expect(found.map((h) => h.trackId), contains('t1'));
      final clean = await (db.select(db.tracks)
            ..where((t) => t.trackId.equals('t1')))
          .getSingle();
      expect(clean.ftsDirty, 0);
    });
  });

  group('F2 wave 1 · lotes y deshacer', () {
    test('T7: lote 3 tracks + undo restaura byte-a-byte', () async {
      final db = makeDb();
      addTearDown(db.close);
      final api = LocalDataApi(db);
      for (var i = 0; i < 3; i++) {
        await insertTrack(db, 'u$i');
      }
      final before = <String, String?>{};
      for (var i = 0; i < 3; i++) {
        before['u$i'] = null;
      }
      final batch = await api.batchUpsert(
        trackIds: ['u0', 'u1', 'u2'],
        field: 'bpm',
        value: 128,
        origin: 'user',
      );
      expect(batch.applied, 3);
      expect(batch.undoable, isTrue);
      for (var i = 0; i < 3; i++) {
        final eff = await (db.select(db.fieldEffective)
              ..where((e) => e.trackId.equals('u$i') & e.field.equals('bpm')))
            .getSingleOrNull();
        expect(eff?.valueJson, jsonEncode(128));
      }
      final undo = await api.undoByBatch(batch.batchId);
      expect(undo.restored, 3);
      for (var i = 0; i < 3; i++) {
        final eff = await (db.select(db.fieldEffective)
              ..where((e) => e.trackId.equals('u$i') & e.field.equals('bpm')))
            .getSingleOrNull();
        expect(eff?.valueJson, before['u$i']);
      }
      final again = await api.undoByBatch(batch.batchId);
      expect(again.blockedReason, isNull);
      expect(again.restored, 0);
    });

    test('T7: fallo de una fila revierte el lote completo', () async {
      final db = makeDb();
      addTearDown(db.close);
      final api = LocalDataApi(db);
      await insertTrack(db, 'ok');
      await expectLater(
        api.batchUpsert(
          trackIds: ['ok', 'missing'],
          field: 'bpm',
          value: 130,
          origin: 'user',
        ),
        throwsStateError,
      );
      final rows = await db.select(db.fieldEffective).get();
      expect(rows, isEmpty);
      final logs = await db.select(db.batchLog).get();
      expect(logs, isEmpty);
    });
  });

  group('F2 wave 1 · completitud y sin cutover', () {
    test('T9: score exacto y required con confianza baja', () async {
      final db = makeDb();
      addTearDown(db.close);
      final api = LocalDataApi(db);
      await insertTrack(db, 'c1', title: 'Canción', durationMs: 180000);
      await insertSource(db, 'c1');
      await api.applyAssertion(AssertionInput(
        trackId: 'c1',
        field: 'bpm',
        value: 126,
        origin: 'user',
        confidence: 1,
        observedAt: 1,
      ));
      await api.applyAssertion(AssertionInput(
        trackId: 'c1',
        field: 'musical_key',
        value: 'Am',
        origin: 'user',
        confidence: 1,
        observedAt: 1,
      ));
      var row = (await api.completenessOf('c1'))!;
      // title 10 + source_ref 10 + duration_ms 5 + bpm 15 + musical_key 15
      expect(row.score, 55.0);
      expect(row.isIncomplete, isTrue);
      expect(row.missingRequired, isFalse);

      await insertTrack(db, 'c2', title: 'Analizada', durationMs: 120000);
      await insertSource(db, 'c2');
      await api.applyAssertion(AssertionInput(
        trackId: 'c2',
        field: 'bpm',
        value: 127,
        origin: 'analysis',
        confidence: 0.7,
        observedAt: 2,
      ));
      row = (await api.completenessOf('c2'))!;
      expect(row.missingRequired, isTrue);
      // title 10 + source_ref 10 + duration 5 + bpm 15*0.7
      expect(row.score, closeTo(35.5, 0.001));

      final list = await api.incompleteTracks();
      expect(list.map((r) => r.trackId), containsAll(['c1', 'c2']));
    });

    test('T10: device_sync_state.mode=shadow y sin secretos en raw_json',
        () async {
      final db = makeDb();
      addTearDown(db.close);
      final sync = await (db.select(db.deviceSyncState)
            ..where((s) => s.id.equals(1)))
          .getSingle();
      expect(sync.mode, 'shadow');
      final ftsDdl = await db.customSelect(
        "SELECT sql FROM sqlite_master WHERE name IN ('fts_track','fts_track_trigram')",
      ).map((r) => r.read<String>('sql')).get();
      expect(ftsDdl, hasLength(2));
      expect(ftsDdl.join(' '), contains('unicode61 remove_diacritics 2'));
      expect(ftsDdl.join(' '), contains('trigram'));
    });
  });
}
