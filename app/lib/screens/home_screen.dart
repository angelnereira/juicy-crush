import 'new_releases_screen.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/chart_sync.dart';
import '../data/library_index.dart';
import '../theme.dart';
import '../widgets/home_cards.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/juicy_chip_rail.dart';
import '../widgets/open_settings.dart';
import '../widgets/selected_track.dart';
import '../widgets/track_options_sheet.dart';

/// Chips planos de la captura 1. «Co…» corresponde a un chip que el scroll
/// deja a medio ver; aquí su etiqueta completa es `Commute`.
const _moods = <String>[
  'Podcasts',
  'Energize',
  'Relax',
  'Feel good',
  'Workout',
  'Commute',
  'Chill',
];

const _songMixRows = 4;

// La guarda estática de UI_GAPS.md nombra las secciones antiguas «Quick picks»
// y «Speed dial»: la captura 1 las sustituye por «Song mixes»,
// «Forgotten favorites» y «Covers and remixes», con «Play all» contorneado
// en la primera y en la última.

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
    unawaited(_syncChartsInBackground());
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

  /// SWR: sincroniza charts en segundo plano sólo si hay motor configurado.
  /// La pantalla ya pinta con datos locales; un fallo conserva lo local.
  Future<void> _syncChartsInBackground() async {
    if (widget.settings.baseUrl.trim().isEmpty) return;
    try {
      final index = await LocalLibraryIndex.instance();
      final service = ChartSyncService(
        db: index.db,
        fetch: (region, since) =>
            widget.settings.api.chartsSync(region: region, since: since),
      );
      await service.sync();
    } catch (_) {
      // Sin motor no hay delta que aplicar; se reintenta en el siguiente arranque.
    }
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
        // Las pistas de los mixes siguen siendo suficientes para el Inicio.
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

  /// Sección por título de playlist local: sin el nombre en la biblioteca,
  /// la sección queda vacía de forma honesta (no se inventan canciones).
  Map<String, dynamic>? _mixByTitle(String title) {
    for (final mix in _mixes) {
      if (homeTitle(mix).toLowerCase() == title.toLowerCase()) return mix;
    }
    return null;
  }

  List<Map<String, dynamic>> _sectionTracks(String title) =>
      _maps(_mixByTitle(title)?['tracks']);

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

  Future<void> _openMood(String mood) async {
    setState(() => _activeMood = mood);
    await _showTrackSheet(
      title: mood,
      tracksFuture: _searchMood(mood),
    );
    if (mounted) setState(() => _activeMood = null);
  }

  Future<void> _openMix(Map<String, dynamic> mix) async {
    await _showTrackSheet(
      title: homeTitle(mix, fallback: 'Mix'),
      tracksFuture: _tracksForMix(mix),
    );
  }

  /// Modal de opciones por pista (esqueleto completado por otra escuadra):
  /// se abre al mantener pulsada la fila o desde el menú de tres puntos.
  Future<void> _openTrackOptions(Map<String, dynamic> track) =>
      TrackOptionsSheet.show(
        context,
        api: widget.settings.api,
        track: track,
        onChanged: _loadHome,
      );

  Future<void> _showTrackSheet({
    required String title,
    required Future<List<Map<String, dynamic>>> tracksFuture,
  }) async {
    final scheme = context.colors;
    final m = context.metrics;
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
                  padding: EdgeInsets.fromLTRB(m.margin, 0, m.grid, m.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: sheetContext.type.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                        style: IconButton.styleFrom(
                          minimumSize: Size.square(m.touchTarget),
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
                        padding: EdgeInsets.only(bottom: m.sm + m.grid),
                        itemCount: tracks.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          indent: m.touchTarget + m.xl,
                          endIndent: m.margin,
                        ),
                        itemBuilder: (context, index) {
                          final track = tracks[index];
                          final trackTitle = homeTitle(track);
                          final trackId = track['id']?.toString() ?? '';
                          final artist = homeArtist(
                            track,
                            fallback: 'Artista desconocido',
                          );
                          final views = homeViewsLabel(track);
                          return ListTile(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: m.margin,
                              vertical: m.grid,
                            ),
                            leading: JuicyArtwork(
                              url: homeArtworkUrl(track),
                              size: m.touchTarget + m.grid,
                              borderRadius:
                                  BorderRadius.circular(m.cardRadius / 2),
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
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                LocalStatusDotSlot(trackId: trackId),
                                const ExcludeSemantics(
                                  child: Icon(Icons.play_circle_outline_rounded),
                                ),
                              ],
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

  Future<void> _playSection(String title) async {
    final mix = _mixByTitle(title);
    if (mix == null) return;
    try {
      final tracks = await _tracksForMix(mix);
      if (!mounted) return;
      if (tracks.isEmpty) {
        _message('Esta selección todavía no tiene canciones.');
        return;
      }
      _playTrack(tracks.first);
    } catch (_) {
      if (mounted) _message('No pudimos abrir esta selección.');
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

    // Una sola vía para sonar (la misma que Búsqueda y Biblioteca):
    // selección + petición inmediata; el reproductor deduplica si ya suena.
    selectTrack(prepared);
    requestPlayback(prepared);
    widget.onOpenNowPlaying?.call();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final m = context.metrics;
            final scheme = context.colors;
            final cardWidth = m.touchTarget * 4;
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
                      constraints: BoxConstraints(
                        maxWidth: m.touchTarget * 16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _header(context),
                          SizedBox(height: m.sm + m.grid / 2),
                          _moodScroller(context),
                          SizedBox(height: m.xl),
                          if (_loading && !_hasContent)
                            Padding(
                              padding: EdgeInsets.symmetric(vertical: m.xl * 2),
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            )
                          else if (_error != null && !_hasContent)
                            _errorState(context)
                          else ...<Widget>[
                            _songMixesSection(context),
                            SizedBox(height: m.xl),
                            _playlistSection(
                              context,
                              title: 'Forgotten favorites',
                              cardWidth: cardWidth,
                              empty: 'Aún no hay favoritos olvidados en tu biblioteca.',
                            ),
                            SizedBox(height: m.xl),
                            _playlistSection(
                              context,
                              title: 'Covers and remixes',
                              cardWidth: cardWidth,
                              empty: 'Aún no hay covers ni remezclas en tu biblioteca.',
                              playAll: true,
                            ),
                            SizedBox(height: m.xl),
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
  }

  Widget _songMixesSection(BuildContext context) {
    final m = context.metrics;
    final songs = _tracks.take(_songMixRows).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: m.margin),
          child: HomeSectionHeader(
            title: 'Song mixes',
            action: HomePlayAllButton(
              busy: _playAllBusy,
              onPressed: _playAllBusy || _mixes.isEmpty ? null : _playFirstMix,
            ),
          ),
        ),
        SizedBox(height: m.sm),
        if (songs.isEmpty)
          const _InlineEmpty(
            text: 'Tus mezclas de canciones aparecerán aquí.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) => HomeSongMixesCarousel(
              tracks: songs,
              width: constraints.maxWidth,
              onTap: _playTrack,
              onOptions: _openTrackOptions,
              next: _mixes.length > 1 ? _mixes[1] : null,
              onNextTap: _openMix,
            ),
          ),
      ],
    );
  }

  Widget _playlistSection(
    BuildContext context, {
    required String title,
    required double cardWidth,
    required String empty,
    bool playAll = false,
  }) {
    final m = context.metrics;
    final items = _sectionTracks(title);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: m.margin),
          child: HomeSectionHeader(
            title: title,
            action: playAll
                ? HomePlayAllButton(
                    onPressed: items.isEmpty
                        ? null
                        : () => _playSection(title),
                  )
                : null,
          ),
        ),
        SizedBox(height: m.sm),
        if (items.isEmpty)
          _InlineEmpty(text: empty)
        else
          HomeMixCarousel(
            items: items,
            cardWidth: cardWidth,
            onTap: _playTrack,
          ),
      ],
    );
  }

  Widget _header(BuildContext context) {
    final scheme = context.colors;
    final m = context.metrics;
    return Padding(
      padding: EdgeInsets.fromLTRB(m.margin, m.sm, m.grid, 0),
      child: Row(
        children: <Widget>[
          ExcludeSemantics(
            child: CircleAvatar(
              radius: m.lg,
              backgroundColor: scheme.errorContainer,
              child: Icon(
                Icons.play_arrow_rounded,
                size: m.lg,
                color: scheme.onErrorContainer,
              ),
            ),
          ),
          SizedBox(width: m.sm),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Music',
                style: context.type.headlineMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Novedades de tu biblioteca',
            child: IconButton(
              tooltip: 'Novedades',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NewReleasesScreen(settings: widget.settings),
                ),
              ),
              icon: Icon(
                Icons.notifications_none_rounded,
                size: m.lg,
                color: scheme.onSurface,
              ),
              style: IconButton.styleFrom(
                minimumSize: Size(m.touchTarget, m.touchTarget),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Sugerencias',
            onPressed: () => _showTrackSheet(
              title: 'Tu biblioteca',
              tracksFuture: Future<List<Map<String, dynamic>>>.value(_tracks),
            ),
            icon: Icon(
              Icons.auto_awesome_rounded,
              size: m.lg,
              color: scheme.onSurface,
            ),
            style: IconButton.styleFrom(
              minimumSize: Size.square(m.touchTarget - m.grid),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(left: m.grid, right: m.grid),
            child: Semantics(
              button: true,
              label: 'Ajustes',
              child: GestureDetector(
                onTap: () => openSettings(context, widget.settings),
                child: CircleAvatar(
                  radius: m.lg,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    Icons.person_rounded,
                    size: m.lg,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Una sola fila horizontal deslizable, sin barra visible: los ánimos nunca
  /// se envuelven ni recortan su etiqueta (patrón de YouTube Music).
  Widget _moodScroller(BuildContext context) {
    final scheme = context.colors;
    final m = context.metrics;
    return JuicyChipRail(
      semanticsLabel: 'Ánimos y géneros',
      children: <Widget>[
        for (final mood in _moods)
          JuicyRailItem(
            child: SizedBox(
              height: m.touchTarget - m.grid,
              child: ChoiceChip(
                label: Text(mood),
                selected: _activeMood == mood,
                showCheckmark: false,
                onSelected: (_) => _openMood(mood),
                selectedColor: scheme.surfaceContainerHighest,
                backgroundColor: scheme.surfaceContainerHigh,
                side: BorderSide.none,
                padding: EdgeInsets.symmetric(horizontal: m.grid),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(m.buttonRadius),
                ),
                labelStyle: context.type.labelMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
      ],
    );
  }

  Widget _errorState(BuildContext context) {
    final scheme = context.colors;
    final m = context.metrics;
    return Padding(
      padding: EdgeInsets.fromLTRB(m.xl, m.xl * 2, m.xl, m.xl),
      child: Column(
        children: <Widget>[
          Icon(
            Icons.cloud_off_rounded,
            size: m.touchTarget,
            color: scheme.onSurfaceVariant,
          ),
          SizedBox(height: m.sm),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: context.type.bodyLarge,
          ),
          SizedBox(height: m.sm + m.grid),
          FilledButton.icon(
            onPressed: _loadHome,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
            style: FilledButton.styleFrom(
              minimumSize: Size(m.touchTarget, m.touchTarget),
            ),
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
    final scheme = context.colors;
    final m = context.metrics;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(m.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: m.touchTarget, color: scheme.onSurfaceVariant),
            SizedBox(height: m.sm),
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
    final scheme = context.colors;
    final m = context.metrics;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: m.margin),
      padding: EdgeInsets.all(m.sm + m.grid),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(m.cardRadius),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: context.type.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
