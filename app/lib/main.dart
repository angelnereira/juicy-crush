import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import 'app_state.dart';
import 'audio_handler.dart';
import 'design/design.dart';
import 'local_engine.dart';
import 'screens/home_screen.dart';
import 'screens/library_screen.dart';
import 'screens/now_playing_screen.dart';
import 'screens/onboarding.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'widgets/ambient_background.dart';
import 'widgets/appearance.dart';
import 'widgets/dj_mini_player.dart';
import 'widgets/dj_nav.dart';
import 'widgets/home_cards.dart';
import 'widgets/mini_player.dart';
import 'widgets/selected_track.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preferencias de apariencia (tema/idioma) antes del primer frame.
  await JuicyAppearance.instance.load();

  // Arte local: se materializa el asset incluido, sin peticiones de red.
  await prepareLocalArtwork();

  // Sesión nativa (notificación, auriculares, Bluetooth, lock screen). Si la
  // plataforma no la ofrece, la reproducción en primer plano sigue activa.
  try {
    await AudioService.init(
      builder: () => juicyAudioHandler,
      config: AudioServiceConfig(
        androidNotificationChannelId: 'com.juicycrush.juicy_crush_app.audio',
        androidNotificationChannelName: 'Reproducción',
        androidNotificationChannelDescription:
            'Controles de la pista que está sonando',
        androidNotificationIcon: 'mipmap/ic_launcher',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: true,
        androidResumeOnClick: true,
        preloadArtwork: false,
        artDownscaleWidth: 256,
        artDownscaleHeight: 256,
      ),
    );
  } catch (_) {
    // Sin notificación nativa: no es una razón para no abrir la app.
  }

  runApp(const JuicyApp());
}

class JuicyApp extends StatefulWidget {
  const JuicyApp({super.key});

  @override
  State<JuicyApp> createState() => _JuicyAppState();
}

class _JuicyAppState extends State<JuicyApp> {
  final _settings = AppSettings();
  bool? _onboardingDone;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  /// Local-first: arranca el motor incluido antes de mostrar nada al DJ.
  Future<void> _bootstrap() async {
    await _settings.load();
    if (_settings.localFirst) {
      final base = await LocalEngine.start();
      if (base != null) {
        _settings.update(base: base, tokenValue: '');
      }
    }
    final done = await OnboardingScreen.isDone();
    if (!mounted) return;
    setState(() => _onboardingDone = done);
  }

  Future<void> _finishOnboarding() async {
    await OnboardingScreen.markDone();
    if (!mounted) return;
    setState(() => _onboardingDone = true);
  }

  @override
  Widget build(BuildContext context) {
    final done = _onboardingDone;
    final Widget home = switch (done) {
      null => const Scaffold(body: Center(child: CircularProgressIndicator())),
      true => HomePage(settings: _settings),
      false => OnboardingScreen(onFinished: _finishOnboarding),
    };

    // Tema e idioma elegidos en Ajustes se aplican a TODA la app, no sólo a
    // la pantalla de ajustes. JuicyAppearanceScope expone además AppStrings.
    return AnimatedBuilder(
      animation: JuicyAppearance.instance,
      builder: (context, child) => JuicyAppearanceScope(
        child: MaterialApp(
          title: 'juicy-crush',
          debugShowCheckedModeBanner: false,
          theme: JuicyAppearance.instance.themeData,
          locale: JuicyAppearance.instance.locale,
          builder: (context, child) => AmbientBackground(child: child),
          home: child,
        ),
      ),
      child: home,
    );
  }
}

/// Navegación principal con cuatro pestañas y un reproductor persistente.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  bool _showNowPlaying = false;

  void _openNowPlaying() {
    if (!mounted || _showNowPlaying) return;
    setState(() => _showNowPlaying = true);
  }

  void _closeNowPlaying() {
    if (!mounted || !_showNowPlaying) return;
    setState(() => _showNowPlaying = false);
  }

  Duration _durationOf(Map<String, dynamic>? track) {
    final raw = track?['duration_secs'] ?? track?['duration'];
    final seconds = raw is num
        ? raw.toInt()
        : int.tryParse(raw?.toString() ?? '') ?? 0;
    return Duration(seconds: seconds < 0 ? 0 : seconds);
  }

  String _artistOf(Map<String, dynamic> track) {
    for (final key in <String>[
      'artist',
      'channel',
      'channel_title',
      'playlist_title',
      'author',
      'uploader',
    ]) {
      final value = track[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return 'Artista desconocido';
  }

  /// El estado real lo publica «Ahora suena» mediante los notificadores
  /// compartidos; esta superficie sólo los presenta y emite acciones.
  Widget _globalMiniPlayer() {
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: selectedTrack,
      builder: (context, track, _) {
        final id = track?['id']?.toString() ?? '';
        if (track == null || id.isEmpty) return const SizedBox.shrink();
        final title = homeTitle(track, fallback: 'Nada sonando ahora');
        final view = TrackView(
          id: id,
          title: title,
          artist: _artistOf(track),
          duration: _durationOf(track),
          artworkPath: homeArtworkUrl(track),
        );

        return ValueListenableBuilder<bool>(
          valueListenable: miniPlayerPlaying,
          builder: (context, playing, _) {
            return ValueListenableBuilder<double>(
              valueListenable: miniPlayerProgress,
              builder: (context, progress, _) {
                return JuicyMiniPlayer(
                  track: view,
                  playing: playing,
                  progress: progress,
                  onToggle: () {
                    final toggle = miniPlayerToggle.value;
                    if (toggle != null) {
                      toggle();
                    } else {
                      _openNowPlaying();
                    }
                  },
                  onNext: () {
                    final next = miniPlayerNext.value;
                    if (next != null) {
                      next();
                    } else {
                      juicyAudioHandler.skipToNext();
                    }
                  },
                  onExpand: _openNowPlaying,
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_showNowPlaying,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _showNowPlaying) _closeNowPlaying();
      },
      child: Scaffold(
        body: Stack(
          children: <Widget>[
            IndexedStack(
              index: _showNowPlaying ? 4 : _index,
              children: <Widget>[
                HomeScreen(
                  settings: widget.settings,
                  onOpenNowPlaying: _openNowPlaying,
                ),
                SearchScreen(settings: widget.settings),
                LibraryScreen(settings: widget.settings),
                SettingsScreen(settings: widget.settings),
                NowPlayingScreen(settings: widget.settings),
              ],
            ),
            if (_showNowPlaying)
              Positioned(
                top: 0,
                right: 4,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Semantics(
                      button: true,
                      label: 'Cerrar ahora suena',
                      child: IconButton.filledTonal(
                        tooltip: 'Cerrar ahora suena',
                        onPressed: _closeNowPlaying,
                        icon: const Icon(Icons.expand_more_rounded),
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(48),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: _showNowPlaying
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _globalMiniPlayer(),
                  JuicyNav(
                    selectedIndex: _index,
                    onDestinationSelected: (index) {
                      setState(() => _index = index);
                    },
                  ),
                ],
              ),
      ),
    );
  }
}
