import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/home_cards.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/mini_player.dart';
import '../widgets/selected_track.dart';

class _Mood {
  const _Mood(this.label, this.icon);

  final String label;
  final IconData icon;
}

const _moods = <_Mood>[
  _Mood('Podcasts', Icons.podcasts_rounded),
  _Mood('Energize', Icons.bolt_rounded),
  _Mood('Relax', Icons.spa_outlined),
  _Mood('Feel good', Icons.sentiment_satisfied_alt_rounded),
  _Mood('Party', Icons.celebration_outlined),
  _Mood('Workout', Icons.fitness_center_rounded),
];

List<Map<String, dynamic>> _maps(dynamic value) {
  if (value is! List) return <Map<String, dynamic>>[];
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

/// Inicio musical: contenido local primero y descubrimiento online como apoyo.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.settings, this.onOpenNowPlaying});

  final AppSettings settings;
  final VoidCallback? onOpenNowPlaying;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> _mixes = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _tracks = <Map<String, dynamic>>[];
  bool _loading = true;
  bool _playAllBusy = false;
  String? _error;
  String? _activeMood;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_onSettingsChanged);
    _loadHome();
  }

  @override
  void dispose() {
    _request++;
    widget.settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() => _loadHome();

  bool get _hasContent => _mixes.isNotEmpty || _tracks.isNotEmpty;

  Future<Map<String, dynamic>> _loadMix(Map<String, dynamic> summary) async {
    final id = summary['id']?.toString() ?? '';
    if (id.isEmpty || _maps(summary['tracks']).isNotEmpty) return summary;
    try {
      final detail = await widget.settings.api.playlist(id);
      return <String, dynamic>{...summary, ...detail};
    } catch (_) {
      return summary;
    }
  }

  List<Map<String, dynamic>> _uniqueTracks(
    Iterable<Map<String, dynamic>> source,
  ) {
    final seen = <String>{};
    final result = <Map<String, dynamic>>[];
    for (final track in source) {
      final id = track['id']?.toString().trim() ?? '';
      final url = track['url']?.toString().trim() ?? '';
      final key = id.isNotEmpty
          ? 'id:$id'
          : url.isNotEmpty
          ? 'url:$url'
          : 'title:${homeTitle(track)}:${homeArtist(track)}';
      if (seen.add(key)) result.add(track);
    }
    return result;
  }

  Future<void> _loadHome() async {
    final request = ++_request;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final playlistData = await widget.settings.api.playlists();
      final summaries = _maps(playlistData['playlists']);
      final detailed = await Future.wait(summaries.take(10).map(_loadMix));
      final mixes = <Map<String, dynamic>>[...detailed, ...summaries.skip(10)];

      var tracks = <Map<String, dynamic>>[];
      try {
        final searchData = await widget.settings.api.search('');
        tracks = _maps(searchData['tracks']);
      } catch (_) {
        // Las pistas de los mixes siguen siendo suficientes para Speed dial.
      }
      if (tracks.isEmpty) {
        tracks = mixes.expand((mix) => _maps(mix['tracks'])).toList();
      }
      if (tracks.isEmpty) {
        try {
          final online = await widget.settings.api.onlineSearch('music mix');
          tracks = _maps(online['results']);
        } catch (_) {
          if (mixes.isEmpty) rethrow;
        }
      }

      if (!mounted || request != _request) return;
      setState(() {
        _mixes = mixes;
        _tracks = _uniqueTracks(tracks).take(8).toList();
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = 'No pudimos cargar tu música. Inténtalo de nuevo.';
      });
    }
  }

  Future<List<Map<String, dynamic>>> _tracksForMix(
    Map<String, dynamic> mix,
  ) async {
    var tracks = _maps(mix['tracks']);
    if (tracks.isEmpty) {
      final id = mix['id']?.toString() ?? '';
      if (id.isEmpty) return tracks;
      final detail = await widget.settings.api.playlist(id);
      tracks = _maps(detail['tracks']);
    }
    final playlistTitle = homeTitle(mix, fallback: 'Mix');
    return tracks
        .map(
          (track) => <String, dynamic>{
            ...track,
            if (homeArtist(track).isEmpty) 'playlist_title': playlistTitle,
          },
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> _searchMood(String mood) async {
    final tracks = <Map<String, dynamic>>[];
    Object? failure;
    try {
      final local = await widget.settings.api.search(mood);
      tracks.addAll(_maps(local['tracks']));
    } catch (error) {
      failure = error;
    }
    if (tracks.length < 8) {
      try {
        final online = await widget.settings.api.onlineSearch('$mood music');
        tracks.addAll(_maps(online['results']));
      } catch (error) {
        failure = error;
      }
    }
    if (tracks.isEmpty && failure != null) {
      throw StateError('No search results');
    }
    return _uniqueTracks(tracks).take(16).toList();
  }

  Future<void> _openMood(_Mood mood) async {
    setState(() => _activeMood = mood.label);
    await _showTrackSheet(
      title: mood.label,
      tracksFuture: _searchMood(mood.label),
    );
  }

  Future<void> _openMix(Map<String, dynamic> mix) async {
    await _showTrackSheet(
      title: homeTitle(mix, fallback: 'Mix'),
      tracksFuture: _tracksForMix(mix),
    );
  }

  Future<void> _showTrackSheet({
    required String title,
    required Future<List<Map<String, dynamic>>> tracksFuture,
  }) async {
    final scheme = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: scheme.surface,
      builder: (sheetContext) {
        final height = MediaQuery.sizeOf(sheetContext).height;
        return SafeArea(
          child: SizedBox(
            height: height * 0.74,
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(sheetContext)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(48),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: tracksFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return const _SheetMessage(
                          icon: Icons.cloud_off_rounded,
                          text:
                              'No pudimos completar la búsqueda. '
                              'Inténtalo de nuevo.',
                        );
                      }
                      final tracks =
                          snapshot.data ?? const <Map<String, dynamic>>[];
                      if (tracks.isEmpty) {
                        return const _SheetMessage(
                          icon: Icons.music_off_rounded,
                          text: 'No encontramos canciones para esta selección.',
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.only(bottom: 20),
                        itemCount: tracks.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, indent: 88, endIndent: 20),
                        itemBuilder: (context, index) {
                          final track = tracks[index];
                          final trackTitle = homeTitle(track);
                          final artist = homeArtist(
                            track,
                            fallback: 'Artista desconocido',
                          );
                          final views = homeViewsLabel(track);
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 7,
                            ),
                            leading: JuicyArtwork(
                              url: homeArtworkUrl(track),
                              size: 56,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            title: Text(
                              trackTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              <String>[artist, ?views].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const ExcludeSemantics(
                              child: Icon(Icons.play_circle_outline_rounded),
                            ),
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              _playTrack(track);
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _playFirstMix() async {
    if (_playAllBusy || _mixes.isEmpty) return;
    setState(() => _playAllBusy = true);
    try {
      final tracks = await _tracksForMix(_mixes.first);
      if (!mounted) return;
      if (tracks.isEmpty) {
        _message('El primer mix todavía no tiene canciones.');
        return;
      }
      _playTrack(tracks.first);
    } catch (_) {
      if (mounted) _message('No pudimos abrir el primer mix.');
    } finally {
      if (mounted) setState(() => _playAllBusy = false);
    }
  }

  void _playTrack(Map<String, dynamic> track) {
    final prepared = Map<String, dynamic>.from(track);
    final id = prepared['id']?.toString().trim() ?? '';
    final url = prepared['url']?.toString().trim() ?? '';
    if (id.isEmpty && url.isNotEmpty) prepared['id'] = url;
    if ((prepared['id']?.toString() ?? '').isEmpty) {
      _message('No pudimos reproducir esta canción.');
      return;
    }

    final currentId = selectedTrack.value?['id']?.toString() ?? '';
    final alreadyPlaying =
        currentId == prepared['id']?.toString() && miniPlayerPlaying.value;
    selectTrack(prepared);
    widget.onOpenNowPlaying?.call();
    if (!alreadyPlaying) miniPlayerToggle.value?.call();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  ThemeData _musicTheme(BuildContext context) {
    final base = Theme.of(context);
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF8B5CF6),
      brightness: Brightness.dark,
    );
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF0B0910),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _musicTheme(context),
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          return Scaffold(
            backgroundColor: const Color(0xFF0B0910),
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = (constraints.maxWidth * 0.58)
                      .clamp(176.0, 228.0)
                      .toDouble();
                  return RefreshIndicator(
                    onRefresh: _loadHome,
                    color: scheme.primary,
                    backgroundColor: scheme.surfaceContainerHigh,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                _header(context),
                                const SizedBox(height: 18),
                                _moodScroller(context),
                                const SizedBox(height: 30),
                                if (_loading && !_hasContent)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 72),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  )
                                else if (_error != null && !_hasContent)
                                  _errorState(context)
                                else ...<Widget>[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                    ),
                                    child: HomeSectionHeader(
                                      title: 'Quick picks',
                                      action: FilledButton.icon(
                                        onPressed:
                                            _playAllBusy || _mixes.isEmpty
                                            ? null
                                            : _playFirstMix,
                                        icon: _playAllBusy
                                            ? const SizedBox.square(
                                                dimension: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            : const Icon(
                                                Icons.play_arrow_rounded,
                                              ),
                                        label: const Text('Play all'),
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(48, 48),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  if (_mixes.isEmpty)
                                    const _InlineEmpty(
                                      text: 'Tus mixes aparecerán aquí.',
                                    )
                                  else
                                    HomeMixCarousel(
                                      mixes: _mixes,
                                      cardWidth: cardWidth,
                                      onTap: _openMix,
                                    ),
                                  const SizedBox(height: 32),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 20,
                                    ),
                                    child: HomeSectionHeader(
                                      title: 'Speed dial',
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      0,
                                      20,
                                      32,
                                    ),
                                    child: _tracks.isEmpty
                                        ? const _InlineEmpty(
                                            text: 'Tus canciones aparecerán aquí.',
                                          )
                                        : HomeSpeedDialGrid(
                                            items: _tracks,
                                            onTap: _playTrack,
                                          ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
      child: Row(
        children: <Widget>[
          ExcludeSemantics(
            child: ClipOval(
              child: Container(
                width: 48,
                height: 48,
                color: scheme.primaryContainer,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Center(
                      child: Icon(
                        Icons.music_note_rounded,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    Image.asset(
                      'assets/images/logo.png',
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Music',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Semantics(
              label: 'Notificaciones',
              child: Badge(
                backgroundColor: scheme.primary,
                child: Icon(
                  Icons.notifications_none_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Actualizar música',
            onPressed: _loadHome,
            icon: const Icon(Icons.refresh_rounded),
            color: scheme.onSurfaceVariant,
            style: IconButton.styleFrom(minimumSize: const Size.square(48)),
          ),
        ],
      ),
    );
  }

  Widget _moodScroller(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: <Widget>[
          for (final (index, mood) in _moods.indexed)
            Padding(
              // El último chip no arrastra separador: al desplazar hasta el
              // final queda totalmente visible tras el padding de la fila.
              padding: EdgeInsets.only(
                right: index == _moods.length - 1 ? 0 : 10,
              ),
              child: SizedBox(
                height: 48,
                child: ChoiceChip(
                  avatar: Icon(
                    mood.icon,
                    size: 19,
                    color: _activeMood == mood.label
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                  label: Text(mood.label),
                  selected: _activeMood == mood.label,
                  showCheckmark: false,
                  onSelected: (_) => _openMood(mood),
                  selectedColor: scheme.primaryContainer,
                  backgroundColor: scheme.surfaceContainerHigh,
                  side: BorderSide(color: scheme.outlineVariant),
                  labelStyle: TextStyle(
                    color: _activeMood == mood.label
                        ? scheme.onPrimaryContainer
                        : scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _errorState(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 64, 32, 32),
      child: Column(
        children: <Widget>[
          Icon(
            Icons.cloud_off_rounded,
            size: 52,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _loadHome,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ],
      ),
    );
  }
}

class _SheetMessage extends StatelessWidget {
  const _SheetMessage({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 48, color: scheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: scheme.onSurfaceVariant),
      ),
    );
  }
}
