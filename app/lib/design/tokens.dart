// Capa pública de tokens M3E. Los valores viven en `tokens.g.dart`, generado
// desde `tokens.json`. Aquí NO hay colores, radios ni tamaños literales.
// Fuentes: docs/f1/03-sistema-diseno.md:24-50; DECISIONS.md D-F1-13.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'tokens.g.dart';

/// Usos permitidos del acento naranja (AC-09). Cualquier otro uso es veto.
enum JuicyAccentUse {
  play('play'),
  progress('progress'),
  confidence('confidence'),
  alert('alert');

  const JuicyAccentUse(this.tokenName);
  final String tokenName;

  static const List<String> allowedTokenNames = GeneratedTokens.accentAllowedUses;
}

/// Colores semánticos: violeta M3 para selección/foco/CTA; naranja **sólo**
/// en los cuatro usos de [JuicyAccentUse].
class JuicyColors {
  const JuicyColors(this.scheme);

  final ColorScheme scheme;

  Color get primary => scheme.primary;
  Color get onPrimary => scheme.onPrimary;
  Color get surface => scheme.surface;
  Color get surfaceContainer => scheme.surfaceContainer;
  Color get surfaceContainerLow => scheme.surfaceContainerLow;
  Color get surfaceContainerHigh => scheme.surfaceContainerHigh;
  Color get onSurface => scheme.onSurface;
  Color get onSurfaceVariant => scheme.onSurfaceVariant;
  Color get outline => scheme.outline;
  Color get outlineVariant => scheme.outlineVariant;
  Color get error => scheme.error;

  /// Reproducción: cabezal y progreso de pista.
  Color get accentPlay => GeneratedTokens.accentOrange;

  /// Progreso determinado de cola de trabajos («n de m»).
  Color get accentProgress => GeneratedTokens.accentOrange;

  /// Confianza baja del análisis. Nunca se aplica a datos manuales.
  Color get accentConfidence => GeneratedTokens.accentOrange;

  /// Aviso/error inline. `error` M3 queda para confirmaciones destructivas.
  Color get accentAlert => GeneratedTokens.accentOrange;

  Color get onAccent => GeneratedTokens.onAccent;

  /// Umbral del motor por debajo del cual se explica la confianza
  /// (`docs/f0/04-datos.md:270`).
  double get confidenceWarnBelow => GeneratedTokens.confidenceWarnBelow;

  /// Tono Camelot derivado por rotación HSL desde la semilla violeta.
  /// Nunca sustituye a la etiqueta textual `código · nombre`.
  Color camelotTone(String code) {
    final index = _camelotIndex(code);
    final seedHsv = HSVColor.fromColor(GeneratedTokens.seedViolet);
    final hue = (seedHsv.hue + index * GeneratedTokens.camelotHueStepDeg) %
        (GeneratedTokens.camelotHueStepDeg * GeneratedTokens.camelotTones);
    return HSVColor.fromAHSV(
      seedHsv.alpha,
      hue,
      seedHsv.saturation,
      seedHsv.value,
    ).toColor();
  }

  int _camelotIndex(String code) {
    final digits = code.replaceAll(RegExp(r'[^0-9]'), '');
    final number = int.tryParse(digits) ?? GeneratedTokens.camelotTones;
    final offset = code.toUpperCase().endsWith('B')
        ? GeneratedTokens.camelotTones ~/ 2
        : 0;
    return (number - 1 + offset) % GeneratedTokens.camelotTones;
  }
}

/// Geometría: grilla de 8 dp, táctiles ≥48, mini-player ≤72 (AC-03/06/19).
class JuicyMetrics {
  const JuicyMetrics();

  double get s0 => GeneratedTokens.space['0']!;
  double get s1 => GeneratedTokens.space['1']!;
  double get s2 => GeneratedTokens.space['2']!;
  double get s3 => GeneratedTokens.space['3']!;
  double get s4 => GeneratedTokens.space['4']!;
  double get s5 => GeneratedTokens.space['5']!;
  double get s6 => GeneratedTokens.space['6']!;

  double get radiusS => GeneratedTokens.radius['s']!;
  double get radiusM => GeneratedTokens.radius['m']!;
  double get radiusL => GeneratedTokens.radius['l']!;

