// Guarda estática del punto de estado persistente del archivo de audio.
//
// Regla de producto (2026-12-09): un `LocalStatusDot` por pista en TODAS las
// superficies donde aparece una canción; tres estados (`missing`, `importing`,
// `available`), sin colores literales. Excepción justificada y verificada:
// `now_playing_hero.dart` sólo pinta la carátula/título de la pista actual y
// expone el slot `status`; es la pantalla quien le inyecta el dot.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

const _surfaces = <String>[
  'lib/screens/home_screen.dart',
  'lib/widgets/home_cards.dart',
  'lib/screens/library_screen.dart',
  'lib/screens/search_screen.dart',
  'lib/screens/now_playing_screen.dart',
  'lib/screens/playlist_detail_screen.dart',
  'lib/screens/new_releases_screen.dart',
  'lib/widgets/track_options_sheet.dart',
];

void main() {
  test('toda superficie con pistas integra LocalStatusDot', () {
    for (final path in _surfaces) {
      expect(
        _read(path),
        contains('LocalStatusDot'),
        reason: '$path no muestra el punto de estado del archivo de audio',
      );
    }
  });

  test('el hero delega el dot a la pantalla: no lista pistas ni decide estado',
      () {
    final hero = _read('lib/widgets/now_playing_hero.dart');
    expect(hero, contains('final Widget? status'));
    expect(hero, contains('if (status != null)'));
    expect(hero, isNot(contains('ListView')));
    expect(hero, isNot(contains('LocalTrackStatus')));

    final player = _read('lib/screens/now_playing_screen.dart');
    expect(player, contains('NowPlayingHero'));
    expect(player, contains('LocalStatusDot'));
  });

  test('el indicador conserva los tres estados y el ColorScheme', () {
    final dot = _read('lib/widgets/local_status_dot.dart');
    for (final status in <String>['missing', 'importing', 'available']) {
      expect(dot, contains('LocalTrackStatus.$status'));
    }
    expect(dot, contains('Sin descargar'));
    expect(dot, contains('Importando…'));
    expect(dot, contains('En el dispositivo'));
    expect(dot, contains('ColorScheme'));
    expect(dot, isNot(contains('Color(0x')));
  });
}
