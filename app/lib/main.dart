import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import 'app_state.dart';
import 'audio_handler.dart';
import 'local_engine.dart';
import 'screens/library_screen.dart';
import 'screens/onboarding.dart';
import 'screens/search_screen.dart';
import 'screens/now_playing_screen.dart';
import 'screens/settings_screen.dart';
import 'widgets/ambient_background.dart';
import 'widgets/appearance.dart';
import 'widgets/mini_player.dart';
import 'widgets/now_playing_overlay.dart';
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
        androidNotificationChannelId:
            'com.juicycrush.juicy_crush_app.audio',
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
      null => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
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

/// Navegación principal con cuatro pestañas.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  /// Pista que el DJ cerró explícitamente: vuelve a aparecer al seleccionar
  /// otra canción (se compara por id).
  String? _hiddenTrackId;

  Duration _durationOf(Map<String, dynamic>? track) {
    final raw = track?['duration_secs'] ?? track?['duration'];
    final seconds = raw is num
        ? raw.toInt()
        : int.tryParse(raw?.toString() ?? '') ?? 0;
    return Duration(seconds: seconds < 0 ? 0 : seconds);
  }

  /// Superficie de reproducción global.
  ///
  /// Decisión de integración: sustituye al `MiniPlayer` anterior para no tener
  /// «un reproductor dentro del reproductor» (hallazgo 6 del rediseño). Los
  /// notificadores compartidos (`miniPlayerPlaying`, `miniPlayerToggle`,
  /// `miniPlayerNext`, `miniPlayerProgress`) se conservan intactos: el overlay
  /// los lee y «Ahora suena» sigue siendo el único dueño del audio.
  Widget _globalOverlay() {
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: selectedTrack,
      builder: (context, track, _) {
        final id = track?['id']?.toString() ?? '';
        if (id.isEmpty || id == _hiddenTrackId) {
          return const SizedBox.shrink();
        }
        final rawTitle = track?['title']?.toString().trim() ?? '';
        String artist = 'Elige una canción en Buscar o Biblioteca';
        for (final key in [
          'artist',
          'channel',
          'channel_title',
          'playlist_title',
          'author',
        ]) {
          final value = track?[key]?.toString().trim() ?? '';
          if (value.isNotEmpty) {
            artist = value;
            break;
          }
        }
        final duration = _durationOf(track);
        final rawCues = track?['cue_points'];
        final cues = rawCues is List
            ? rawCues.whereType<Map<String, dynamic>>().toList()
            : <Map<String, dynamic>>[];

        return ValueListenableBuilder<bool>(
          valueListenable: miniPlayerPlaying,
          builder: (context, playing, _) {
            return ValueListenableBuilder<double>(
              valueListenable: miniPlayerProgress,
              builder: (context, progress, _) {
                return JuicyNowPlayingOverlay(
                  title:
                      rawTitle.isEmpty ? 'Nada sonando ahora' : rawTitle,
                  artist: artist,
                  playing: playing,
                  progress: progress,
                  position: Duration(
                    milliseconds:
                        (progress.clamp(0.0, 1.0) * duration.inMilliseconds)
                            .round(),
                  ),
                  duration: duration,
                  seed: id,
                  cues: cues,
                  onTogglePlay: () {
                    final toggle = miniPlayerToggle.value;
                    if (toggle != null) {
                      toggle();
                    } else {
                      setState(() => _index = 2);
                    }
                  },
                  onPrevious: () => juicyAudioHandler.skipToPrevious(),
                  onNext: () {
                    final next = miniPlayerNext.value;
                    if (next != null) {
                      next();
                    } else {
                      juicyAudioHandler.skipToNext();
                    }
                  },
                  onSeek: (value) => juicyAudioHandler.seek(value),
                  onOpen: () => setState(() => _index = 2),
                  onClose: () => setState(() => _hiddenTrackId = id),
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
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          LibraryScreen(settings: widget.settings),
          SearchScreen(settings: widget.settings),
          NowPlayingScreen(settings: widget.settings),
          SettingsScreen(settings: widget.settings),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_index != 2) _globalOverlay(),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (index) => setState(() => _index = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music),
                label: 'Biblioteca',
              ),
              NavigationDestination(
                icon: Icon(Icons.search_outlined),
                selectedIcon: Icon(Icons.search),
                label: 'Buscar',
              ),
              NavigationDestination(
                icon: Icon(Icons.play_circle_outline),
                selectedIcon: Icon(Icons.play_circle),
                label: 'Ahora suena',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Ajustes',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
