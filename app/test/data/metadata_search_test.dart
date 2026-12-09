// Búsqueda avanzada por metadata (índices FTS existentes + letra opcional).
// BD en memoria, sin esquema nuevo ni migraciones: `customSelect` sobre lo que
// ya existe en `fts_track` / `fts_track_trigram` / `field_effective`.
library;

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/api.dart';
import 'package:juicy_crush_app/data/db/database.dart';
import 'package:juicy_crush_app/data/models.dart';
import 'package:juicy_crush_app/data/search.dart';

import 'support.dart';

Future<void> insertLyrics(
  LocalDatabase db,
  String trackId,
  String lyrics,
) async {
  await db.into(db.fieldEffective).insert(
        FieldEffectiveCompanion.insert(
          trackId: trackId,
          field: 'lyrics',
          valueJson: Value(jsonEncode(lyrics)),
          origin: 'user',
          confidence: 1.0,
          updatedAt: 1,
        ),
      );
}

Future<LocalDataApi> seed(LocalDatabase db) async {
  final api = LocalDataApi(db);
  await insertTrack(db, 't1', title: 'Café Vertigo', channel: 'Radio Uno');
  await insertTrack(db, 't2', title: 'Otra canción', channel: 'Café Canal');
  await insertTrack(db, 't3', title: 'Sin nombre');
  await insertTrack(db, 't4', title: 'Pista etiquetada');
  await insertTrack(db, 't5', title: 'Pista con ruta');
  await insertTrack(db, 't6', title: 'Instrumental');

  await api.applyAssertion(
    AssertionInput(
      trackId: 't3',
      field: 'notes',
      value: 'nota manual del DJ',
      origin: 'user',
      observedAt: 1,
    ),
  );
  await api.batchSetTags(trackIds: <String>['t4'], tags: <String>['verano']);
  await insertSource(
    db,
    't5',
    kind: 'mp3_file',
    nativeId: 'music/rareza.mp3',
    pathRel: 'music/rareza.mp3',
  );
  await insertLyrics(db, 't6', 'corazón de cristal en la madrugada');
  await api.reindexFts();
  return api;
}

void main() {
  test('título y artista: unicode61 pliega diacríticos y dice dónde coincidió',
      () async {
    final db = makeDb();
    addTearDown(db.close);
    await seed(db);

    final byTitle = await searchMetadata(db, 'cafe vertigo');
    expect(byTitle.map((h) => h.trackId), contains('t1'));
    final titleHit = byTitle.firstWhere((h) => h.trackId == 't1');
    expect(titleHit.title, 'Café Vertigo');
    expect(titleHit.fields, contains(MetadataField.title));
    expect(titleHit.source, 'local');
    expect(titleHit.score, isNegative);

    final byArtist = await searchMetadata(db, 'canal');
    final artistHit = byArtist.firstWhere((h) => h.trackId == 't2');
    expect(artistHit.fields, contains(MetadataField.artist));
  });

  test('tags, notas y ruta siguen los índices existentes (sin letra)', () async {
    final db = makeDb();
    addTearDown(db.close);
    await seed(db);
    // Sin letra para estas pistas: la búsqueda no depende de `lyrics`.
    expect(
      await db.customSelect(
        "SELECT COUNT(*) AS n FROM field_effective WHERE field = 'lyrics'",
      ).map((r) => r.read<int>('n')).getSingle(),
      1,
    );

    final byTag = await searchMetadata(db, 'verano');
    expect(byTag.single.trackId, 't4');
    expect(byTag.single.fields, contains(MetadataField.tags));

    final byNotes = await searchMetadata(db, 'manual');
    expect(byNotes.single.trackId, 't3');
    expect(byNotes.single.fields, contains(MetadataField.notes));

    final byPath = await searchMetadata(db, 'rareza');
    expect(byPath.single.trackId, 't5');
    expect(byPath.single.fields, contains(MetadataField.path));
    expect(byPath.single.hasLyrics, isFalse);
  });

  test('trigram: substring del título sin segunda consulta por campo', () async {
    final db = makeDb();
    addTearDown(db.close);
    await seed(db);

    final hits = await searchMetadata(db, 'ertig');
    expect(hits.map((h) => h.trackId), contains('t1'));
    expect(
      hits.firstWhere((h) => h.trackId == 't1').fields,
      contains(MetadataField.title),
    );
  });

  test('letra disponible en field_effective: coincide y se marca como letra',
      () async {
    final db = makeDb();
    addTearDown(db.close);
    await seed(db);

    final byLyrics = await searchMetadata(db, 'cristal');
    expect(byLyrics.single.trackId, 't6');
    expect(byLyrics.single.fields, contains(MetadataField.lyrics));
    expect(byLyrics.single.hasLyrics, isTrue);
    expect(byLyrics.single.score, isNegative);

    // Plegado de diacríticos también sobre el texto de la letra.
    final byFolded = await searchMetadata(db, 'corazon');
    expect(byFolded.single.trackId, 't6');
    expect(byFolded.single.fields, contains(MetadataField.lyrics));

    expect(await searchMetadata(db, 'no existe esa frase'), isEmpty);
  });

  test('sin ninguna letra la búsqueda por metadata sigue funcionando', () async {
    final db = makeDb();
    addTearDown(db.close);
    final api = LocalDataApi(db);
    await insertTrack(db, 'solo', title: 'Solamente metadata', channel: 'Dos');
    await api.reindexFts();

    final hits = await searchMetadata(db, 'metadata');
    expect(hits.single.trackId, 'solo');
    expect(hits.single.fields, contains(MetadataField.title));
    expect(hits.single.hasLyrics, isFalse);
  });

  test('la letra funciona aunque el índice FTS esté vacío', () async {
    final db = makeDb();
    addTearDown(db.close);
    await insertTrack(db, 'sin-indice', title: 'Sin índice');
    await insertLyrics(db, 'sin-indice', 'verso de lluvia en el patio');

    final hits = await searchMetadata(db, 'lluvia');
    expect(hits.single.trackId, 'sin-indice');
    expect(hits.single.hasLyrics, isTrue);
    expect(hits.single.fields, contains(MetadataField.lyrics));
  });

  test('coincidencias en varios campos se combinan y respetan limit', () async {
    final db = makeDb();
    addTearDown(db.close);
    await seed(db);
    // Mismo token en título y letra: un único hit con ambos indicadores.
    await insertLyrics(db, 't1', 'vertigo en la pista');

    final combined = await searchMetadata(db, 'vertigo');
    final hit = combined.firstWhere((h) => h.trackId == 't1');
    expect(hit.fields, containsAll(<MetadataField>[
      MetadataField.title,
      MetadataField.lyrics,
    ]));
    expect(combined.where((h) => h.trackId == 't1'), hasLength(1));

    final limited = await searchMetadata(db, 'a', limit: 2);
    expect(limited, hasLength(lessThanOrEqualTo(2)));
    expect(await searchMetadata(db, '   '), isEmpty);
    expect(await searchMetadata(db, 'cafe', limit: 0), isEmpty);
  });

  test('pistas eliminadas no aparecen ni por metadata ni por letra', () async {
    final db = makeDb();
    addTearDown(db.close);
    await seed(db);
    await (db.update(db.tracks)..where((t) => t.trackId.equals('t6')))
        .write(const TracksCompanion(deletedAt: Value(2)));

    final hits = await searchMetadata(db, 'cristal');
    expect(hits.map((h) => h.trackId), isNot(contains('t6')));
  });
}
