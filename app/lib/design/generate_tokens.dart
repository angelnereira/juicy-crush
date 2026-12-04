// Generador de tokens M3E. Ejecutar desde `app/` con el toolchain de Flutter:
//   flutter test test/design/tokens_sync_test.dart
// (El harness llama a `generateTokens()`. `dart run` directo no sirve: el
// paquete Flutter necesita el compilador del toolchain, no el VM de Dart.)
// Lee `tokens.json` (única fuente editable) y escribe `tokens.g.dart` y
// `contrast-report.json` (salidas generadas, NO editar a mano).
// Las literales de color/radio/tiempo sólo existen en `tokens.json` y en este
// generador; los widgets las consumen exclusivamente desde `tokens.dart`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

void main() => generateTokens();

void generateTokens() {
  final source = File('lib/design/tokens.json');
  final json = jsonDecode(source.readAsStringSync()) as Map<String, dynamic>;

  final seed = _color(json['seed']['violet'] as String);
  final orange = _color(json['accent']['orange'] as String);
  final onOrange = _color(json['accent']['onOrange'] as String);
  final space = json['space'] as Map<String, dynamic>;
  final radius = json['radius'] as Map<String, dynamic>;
  final size = json['size'] as Map<String, dynamic>;
  final motion = json['motion'] as Map<String, dynamic>;
  final contrastMin = json['contrast'] as Map<String, dynamic>;
  final camelot = json['camelot'] as Map<String, dynamic>;
  final type = json['type'] as Map<String, dynamic>;
  final allowed = (json['accent']['allowedUses'] as List<dynamic>).cast<String>();
  final forbidden =
      (json['accent']['forbiddenUses'] as List<dynamic>).cast<String>();

  final buffer = StringBuffer()
    ..writeln('// CÓDIGO GENERADO — no editar. Fuente: lib/design/tokens.json')
    ..writeln('// Regenerar con: flutter test test/design/tokens_sync_test.dart')
    ..writeln("import 'package:flutter/material.dart';")
    ..writeln()
    ..writeln('abstract final class GeneratedTokens {')
    ..writeln("  static const String version = '${json['version']}';")
    ..writeln('  static const Color seedViolet = '
        "${_dartColor(json['seed']['violet'] as String)};")
    ..writeln('  static const Color accentOrange = '
        "${_dartColor(json['accent']['orange'] as String)};")
    ..writeln('  static const Color onAccent = '
        "${_dartColor(json['accent']['onOrange'] as String)};")
    ..writeln('  static const List<String> accentAllowedUses = '
        '${_dartStringList(allowed)};')
    ..writeln('  static const List<String> accentForbiddenUses = '
        '${_dartStringList(forbidden)};')
    ..writeln('  static const Map<String, double> space = <String, double>{');
  space.forEach((k, v) => buffer.writeln("    '$k': ${(v as num).toDouble()},"));
  buffer
    ..writeln('  };')
    ..writeln('  static const Map<String, double> radius = <String, double>{');
  radius.forEach((k, v) => buffer.writeln("    '$k': ${(v as num).toDouble()},"));
  buffer
    ..writeln('  };')
    ..writeln('  static const Map<String, double> size = <String, double>{');
  size.forEach((k, v) => buffer.writeln("    '$k': ${(v as num).toDouble()},"));
  buffer
    ..writeln('  };')
    ..writeln("  static const String typeFamily = '${type['family']}';")
    ..writeln("  static const String numericFeature = '${type['numericFeature']}';")
    ..writeln('  static const int motionFastMs = ${motion['fastMs']};')
    ..writeln('  static const int motionMediumMs = ${motion['mediumMs']};')
    ..writeln('  static const int motionSlowMs = ${motion['slowMs']};')
    ..writeln("  static const String easeOut = '${motion['easeOut']}';")
    ..writeln("  static const String easeInOut = '${motion['easeInOut']}';")
    ..writeln('  static const double contrastNormal = '
        '${(contrastMin['normal'] as num).toDouble()};')
    ..writeln('  static const double contrastLarge = '
        '${(contrastMin['large'] as num).toDouble()};')
    ..writeln('  static const double contrastUi = '
        '${(contrastMin['ui'] as num).toDouble()};')
    ..writeln('  static const double confidenceWarnBelow = '
        '${(json['thresholds']['confidenceWarnBelow'] as num).toDouble()};')
    ..writeln('  static const int jobCancelAfterMs = '
        '${json['thresholds']['jobCancelAfterMs']};')
    ..writeln("  static const String camelotPolicyVersion = "
        "'${camelot['policyVersion']}';")
    ..writeln('  static const int camelotTones = ${camelot['tones']};')
    ..writeln('  static const double camelotHueStepDeg = '
        '${(camelot['hueStepDeg'] as num).toDouble()};')
    ..writeln('}');
  File('lib/design/tokens.g.dart').writeAsStringSync(buffer.toString());

  // Contraste: pares semánticos reales del esquema M3 generado + acento.
  final scheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: Brightness.dark,
  );
  final pairs = <Map<String, dynamic>>[
    _pair('primary', 'onPrimary', scheme.primary, scheme.onPrimary,
        contrastMin['normal'] as num),
    _pair('surface', 'onSurface', scheme.surface, scheme.onSurface,
        contrastMin['normal'] as num),
    _pair('surfaceContainer', 'onSurface', scheme.surfaceContainer,
        scheme.onSurface, contrastMin['normal'] as num),
    _pair('surfaceContainerLow', 'onSurface', scheme.surfaceContainerLow,
        scheme.onSurface, contrastMin['normal'] as num),
    _pair('surfaceContainerHigh', 'onSurfaceVariant',
        scheme.surfaceContainerHigh, scheme.onSurfaceVariant,
        contrastMin['normal'] as num),
    _pair('secondaryContainer', 'onSecondaryContainer',
        scheme.secondaryContainer, scheme.onSecondaryContainer,
        contrastMin['normal'] as num),
    _pair('tertiaryContainer', 'onTertiaryContainer', scheme.tertiaryContainer,
        scheme.onTertiaryContainer, contrastMin['normal'] as num),
    _pair('error', 'onError', scheme.error, scheme.onError,
        contrastMin['normal'] as num),
    _pair('errorContainer', 'onErrorContainer', scheme.errorContainer,
        scheme.onErrorContainer, contrastMin['normal'] as num),
    _pair('accentOrange', 'onAccent', orange, onOrange,
        contrastMin['normal'] as num),
    _pair('surface', 'accentOrange', scheme.surface, orange,
        contrastMin['normal'] as num),
    _pair('surface', 'outline', scheme.surface, scheme.outline,
        contrastMin['ui'] as num),
  ];
  final report = <String, dynamic>{
    'generatedFrom': 'lib/design/tokens.json',
    'tokenVersion': json['version'],
    'flutter': 'ColorScheme.fromSeed(seed: violet, brightness: dark)',
    'thresholds': {
      'normal': contrastMin['normal'],
      'large': contrastMin['large'],
      'ui': contrastMin['ui'],
    },
    'pairs': pairs,
    'allPass': pairs.every((p) => p['pass'] == true),
  };
  File('lib/design/contrast-report.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(report)}\n');

  stdout.writeln(
      'tokens.g.dart + contrast-report.json generados (${pairs.length} pares, '
      'allPass=${report['allPass']}).');
}

Map<String, dynamic> _pair(
  String backgroundName,
  String foregroundName,
  Color background,
  Color foreground,
  num minimum,
) {
  final ratio = _contrast(background, foreground);
  return <String, dynamic>{
    'background': backgroundName,
    'foreground': foregroundName,
    'ratio': double.parse(ratio.toStringAsFixed(3)),
    'minimum': minimum,
    'pass': ratio >= minimum,
  };
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color _color(String hex) => Color(int.parse(hex.substring(2), radix: 16) + 0xFF000000);

String _dartColor(String hex) => 'Color($hex)';

String _dartStringList(List<String> values) =>
    '<String>[${values.map((v) => "'$v'").join(', ')}]';
