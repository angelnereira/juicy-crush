// Guardas estáticas de la fidelidad visual: evitan que un refactor posterior
// devuelva las pantallas a los defectos detectados en UI_GAPS.md.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('Inicio conserva la jerarquía de la referencia', () {
    final home = _read('lib/screens/home_screen.dart');
    expect(home, contains('Podcasts'));
    expect(home, contains('Quick picks'));
    expect(home, contains('Speed dial'));
  });

  test('Búsqueda conserva placeholder, filtros y Novedades', () {
    final search = _read('lib/screens/search_screen.dart');
    expect(search, contains('Type to search'));
    expect(search, contains('Icons.tune'));
    expect(search, contains('NewReleasesScreen'));
    expect(search, contains('New music videos'));
  });

  test('Biblioteca usa chips oscuros de alto contraste', () {
    final library = _read('lib/screens/library_screen.dart');
    expect(library, contains('backgroundColor: scheme.surfaceContainerHigh'));
    expect(library, contains('selectedColor: scheme.primaryContainer'));
    expect(library, isNot(contains('selectedColor: scheme.inverseSurface')));
  });

  test('Reproductor usa el hero a sangre completa y métricas', () {
    final player = _read('lib/screens/now_playing_screen.dart');
    expect(player, contains('NowPlayingHero'));
    expect(player, contains('Lyrics'));
    expect(player, contains('fetched_at'));
  });

  test('Las carátulas sin URL no quedan vacías', () {
    final artwork = _read('lib/widgets/juicy_artwork.dart');
    expect(artwork, contains('HSVColor'));
    expect(artwork, isNot(contains('Color(0x')));
  });

  test('Novedades existe y no descarga audio', () {
    final releases = _read('lib/screens/new_releases_screen.dart');
    expect(releases, contains('Novedades'));
    expect(releases, contains('Albums & singles'));
    expect(releases, isNot(contains('downloadAudio')));
  });
}
