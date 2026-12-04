// F2 wave 1 · FTS5 (unicode61 + trigram) y completitud derivada.
// Las tablas virtuales se crean con customStatement (no existen en el esquema
// generado por drift); activación local supeditada a F1-1.
library;

import 'package:drift/drift.dart';

import 'db/database.dart';
import 'models.dart';

/// Borra + reinserta ambos índices por `rowid` en una sola transacción.
/// FTS5 no admite upsert; se respeta `tracks.id` como rowid.
Future<int> reindexFts(LocalDatabase db) async {
  return db.transaction(() async {
    await db.customStatement('DELETE FROM fts_track');
    await db.customStatement('DELETE FROM fts_track_trigram');
    const select = r'''
SELECT t.id,
       t.title,
       COALESCE(t.channel, ''),
       COALESCE((SELECT group_concat(tg.label, ' ')
                   FROM track_tag tt JOIN tags tg ON tg.tag_id = tt.tag_id
                  WHERE tt.track_id = t.track_id), ''),
       COALESCE((SELECT json_extract(fe.value_json, '$')
                   FROM field_effective fe
                  WHERE fe.track_id = t.track_id AND fe.field = 'notes'), ''),
       COALESCE((SELECT sr.path_rel FROM source_ref sr
                  WHERE sr.track_id = t.track_id LIMIT 1), '')
  FROM tracks t
 WHERE t.deleted_at IS NULL
''';
    await db.customStatement(
      'INSERT INTO fts_track(rowid, title, channel, tags, notes, path_rel) $select',
    );
    await db.customStatement(
      'INSERT INTO fts_track_trigram(rowid, title, channel, tags, notes, path_rel) $select',
    );
    final count = await db.customSelect('SELECT COUNT(*) AS n FROM fts_track')
      .map((row) => row.read<int>('n'))
      .getSingle();
    await db.customStatement('UPDATE tracks SET fts_dirty = 0');
    return count;
  });
}

/// Consulta dual: `unicode61` para tokens normalizados y `trigram` para
/// substrings. `score` es bm25 crudo (negativo; MENOR = mejor).
/// Los resultados son siempre `source='local'`, `fetchedAt=null`.
Future<List<SearchHit>> searchFts(
  LocalDatabase db,
  String query, {
  int limit = 20,
}) async {
  final trimmed = query.trim();
  if (trimmed.isEmpty) return const <SearchHit>[];
  final tokens = trimmed.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  final unicodeExpr = tokens.map((t) => '"${_escape(t)}"*').join(' ');
  final hits = <String, SearchHit>{};

  Future<void> run(String sql, List<Variable<Object>> vars, String index) async {
    try {
      final rows = await db.customSelect(sql, variables: vars)
          .map((row) => SearchHit(
                trackId: row.read<String>('track_id'),
                title: row.read<String>('title'),
                channel: row.read<String?>('channel'),
                score: row.read<double>('score'),
                index: index,
              ))
          .get();
      for (final hit in rows) {
        final old = hits[hit.trackId];
        if (old == null || hit.score < old.score) hits[hit.trackId] = hit;
      }
    } on Exception {
      // Consulta inválida para un tokenizador: el otro índice sigue vivo.
    }
  }

  await run(
    r'''
SELECT t.track_id AS track_id, t.title AS title, t.channel AS channel,
       bm25(fts_track, 8.0, 4.0, 2.0, 1.0, 1.0) AS score
  FROM fts_track JOIN tracks t ON t.id = fts_track.rowid
 WHERE fts_track MATCH ? AND t.deleted_at IS NULL
 ORDER BY score LIMIT ?''',
    [Variable<String>(unicodeExpr), Variable<int>(limit)],
    'unicode61',
  );

  final trigramExpr = trimmed.length >= 3 ? '"${_escape(trimmed)}"' : null;
  if (trigramExpr != null) {
    await run(
      r'''
SELECT t.track_id AS track_id, t.title AS title, t.channel AS channel,
       bm25(fts_track_trigram, 8.0, 4.0, 2.0, 1.0, 1.0) AS score
  FROM fts_track_trigram JOIN tracks t ON t.id = fts_track_trigram.rowid
 WHERE fts_track_trigram MATCH ? AND t.deleted_at IS NULL
 ORDER BY score LIMIT ?''',
      [Variable<String>(trigramExpr), Variable<int>(limit)],
      'trigram',
    );
  }

  final out = hits.values.toList()
    ..sort((a, b) => a.score.compareTo(b.score));
  return out.take(limit).toList();
}

String _escape(String value) => value.replaceAll('"', '""');

/// «Por completar»: única fuente = vista `v_track_completeness`.
/// Orden: `missing_required DESC, score ASC, updated_at DESC` (§8).
Future<List<CompletenessRow>> incompleteTracks(
  LocalDatabase db, {
  int limit = 200,
}) async {
  return db.customSelect(
    r'''
SELECT track_id, score, missing_required, is_incomplete, computed_at
  FROM v_track_completeness
 WHERE is_incomplete = 1
 ORDER BY missing_required DESC, score ASC, computed_at DESC
 LIMIT ?''',
    variables: [Variable<int>(limit)],
  ).map(_completenessFromRow).get();
}

Future<CompletenessRow?> completenessOf(LocalDatabase db, String trackId) async {
  return db.customSelect(
    r'''
SELECT track_id, score, missing_required, is_incomplete, computed_at
  FROM v_track_completeness WHERE track_id = ?''',
    variables: [Variable<String>(trackId)],
  ).map(_completenessFromRow).getSingleOrNull();
}

/// La vista se calcula en lectura: aquí sólo se limpia la señal de suciedad.
Future<void> refreshCompleteness(LocalDatabase db) async {
  await db.customStatement('UPDATE tracks SET completeness_dirty = 0');
}

/// D-F1-15: señal durable de archivo local (`ready` / `source.localMissing`).
Future<void> markDownloaded(LocalDatabase db, DownloadedInput input) async {
  await db.into(db.downloadedFile).insert(
        DownloadedFileCompanion.insert(
          trackId: input.trackId,
          pathRel: input.pathRel,
          sha256: Value(input.sha256),
          size: input.size,
          kind: Value(input.kind),
          status: Value(input.status),
          validatedAt: Value(input.validatedAt ?? DateTime.now().millisecondsSinceEpoch),
        ),
        mode: InsertMode.insertOrReplace,
      );
}

Future<DownloadedFileData?> downloadedOf(LocalDatabase db, String trackId) async {
  return (db.select(db.downloadedFile)
        ..where((d) => d.trackId.equals(trackId)))
      .getSingleOrNull();
}

CompletenessRow _completenessFromRow(QueryRow row) => CompletenessRow(
      trackId: row.read<String>('track_id'),
      score: row.read<double>('score'),
      missingRequired: row.read<int>('missing_required') == 1,
      isIncomplete: row.read<int>('is_incomplete') == 1,
      computedAt: row.read<int>('computed_at'),
    );
