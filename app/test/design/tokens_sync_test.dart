// Genera y valida los artefactos derivados de `tokens.json`.
// Es el único «comando de generación» soportado con el toolchain disponible.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/generate_tokens.dart';

void main() {
  test('tokens.g.dart y contrast-report.json se generan desde tokens.json', () {
    final cwd = Directory.current.path;
    expect(
      File('$cwd/lib/design/tokens.json').existsSync(),
      isTrue,
      reason: 'Ejecutar flutter test desde la carpeta app/',
    );

    generateTokens();

    final generated = File('$cwd/lib/design/tokens.g.dart').readAsStringSync();
    final report = jsonDecode(
      File('$cwd/lib/design/contrast-report.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final source = jsonDecode(
      File('$cwd/lib/design/tokens.json').readAsStringSync(),
    ) as Map<String, dynamic>;

    expect(generated, contains("version = '${source['version']}'"));
    expect(generated, contains("'touchMin': 48.0"));
    expect(generated, contains("'miniPlayerH': 72.0"));
    expect(generated, contains('Color(0xFF6750A4)'));
    expect(report['tokenVersion'], source['version']);
    expect(report['allPass'], isTrue, reason: 'AC-08: todos los pares AA');
    for (final pair in (report['pairs'] as List<dynamic>)) {
      expect(pair['pass'], isTrue, reason: 'par ${pair['background']}/'
          '${pair['foreground']} = ${pair['ratio']}:1');
    }
  });
}
