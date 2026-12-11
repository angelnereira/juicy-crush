// Regresión: el back desde «Ahora suena» contrae el reproductor; nunca cierra
// la Activity mientras la capa está expandida (ni durante un doble back).
library;


import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/app_state.dart';
import 'package:juicy_crush_app/main.dart';
import 'package:juicy_crush_app/widgets/appearance.dart';
import 'package:juicy_crush_app/widgets/dj_mini_player.dart';
import 'package:juicy_crush_app/widgets/mini_player.dart';
import 'package:juicy_crush_app/widgets/selected_track.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<MethodCall> calls;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    calls = <MethodCall>[];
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
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => '/tmp/juicy-back-test',
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    selectedTrack.value = <String, dynamic>{
      'id': 'track-1',
      'title': 'Tema de prueba',
      'artist': 'Artista',
    };
    miniPlayerPlaying.value = false;
    miniPlayerProgress.value = 0;
    miniPlayerToggle.value = null;
    miniPlayerNext.value = null;
    miniPlayerPrevious.value = null;
    await JuicyAppearance.instance.load();
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    selectedTrack.value = null;
  });

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      JuicyAppearanceScope(
        child: MaterialApp(
          theme: JuicyAppearance.instance.themeData,
          home: HomePage(settings: AppSettings()..baseUrl = ''),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('back contrae el reproductor y no cierra la app', (tester) async {
    await pumpHome(tester);
    expect(find.byType(JuicyMiniPlayer), findsOneWidget);
    expect(tester.getSize(find.byType(JuicyMiniPlayer)).height, greaterThan(0));

    await tester.tap(find.byKey(const Key('mini-player-open')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.byType(HomePage), findsOneWidget);
    final layer = tester.widget<SlideTransition>(
      find.byKey(const Key('now-playing-layer')),
    );
    expect(layer.position.value, Offset.zero);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(HomePage), findsOneWidget);
    expect(
      calls.where((call) => call.method == 'SystemNavigator.pop'),
      isEmpty,
    );
    expect(tester.getSize(find.byType(JuicyMiniPlayer)).height, greaterThan(0));

    // Ya contraído: el siguiente back sí es salida controlada.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(
      calls.where((call) => call.method == 'SystemNavigator.pop'),
      hasLength(1),
    );
  });
}
