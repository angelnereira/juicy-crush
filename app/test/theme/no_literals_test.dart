// AC-07/AC-09/AC-19 sobre los archivos de tema: sin colores, radios ni
// fontSize literales; grilla 8 dp; táctiles ≥48; naranja no usado en nav/CTA.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/theme.dart';

void main() {
  test('theme.dart y appearance.dart no tienen literales de diseño', () {
    for (final relative in <String>[
      'lib/theme.dart',
      'lib/widgets/appearance.dart',
    ]) {
      final source = File(relative).readAsStringSync();
      expect(source, isNot(matches(RegExp(r'Color\(0x'))), reason: relative);
      expect(source, isNot(contains('0xFF')), reason: relative);
      expect(source, isNot(matches(RegExp(r'Colors\.'))), reason: relative);
      expect(source, isNot(matches(RegExp(r'fontSize:\s*\d'))), reason: relative);
      expect(
        source,
        isNot(matches(RegExp(r'BorderRadius\.circular\(\s*\d'))),
        reason: relative,
      );
      expect(source, isNot(contains('VisualDensity.compact')), reason: relative);
    }
  });

  test('valores de tema iguales a los tokens generados', () {
    expect(AppColors.seed, GeneratedTokens.seedViolet);
    expect(
      AppMotion.fast,
      Duration(milliseconds: GeneratedTokens.motionFastMs),
    );
    expect(
      AppMotion.medium,
      Duration(milliseconds: GeneratedTokens.motionMediumMs),
    );
    expect(AppMotion.slow, Duration(milliseconds: GeneratedTokens.motionSlowMs));

    final m = AppTheme.metrics;
    expect(m.grid, 8);
    expect(m.margin, 16);
    expect(m.cardRadius, 16);
    expect(m.buttonRadius, 24);
    expect(m.touchTarget, 48);
    expect(m.xxs, 8);
    expect(m.xs, 8);
    expect(m.sm, 16);
    expect(m.md, 16);
    expect(m.lg, 24);
    expect(m.xl, 32);
  });

  test('violeta en nav/CTA, naranja no aparece como color de tema', () {
    final dark = AppTheme.dark;
    expect(
      dark.navigationBarTheme.indicatorColor,
      dark.colorScheme.primary,
    );
    expect(
      dark.navigationBarTheme.indicatorColor,
      isNot(GeneratedTokens.accentOrange),
    );
    final buttonStyle = dark.filledButtonTheme.style;
    final minimum = buttonStyle?.minimumSize?.resolve(<WidgetState>{});
    expect(minimum, isNotNull);
    expect(minimum!.height, greaterThanOrEqualTo(AppTheme.metrics.touchTarget));
    expect(minimum.width, greaterThanOrEqualTo(AppTheme.metrics.touchTarget));
  });

  test('una familia tipográfica tokenizada en ambos temas', () {
    for (final theme in <ThemeData>[AppTheme.dark, AppTheme.light]) {
      expect(
        theme.textTheme.bodyMedium?.fontFamily,
        GeneratedTokens.typeFamily,
      );
      expect(
        theme.textTheme.titleLarge?.fontFamily,
        GeneratedTokens.typeFamily,
      );
    }
  });
}
