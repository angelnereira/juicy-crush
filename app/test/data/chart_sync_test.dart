// D-MET-04 · SWR + delta: TTL, aplicación transaccional y fallo honesto.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/data.dart';
import 'package:juicy_crush_app/data/db/database.dart';

import 'support.dart';

int _now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

void main() {
  test('dentro del TTL no se pide nada a la red', () async {
    final db = makeDb();
    addTearDown(db.close);
    await db.into(db.syncState).insert(
          SyncStateCompanion.insert(
            syncKey: 'PA:charts',
            lastCursor: 111,
            lastSyncedAt: _now(),
            ttlSeconds: 900,
          ),
        );
    var calls = 0;
    final service = ChartSyncService(
      db: db,
      fetch: (region, since) async {
        calls++;
        return <String, dynamic>{'snapshots': <dynamic>[], 'cursor': since};
      },
    );
    expect(await service.sync(), isFalse);
    expect(calls, 0);
  });

  test('caducado aplica el delta y respeta el TTL en la siguiente llamada', () async {
    final db = makeDb();
    addTearDown(db.close);
    final now = _now();
    var calls = 0;
    final service = ChartSyncService(
      db: db,
      fetch: (region, since) async {
        calls++;
        expect(region, 'PA');
        expect(since, 0);
        return <String, dynamic>{
          'region': 'PA',
          'since': since,
          'cursor': now + 60,
          'count': 1,
          'snapshots': <dynamic>[
            <String, dynamic>{
              'id': 'configured_list:PA:$now',
              'chart_type': 'configured_list',
              'region_code': 'PA',
              'fetched_at': now + 60,
              'entries': <dynamic>[
                <String, dynamic>{
                  'rank': 3,
                  'rank_delta': 2,
                  'entity_id': 'a',
                  'title': 'Tema a',
                  'artist_or_channel': 'Artista',
                },
                <String, dynamic>{
                  'rank': 1,
                  'rank_delta': null,
                  'entity_id': 'b',
                  'title': 'Tema b',
                },
              ],
            },
          ],
        };
      },
    );

    expect(await service.sync(), isTrue);
    expect(calls, 1);
    final entries = await service.latestEntries('configured_list');
    expect(entries.map((e) => e.entityId), <String>['b', 'a']);
    expect(entries.firstWhere((e) => e.entityId == 'a').rankDelta, 2);
    final state = await (db.select(db.syncState)
          ..where((t) => t.syncKey.equals('PA:charts')))
        .getSingle();
    expect(state.lastCursor, now + 60);

    expect(await service.sync(), isFalse);
    expect(calls, 1);
  });

  test('si la red falla se conserva lo local sin lanzar', () async {
    final db = makeDb();
    addTearDown(db.close);
    final service = ChartSyncService(
      db: db,
      fetch: (region, since) async => throw StateError('sin red'),
    );
    expect(await service.sync(), isFalse);
    expect(await service.latestEntries('configured_list'), isEmpty);
  });
}
