// Pantalla «Novedades» (captura 2 de la referencia YouTube Music).
//
// Sólo consume la biblioteca local: no descarga audio ni depende de YouTube.
// La carátula la aporta JuicyArtwork (con degradado cuando no hay URL).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/library_index.dart' show LocalLibraryIndex, LocalTrackStatusEvent;
import '../design/design.dart' hide JuicyMetrics;
import '../local_library.dart' show LocalLibrary, LocalTrackStatus;
import '../theme.dart';
import '../widgets/dj_mini_player.dart';
import '../widgets/home_cards.dart';
import '../widgets/dj_nav.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/local_status_dot.dart';
import '../widgets/mini_player.dart';
import '../widgets/selected_track.dart';
import 'playlist_detail_screen.dart';

class NewReleasesScreen extends StatefulWidget {
  const NewReleasesScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<NewReleasesScreen> createState() => _NewReleasesScreenState();
}

class _NewReleasesScreenState extends State<NewReleasesScreen> {
  List<Map<String, dynamic>> _playlists = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _tracks = <Map<String, dynamic>>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    var playlists = <Map<String, dynamic>>[];
    var tracks = <Map<String, dynamic>>[];
    try {
      final data = await widget.settings.api.playlists();
      playlists = (data['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      // Sin biblioteca remota la vista se muestra vacía de forma honesta.
    }
    for (final playlist in playlists.take(4)) {
      for (final track
          in (playlist['tracks'] as List? ?? const <dynamic>[])
              .whereType<Map>()) {
        tracks.add(Map<String, dynamic>.from(track));
      }
    }
    if (tracks.isEmpty) {
      try {
        final search = await widget.settings.api.search('');
        tracks = (search['tracks'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _playlists = playlists;
      _tracks = tracks.take(10).toList();
      _loading = false;
    });
  }

  String _titleOf(Map<String, dynamic> item) =>
      item['title']?.toString().trim().isNotEmpty == true
          ? item['title'].toString().trim()
          : 'Sin título';

  String _artistOf(Map<String, dynamic> item) {
    for (final key in const [
      'artist',
      'channel',
      'channel_title',
      'author',
      'playlist_title',
    ]) {
      final value = item[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return 'Artista desconocido';
  }

  String _trackIdOf(Map<String, dynamic> item) =>
      (item['id'] ?? item['track_id'] ?? item['video_id'])?.toString().trim() ??
      '';

  String? _artworkOf(Map<String, dynamic> item) {
    for (final key in const [
      'thumbnail',
      'artwork_url',
      'artwork',
      'cover',
      'image',
    ]) {
      final value = item[key]?.toString().trim() ?? '';
      if (value.isNotEmpty && value != 'null') return value;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(m.md, m.sm, m.md, m.xs),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Volver',
                    child: IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  ),
                  SizedBox(width: m.xs),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Novedades\npara ti',
                        style: context.type.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, m.xl),
                      children: [
                        _featuredCard(m),
                        SizedBox(height: m.lg),
                        Semantics(
                          header: true,
                          child: Text(
                            'Albums & singles',
                            style: context.type.titleLarge,
                          ),
                        ),
                        SizedBox(height: m.sm),
                        SizedBox(
                          height: 210 * MediaQuery.textScalerOf(context)
                              .scale(1.0)
                              .clamp(1.0, 1.4),
                          child: _albumsCarousel(m),
                        ),
                      ],
                    ),
            ),
            _miniPlayer(),
            JuicyNav(
              selectedIndex: 0,
              onDestinationSelected: (index) {
                Navigator.of(context).popUntil((r) => r.isFirst);
                homeNavTo.value?.call(index);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _featuredCard(JuicyMetrics m) {
    final featured = _playlists.isNotEmpty ? _playlists.first : null;
    final title = featured == null ? 'Sin playlist destacada' : _titleOf(featured);
    return Semantics(
      button: true,
      label: featured == null ? title : 'Abrir $title',
      child: Material(
        color: context.colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(context.metrics.cardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: featured == null
              ? null
              : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PlaylistDetailScreen(
                        settings: widget.settings,
                        playlist: featured,
                      ),
                    ),
                  ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              JuicyArtwork(
                url: featured == null ? null : _artworkOf(featured),
                size: MediaQuery.sizeOf(context).width - 2 * m.md,
                borderRadius: BorderRadius.zero,
              ),
              Padding(
                padding: EdgeInsets.all(m.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.type.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: m.xxs),
                    Text(
                      featured == null
                          ? 'Lo nuevo de tu biblioteca'
                          : '${(featured['tracks'] as List? ?? const []).length} canciones',
                      style: context.type.bodyMedium?.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _albumsCarousel(JuicyMetrics m) {
    if (_tracks.isEmpty) {
      return Center(
        child: Text(
          'Todavía no hay álbumes en tu biblioteca.',
          style: context.type.bodyMedium?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
      );
    }
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: _tracks.length,
      separatorBuilder: (_, _) => SizedBox(width: m.sm),
      itemBuilder: (context, index) {
        final track = _tracks[index];
        return SizedBox(
          width: 148,
          child: InkWell(
            borderRadius: BorderRadius.circular(m.cardRadius),
            onTap: () {
              selectTrack(track);
              requestPlayback(track);
            },
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  JuicyArtwork(
                    url: _artworkOf(track),
                    size: 148,
                    borderRadius: BorderRadius.circular(m.cardRadius),
                  ),
                  // Decisión de producto: la «E» se pintaba en TODAS las
                  // carátulas, sin leer `explicit`; era una capsulilla
                  // irrelevante y ruido visual. Sólo aparece cuando la pista
                  // está marcada, en un espacio fijo y siempre alineada en la
                  // misma esquina (sin `Wrap` ni saltos de fila).
                  if (track['explicit'] == true)
                    Positioned(
                      right: m.xxs,
                      top: m.xxs,
                      child: Semantics(
                        label: 'Contenido explícito',
                        child: SizedBox.square(
                          dimension: m.sm + m.xxs,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color:
                                  context.colors.scrim.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(m.xxs),
                            ),
                            child: Center(
                              child: Text(
                                'E',
                                style: context.type.labelSmall?.copyWith(
                                  color: context.colors.onPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: m.xxs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _titleOf(track),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  // Hueco fijo y alineado en todas las tarjetas: ni segunda
                  // fila ni recorte adicional del título.
                  _LocalStatusSlot(trackId: _trackIdOf(track)),
                ],
              ),
              Text(
                _artistOf(track),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
            ),
          ),
        );
      },
    );
  }

  Widget _miniPlayer() {
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: selectedTrack,
      builder: (context, track, _) {
        final id = track?['id']?.toString() ?? '';
        if (track == null || id.isEmpty) return const SizedBox.shrink();
        return ValueListenableBuilder<bool>(
          valueListenable: miniPlayerPlaying,
          builder: (context, playing, _) {
            return ValueListenableBuilder<double>(
              valueListenable: miniPlayerProgress,
              builder: (context, progress, _) {
                return JuicyMiniPlayer(
                  track: TrackView(
                    id: id,
                    title: _titleOf(track),
                    artist: _artistOf(track),
                    artworkPath: _artworkOf(track),
                  ),
                  playing: playing,
                  progress: progress,
                  onToggle: miniPlayerToggle.value,
                  onNext: miniPlayerNext.value,
                  onPrevious: miniPlayerPrevious.value,
                  onExpand: () {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    openNowPlaying.value?.call();
                  },
                  statusDot: LocalStatusDotSlot(trackId: id),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Hueco fijo para el punto de estado en las tarjetas del carrusel.
class _LocalStatusSlot extends StatefulWidget {
  const _LocalStatusSlot({required this.trackId});

  final String trackId;

  @override
  State<_LocalStatusSlot> createState() => _LocalStatusSlotState();
}

class _LocalStatusSlotState extends State<_LocalStatusSlot> {
  final LocalLibrary _library = LocalLibrary();
  StreamSubscription<LocalTrackStatusEvent>? _subscription;
  Future<LocalTrackStatus>? _status;

  @override
  void initState() {
    super.initState();
    _status = _readStatus();
    unawaited(_listen());
  }

  /// `LocalLibrary.statusOf` deriva de `LocalLibraryIndex.factsOf`; sin índice
  /// o ante cualquier fallo, el punto degrada a `missing`.
  Future<LocalTrackStatus> _readStatus() async {
    if (widget.trackId.isEmpty) return LocalTrackStatus.missing;
    try {
      return await _library.statusOf(widget.trackId);
    } catch (_) {
      return LocalTrackStatus.missing;
    }
  }

  Future<void> _listen() async {
    try {
      final index = await LocalLibraryIndex.instance();
      _subscription = index.statusChanges.listen((event) {
        if (!mounted || event.trackId != widget.trackId) return;
        setState(() => _status = _readStatus());
      });
    } catch (_) {
      // Sin índice el punto permanece en `missing`.
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return SizedBox(
      width: m.sm,
      height: m.sm,
      child: Center(
        child: FutureBuilder<LocalTrackStatus>(
          future: _status,
          initialData: LocalTrackStatus.missing,
          builder: (context, snapshot) => LocalStatusDot(
            status: snapshot.data ?? LocalTrackStatus.missing,
            trackId: widget.trackId,
            size: m.grid,
          ),
        ),
      ),
    );
  }
}
