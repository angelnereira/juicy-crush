// Caratula con cache persistente: sin red visible degradado, sin fades.
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/widgets/juicy_artwork.dart';

void main() {
  testWidgets('url invalida degrada sin excepcion y sin fades', (tester) async {
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true, devicePixelRatio: 3.0),
        child: MaterialApp(
          home: Scaffold(
            body: JuicyArtwork(
              url: 'https://invalid.example/x.jpg',
              size: 48,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
    final cached = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(cached.fadeInDuration, Duration.zero);
    expect(cached.fadeOutDuration, Duration.zero);
    expect(cached.memCacheWidth, 144);
  });
}
