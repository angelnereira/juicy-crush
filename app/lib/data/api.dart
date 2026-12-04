// F2 wave 1 · fachada pública de datos para wave 2 (agentes 7 y 10).
// Un único punto de entrada: LocalDataApi. Ningún método activa cutover ni
// escribe `state.json`, SharedPreferences ni `index.sqlite3`.
library;

import 'assertions.dart' as assertapi;
import 'batches.dart' as batchapi;
import 'db/database.dart';
import 'models.dart';
import 'search.dart' as searchapi;
import 'seed.dart' as seedapi;

class LocalDataApi {
  LocalDataApi(this.db);

  final LocalDatabase db;

  /// Una transacción por campo. `origin=user` gana siempre.
  Future<AssertionOutcome> applyAssertion(AssertionInput input) =>
      db.transaction(() => assertapi.applyAssertionInTx(db, input));

  Future<BatchOutcome> batchUpsert({
    required List<String> trackIds,
    required String field,
    required Object? value,
    required String origin,
    double confidence = 1.0,
    int? observedAt,
    String kind = 'upsert',
  }) =>
      batchapi.batchUpsert(
        db,
        trackIds: trackIds,
        field: field,
        value: value,
        origin: origin,
        confidence: confidence,
        observedAt: observedAt,
        kind: kind,
      );

  Future<BatchOutcome> batchSetTags({
    required List<String> trackIds,
    required List<String> tags,
    String origin = 'user',
  }) =>
      batchapi.batchSetTags(db, trackIds: trackIds, tags: tags, origin: origin);

  /// Clave: `trackId -> {'campo:confianza': valor}`.
  Future<BatchOutcome> batchApplyAnalysis(
    Map<String, Map<String, Object?>> items,
  ) =>
      batchapi.batchApplyAnalysis(db, items: items);

  Future<BatchOutcome> batchMoveToFolder({
    required List<String> trackIds,
    required int? folderId,
  }) =>
      batchapi.batchMoveToFolder(db, trackIds: trackIds, folderId: folderId);

  Future<BatchOutcome> batchAddToSet({
    required List<String> trackIds,
    required String setId,
  }) =>
      batchapi.batchAddToSet(db, trackIds: trackIds, setId: setId);

  Future<UndoOutcome> undoByBatch(String batchId) =>
      batchapi.undoByBatch(db, batchId);

  Future<List<UndoOutcome>> undoLast(int n) => batchapi.undoLast(db, n);

  /// Seed idempotente; `mode` queda en `shadow`.
  Future<SeedReport> seed(SeedSources sources) => seedapi.seedFromSources(db, sources);

  Future<int> reindexFts() => searchapi.reindexFts(db);

  /// `score` = bm25 crudo (negativo; menor = mejor). Siempre `source='local'`.
  Future<List<SearchHit>> search(String query, {int limit = 20}) =>
      searchapi.searchFts(db, query, limit: limit);

  /// Segmentación «Por completar», ordenada por required/score/updated_at.
  Future<List<CompletenessRow>> incompleteTracks({int limit = 200}) =>
      searchapi.incompleteTracks(db, limit: limit);

  Future<CompletenessRow?> completenessOf(String trackId) =>
      searchapi.completenessOf(db, trackId);

  Future<void> refreshCompleteness() => searchapi.refreshCompleteness(db);

  Future<void> markDownloaded(DownloadedInput input) =>
      searchapi.markDownloaded(db, input);

  Future<DownloadedFileData?> downloadedOf(String trackId) =>
      searchapi.downloadedOf(db, trackId);

  /// Crea jerarquía de carpetas relativa y devuelve el id de la hoja.
  Future<int> ensureFolderPath(String pathRel, {int? now}) =>
      seedapi.ensureFolderPath(db, pathRel, now: now);

  Future<void> close() => db.close();
}
