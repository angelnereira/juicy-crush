// Music Lake (ADR-00W): una sola carpeta, playlists como referencias por ID.
// BD en memoria (`makeDb`) + directorio temporal como documentos de la app;
// no se descarga audio ni se modifican goldens.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/library_index.dart';
import 'package:juicy_crush_app/data/search.dart' show MetadataField;
import 'package:juicy_crush_app/local_library.dart';
import 'package:juicy_crush_app/music_lake.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  late Directory documents;
  late MusicLake lake;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    documents = await Directory.systemTemp.createTemp('juicy_music_lake_');
    lake = MusicLake(documentsPath: documents.path);
    await lake.ensureDirectory();
  });

  tearDown(() {
    if (documents.existsSync()) documents.deleteSync(recursive: true);
  });

  Map<String, dynamic> playlist(
    String id,
    Map<String, dynamic> track,
  ) =>
      <String, dynamic>{
        'id': id,
        'title': 'Set $id',
        'tracks': <Map<String, dynamic>>[track],
      };

  test('nombre canónico estable y referencia lógica (sin copia física)', () {
    final name = MusicLake.canonicalFileName('t1', 'Café: Vertigo / Parte', '.MP3');
    expect(
      name,
      MusicLake.canonicalFileName('t1', 'Café: Vertigo / Parte', '.MP3'),
    );
    expect(name, startsWith('t1 - '));
    expect(name, endsWith('.mp3'));
    expect(name.contains('/'), isFalse);
    expect(name.contains(':'), isFalse);

    final rel = lake.pathRelFor('t1', title: 'Café Vertigo');
    expect(rel, 'MusicLake/t1 - Café Vertigo.mp3');
    expect(lake.isLakePath(rel), isTrue);
    expect(lake.isLakePath('music/t1.mp3'), isFalse);
    expect(lake.directoryRel, 'MusicLake');
    expect(lake.directoryPath, contains('MusicLake'));
    expect(lake.pathFor('t1', title: 'Café Vertigo'), lake.pathForRel(rel));

    // La playlist guarda el ID + ruta lógica; el audio no se copia aquí.
    final ref = lake.reference('t1', title: 'Café Vertigo');
    expect(ref.trackId, 't1');
    expect(ref.pathRel, rel);
    expect(ref.fileName, 't1 - Café Vertigo.mp3');
    expect(Directory(lake.directoryPath).listSync(), isEmpty);

    final hash = sha256.convert(utf8.encode('audio')).toString();
    final refs = <MusicLakeReference>[
      ref.copyWith(sha256: hash),
      lake.reference('t2', title: 'Otra', sha256: hash),
    ];
    expect(lake.dedupeByHash(refs), hasLength(1));
    expect(lake.canonicalForHash(refs, hash)!.trackId, 't1');
    expect(lake.hashCount(refs, hash), 2);
  });

  test('importar dos veces el mismo archivo: una entrada física y dos referencias',
      () async {
    final db = makeDb();
    final index = LocalLibraryIndex.forTesting(db, lake: lake);
    addTearDown(index.close);
    final library = LocalLibrary(index: index);

    final bytes = utf8.encode('audio autorizado del usuario');
    final hash = sha256.convert(bytes).toString();
    final canonical = lake.pathRelFor('t1', title: 'Canción Uno');
    await File(lake.pathFor('t1', title: 'Canción Uno')).writeAsBytes(bytes);

    final first = playlist('pl1', <String, dynamic>{
      'id': 't1',
      'title': 'Canción Uno',
      'sha256': hash,
    });
    await library.upsertPlaylist(first);
    // Otra playlist con el mismo contenido (hash): referencia, no copia.
    await library.upsertPlaylist(playlist('pl2', <String, dynamic>{
      'id': 't2',
      'title': 'Canción Dos',
      'sha256': hash,
    }));
    // Reimportar la misma playlist no crea una segunda entrada física.
    await library.upsertPlaylist(first);

    final files = await db.select(db.downloadedFile).get();
    expect(files, hasLength(1));
    expect(files.single.trackId, 't1');
    expect(files.single.pathRel, canonical);
    expect(files.single.sha256, hash);
    expect(files.single.status, 'present');

    final physical = Directory(lake.directoryPath)
        .listSync()
        .whereType<File>()
        .toList();
    expect(physical, hasLength(1));

    // Las playlists referencian por ID: dos filas, ninguna copia de audio.
    final references = await db.select(db.playlistTrack).get();
    expect(references, hasLength(2));
    expect(references.map((r) => r.trackId), containsAll(<String>['t1', 't2']));
    expect(
      references.map((r) => r.playlistId),
      containsAll(<String>['pl1', 'pl2']),
    );
    expect((await index.playlistOrder('pl1')).single.trackId, 't1');

    // Un mismo hash existe una sola vez y ambas pistas apuntan a esa ruta.
    expect(await index.trackIdByHash(hash), 't1');
    expect(await index.lakeHashIndex(), hasLength(1));
    final lakeRefs = await (db.select(db.sourceRef)
          ..where((r) => r.kind.equals('mp3_file')))
        .get();
    expect(lakeRefs, hasLength(2));
    expect(lakeRefs.every((r) => r.pathRel == canonical), isTrue);
    expect(await index.statusOf('t1'), LocalTrackStatus.available);
    expect(await index.statusOf('t2'), LocalTrackStatus.available);
  });

  test('available sólo cuando el archivo existe realmente en el lake', () async {
    final db = makeDb();
    final index = LocalLibraryIndex.forTesting(db, lake: lake);
    addTearDown(index.close);
    final library = LocalLibrary(index: index);

    final rel = lake.pathRelFor('t1', title: 'Canción Uno');
    final absolute = lake.pathForRel(rel);
    // Señal durable `present` pero SIN archivo: el estado no se inventa.
    await library.finishImport('t1', pathRel: rel, size: 16);
    expect(await library.statusOf('t1'), LocalTrackStatus.missing);
    expect((await library.statusFacts('t1')).hasLocalFile, isFalse);

    await File(absolute).writeAsBytes(utf8.encode('audio local'));
    expect(await library.statusOf('t1'), LocalTrackStatus.available);
    expect((await library.statusFacts('t1')).hasLocalFile, isTrue);

    // upsertPlaylist reutiliza las filas existentes y no cambia el estado.
    await library.upsertPlaylist(playlist('pl1', <String, dynamic>{
      'id': 't1',
      'title': 'Canción Uno',
    }));
    expect(await library.statusOf('t1'), LocalTrackStatus.available);
    expect(await db.select(db.downloadedFile).get(), hasLength(1));

    await File(absolute).delete();
    expect(await library.statusOf('t1'), LocalTrackStatus.missing);
    expect((await library.statusFacts('t1')).hasLocalFile, isFalse);
  });

  test('fachada de búsqueda por metadata con límite y paginación', () async {
    final db = makeDb();
    final index = LocalLibraryIndex.forTesting(db, lake: lake);
    addTearDown(index.close);

    await index.importPlaylist(<String, dynamic>{
      'id': 'pl1',
      'title': 'Set',
      'tracks': <Map<String, dynamic>>[
        <String, dynamic>{'id': 't1', 'title': 'Lago Azul'},
        <String, dynamic>{'id': 't2', 'title': 'Lago Verde'},
        <String, dynamic>{'id': 't3', 'title': 'Lago Rojo'},
      ],
    });
    expect(await index.reindexMetadataSearch(), 3);

    final first = await index.searchMetadata('lago', limit: 2);
    expect(first, hasLength(2));
    expect(first.first.matched(MetadataField.title), isTrue);
    final second = await index.searchMetadata('lago', limit: 2, offset: 2);
    expect(second, hasLength(1));
    expect(first.map((h) => h.trackId), isNot(contains(second.single.trackId)));
    expect(await index.searchMetadata('lago', limit: 0), isEmpty);
    expect(await index.searchMetadata('   '), isEmpty);
  });
}
