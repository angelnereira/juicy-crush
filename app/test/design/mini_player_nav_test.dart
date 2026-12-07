// AC-03 mini-player ≤72 dp; AC-04 nav 4 etiquetas exactas sin «Ahora suena»;
// AC-06 táctiles ≥48; AC-18 movimiento reducido => Duration.zero.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_widgets.dart';

import 'support.dart';

void main() {
  testWidgets('mini-player mide 72 dp incluido el inset', (tester) async {
    await tester.pumpWidget(designTestApp(
      JuicyMiniPlayer(
        track: sampleTrack(),
        playing: false,
        progress: 0.25,
        onNext: () {},
      ),
    ));
    final size = tester.getSize(find.byType(JuicyMiniPlayer));
    expect(size.height, lessThanOrEqualTo(72));
    expect(find.byType(IconButton), findsNWidgets(2));
    expect(find.text('Pista de prueba'), findsOneWidget);
  });

  testWidgets('mini-player oculto sin pista; toggle y expandir responden', (tester) async {
    var toggles = 0;
    var expands = 0;
    await tester.pumpWidget(designTestApp(
      JuicyMiniPlayer(
        track: sampleTrack(),
        playing: true,
        progress: 0,
        onToggle: () => toggles++,
        onExpand: () => expands++,
        onNext: () {},
      ),
    ));
    await tester.tap(find.byKey(const ValueKey('miniplayer-toggle')));
    await tester.tap(find.byKey(const ValueKey('miniplayer-next')));
    await tester.tap(find.text('Pista de prueba'));
    expect(toggles, 1);
    expect(expands, 1);

    await tester.pumpWidget(designTestApp(
      const JuicyMiniPlayer(track: null, playing: false, progress: 0),
    ));
    expect(find.byType(IconButton), findsNothing);
    expect(find.text('Pista de prueba'), findsNothing);
  });

  testWidgets('nav tiene 4 destinos exactos, sin «Ahora suena»', (tester) async {
    var selected = -1;
    await tester.pumpWidget(designTestApp(
      JuicyNav(selectedIndex: 0, onDestinationSelected: (i) => selected = i),
    ));
    for (final label in JuicyNav.labels) {
      expect(find.text(label), findsOneWidget);
    }
    expect(JuicyNav.labels, <String>['Home', 'Search', 'Library', 'Ajustes']);
    expect(find.text('Ahora suena'), findsNothing);
    await tester.tap(find.text('Library'));
    expect(selected, 2);
  });

  testWidgets('todos los objetivos táctiles miden ≥48 dp', (tester) async {
    await tester.pumpWidget(designTestApp(
      JuicyMiniPlayer(track: sampleTrack(), playing: false, progress: 0),
    ));
    for (final button in find.byType(IconButton).evaluate()) {
      final size = tester.getSize(find.byWidget(button.widget));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('disableAnimations => duración de movimiento cero', (tester) async {
    Duration? observed;
    await tester.pumpWidget(designTestApp(
      Builder(
        builder: (context) {
          observed = context.designMotion(const Duration(milliseconds: 250));
          return const SizedBox.shrink();
        },
      ),
      disableAnimations: true,
    ));
    expect(observed, Duration.zero);
  });
}
