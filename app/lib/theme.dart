import 'package:flutter/material.dart';

/// Paleta del rediseño. Los únicos colores literales viven aquí y en el tema.
abstract final class AppColors {
  /// Violeta semilla del esquema Material 3 (también usado por el cue A).
  static const Color seed = Color(0xFF6750A4);

  /// Colores de los cuatro marcadores de cue.
  static const Color cueA = Color(0xFF6750A4); // violeta
  static const Color cueB = Color(0xFFFF6B6B); // coral
  static const Color cueC = Color(0xFF26C6DA); // cian
  static const Color cueD = Color(0xFFFFB300); // ámbar
}

/// Tokens de movimiento compartidos por toda la app.
///
/// Las duraciones y curvas viven aquí para que las transiciones sean
/// consistentes. `context.motionDuration(...)` las desactiva cuando el
/// sistema pide reducir el movimiento.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);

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

/// Métricas de diseño: grid de 4 dp, márgenes de 16 dp, tarjetas de 16 dp
/// y botones de 20 dp de radio. Se expone como [ThemeExtension] para que
/// cualquier widget pueda leerla con `context.metrics`.
class JuicyMetrics extends ThemeExtension<JuicyMetrics> {
  const JuicyMetrics({
    this.grid = 4.0,
    this.margin = 16.0,
    this.cardRadius = 16.0,
    this.buttonRadius = 20.0,
    this.touchTarget = 48.0,
  });

  /// Unidad base del grid (4 dp).
  final double grid;

  /// Margen lateral de pantalla (16 dp).
  final double margin;

  /// Radio de tarjetas (16 dp).
  final double cardRadius;

  /// Radio de botones pastilla (20 dp).
  final double buttonRadius;

  /// Área mínima interactiva (48 dp).
  final double touchTarget;

  double get xxs => grid; // 4
  double get xs => grid * 2; // 8
  double get sm => grid * 3; // 12
  double get md => grid * 4; // 16
  double get lg => grid * 5; // 20
  double get xl => grid * 6; // 24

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

/// Tema oscuro Material 3 con semilla violeta.
abstract final class AppTheme {
  static const JuicyMetrics metrics = JuicyMetrics();
  static const JuicyMotion motion = JuicyMotion();

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      typography: Typography.material2021(colorScheme: scheme),
      // Transparente a propósito: `AmbientBackground` pinta la superficie
      // base (opaca) y la textura detrás de todo el contenido.
      scaffoldBackgroundColor: scheme.surface.withValues(alpha: 0),
      visualDensity: VisualDensity.compact,
      extensions: const <ThemeExtension<dynamic>>[metrics, motion],
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.secondaryContainer,
        surfaceTintColor: scheme.surfaceTint,
        labelTextStyle: WidgetStateProperty.all(
          TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: scheme.onSurfaceVariant,
          ),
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
          minimumSize: Size(64, metrics.touchTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(metrics.buttonRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(64, metrics.touchTarget),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(metrics.buttonRadius),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: Size(64, metrics.touchTarget),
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
