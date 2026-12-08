// FR-002 · Procedencia en Drift: valor por defecto y round-trip.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/data.dart';

import 'support.dart';

void main() {
  test('sin registro: unknown, no declarado', () async {
    final db = makeDb();
    addTearDown(db.close);
    await insertTrack(db, 't1');
    final info = await TrackProvenanceApi(db).read('t1');
    expect(info.trackId, 't1');
    expect(info.originKind, 'unknown');
    expect(info.isDeclared, isFalse);
  });

  test('round-trip conserva origen, licencia y referencia', () async {
    final db = makeDb();
    addTearDown(db.close);
    await insertTrack(db, 't1');
    final api = TrackProvenanceApi(db);
    await api.put(
      't1',
      originKind: 'user_file',
      license: 'propietario',
      authorizationRef: 'grant-123',
      acquiredAt: 1234,
    );
    final info = await api.read('t1');
    expect(info.originKind, 'user_file');
    expect(info.license, 'propietario');
    expect(info.authorizationRef, 'grant-123');
    expect(info.acquiredAt, 1234);
    expect(info.isDeclared, isTrue);

    // Una segunda escritura reemplaza, no duplica (primary key = track_id).
    await api.put('t1', originKind: 'youtube_reference');
    final again = await api.read('t1');
    expect(again.originKind, 'youtube_reference');
    expect(again.license, isNull);
  });

  test('la hoja de editor muestra procedencia y no ofrece descarga', () {
    final sheet = File('lib/widgets/track_editor_sheet.dart').readAsStringSync();
    expect(sheet, contains('Procedencia'));
    expect(sheet, contains('Origen desconocido'));
    expect(sheet, isNot(contains('downloadAudio')));
    expect(sheet, isNot(contains('startDownload')));
  });
}
