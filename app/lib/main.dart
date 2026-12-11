import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'audio_handler.dart';
import 'design/design.dart';
import 'download_notifications.dart';
import 'local_engine.dart';
import 'theme.dart';
import 'screens/home_screen.dart';
import 'screens/library_screen.dart';
import 'screens/now_playing_screen.dart';
import 'screens/onboarding.dart';
import 'screens/search_screen.dart';
import 'widgets/ambient_background.dart';
import 'widgets/appearance.dart';
import 'widgets/dj_mini_player.dart';
import 'widgets/dj_nav.dart';
import 'widgets/home_cards.dart';
import 'widgets/juicy_haptics.dart';
import 'widgets/mini_player.dart';
import 'widgets/selected_track.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preferencias de apariencia (tema/idioma) antes del primer frame.
  await JuicyAppearance.instance.load();

  // Arte local: se materializa el asset incluido, sin peticiones de red.
  await prepareLocalArtwork();

  // Notificaciones de progreso de descargas/importaciones (best-effort).
  await DownloadNotifications.init();

  // Sesión nativa (notificación, auriculares, Bluetooth, lock screen) con la
  // configuración canónica: conserva el servicio en primer plano al pausar.
  // Si la plataforma la rechaza, se publica `notification.denied` y la
  // reproducción en primer plano sigue activa.
  await initJuicyAudioService();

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

/// Navegación principal con tres destinos y un reproductor persistente.
/// Ajustes se abre por ruta desde el avatar (`openSettings`), no desde el stack.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  int _index = 0;
  bool _showNowPlaying = false;

  /// Un único controlador gira la capa «Ahora suena» y la barra inferior:
  /// nunca se desmonta el reproductor, porque es dueño del audio en background.
  late final AnimationController _playerController;
  late final Animation<Offset> _playerOffset;
  late final Animation<double> _playerFade;
  late final Animation<double> _navSize;

  @override
  void initState() {
    super.initState();
    _playerController = AnimationController(
      vsync: this,
      duration: AppMotion.medium,
    );
    _playerOffset = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _playerController, curve: AppMotion.easeOutCubic),
    );
    _playerFade = CurvedAnimation(
      parent: _playerController,
      curve: AppMotion.easeInOutCubic,
    );
    // La barra inferior crece cuando el reproductor se contrae y viceversa.
    _navSize = ReverseAnimation(_playerController);
  }

  @override
  void dispose() {
    _playerController.dispose();
    super.dispose();
  }

  void _openNowPlaying() {
    if (!mounted || _showNowPlaying) return;
    setState(() => _showNowPlaying = true);
    if (MediaQuery.disableAnimationsOf(context)) {
      _playerController.value = 1;
    } else {
      unawaited(_playerController.forward());
    }
  }

  void _closeNowPlaying() {
    if (!mounted || !_showNowPlaying) return;
    setState(() => _showNowPlaying = false);
    if (MediaQuery.disableAnimationsOf(context)) {
      _playerController.value = 0;
    } else {
      unawaited(_playerController.reverse());
    }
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
                  onPrevious: () {
                    final previous = miniPlayerPrevious.value;
                    if (previous != null) previous();
                  },
                  onExpand: _openNowPlaying,
                  statusDot: LocalStatusDotSlot(trackId: id),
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
      // El back nunca decide por el estado en el instante del gesto: siempre
      // se resuelve aquí. Así el predictive-back no puede cerrar la Activity
      // mientras «Ahora suena» se está contrayendo.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_showNowPlaying) {
          _closeNowPlaying();
          return;
        }
        // Salida controlada desde la ruta raíz (no un pop implícito).
        unawaited(SystemNavigator.pop());
      },
      child: Scaffold(
        body: Stack(
          clipBehavior: Clip.hardEdge,
          children: <Widget>[
            IndexedStack(
              index: _index,
              children: <Widget>[
                HomeScreen(
                  settings: widget.settings,
                  onOpenNowPlaying: _openNowPlaying,
                ),
                SearchScreen(settings: widget.settings),
                LibraryScreen(settings: widget.settings),
              ],
            ),
            SlideTransition(
              key: Key('now-playing-layer'),
              position: _playerOffset,
              child: FadeTransition(
                opacity: _playerFade,
                child: IgnorePointer(
                  ignoring: !_showNowPlaying,
                  child: NowPlayingScreen(
                    settings: widget.settings,
                    onCollapse: _closeNowPlaying,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 4,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: FadeTransition(
                    opacity: _playerFade,
                    child: IgnorePointer(
                      ignoring: !_showNowPlaying,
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
              ),
            ),
          ],
        ),
        bottomNavigationBar: SizeTransition(
          sizeFactor: _navSize,
          alignment: Alignment.bottomLeft,
          child: IgnorePointer(
            ignoring: _showNowPlaying,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _globalMiniPlayer(),
                JuicyNav(
                  selectedIndex: _index,
                  onDestinationSelected: (index) {
                    JuicyHaptics.selection();
                    setState(() => _index = index);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
