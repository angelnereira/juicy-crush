// Gestos, háptica, animaciones y notificaciones: comportamiento verificable.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/download_notifications.dart';
import 'package:juicy_crush_app/theme.dart';
import 'package:juicy_crush_app/widgets/appearance.dart';
import 'package:juicy_crush_app/widgets/dj_mini_player.dart';
import 'package:juicy_crush_app/widgets/juicy_haptics.dart';

void main() {
  group('transiciones del tema', () {
    testWidgets('todas las plataformas usan transiciones sin predictive-back', (tester) async {
      late PageTransitionsTheme transitions;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) {
              transitions = Theme.of(context).pageTransitionsTheme;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(
        transitions.builders[TargetPlatform.android],
        isA<FadeForwardsPageTransitionsBuilder>(),
      );
      expect(
        transitions.builders[TargetPlatform.linux],
        isA<FadeForwardsPageTransitionsBuilder>(),
      );
      expect(
        transitions.builders[TargetPlatform.iOS],
        isA<CupertinoPageTransitionsBuilder>(),
      );
    });
  });

  group('JuicyHaptics', () {
    final calls = <MethodCall>[];

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call);
        return null;
      });
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        (call) async => null,
      );
    });

    tearDown(() async {
      await JuicyAppearance.instance.setHapticsEnabled(true);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        null,
      );
      calls.clear();
    });

    test('desactivada no llama al canal; activada sí', () async {
      await JuicyAppearance.instance.load();
      await JuicyAppearance.instance.setHapticsEnabled(false);
      JuicyHaptics.selection();
      await Future<void>.delayed(Duration.zero);
      expect(
        calls.where((c) => c.method == 'HapticFeedback.vibrate'),
        isEmpty,
      );

      await JuicyAppearance.instance.setHapticsEnabled(true);
      JuicyHaptics.selection();
      await Future<void>.delayed(Duration.zero);
      expect(
        calls.where((c) => c.method == 'HapticFeedback.vibrate'),
        hasLength(1),
      );
    });
  });

  group('DownloadNotifications', () {
    test('sin inicializar es no-op y no lanza', () async {
      expect(DownloadNotifications.isReady, isFalse);
      await DownloadNotifications.showProgress(title: 'Descargando');
      await DownloadNotifications.showDone(ok: true);
      await DownloadNotifications.showDone(ok: false);
      await DownloadNotifications.close();
    });
  });

  group('gestos del mini-player', () {
    testWidgets('deslizar al izquierda siguiente, a la derecha anterior', (tester) async {
      var next = 0;
      var previous = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: JuicyTheme.apply(),
          home: Scaffold(
            body: JuicyMiniPlayer(
              track: const TrackView(id: 't1', title: 'Tema', artist: 'Artista'),
              playing: true,
              progress: 0.5,
              onToggle: () {},
              onNext: () => next++,
              onPrevious: () => previous++,
            ),
          ),
        ),
      );
      await tester.fling(
        find.byType(JuicyMiniPlayer),
        const Offset(-400, 0),
        1000,
      );
      await tester.pump();
      expect(next, 1);

      await tester.fling(
        find.byType(JuicyMiniPlayer),
        const Offset(400, 0),
        1000,
      );
      await tester.pump();
      expect(previous, 1);
    });

    testWidgets('deslizar arriba abre Ahora suena', (tester) async {
      var expanded = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: JuicyTheme.apply(),
          home: Scaffold(
            body: JuicyMiniPlayer(
              track: const TrackView(id: 't1', title: 'Tema', artist: 'Artista'),
              playing: true,
              progress: 0.5,
              onToggle: () {},
              onExpand: () => expanded++,
            ),
          ),
        ),
      );
      await tester.fling(
        find.byType(JuicyMiniPlayer),
        const Offset(0, -400),
        1000,
      );
      await tester.pump();
      expect(expanded, 1);
    });
  });
}
