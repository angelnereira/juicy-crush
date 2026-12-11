// Guardas estáticas de la fidelidad visual y del comportamiento de audio.
// Evitan que un refactor devuelva las pantallas a los defectos detectados en
// UI_GAPS.md / UI_REFERENCIA_2026-12-09.md.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('Inicio conserva la jerarquía de la referencia', () {
    final home = _read('lib/screens/home_screen.dart');
    expect(home, contains('Song mixes'));
    expect(home, contains('Forgotten favorites'));
    expect(home, contains('Covers and remixes'));
    expect(home, contains('Podcasts'));
    expect(home, contains('Play all'));
  });

  test('Búsqueda conserva placeholder, filtros y Novedades', () {
    final search = _read('lib/screens/search_screen.dart');
    expect(search, contains('Escribe para buscar'));
    expect(search, contains('Icons.tune'));
    expect(search, contains('NewReleasesScreen'));
    expect(search, contains('Música nueva en tu biblioteca'));
    expect(search, isNot(contains('Reproducir vídeo')));
    expect(search, contains('Tendencias y tops'));
    expect(search, isNot(contains('juicy_search_recent_v2')));
  });

  test('Biblioteca usa chips oscuros y abre el detalle', () {
    final library = _read('lib/screens/library_screen.dart');
    expect(library, contains('backgroundColor: scheme.surfaceContainerHigh'));
    expect(library, contains('PlaylistDetailScreen'));
  });

  test('Novedades existe y no descarga audio', () {
    final releases = _read('lib/screens/new_releases_screen.dart');
    expect(releases, contains('Novedades'));
    expect(releases, contains('Albums & singles'));
    expect(releases, isNot(contains('downloadAudio')));
  });

  test('Detalle de playlist reproduce la captura 4', () {
    final detail = _read('lib/screens/playlist_detail_screen.dart');
    expect(detail, contains('Añadir canción'));
    expect(detail, isNot(contains('Refine')));
    expect(detail, isNot(contains('onPressed ?? () {}')));
  });

  test('Navegación de 3 destinos y ajustes por avatar', () {
    final nav = _read('lib/widgets/dj_nav.dart');
    expect(nav, contains("'Home'"));
    expect(nav, contains("'Search'"));
    expect(nav, contains("'Library'"));
    expect(nav, isNot(contains("'Ajustes'")));
    expect(nav, contains('Icons.bookmark_rounded'));
  });

  test('Reproducción en segundo plano usa la config canónica', () {
    final main = _read('lib/main.dart');
    expect(main, contains('initJuicyAudioService'));
    expect(main, isNot(contains('androidStopForegroundOnPause: true')));
    final handler = _read('lib/audio_handler.dart');
    expect(handler, contains('androidStopForegroundOnPause: false'));
  });

  test('Las carátulas sin URL no quedan vacías', () {
    final artwork = _read('lib/widgets/juicy_artwork.dart');
    expect(artwork, contains('HSVColor'));
    expect(artwork, isNot(contains('Color(0x')));
  });

  test('Reproductor integra opciones y estado local', () {
    final player = _read('lib/screens/now_playing_screen.dart');
    expect(player, contains('TrackOptionsSheet'));
    expect(player, contains('LocalStatusChip'));
    expect(player, contains('Lyrics'));
    expect(player, contains('fetched_at'));
  });

  test('Estado de persistencia local con tres valores', () {
    final chip = _read('lib/widgets/local_status_chip.dart');
    // Una sola fuente de etiquetas y colores: el punto; el chip delega.
    final dot = _read('lib/widgets/local_status_dot.dart');
    expect(chip, contains('LocalStatusDot.labelOf'));
    expect(chip, contains('scheme.tertiary'));
    expect(dot, contains('Sin descargar'));
    expect(dot, contains('En el dispositivo'));
    expect(dot, contains('Importando'));
  });

  test('Punto de estado persistente en el reproductor, sin literales ni Wrap', () {
    expect(_read('lib/screens/now_playing_screen.dart'),
        contains('LocalStatusDot'));
    final dot = _read('lib/widgets/local_status_dot.dart');
    expect(dot, isNot(contains('Color(0x')));
    expect(dot, isNot(contains('Wrap(')));
  });

  test('sin datos ni imagenes hardcodeadas en produccion', _noMockProductionData);

  test('Modal de opciones ofrece etiquetas, metadata e importar/exportar', () {
    final sheet = _read('lib/widgets/track_options_sheet.dart');
    expect(sheet, contains('Editar etiquetas'));
    expect(sheet, contains('Editar metadata'));
    expect(sheet, contains('Importar audio'));
    expect(sheet, contains('Exportar audio'));
    expect(sheet, contains('LocalStatusChip'));
    expect(sheet, isNot(contains('downloadAudio')));
  });
}

void _noMockProductionData() {
  // Sin datos ni imágenes simuladas en el código que se envía en la app:
  // las consultas de ejemplo y el logo como carátula están prohibidos.
  final search = _read('lib/screens/search_screen.dart');
  expect(search, isNot(contains('_sampleQueries')));
  expect(search, isNot(contains('demarco mr chief')));
  final mini = _read('lib/widgets/mini_player.dart');
  expect(mini, isNot(contains('assets/images/logo.png')));
  final artwork = _read('lib/widgets/juicy_artwork.dart');
  expect(artwork, isNot(contains('assets/images/logo.png')));
}

