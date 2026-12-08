// F2 wave 1 · API pública de datos. Importar SIEMPRE este barrel desde el
// resto de la app (agentes 7 y 10 en wave 2).
library;

export 'api.dart';
export 'assertions.dart' show applyAssertionInTx;
export 'batches.dart'
    show
        batchUpsert,
        batchSetTags,
        batchApplyAnalysis,
        batchMoveToFolder,
        batchAddToSet,
        undoByBatch,
        undoLast;
export 'db/database.dart' show LocalDatabase, dropSchema;
export 'export.dart'
    show
        ExportManifest,
        LibraryExport,
        LibraryExportApi,
        buildLibraryExportFrom,
        writeLibraryExportFiles;
export 'models.dart';
export 'provenance.dart' show TrackProvenanceApi, TrackProvenanceInfo;
export 'search.dart'
    show
      reindexFts,
      searchFts,
      incompleteTracks,
      completenessOf,
      refreshCompleteness,
      markDownloaded,
      downloadedOf;
export 'seed.dart' show seedFromSources, ensureFolderPath;
