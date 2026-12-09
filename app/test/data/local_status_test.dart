// Estado verificable de persistencia local: missing / importing / available.
// Fuente de verdad: señales reales del índice Drift (sin descargas ADR-00Y).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/library_index.dart';
import 'package:juicy_crush_app/local_library.dart';

import 'support.dart';

const _sha = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

void main() {
  test('pista desconocida: missing por defecto y función pura', () async {
    final db = makeDb();
    final index = LocalLibraryIndex.forTesting(db);
    addTearDown(index.close);

    expect(await index.statusOf('desconocida'), LocalTrackStatus.missing);
    final facts = await index.factsOf('desconocida');
    expect(facts.hasLocalFile, isFalse);
    expect(facts.importInProgress, isFalse);
    expect(await db.select(db.jobs).get(), isEmpty);

    expect(
      localTrackStatus(const LocalTrackStatusFacts(trackId: 'x')),
      LocalTrackStatus.missing,
    );
    expect(
      localTrackStatus(
        const LocalTrackStatusFacts(trackId: 'x', importInProgress: true),
      ),
      LocalTrackStatus.importing,
    );
    expect(
      localTrackStatus(
        const LocalTrackStatusFacts(
          trackId: 'x',
          downloadedStatus: 'present',
          importInProgress: true,
        ),
      ),
      LocalTrackStatus.available,
    );
  });

  test('transición importing → available coherente con la biblioteca', () async {
    final db = makeDb();
    final index = LocalLibraryIndex.forTesting(db);
    addTearDown(index.close);
    final events = <LocalTrackStatusEvent>[];
    final subscription = index.statusChanges.listen(events.add);
    addTearDown(subscription.cancel);

    await index.importPlaylist(<String, dynamic>{
      'id': 'pl1',
      'title': 'Mi biblioteca',
      'tracks': <Map<String, dynamic>>[
        <String, dynamic>{'id': 't1', 'title': 'Canción'},
      ],
    });
    // Una referencia importada desde YouTube NO es un archivo adquirido.
    expect(await index.statusOf('t1'), LocalTrackStatus.missing);

    await index.beginImport('t1');
    expect(await index.statusOf('t1'), LocalTrackStatus.importing);
    expect((await index.factsOf('t1')).importInProgress, isTrue);

    await index.finishImport(
      't1',
      pathRel: 'music/t1.mp3',
      size: 2048,
      fileSha256: _sha,
    );
    expect(await index.statusOf('t1'), LocalTrackStatus.available);
    expect((await index.factsOf('t1')).importInProgress, isFalse);

    final file = await (db.select(db.downloadedFile)
          ..where((f) => f.trackId.equals('t1')))
        .getSingle();
    expect(file.status, 'present');
    expect(file.sha256, _sha);
    expect(file.size, 2048);
    expect(
      (await index.searchTracks(onlyDownloaded: true))
          .map((track) => track.trackId),
      contains('t1'),
    );
    expect(
      events.map((event) => event.status).toList(),
      <LocalTrackStatus>[
        LocalTrackStatus.importing,
        LocalTrackStatus.available,
      ],
    );
    expect(events.every((event) => event.trackId == 't1'), isTrue);
  });

  test('idempotencia: repetir la misma importación no crea duplicados', () async {
    final db = makeDb();
    final index = LocalLibraryIndex.forTesting(db);
    addTearDown(index.close);

    await index.beginImport('t1');
    await index.beginImport('t1');
    await index.beginImport('t1');
    expect(await db.select(db.jobs).get(), hasLength(1));
    expect(
      LocalLibraryIndex.importIdempotencyKey('t1'),
      (await db.select(db.jobs).get()).single.idempotencyKey,
    );

    await index.finishImport('t1', pathRel: 'music/t1.mp3', size: 1024);
    await index.finishImport('t1', pathRel: 'music/t1.mp3', size: 1024);
    expect(await db.select(db.downloadedFile).get(), hasLength(1));
    expect(await db.select(db.sourceRef).get(), hasLength(1));
    expect(await db.select(db.jobs).get(), hasLength(1));
    expect((await db.select(db.jobs).get()).single.status, 'done');
    expect(await index.statusOf('t1'), LocalTrackStatus.available);

    // Reimportar una pista disponible: la copia local manda y no duplica.
    await index.beginImport('t1');
    expect(await index.statusOf('t1'), LocalTrackStatus.available);
    expect(await db.select(db.jobs).get(), hasLength(1));
  });

  test('sourceRef de YouTube no es copia local; integridad explícita manda', () async {
    final db = makeDb();
    final index = LocalLibraryIndex.forTesting(db);
    addTearDown(index.close);
    await insertTrack(db, 't1');

    await insertSource(db, 't1', pathRel: 'music/referencia.mp3');
    expect(await index.statusOf('t1'), LocalTrackStatus.missing);

    await insertSource(
      db,
      't1',
      kind: 'mp3_file',
      nativeId: 'music/real.mp3',
      pathRel: 'music/real.mp3',
    );
    expect(await index.statusOf('t1'), LocalTrackStatus.available);

    // Un `downloaded_file.absent/stale` pesa más que la referencia de origen.
    await index.setStatus('t1', LocalTrackStatus.missing);
    expect(await index.statusOf('t1'), LocalTrackStatus.missing);
    await index.setStatus('t1', LocalTrackStatus.importing);
    expect(await index.statusOf('t1'), LocalTrackStatus.importing);
    await index.cancelImport('t1');
    expect(await index.statusOf('t1'), LocalTrackStatus.missing);

    expect(
      index.setStatus('t2', LocalTrackStatus.available),
      throwsArgumentError,
    );
  });

  test('LocalLibrary expone consulta y actualización por trackId', () async {
    final db = makeDb();
    final index = LocalLibraryIndex.forTesting(db);
    addTearDown(index.close);
    final library = LocalLibrary(index: index);

    expect(await library.statusOf('t1'), LocalTrackStatus.missing);
    await library.beginImport('t1');
    expect(await library.statusOf('t1'), LocalTrackStatus.importing);
    expect((await library.statusFacts('t1')).hasLocalFile, isFalse);

    await library.finishImport('t1', pathRel: 'music/t1.mp3', size: 512);
    expect(await library.statusOf('t1'), LocalTrackStatus.available);

    await library.setStatus('t1', LocalTrackStatus.missing);
    expect(await library.statusOf('t1'), LocalTrackStatus.missing);

    // Sin índice disponible se degrada a `missing`, sin lanzar errores.
    expect(await LocalLibrary().statusOf('t1'), LocalTrackStatus.missing);
  });
}
