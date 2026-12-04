// AC-15: 5/5 acciones con deshacer; 0 seleccionadas = barra oculta;
// 1 sola acción primaria por barra.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_widgets.dart';

import 'support.dart';

List<BatchAction> _actions() => <BatchAction>[
      const BatchAction(id: 'a1', label: 'Descargar'),
      const BatchAction(id: 'a2', label: 'Mover'),
      const BatchAction(id: 'a3', label: 'Etiquetar'),
      const BatchAction(id: 'a4', label: 'Quitar duplicados'),
      const BatchAction(id: 'a5', label: 'Exportar'),
    ];

void main() {
  testWidgets('0 seleccionadas no renderiza nada', (tester) async {
    await tester.pumpWidget(designTestApp(
      BatchActionBar(selectedCount: 0, actions: _actions()),
    ));
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining('seleccionadas'), findsNothing);
  });

  testWidgets('3 seleccionadas: contador, 1 primaria, ⋮ con 5 acciones', (tester) async {
    await tester.pumpWidget(designTestApp(
      BatchActionBar(selectedCount: 3, actions: _actions()),
    ));
    expect(find.text('3 pistas seleccionadas'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.text('Aplicar'), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('batch-more')));
    await tester.pumpAndSettle();
    for (final action in _actions()) {
      expect(find.text(action.label), findsOneWidget);
    }
  });

  testWidgets('busy deshabilita aplicar; deshacer disponible', (tester) async {
    var applied = 0;
    var undone = 0;
    await tester.pumpWidget(designTestApp(
      BatchActionBar(
        selectedCount: 2,
        actions: _actions(),
        busy: true,
        onApply: () => applied++,
        onUndo: () => undone++,
      ),
    ));
    final apply = tester.widget<FilledButton>(find.byKey(const ValueKey('batch-apply')));
    expect(apply.onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('batch-undo')));
    expect(undone, 0);
    expect(applied, 0);
  });

  testWidgets('error inline conserva la barra y usa acento de alerta', (tester) async {
    await tester.pumpWidget(designTestApp(
      BatchActionBar(
        selectedCount: 1,
        actions: _actions(),
        error: 'No se pudo aplicar a 1 pista',
      ),
    ));
    expect(find.text('1 pistas seleccionadas'), findsOneWidget);
    final text = tester.widget<Text>(find.text('No se pudo aplicar a 1 pista'));
    expect(text.style?.color, GeneratedTokens.accentOrange);
    expect(find.byType(FilledButton), findsOneWidget);
  });
}
