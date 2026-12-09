// Capturas visuales de las pantallas reales con datos de ejemplo.
//
// Genera PNG en test/capturas/capturas/ para revisión humana frente a la
// referencia de YouTube Music (docs/REFERENCIA_VISUAL_YTMUSIC_2026-11-29.md).
//
//   flutter test --update-goldens test/capturas/captures_test.dart
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/app_state.dart';
import 'package:juicy_crush_app/main.dart';
import 'package:juicy_crush_app/screens/now_playing_screen.dart';
import 'package:juicy_crush_app/widgets/mini_player.dart';
import 'package:juicy_crush_app/widgets/selected_track.dart';
import 'package:juicy_crush_app/widgets/ambient_background.dart';
import 'package:juicy_crush_app/widgets/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  final icons = FontLoader('MaterialIcons');
  final iconFile = File('/home/angel-nereira/.local/opt/gravital-talk/data/flutter_assets/fonts/MaterialIcons-Regular.otf');
  if (iconFile.existsSync()) {
    icons.addFont(Future.value(ByteData.sublistView(iconFile.readAsBytesSync())));
  }
  await icons.load();
  final loader = FontLoader('Roboto');
  for (final path in <String>[
    '/home/angel-nereira/opt/flutter/engine/src/flutter/txt/third_party/fonts/Roboto-Regular.ttf',
    '/home/angel-nereira/opt/flutter/engine/src/flutter/txt/third_party/fonts/Roboto-Medium.ttf',
    '/home/angel-nereira/.bun/install/cache/@betteroffice/fonts@0.4.0@@@1/assets/Roboto-Bold.ttf',
  ]) {
    final file = File(path);
    if (file.existsSync()) {
      loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
  }
  await loader.load();
}

Map<String, dynamic> _track(String id, String title, String artist, int secs,
        {int views = 0, String? bpm, String? key}) =>
    <String, dynamic>{
      'id': id,
      'title': title,
      'channel': artist,
      'duration_secs': secs,
      'view_count': views,
      'bpm': ?bpm,
      'musical_key': ?key,
      'published_at': '2026-03-14',
    };

String _seed() {
  final dance = <String, dynamic>{
    'id': 'PLdance01',
    'title': 'Fiesta en casa',
    'url': 'https://music.youtube.com/playlist?list=PLdance01',
    'tracks': <Map<String, dynamic>>[
      _track('v01', 'Medianoche', 'Akim', 214, views: 46000000, bpm: '124', key: 'Am'),
      _track('v02', 'Si tu cama hablara', 'Akim', 199, views: 38000),
      _track('v03', 'Peli de terror', 'DJ Flow', 163, views: 4800000, bpm: '128', key: 'F'),
      _track('v04', 'Luces de neón', 'Marina', 233, views: 182000),
      _track('v05', 'Baila conmigo', 'El Kan', 201, views: 1200000),
      _track('v06', 'Ritmo del barrio', 'Los del Sur', 187, views: 940000),
      _track('v07', 'Fuego lento', 'Sofía Reyes', 244, views: 63000000),
      _track('v08', 'Después de medianoche', 'Nébula', 210, views: 72000),
    ],
  };
  final relax = <String, dynamic>{
    'id': 'PLrelax01',
    'title': 'Relajado',
    'url': 'https://music.youtube.com/playlist?list=PLrelax01',
    'tracks': <Map<String, dynamic>>[
      _track('r01', 'Café y lluvia', 'Ana Paz', 251, views: 8800000),
      _track('r02', 'Domingo lento', 'Banda Azul', 262, views: 410000),
      _track('r03', 'Hasta el amanecer', 'Marta', 229, views: 1500000),
      _track('r04', 'Viento suave', 'Ciro', 275, views: 330000),
      _track('r05', 'Bruma', 'Lía', 240, views: 560000),
    ],
  };
  final workout = <String, dynamic>{
    'id': 'PLwork01',
    'title': 'Entrenamiento',
    'url': 'https://music.youtube.com/playlist?list=PLwork01',
    'tracks': <Map<String, dynamic>>[
      _track('w01', 'A toda máquina', 'Kilo', 182, views: 23000000, bpm: '140'),
      _track('w02', 'Sin frenos', 'Danna', 176, views: 3100000),
      _track('w03', 'Empuja', 'Metró', 191, views: 99000),
      _track('w04', 'Adrenalina', 'Vox', 168, views: 5400000),
    ],
  };
  return jsonEncode(<String, dynamic>{
    'playlists': <Map<String, dynamic>>[dance, relax, workout],
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  // Un único salto de reloj cubre el timeout HTTP de 12 s sin cientos de frames.
  await tester.pump(const Duration(seconds: 13));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('capturas/$name.png'),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => '/tmp/juicy-captures',
    );
    await _loadFonts();
  });

  Future<AppSettings> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    selectedTrack.value = null;
    miniPlayerPlaying.value = false;
    miniPlayerProgress.value = 0.0;
    SharedPreferences.setMockInitialValues(<String, Object>{
      'juicy_local_library_v1': _seed(),
      'pref_auto_download': 'false',
    });
    await JuicyAppearance.instance.load();
    final settings = AppSettings()..baseUrl = '';
    await tester.pumpWidget(
      JuicyAppearanceScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: JuicyAppearance.instance.themeData,
          builder: (context, child) => AmbientBackground(child: child),
          home: HomePage(settings: settings),
        ),
      ),
    );
    await _settle(tester);
    return settings;
  }

  testWidgets('01 inicio', (tester) async {
    await boot(tester);
    await _shot(tester, '01_home');
  });

  testWidgets('02 busqueda', (tester) async {
    await boot(tester);
    await tester.tap(find.text('Search'));
    await _settle(tester);
    await _shot(tester, '02_search');
  });

  testWidgets('03 biblioteca', (tester) async {
    await boot(tester);
    await tester.tap(find.text('Library'));
    await _settle(tester);
    await _shot(tester, '03_library');
  });

  testWidgets('07 novedades', (tester) async {
    await boot(tester);
    selectedTrack.value = _track('v01', 'Medianoche', 'Akim', 214);
    miniPlayerPlaying.value = false;
    miniPlayerProgress.value = 0.18;
    await tester.tap(find.text('Search'));
    await _settle(tester);
    await tester.tap(find.text('New releases'));
    await _settle(tester);
    await _shot(tester, '07_new_releases');
  });

  testWidgets('04 ajustes', (tester) async {
    await boot(tester);
    await tester.tap(find.text('Ajustes'));
    await _settle(tester);
    await _shot(tester, '04_settings');
  });

  testWidgets('05 ahora suena', (tester) async {
    final settings = await boot(tester);
    selectedTrack.value = _track('v01', 'Medianoche', 'Akim', 214, views: 46000000);
    miniPlayerPlaying.value = true;
    miniPlayerProgress.value = 0.12;
    await _settle(tester);
    await _shot(tester, '05_home_miniplayer');

    await tester.pumpWidget(
      JuicyAppearanceScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: JuicyAppearance.instance.themeData,
          home: NowPlayingScreen(settings: settings),
        ),
      ),
    );
    await _settle(tester);
    await _shot(tester, '06_now_playing');
  });
}
