// F2 wave 2 · P1/H5/K1: búsqueda local sin servidor ni red (0 HttpClient).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  HttpOverrides? previous;

  setUp(() {
    // `global` es sólo setter en el SDK actual; `current` es el getter equivalente.
    previous = HttpOverrides.current;
    HttpOverrides.global = NoNetworkHttpOverrides();
  });

  tearDown(() => HttpOverrides.global = previous);

  test('P1/K1: unicode61 y trigram responden sin red', () async {
    final api = await seedSynthetic(200, prefix: 'Café Vertigo');
    addTearDown(api.close);
    await api.reindexFts();

    final unicode = await api.search('vertigo');
    final trigram = await api.search('Vertig');
    expect(unicode, isNotEmpty);
    expect(trigram, isNotEmpty);
    expect(unicode.first.title, contains('Café Vertigo'));
    expect(
      unicode.map((h) => h.index),
      everyElement(isIn(<String>['unicode61', 'trigram'])),
    );
  });

  test('P1/K1: query vacía no consulta nada y no lanza', () async {
    final api = await seedSynthetic(20);
    addTearDown(api.close);
    expect(await api.search('   '), isEmpty);
  });
}
