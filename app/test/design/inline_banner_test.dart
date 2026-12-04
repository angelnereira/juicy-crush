// AC-17: 0 errores que sustituyan la pantalla; un solo liveRegion.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_widgets.dart';

import 'support.dart';

void main() {
  testWidgets('warning conserva el contenido y usa un solo liveRegion', (tester) async {
    var actionCalls = 0;
    await tester.pumpWidget(designTestApp(
      InlineBanner(
        kind: BannerKind.warning,
        message: 'Sin red: se muestra la caché',
        actions: <BannerAction>[
          BannerAction(label: 'Reintentar', onPressed: () => actionCalls++),
        ],
        dismissible: true,
        onDismiss: () {},
        child: const Text('Contenido conservado'),
      ),
    ));

    expect(find.text('Contenido conservado'), findsOneWidget);
    expect(find.text('Sin red: se muestra la caché'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true),
      findsOneWidget,
    );
    await tester.tap(find.text('Reintentar'));
    expect(actionCalls, 1);
  });

  testWidgets('success no usa acento de alerta', (tester) async {
    await tester.pumpWidget(designTestApp(
      const InlineBanner(kind: BannerKind.success, message: 'Guardado'),
    ));
    expect(find.text('Guardado'), findsOneWidget);
    final text = tester.widget<Text>(find.text('Guardado'));
    expect(text.style?.color, isNot(GeneratedTokens.accentOrange));
  });
}
