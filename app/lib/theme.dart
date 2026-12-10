// Tema M3 heredado, realimentado desde los tokens generados de F2 wave 1.
// Aquí NO hay colores, radios ni fontSize literales: se leen de
// `design/tokens.g.dart` a través de `design/tokens.dart`.
// Fuentes: docs/f1/03-sistema-diseno.md:24-50; DECISIONS.md D-F1-13;
// docs/f1/03-sistema-diseno.md:268-280 (O1/O5).
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'design/design.dart' as m3e;

/// Paleta heredada. Los valores vienen de la única fuente de tokens.
abstract final class AppColors {
  /// Violeta semilla del esquema Material 3.
  static const Color seed = m3e.GeneratedTokens.seedViolet;

  // Aliases transitorios para `cue_pad.dart`/`onboarding.dart` (fuera de esta
  // propiedad). No son literales: son colores del archivo generado. La
  // diferenciación A–D sigue apoyada en letra + forma; cuando esos widgets
  // migren a `context.juicy.colors.camelotTone(code)` podrán retirarse.
  static const Color cueA = m3e.GeneratedTokens.seedViolet;
  static const Color cueB = m3e.GeneratedTokens.onAccent;
  static const Color cueC = m3e.GeneratedTokens.seedViolet;
  static const Color cueD = m3e.GeneratedTokens.onAccent;
}

/// Duraciones y curvas tokenizadas (`motion.fast/medium/slow`).
abstract final class AppMotion {
  static const Duration fast =
      Duration(milliseconds: m3e.GeneratedTokens.motionFastMs);
  static const Duration medium =
      Duration(milliseconds: m3e.GeneratedTokens.motionMediumMs);
  static const Duration slow =
      Duration(milliseconds: m3e.GeneratedTokens.motionSlowMs);

  static const Curve easeOutCubic = Curves.easeOutCubic;
  static const Curve easeInOutCubic = Curves.easeInOutCubic;
}

/// Movimiento expuesto como [ThemeExtension], igual que [JuicyMetrics].
class JuicyMotion extends ThemeExtension<JuicyMotion> {
  const JuicyMotion({
    this.fast = AppMotion.fast,
    this.medium = AppMotion.medium,
    this.slow = AppMotion.slow,
    this.easeOut = AppMotion.easeOutCubic,
    this.easeInOut = AppMotion.easeInOutCubic,
  });

  final Duration fast;
  final Duration medium;
  final Duration slow;
  final Curve easeOut;
  final Curve easeInOut;

  @override
  JuicyMotion copyWith({
    Duration? fast,
    Duration? medium,
    Duration? slow,
    Curve? easeOut,
    Curve? easeInOut,
  }) {
    return JuicyMotion(
      fast: fast ?? this.fast,
      medium: medium ?? this.medium,
      slow: slow ?? this.slow,
      easeOut: easeOut ?? this.easeOut,
      easeInOut: easeInOut ?? this.easeInOut,
    );
  }

  @override
  JuicyMotion lerp(ThemeExtension<JuicyMotion>? other, double t) {
    if (other is! JuicyMotion) return this;
    Duration mixDuration(Duration a, Duration b) => a + (b - a) * t;
    return JuicyMotion(
      fast: mixDuration(fast, other.fast),
      medium: mixDuration(medium, other.medium),
      slow: mixDuration(slow, other.slow),
      easeOut: t < 0.5 ? easeOut : other.easeOut,
      easeInOut: t < 0.5 ? easeInOut : other.easeInOut,
    );
  }
}

/// Métricas heredadas sobre la grilla de 8 dp de los tokens.
/// `xxs/xs` = 8, `sm/md` = 16, `lg` = 24, `xl` = 32;`táctil` = 48.
/// Se expone como [ThemeExtension] para `context.metrics`.
class JuicyMetrics extends ThemeExtension<JuicyMetrics> {
  JuicyMetrics({
    double? grid,
    double? margin,
    double? cardRadius,
    double? buttonRadius,
    double? touchTarget,
  })  : grid = grid ?? const m3e.JuicyMetrics().s1,
        margin = margin ?? const m3e.JuicyMetrics().s2,
        cardRadius = cardRadius ?? const m3e.JuicyMetrics().radiusM,
        buttonRadius = buttonRadius ?? const m3e.JuicyMetrics().radiusL,
        touchTarget = touchTarget ?? const m3e.JuicyMetrics().touchMin;

  /// Unidad base de la grilla (8 dp).
  final double grid;

