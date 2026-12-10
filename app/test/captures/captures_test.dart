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
import 'package:juicy_crush_app/screens/playlist_detail_screen.dart';
import 'package:juicy_crush_app/screens/settings_screen.dart';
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

Map<String, dynamic> _track(
  String id,
  String title,
  String artist,
  int secs, {
  int views = 0,
  int likes = 0,
  int comments = 0,
  bool verified = false,
  bool explicit = false,
  String? bpm,
  String? key,
}) =>
    <String, dynamic>{
      'id': id,
      'title': title,
      'channel': artist,
      'duration_secs': secs,
      'view_count': views,
      'like_count': likes,
      'comment_count': comments,
      'verified': verified,
      'explicit': explicit,
      'published_at': '2026-03-14',
      'bpm': ?bpm,
      'musical_key': ?key,
    };

Map<String, dynamic> _playlist(
  String id,
  String title,
  List<Map<String, dynamic>> tracks, {
  String owner = 'Ángel Nereira',
  String kind = 'Playlist',
}) =>
    <String, dynamic>{
      'id': id,
      'title': title,
      'url': 'https://music.youtube.com/playlist?list=$id',
      'owner': owner,
      'kind': kind,
      'track_count': tracks.length,
      'tracks': tracks,
    };

String _seed() {
  final dancehall = _playlist('PLdance', 'Dancehall Planet', [
    _track('v01', 'Destiny', 'Buju Banton', 237,
        views: 41000000, likes: 86000, comments: 1000, verified: true),
    _track('v02', 'Wrong Way', 'El Kid', 214, views: 94000),
    _track('v03', 'Es Épico', 'Canserbero', 233,
        views: 738000000, explicit: true),
    _track('v04', 'ElloXX (feat. Don Pablo Mures & Real Boss)',
        'Yemil, Gared, Eiby & Valentino GRM', 221,
        views: 724000000, explicit: true),
    _track('v05', 'Boi Listen', 'She Rasta', 153, verified: true),
    _track('v06', 'BAD & BBC RICH', 'Mavado, DJ MAC & CrashDummy', 145,
        verified: true, explicit: true),
    _track('v07', 'General', 'Skillibeng', 119, verified: true),
    _track('v08', 'W.Y.F.L.', 'Remy Ma, DJ MAC & CrashDummy', 139,
        explicit: true),
    _track('v09', 'Clarks Again', 'Vybz Kartel', 149, verified: true),
    _track('v10', 'Come Breed Me', 'Vybz Kartel', 200, explicit: true),
    _track('v11', 'Mad at Night', 'Valiant', 145, explicit: true),
    _track('v12', 'Champion (feat. Jigsy King, Capleton, Buju Banton & Shabba Ranks)',
        'Yellow Man', 251),
    _track('v13', 'Dying (feat. Serani)', 'Mavado', 210),
    _track('v14', 'Colouring Book', 'Vybz Kartel & Notnice', 182),
    _track('v15', 'Like Glue', 'Sean Paul', 213),
  ]);
  final forgotten = _playlist('PLforgotten', 'Forgotten favorites', [
    _track('f01', 'Hiucker Francis (El Panda) - No Va A Volver (Ft Cheka)',
        'Dangelo Producer', 232, views: 1400),
    _track('f02', 'Archive Mix', 'YouTube Music', 3600, views: 98000),
    _track('f03', 'Peli De Terror Mix', 'DJ Flow', 2900, views: 45000),
  ], kind: 'Mix');
  final covers = _playlist('PLcovers', 'Covers and remixes', [
    _track('c01', 'No Va A Volver (Remix)', 'Hiucker Francis', 245),
    _track('c02', 'Destiny (Cover)', 'Buju Banton Tribute', 231),
  ], kind: 'Mix');
  final others = <Map<String, dynamic>>[
    _playlist('PLliked', 'Liked Music', [], kind: 'Auto playlist'),
    _playlist('PLepisodes', 'New Episodes', [], kind: 'Auto playlist'),
    _playlist('PLbeat', 'Beat', [
      _track('b01', 'Mad Cry', 'Skillibeng', 178),
      _track('b02', 'Beat de la casa', 'Ángel Nereira', 190),
    ]),
    _playlist('PLelkid', 'El Kid: Colección Completa por Tempo (Oficiales y Clásicos)', [
      _track('e01', 'Wrong Way', 'El Kid', 214),
      _track('e02', 'Straight', 'El Kid', 201),
    ]),
    _playlist('PLtop', 'Top2026', [
      _track('t01', 'Happy', 'Varios', 198),
    ]),
    _playlist('PL507', '507-Outta-Control-Plena-2026', [
      _track('p01', 'Spontanitr', 'Plena 507', 205),
    ]),
    _playlist('PLcrush', 'Crush-2026', [
      _track('cr01', 'Peli De Terror', 'DJ Flow', 163),
    ]),
  ];
  return jsonEncode(<String, dynamic>{
    'playlists': <Map<String, dynamic>>[
      dancehall,
      forgotten,
      covers,
      ...others,
    ],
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
  // Drena timeouts de manifiesto/spool (25 s + reintentos) para que no quede
  // ningún Timer vivo al cerrar el test.
  await tester.pump(const Duration(seconds: 75));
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

  testWidgets('08 detalle de playlist', (tester) async {
    final settings = await boot(tester);
    final seed = jsonDecode(_seed()) as Map<String, dynamic>;
    final playlist = (seed['playlists'] as List).first as Map<String, dynamic>;
    await tester.pumpWidget(
      JuicyAppearanceScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: JuicyAppearance.instance.themeData,
          builder: (context, child) => AmbientBackground(child: child),
          home: PlaylistDetailScreen(settings: settings, playlist: playlist),
        ),
      ),
    );
    await _settle(tester);
    await _shot(tester, '08_playlist_detail');
  });

  testWidgets('04 ajustes', (tester) async {
    final settings = await boot(tester);
    // La referencia no tiene pestaña «Ajustes»: se abre desde el avatar.
    await tester.pumpWidget(
      JuicyAppearanceScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: JuicyAppearance.instance.themeData,
          builder: (context, child) => AmbientBackground(child: child),
          home: SettingsScreen(settings: settings),
        ),
      ),
    );
    await _settle(tester);
    await _shot(tester, '04_settings');
  });

  testWidgets('05 ahora suena', (tester) async {
    final settings = await boot(tester);
    selectedTrack.value = _track('v01', 'Destiny', 'Buju Banton', 237, views: 41000000, likes: 86000, comments: 1000);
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
    // Drena la cadena de reintentos manifiesto/spool que la selección
    // disparó al montar «Ahora suena» (timeouts de 8/25 s encadenados).
    await tester.pump(const Duration(seconds: 180));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 180));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  });
}
