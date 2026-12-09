// Guarda anti-regresión del patrón de capsulillas.
//
// Regla de producto (2026-12-09): los grupos de chips van en UNA sola fila
// horizontal deslizable y con barra invisible. Nada de `Wrap`/`runSpacing` en
// las pantallas principales: desalinea, desperdicia espacio y añade ruido.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

const _mainScreens = <String>[
  'lib/screens/now_playing_screen.dart',
  'lib/screens/home_screen.dart',
  'lib/screens/library_screen.dart',
  'lib/screens/search_screen.dart',
  'lib/screens/playlist_detail_screen.dart',
  'lib/screens/new_releases_screen.dart',
  'lib/widgets/home_cards.dart',
  'lib/widgets/track_options_sheet.dart',
  'lib/widgets/now_playing_hero.dart',
];

void main() {
  test('el rail es horizontal, de altura fija y sin barra visible', () {
    final rail = _read('lib/widgets/juicy_chip_rail.dart');
    expect(rail, contains('SingleChildScrollView'));
    expect(rail, contains('scrollDirection: Axis.horizontal'));
    expect(rail, contains('ScrollBehavior'));
    expect(rail, contains('SizedBox('));
    expect(rail, isNot(contains('Wrap(')));
    expect(rail, isNot(contains('Scrollbar(')));
  });

  test('ninguna pantalla principal envuelve capsulillas en varias filas', () {
    for (final path in _mainScreens) {
      final source = _read(path);
      expect(source, isNot(contains('Wrap(')), reason: '$path usa Wrap');
      expect(source, isNot(contains('runSpacing')),
          reason: '$path usa runSpacing');
    }
  });

  test('los grupos de chips usan el componente único', () {
    for (final path in <String>[
      'lib/screens/now_playing_screen.dart',
      'lib/screens/home_screen.dart',
      'lib/screens/library_screen.dart',
      'lib/screens/search_screen.dart',
      'lib/widgets/track_options_sheet.dart',
    ]) {
      expect(_read(path), contains('JuicyChipRail'), reason: path);
    }
  });

  test('el panel de filtros sólo conserva cuadrículas justificadas', () {
    final filters = _read('lib/widgets/filter_sheet.dart');
    final wraps = 'Wrap('.allMatches(filters).length;
    expect(wraps, lessThanOrEqualTo(2),
        reason: 'quedan $wraps Wrap sin convertir a JuicyChipRail');
    if (wraps > 0) {
      expect(filters, contains('GRID_PERMITIDA'),
          reason: 'todo Wrap restante debe estar justificado');
    }
  });
}
