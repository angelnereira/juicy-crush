// Charts de música sin cuenta (captura de referencia: acceso «Charts»).
//
// Listas públicas de YouTube Music leídas por la capa local. Cada lista se
// etiqueta con su frecuencia y fecha de consulta; nunca se presentan como
// ranking oficial en tiempo real ni se derivan posiciones de las vistas.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../design/design.dart' hide JuicyMetrics;
import '../local_library.dart';
import '../theme.dart';
import '../widgets/dj_mini_player.dart';
import '../widgets/dj_nav.dart';
import '../widgets/home_cards.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/local_status_dot.dart';
import '../widgets/mini_player.dart';
import '../widgets/selected_track.dart';

class ChartsScreen extends StatefulWidget {
  const ChartsScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<ChartsScreen> createState() => _ChartsScreenState();
}

class _ChartsScreenState extends State<ChartsScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.settings.api.publicCharts();
  }

  void _retry() => setState(() => _future = widget.settings.api.publicCharts());

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: EdgeInsets.fromLTRB(m.md, m.sm, m.md, m.xs),
              child: Row(
                children: <Widget>[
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
                        'Charts de música',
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
            Padding(
              padding: EdgeInsets.symmetric(horizontal: m.md),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Listas públicas de YouTube Music · sin cuenta',
                  style: context.type.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _message(
                      'No se pudieron cargar los charts ahora. '
                      'Revisa tu conexión e inténtalo de nuevo.',
                      retry: true,
                    );
                  }
                  final charts = snapshot.data?['charts'];
                  if (charts is! List || charts.isEmpty) {
                    return _message(
                      'Ahora mismo no hay listas públicas disponibles.',
                      retry: true,
                    );
                  }
                  return ListView(
                    padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, m.xl),
                    children: <Widget>[
                      for (final chart in charts)
                        if (chart is Map) ...<Widget>[
                          _chartSection(
                            context,
                            Map<String, dynamic>.from(chart),
                          ),
                          SizedBox(height: m.lg),
                        ],
                    ],
                  );
                },
              ),
            ),
            _miniPlayer(),
            JuicyNav(
              selectedIndex: 1,
              onDestinationSelected: (_) => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _message(String text, {required bool retry}) {
    final m = context.metrics;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(m.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              text,
              textAlign: TextAlign.center,
              style: context.type.bodyMedium?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
            if (retry) ...<Widget>[
              SizedBox(height: m.sm),
              OutlinedButton(onPressed: _retry, child: const Text('Reintentar')),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chartSection(BuildContext context, Map<String, dynamic> chart) {
    final m = context.metrics;
    final label = chart['label']?.toString() ?? 'Chart';
    final frequency = chart['frequency']?.toString() ?? '';
    final fetchedAt = _formatDate(chart['fetched_at']);
    final tracks = chart['tracks'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(label, style: context.type.titleLarge),
        ),
        SizedBox(height: m.xxs),
        Text(
          <String>[
            if (frequency.isNotEmpty) frequency,
            if (fetchedAt != null) 'consultado el $fetchedAt',
          ].join(' · '),
          style: context.type.bodySmall?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        SizedBox(height: m.sm),
        if (tracks is List && tracks.isNotEmpty)
          for (var i = 0; i < tracks.length; i++)
            if (tracks[i] is Map)
              _rankRow(
                context,
                Map<String, dynamic>.from(tracks[i] as Map),
              )
        else
          Text(
            'Esta lista no devolvió canciones ahora.',
            style: context.type.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }

  Widget _rankRow(BuildContext context, Map<String, dynamic> track) {
    final m = context.metrics;
    final rank = track['rank']?.toString() ?? '';
    final id = track['id']?.toString() ?? '';
    return ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: m.xxs, vertical: m.xxs),
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: m.md,
            child: Text(
              rank,
              textAlign: TextAlign.center,
              style: context.type.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
          SizedBox(width: m.xs),
          JuicyArtwork(
            url: homeArtworkUrl(track),
            seed: id,
            size: m.touchTarget,
            borderRadius: BorderRadius.circular(m.cardRadius),
          ),
          SizedBox(width: m.xs),
          FutureBuilder<LocalTrackStatus>(
            future: LocalLibrary().statusOf(id),
            initialData: LocalTrackStatus.missing,
            builder: (context, snapshot) => LocalStatusDot(
              status: snapshot.data ?? LocalTrackStatus.missing,
              trackId: id,
              tooltip: false,
            ),
          ),
        ],
      ),
      title: Text(
        homeTitle(track),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.titleSmall,
      ),
      subtitle: Text(
        homeArtist(track, fallback: 'Artista desconocido'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.bodySmall?.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      ),
      onTap: () {
        selectTrack(track);
        requestPlayback(track);
      },
    );
  }

  String? _formatDate(dynamic value) {
    final number = value is num ? value.toInt() : int.tryParse('$value');
    if (number == null) return null;
    final local =
        DateTime.fromMillisecondsSinceEpoch(number * 1000).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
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
                    title: homeTitle(track, fallback: 'Nada sonando ahora'),
                    artist: homeArtist(track, fallback: 'Artista desconocido'),
                    artworkPath: homeArtworkUrl(track),
                  ),
                  playing: playing,
                  progress: progress,
                  onToggle: miniPlayerToggle.value,
                  onNext: miniPlayerNext.value,
                  onPrevious: miniPlayerPrevious.value,
                  onExpand: () => Navigator.of(context).maybePop(),
                );
              },
            );
          },
        );
      },
    );
  }
}
