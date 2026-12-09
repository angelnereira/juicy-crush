// El patrón de chips: una sola fila, scroll lateral, sin barra visible.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/widgets/juicy_chip_rail.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('muchos chips no se envuelven: una sola altura y scroll lateral',
      (tester) async {
    final chips = List<Widget>.generate(
      12,
      (i) => JuicyRailItem(
        key: ValueKey<int>(i),
        child: ActionChip(label: Text('Chip $i'), onPressed: () {}),
      ),
    );
    await tester.pumpWidget(_app(JuicyChipRail(children: chips)));

    final rail = tester.getRect(find.byType(JuicyChipRail));
    expect(rail.height, 48);

    // Todas las capsulillas comparten la misma línea vertical.
    final first = tester.getCenter(find.byKey(const ValueKey<int>(0)));
    final last = tester.getCenter(find.byKey(const ValueKey<int>(11)));
    expect(first.dy, last.dy);

    // La última queda fuera de pantalla y se alcanza deslizando.
    expect(tester.getRect(find.byKey(const ValueKey<int>(11))).right,
        greaterThan(800));
    final before = tester.getRect(find.byKey(const ValueKey<int>(11))).right;
    await tester.drag(find.byType(SingleChildScrollView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    final after = tester.getRect(find.byKey(const ValueKey<int>(11))).right;
    expect(after, lessThan(before));
  });

  testWidgets('no pinta Scrollbar y no produce excepciones de layout',
      (tester) async {
    await tester.pumpWidget(_app(
      JuicyChipRail(
        children: List<Widget>.generate(
          20,
          (i) => JuicyRailItem(child: Chip(label: Text('C$i'))),
        ),
      ),
    ));
    expect(find.byType(Scrollbar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('spacing y height personalizados se respetan', (tester) async {
    await tester.pumpWidget(_app(
      JuicyChipRail(
        spacing: 24,
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: const <Widget>[
          JuicyRailItem(height: 60, child: Chip(label: Text('A'))),
          JuicyRailItem(height: 60, child: Chip(label: Text('B'))),
        ],
      ),
    ));
    expect(tester.getRect(find.byType(JuicyChipRail)).height, 60);
    final a = tester.getRect(find.text('A'));
    final b = tester.getRect(find.text('B'));
    expect(b.left - a.right, greaterThan(0));
  });
}
