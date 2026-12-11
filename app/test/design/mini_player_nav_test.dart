// AC-03 mini-player ≤72 dp; AC-04 nav 3 etiquetas exactas sin «Ahora suena»;
// AC-06 táctiles ≥48; AC-18 movimiento reducido => Duration.zero.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_mini_player.dart';
import 'package:juicy_crush_app/widgets/dj_nav.dart';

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
    // Sin accion de cast cableada no se dibuja un icono inerte.
    expect(find.byType(IconButton), findsNWidgets(1));
    expect(find.byKey(const ValueKey('miniplayer-cast')), findsNothing);
    expect(find.byKey(const ValueKey('miniplayer-toggle')), findsOneWidget);
    expect(find.byKey(const ValueKey('miniplayer-next')), findsNothing);
    expect(find.byIcon(Icons.cast_rounded), findsNothing);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.text('Pista de prueba'), findsOneWidget);
  });

  testWidgets('mini-player oculto sin pista; cast, toggle y expandir responden', (tester) async {
    var casts = 0;
    var toggles = 0;
    var expands = 0;
    await tester.pumpWidget(designTestApp(
      JuicyMiniPlayer(
        track: sampleTrack(),
        playing: true,
        progress: 0,
        onCast: () => casts++,
        onToggle: () => toggles++,
        onExpand: () => expands++,
      ),
    ));
    await tester.tap(find.byKey(const ValueKey('miniplayer-cast')));
    await tester.tap(find.byKey(const ValueKey('miniplayer-toggle')));
    await tester.tap(find.text('Pista de prueba'));
    expect(casts, 1);
    expect(toggles, 1);
    expect(expands, 1);

    await tester.pumpWidget(designTestApp(
      const JuicyMiniPlayer(track: null, playing: false, progress: 0),
    ));
    expect(find.byType(IconButton), findsNothing);
    expect(find.text('Pista de prueba'), findsNothing);
  });

  testWidgets('nav tiene 3 destinos exactos, sin «Ahora suena»', (tester) async {
    var selected = -1;
    await tester.pumpWidget(designTestApp(
      JuicyNav(selectedIndex: 0, onDestinationSelected: (i) => selected = i),
    ));
    for (final label in JuicyNav.labels) {
      expect(find.text(label), findsOneWidget);
    }
    expect(JuicyNav.labels, <String>['Home', 'Search', 'Library']);
    expect(find.text('Ajustes'), findsNothing);
    expect(find.text('Ahora suena'), findsNothing);
    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);
    await tester.tap(find.text('Library'));
    expect(selected, 2);
    await tester.pumpWidget(designTestApp(
      JuicyNav(selectedIndex: 2, onDestinationSelected: (i) => selected = i),
    ));
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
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
