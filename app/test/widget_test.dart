import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:juicy_crush_app/main.dart';

void main() {
  testWidgets('la app arranca sin errores', (WidgetTester tester) async {
    await tester.pumpWidget(const JuicyApp());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