  /// Margen lateral de pantalla (16 dp).
  final double margin;

  /// Radio de tarjetas (16 dp).
  final double cardRadius;

  /// Radio de botones pastilla (24 dp).
  final double buttonRadius;

  /// Área mínima interactiva (48 dp).
  final double touchTarget;

  double get xxs => grid;
  double get xs => grid;
  double get sm => grid * 2;
  double get md => grid * 2;
  double get lg => grid * 3;
  double get xl => grid * 4;

  @override
  JuicyMetrics copyWith({
    double? grid,
    double? margin,
    double? cardRadius,
    double? buttonRadius,
    double? touchTarget,
  }) {
    return JuicyMetrics(
      grid: grid ?? this.grid,
      margin: margin ?? this.margin,
      cardRadius: cardRadius ?? this.cardRadius,
      buttonRadius: buttonRadius ?? this.buttonRadius,
      touchTarget: touchTarget ?? this.touchTarget,
    );
  }

  @override
  JuicyMetrics lerp(ThemeExtension<JuicyMetrics>? other, double t) {
    if (other is! JuicyMetrics) return this;
    double mix(double a, double b) => a + (b - a) * t;
    return JuicyMetrics(
      grid: mix(grid, other.grid),
      margin: mix(margin, other.margin),
      cardRadius: mix(cardRadius, other.cardRadius),
      buttonRadius: mix(buttonRadius, other.buttonRadius),
      touchTarget: mix(touchTarget, other.touchTarget),
    );
  }
}

/// Temas M3 oscuro y claro derivados de la semilla violeta.
/// El tema claro SE CONSERVA (objeción O5, decisión humana pendiente).
abstract final class AppTheme {
  static final JuicyMetrics metrics = JuicyMetrics();
  static const JuicyMotion motion = JuicyMotion();

  static ThemeData get dark => _build(Brightness.dark, opaqueSurface: false);
  static ThemeData get light => _build(Brightness.light, opaqueSurface: true);

  static ThemeData _build(
    Brightness brightness, {
    required bool opaqueSurface,
  }) {
    final base = m3e.JuicyTheme.apply(brightness: brightness);
    final scheme = base.colorScheme;
    final textTheme = _textTheme(brightness, scheme);
    return base.copyWith(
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
      // En oscuro `AmbientBackground` pinta la superficie opaca detrás.
      scaffoldBackgroundColor:
          opaqueSurface ? scheme.surface : scheme.surface.withValues(alpha: 0),
      extensions: <ThemeExtension<dynamic>>[metrics, motion],
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        // Violeta = selección de nav; naranja queda reservado a los 4 usos.
        indicatorColor: scheme.primary,
        surfaceTintColor: scheme.surfaceTint,
        labelTextStyle: WidgetStateProperty.all(
          textTheme.labelMedium!.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: EdgeInsets.symmetric(
          horizontal: metrics.margin,
          vertical: metrics.xxs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(metrics.cardRadius),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(metrics.touchTarget, metrics.touchTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(metrics.buttonRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(metrics.touchTarget, metrics.touchTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(metrics.buttonRadius),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: Size(metrics.touchTarget, metrics.touchTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(metrics.buttonRadius),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(metrics.buttonRadius),
        ),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(metrics.cardRadius),
        ),
      ),
    );
  }

  /// `JuicyTheme.apply` usa la rama `white` para los dos brillos; aquí se
  /// elige la rama correcta de `Typography.material2021` sin tocar `design/**`.
  static TextTheme _textTheme(Brightness brightness, ColorScheme scheme) {
    final typography = Typography.material2021(colorScheme: scheme);
    final source =
        brightness == Brightness.dark ? typography.white : typography.black;
    return source.apply(fontFamily: m3e.GeneratedTokens.typeFamily);
  }
}

/// Accesos cómodos a tema, colores, tipografía y métricas desde cualquier
/// widget, sin colores literales.
extension JuicyThemeX on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;

  TextTheme get type => Theme.of(this).textTheme;

  JuicyMetrics get metrics =>
      Theme.of(this).extension<JuicyMetrics>() ?? AppTheme.metrics;

  JuicyMotion get motion =>
      Theme.of(this).extension<JuicyMotion>() ?? AppTheme.motion;

  /// Respeta `MediaQuery.disableAnimations`: devuelve cero cuando el usuario
  /// ha pedido menos movimiento. Úsalo en todas las transiciones.
  Duration motionDuration(Duration duration) =>
      MediaQuery.disableAnimationsOf(this) ? Duration.zero : duration;
}