  double get touchMin => GeneratedTokens.size['touchMin']!;
  double get miniPlayerH => GeneratedTokens.size['miniPlayerH']!;
  double get rowH => GeneratedTokens.size['rowH']!;
  double get chipH => GeneratedTokens.size['chipH']!;
  double get cueDot => GeneratedTokens.size['cueDot']!;
  double get icon => GeneratedTokens.size['icon']!;
  double get progressH => GeneratedTokens.size['progressH']!;
  double get waveH => GeneratedTokens.size['waveH']!;

  BorderRadius get cardRadius => BorderRadius.circular(radiusM);
  BorderRadius get chipRadius => BorderRadius.circular(radiusS);
  Size get touchSize => Size(touchMin, touchMin);
}

/// Una sola familia y números tabulares en todos los roles numéricos (AC-10).
class JuicyType {
  JuicyType(this.scheme)
      : scale = Typography.material2021(colorScheme: scheme).white;

  final ColorScheme scheme;
  final TextTheme scale;

  TextStyle get display => _withFamily(scale.displaySmall!);
  TextStyle get headline => _withFamily(scale.headlineSmall!);
  TextStyle get title => _withFamily(scale.titleMedium!);
  TextStyle get body => _withFamily(scale.bodyMedium!);
  TextStyle get label => _withFamily(scale.labelLarge!);

  /// Aplica `FontFeature.tabularFigures()` del token a BPM, duración,
  /// energía, contadores y tiempos de entrada/salida.
  TextStyle numeric(TextStyle base) => base.copyWith(
        fontFamily: GeneratedTokens.typeFamily,
        fontFeatures: <FontFeature>[
          FontFeature(GeneratedTokens.numericFeature),
        ],
      );

  TextStyle _withFamily(TextStyle s) =>
      s.copyWith(fontFamily: GeneratedTokens.typeFamily);
}

/// Duraciones y curvas del sistema (AC-18). `designMotion` las lleva a cero
/// cuando el sistema pide reducir movimiento.
class JuicyMotion {
  const JuicyMotion();

  Duration get fast => Duration(milliseconds: GeneratedTokens.motionFastMs);
  Duration get medium => Duration(milliseconds: GeneratedTokens.motionMediumMs);
  Duration get slow => Duration(milliseconds: GeneratedTokens.motionSlowMs);

  Curve get easeOut => switch (GeneratedTokens.easeOut) {
        'easeOutCubic' => Curves.easeOutCubic,
        _ => Curves.easeOut,
      };

  Curve get easeInOut => switch (GeneratedTokens.easeInOut) {
        'easeInOutCubic' => Curves.easeInOutCubic,
        _ => Curves.easeInOut,
      };
}

/// Agregado que consumen todos los componentes: `final t = context.juicy;`
class JuicyTokens {
  JuicyTokens(BuildContext context) : scheme = Theme.of(context).colorScheme;

  final ColorScheme scheme;
  JuicyColors get colors => JuicyColors(scheme);
  JuicyMetrics get metrics => const JuicyMetrics();
  JuicyType get type => JuicyType(scheme);
  JuicyMotion get motion => const JuicyMotion();
}

extension JuicyContextX on BuildContext {
  JuicyTokens get juicy => JuicyTokens(this);

  /// Respeta `MediaQuery.disableAnimationsOf` en TODAS las animaciones.
  Duration designMotion(Duration duration) =>
      MediaQuery.disableAnimationsOf(this) ? Duration.zero : duration;
}

/// Tema oscuro M3 con semilla violeta, Roboto y targets padded.
/// Se aplica como `MaterialApp(theme: JuicyTheme.apply())`; no toca
/// `pubspec.yaml` ni el tema heredado (`docs/f1/03-sistema-diseno.md:268-280`).
class JuicyTheme {
  JuicyTheme._();

  static ThemeData apply({
    Brightness brightness = Brightness.dark,
    ThemeData? base,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: GeneratedTokens.seedViolet,
      brightness: brightness,
    );
    final textTheme = Typography.material2021(colorScheme: scheme)
        .white
        .apply(fontFamily: GeneratedTokens.typeFamily);
    return (base ?? ThemeData()).copyWith(
      colorScheme: scheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
