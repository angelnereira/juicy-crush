// Sincronización de charts con stale-while-revalidate (D-MET-04).
//
// La UI lee siempre de Drift; este servicio sólo decide si el snapshot local
// sigue fresco (TTL) y, si caducó, pide el delta al motor y lo aplica en una
// transacción. Si la red falla se conservan los datos anteriores tal cual.
library;

import 'package:drift/drift.dart';

import 'db/database.dart';

typedef ChartSyncFetcher = Future<Map<String, dynamic>> Function(
  String region,
  int since,
);

class ChartSyncService {
  ChartSyncService({required this.db, required this.fetch});

  final LocalDatabase db;
  final ChartSyncFetcher fetch;

  /// Cadencias por defecto: tendencias ~15 min; listas estables, 6 h.
  static const int trendingTtlSeconds = 15 * 60;
  static const int weeklyTtlSeconds = 6 * 60 * 60;

  static String syncKey(String region) => '$region:charts';

  static int _nowSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;

  Future<bool> isFresh(String region, {required int ttlSeconds}) async {
    final row = await (db.select(db.syncState)
          ..where((t) => t.syncKey.equals(syncKey(region))))
        .getSingleOrNull();
    if (row == null) return false;
    return _nowSeconds() - row.lastSyncedAt < ttlSeconds;
  }

  /// Sincroniza si el TTL caducó (o `force`). Devuelve si aplicó cambios.
  Future<bool> sync({
    String region = 'PA',
    int ttlSeconds = trendingTtlSeconds,
    bool force = false,
  }) async {
    final key = syncKey(region);
    final state = await (db.select(db.syncState)
          ..where((t) => t.syncKey.equals(key)))
        .getSingleOrNull();
    final since = state?.lastCursor ?? 0;
    if (!force &&
        state != null &&
        _nowSeconds() - state.lastSyncedAt < ttlSeconds) {
      return false;
    }
    final Map<String, dynamic> payload;
    try {
      payload = await fetch(region, since);
    } catch (_) {
      // SWR: sin red se sirve lo local tal cual, sin error visible.
      return false;
    }
    final snapshots = payload['snapshots'];
    if (snapshots is! List) return false;
    final cursor = (payload['cursor'] as num?)?.toInt() ?? since;
    await db.transaction(() async {
      for (final raw in snapshots) {
        if (raw is! Map) continue;
        final snapshot = Map<String, dynamic>.from(raw);
        final id = snapshot['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        await db.into(db.chartSnapshots).insert(
              ChartSnapshotsCompanion.insert(
                id: id,
                chartType: snapshot['chart_type']?.toString() ?? 'configured_list',
                regionCode: snapshot['region_code']?.toString() ?? region,
                categoryId: Value(snapshot['category_id']?.toString()),
                fetchedAt:
                    (snapshot['fetched_at'] as num?)?.toInt() ?? _nowSeconds(),
                etag: Value(snapshot['etag']?.toString()),
              ),
              mode: InsertMode.insertOrReplace,
            );
        await (db.delete(db.chartEntries)
              ..where((t) => t.snapshotId.equals(id)))
            .go();
        final entries = snapshot['entries'];
        if (entries is! List) continue;
        for (final rawEntry in entries) {
          if (rawEntry is! Map) continue;
          final entry = Map<String, dynamic>.from(rawEntry);
          await db.into(db.chartEntries).insert(
                ChartEntriesCompanion.insert(
                  snapshotId: id,
                  rank: (entry['rank'] as num?)?.toInt() ?? 0,
                  entityId: entry['entity_id']?.toString() ?? '',
                  title: entry['title']?.toString() ?? '',
                  rankDelta: Value((entry['rank_delta'] as num?)?.toInt()),
                  artistOrChannel:
                      Value(entry['artist_or_channel']?.toString()),
                  thumbnailUrl: Value(entry['thumbnail_url']?.toString()),
                ),
                mode: InsertMode.insertOrReplace,
              );
        }
      }
      await db.into(db.syncState).insert(
            SyncStateCompanion.insert(
              syncKey: key,
              lastCursor: cursor,
              lastSyncedAt: _nowSeconds(),
              ttlSeconds: ttlSeconds,
            ),
            mode: InsertMode.insertOrReplace,
          );
    });
    return snapshots.isNotEmpty;
  }

  /// Entradas del snapshot más reciente de un chart, ordenadas por rank.
  Future<List<ChartEntry>> latestEntries(String chartType) async {
    final snapshot = await (db.select(db.chartSnapshots)
          ..where((t) => t.chartType.equals(chartType))
          ..orderBy([(t) => OrderingTerm.desc(t.fetchedAt)])
          ..limit(1))
        .getSingleOrNull();
    if (snapshot == null) return const <ChartEntry>[];
    return (db.select(db.chartEntries)
          ..where((t) => t.snapshotId.equals(snapshot.id))
          ..orderBy([(t) => OrderingTerm.asc(t.rank)]))
        .get();
  }
}
