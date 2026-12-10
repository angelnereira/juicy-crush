// F2 wave 1 · base drift local-first. Ruta de la app:
// <applicationSupportDirectory>/juicy-crush/library.sqlite3 (nunca dentro del
// repo). El espejo `index.sqlite3` del motor NO se abre ni se escribe.
library;

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'schema.dart';
import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Tracks,
    SourceRef,
    TrackProvenance,
    ChartSnapshots,
    ChartEntries,
    MediaMetrics,
    SyncState,
    FieldAssertion,
    FieldEffective,
    ConflictEvent,
    DeviceSyncState,
    Folders,
    FolderTrack,
    Playlists,
    PlaylistTrack,
    Tags,
    TrackTag,
    SmartRules,
    Sets,
    SetTracks,
    Markers,
    Jobs,
    JobEvent,
    CoverCache,
    CompletenessConfig,
    DownloadedFile,
    UndoLog,
    UndoEvent,
    SeedMap,
    BatchLog,
  ],
)
class LocalDatabase extends _$LocalDatabase {
  /// Constructor para inyectar un executor (tests con `NativeDatabase.memory()`).
  LocalDatabase(super.executor);

  /// Apertura real en la app, en background, con PRAGMAs de integridad.
  LocalDatabase.forApp({required String supportDirectory, String fileName = 'library.sqlite3'})
      : super(
          driftDatabase(
            name: 'juicy_crush_library',
            native: DriftNativeOptions(
              databasePath: () async {
                final base = Uri.directory(supportDirectory);
                final dir = Directory.fromUri(base.resolve('juicy-crush/'));
                if (!await dir.exists()) await dir.create(recursive: true);
                return Directory.fromUri(base.resolve('juicy-crush/$fileName')).path;
              },
            ),
          ),
        );

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: createSchema,
        // drift 2.35 reporta downgrades por el MISMO callback (from > to).
        onUpgrade: (m, from, to) async {
          // F1-5: reversión explícita. Nunca toca blobs del motor.
          if (from > to && to < 1) {
            await m.database.customStatement(kDropAll);
            return;
          }
          // v1 base; v2 procedencia por pista; v3 charts/sync (D-MET-05).
          if (from < 1 && to >= 1) await createSchema(m);
          if (from >= 1 && from < 2 && to >= 2) {
            await m.createTable(trackProvenance);
          }
          if (from >= 1 && from < 3 && to >= 3) {
            await m.createTable(chartSnapshots);
            await m.createTable(chartEntries);
            await m.createTable(mediaMetrics);
            await m.createTable(syncState);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await customStatement('PRAGMA busy_timeout = 5000');
          await customStatement('PRAGMA journal_mode = WAL');
        },
      );

  /// Creación completa de v1: tablas + índices + FTS5 + triggers + vista.
  Future<void> createSchema(Migrator m) async {
    await m.createAll();
    await m.database.customStatement(kCreateIndexes);
    await m.database.customStatement(kCreateFts);
    await m.database.customStatement(kCreateTriggers);
    await m.database.customStatement(kCreateCompletenessView);
    await m.database.customStatement(kSeedConfig);
  }
}

/// Reversión explícita v1 -> 0 (F1-5). drift no puede declarar `schemaVersion`
/// 0, por lo que el rollback operativo se invoca desde el llamador.
Future<void> dropSchema(LocalDatabase db) => db.customStatement(kDropAll);
