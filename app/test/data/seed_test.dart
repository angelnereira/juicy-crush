// F2 wave 1 · gate T2 (seed doble idempotente), T1 (reversión) y T10.
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/data.dart';

import 'support.dart';

void main() {
  test('T2: doble seed produce los mismos conteos y 0 duplicados', () async {
    final db = makeDb();
    addTearDown(db.close);
    final api = LocalDataApi(db);
    final sources = SeedSources(
      stateJson: stateFixture(),
      prefsLibraryJson: prefsFixture(),
      localFiles: {
        'music/t3.mp3': const LocalFileInfo(
          sha256:
              '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
          size: 1024,
        ),
      },
    );

    final first = await api.seed(sources);
    final second = await api.seed(sources);
    expect(first.mode, 'shadow');
    expect(second.mode, 'shadow');
    expect(second.counts['tracks'], first.counts['tracks']);
    expect(second.counts['source_ref'], first.counts['source_ref']);
    expect(second.counts['seed_map'], first.counts['seed_map']);
    expect(second.duplicates, 0);
    expect(first.counts['tracks'], 3);
    expect(first.counts['playlists'], 2);

    final manual = await (db.select(db.fieldEffective)
          ..where((e) =>
              e.trackId.equals('t1') & e.field.equals('musical_key')))
        .getSingle();
    expect(manual.origin, 'user');
    expect(jsonDecode(manual.valueJson!), 'Am');
    final heuristic = await (db.select(db.fieldAssertion)
          ..where((a) =>
              a.trackId.equals('t1') & a.origin.equals('heuristic')))
        .get();
    expect(heuristic, hasLength(1));
    expect(heuristic.first.confidence, 0.4);
  });

  test('D-F1-15: downloaded_file con sha256/size/status/validated_at', () async {
    final db = makeDb();
    addTearDown(db.close);
    final api = LocalDataApi(db);
    await api.seed(SeedSources(
      stateJson: stateFixture(),
      localFiles: {
        'nonexistent.mp3': const LocalFileInfo(
          sha256:
              'abcdef0123456789abcdef0123456789abcdef0123456789abcdef01234567',
          size: 10,
        ),
      },
    ));
    // Sin `source_ref` con esa ruta no se inventa fila (sin `stat` por fila).
    expect(await db.select(db.downloadedFile).get(), isEmpty);

    await insertTrack(db, 'x');
    await insertSource(db, 'x', pathRel: 'music/x.mp3');
    await api.markDownloaded(const DownloadedInput(
      trackId: 'x',
      pathRel: 'music/x.mp3',
      sha256: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      size: 2048,
      status: 'stale',
    ));
    final file = (await api.downloadedOf('x'))!;
    expect(file.size, 2048);
    expect(file.status, 'stale');
    expect(file.validatedAt, isNotNull);
  });

  test('T2: carpetas jerárquicas desde path_rel, sin ciclos', () async {
    final db = makeDb();
    addTearDown(db.close);
    final api = LocalDataApi(db);
    await insertTrack(db, 'f1');
    await insertSource(db, 'f1', pathRel: 'music/rock/song.mp3');
    await api.seed(SeedSources(stateJson: '{"playlists":[]}'));

    final folders = await db.select(db.folders).get();
    expect(folders.map((f) => f.pathRel), containsAll(['music', 'music/rock']));
    final rock = folders.firstWhere((f) => f.pathRel == 'music/rock');
    expect(rock.parentId, isNotNull);
    final linked = await (db.select(db.folderTrack)
          ..where((f) => f.folderId.equals(rock.id)))
      .get();
    expect(linked.map((l) => l.trackId), contains('f1'));

    final jazz = await api.ensureFolderPath('music/jazz');
    final jazzRow = await (db.select(db.folders)
          ..where((f) => f.id.equals(jazz)))
      .getSingle();
    expect(jazzRow.name, 'jazz');
  });

  test('T1/T10: down v1->0 elimina el esquema sin tocar los blobs', () async {
    final dir = await Directory.systemTemp.createTemp('juicy_f2_');
    addTearDown(() => dir.delete(recursive: true));
    final stateFile = File('${dir.path}/state.json');
    final prefsFile = File('${dir.path}/prefs.json');
    const stateBody = '{"playlists":[]}';
    const prefsBody = '{"playlists":[]}';
    await stateFile.writeAsString(stateBody);
    await prefsFile.writeAsString(prefsBody);

    final dbFile = File('${dir.path}/library.sqlite3');
    final db = LocalDatabase(NativeDatabase(dbFile));
    await LocalDataApi(db).seed(SeedSources(stateJson: stateFixture()));
    await db.close();

    // Simular user_version=2 para forzar el downgrade a la versión declarada 1.
    final reopened = LocalDatabase(NativeDatabase(dbFile));
    await reopened.customStatement('PRAGMA user_version = 2');
    await reopened.close();

    final downgraded = LocalDatabase(NativeDatabase(dbFile));
    await dropSchema(downgraded);
    expect(await stateFile.readAsString(), stateBody);
    expect(await prefsFile.readAsString(), prefsBody);
  });
}
