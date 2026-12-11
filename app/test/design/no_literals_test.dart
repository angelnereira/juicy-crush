// AC-07/AC-09/AC-19: linter AST-lite sobre el código escrito a mano.
// Los literales de diseño sólo pueden vivir en tokens.json / tokens.g.dart.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // Solo widgets vivos: los fantasma (track row, banner, editor colapsable,
  // timeline, waveform) se borraron en la consolidación v0.11.10.
  final widgets = <String>[
    'dj_mini_player.dart',
    'dj_nav.dart',
  ];

  test('0 colores/radios/fontSize literales en widgets nuevos', () {
    for (final name in widgets) {
      final source = File('lib/widgets/$name').readAsStringSync();
      expect(source, isNot(matches(RegExp(r'Color\(0x'))), reason: name);
      expect(
        source,
        isNot(matches(RegExp(r'BorderRadius\.circular\(\s*\d'))),
        reason: name,
      );
      expect(source, isNot(matches(RegExp(r'fontSize:\s*\d'))), reason: name);
      expect(
        source,
        isNot(matches(RegExp(r'(width|height):\s*\d+'))),
        reason: '$name: usa tokens de geometría',
      );
      expect(
        source,
        isNot(matches(RegExp(r'EdgeInsets[^\n]*\b(6|10|14)\b'))),
        reason: '$name: grilla 8 dp (AC-19)',
      );
    }
  });

  test('naranja restringido a 4 usos allowlisted', () {
    final allowed = <String, Set<String>>{
      'accentPlay': <String>{
        'dj_mini_player.dart',
      },
      'accentProgress': <String>{},
      'accentConfidence': <String>{},
      'accentAlert': <String>{}
    };
    for (final token in allowed.keys) {
      for (final name in widgets) {
        final source = File('lib/widgets/$name').readAsStringSync();
        if (source.contains(token)) {
          expect(
            allowed[token]!.contains(name),
            isTrue,
            reason: '$token no permitido en $name',
          );
        }
      }
    }
    expect(
      File('lib/widgets/dj_nav.dart').readAsStringSync(),
      isNot(contains('accent')),
    );
  });

  test('tokens.dart y view_models.dart tampoco tienen literales de diseño', () {
    for (final relative in <String>[
      'lib/design/tokens.dart',
      'lib/design/view_models.dart',
    ]) {
      final source = File(relative).readAsStringSync();
      expect(source, isNot(matches(RegExp(r'Color\(0x'))), reason: relative);
      expect(source, isNot(matches(RegExp(r'fontSize:\s*\d'))), reason: relative);
    }
  });
}
