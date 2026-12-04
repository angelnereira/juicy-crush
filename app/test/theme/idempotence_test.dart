// JuicyTheme.apply() es idempotente y el tema claro sigue disponible (O5).
// Además verifica la integración tema → tokens en un árbol de widgets.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart' as m3e;
import 'package:juicy_crush_app/theme.dart';
import 'package:juicy_crush_app/widgets/appearance.dart';

Widget _app(Widget child, {bool disableAnimations = false}) => MaterialApp(
      theme: AppTheme.dark,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: child),
      ),
    );

void main() {
  test('apply(apply(x)) conserva esquema, tipografía y densidad', () {
    final once = m3e.JuicyTheme.apply();
    final twice = m3e.JuicyTheme.apply(base: once);

    expect(twice.colorScheme, once.colorScheme);
    expect(twice.textTheme, once.textTheme);
    expect(twice.visualDensity, once.visualDensity);
    expect(twice.materialTapTargetSize, once.materialTapTargetSize);
    expect(twice, once);
  });

  test('apply sobre AppTheme.dark no rompe los componentes del tema', () {
    final original = AppTheme.dark;
    final again = m3e.JuicyTheme.apply(base: original);

    expect(again.colorScheme, original.colorScheme);
    expect(again.textTheme, original.textTheme);
    expect(again.extensions, original.extensions);
    expect(again.navigationBarTheme, original.navigationBarTheme);
    expect(again.cardTheme, original.cardTheme);
    expect(
      again.filledButtonTheme.style?.minimumSize,
      original.filledButtonTheme.style?.minimumSize,
    );
  });

  test('tema claro conservado y con superficie opaca (O5)', () {
    expect(JuicyAppearance.instance.themeData.colorScheme.brightness,
        Brightness.dark);
    final light = AppTheme.light;
    expect(light.colorScheme.brightness, Brightness.light);
    expect(
      light.scaffoldBackgroundColor,
      light.colorScheme.surface,
    );
    expect(
      light.textTheme.bodyMedium?.color,
      isNot(AppTheme.dark.textTheme.bodyMedium?.color),
    );
  });

  testWidgets('el tema expone grilla, táctiles y cifras tabulares', (tester) async {
    late JuicyMetrics observedMetrics;
    late bool tabular;
    late Duration observedMotion;
    await tester.pumpWidget(_app(
      Builder(
        builder: (context) {
          observedMetrics = context.metrics;
          tabular = context.juicy.type
              .numeric(context.type.bodyMedium!)
              .fontFeatures
              ?.any((feature) => feature.feature == m3e.GeneratedTokens.numericFeature) ??
              false;
          observedMotion =
              context.motionDuration(const Duration(milliseconds: 250));
          return const FilledButton(
            onPressed: null,
            child: Text('Aplicar'),
          );
        },
      ),
      disableAnimations: true,
    ));

    expect(observedMetrics.touchTarget, greaterThanOrEqualTo(48));
    expect(tabular, isTrue);
    expect(observedMotion, Duration.zero);
    final size = tester.getSize(find.byType(FilledButton));
    expect(size.height, greaterThanOrEqualTo(48));
  });
}
