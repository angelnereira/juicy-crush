// Detalle de playlist (captura 4 de `UI_REFERENCIA_2026-12-09.md` §4).
//
// Sólo presenta la biblioteca local: no descarga audio (ADR-00Y), no toca el
// catálogo y delega cada acción en un `VoidCallback` conectable por la ruta
// que abra esta pantalla. Carátulas, colores, tipografía y geometría salen de
// `JuicyArtwork`, `context.colors`, `context.type` y `context.metrics`.
library;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../design/design.dart' hide JuicyMetrics;
import '../theme.dart';
import '../widgets/dj_mini_player.dart';
import '../widgets/dj_nav.dart';
import '../widgets/home_cards.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/juicy_chip_rail.dart';
import '../widgets/mini_player.dart';
import '../widgets/selected_track.dart';

/// Convierte la lista `tracks` del manifiesto en mapas seguros.
List<Map<String, dynamic>> _maps(dynamic value) => value is List
    ? value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList()
    : <Map<String, dynamic>>[];

int _secondsOf(dynamic value) {
  final secs = value is num
      ? value.toInt()
      : int.tryParse(value?.toString() ?? '') ?? 0;
  return secs < 0 ? 0 : secs;
}

/// Duración corta de una pista (`m:ss`).
String _clock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// Duración larga de la línea de metadatos (`2 hours, 16 minutes`).
String _longDuration(int seconds) {
  String unit(int value, String one, String many) =>
      '$value ${value == 1 ? one : many}';
  final hours = seconds ~/ 3600;
  final minutes = (seconds ~/ 60) % 60;
  if (hours > 0) {
    return '${unit(hours, 'hour', 'hours')}, '
        '${unit(minutes, 'minute', 'minutes')}';
  }
  return unit(minutes, 'minute', 'minutes');
}

/// El conteo declarado manda; sin él se conserva la etiqueta de la referencia
/// como marcador de posición (los datos de captura son sólo semilla de pruebas).
String _viewsLabel(Map<String, dynamic> playlist) {
  final raw = playlist['view_count'] ?? playlist['views'];
  final count = raw is num ? raw.toInt() : int.tryParse(raw?.toString() ?? '');
  return count == null ? '34 views' : '${count.abs()} views';
}

class PlaylistDetailScreen extends StatelessWidget {
  const PlaylistDetailScreen({
    super.key,
    required this.settings,
    required this.playlist,
    this.onBack,
    this.onCast,
    this.onSparkle,
    this.onMore,
    this.onDownload,
    this.onEdit,
    this.onComment,
    this.onShuffle,
    this.onPlay,
    this.onAddSong,
    this.onRefine,
    this.onTrackTap,
    this.onTrackMore,
  });

  final AppSettings settings;
  final Map<String, dynamic> playlist;

  /// Controles de la cabecera superpuesta al collage.
  final VoidCallback? onBack;
  final VoidCallback? onCast;
  final VoidCallback? onSparkle;
  final VoidCallback? onMore;

  /// Botones circulares y acciones de edición: sin efecto por defecto, para
  /// que la ruta que monte la pantalla decida qué es seguro ejecutar.
  final VoidCallback? onDownload;
  final VoidCallback? onEdit;
  final VoidCallback? onComment;
  final VoidCallback? onShuffle;
  final VoidCallback? onPlay;
  final VoidCallback? onAddSong;
  final VoidCallback? onRefine;

  final ValueChanged<Map<String, dynamic>>? onTrackTap;
  final ValueChanged<Map<String, dynamic>>? onTrackMore;

  List<Map<String, dynamic>> get _tracks => _maps(playlist['tracks']);

  /// Sin callback, «play» sólo publica la selección: jamás descarga audio.
  void _safePlay() {
    final callback = onPlay;
    if (callback != null) {
      callback();
      return;
    }
    if (_tracks.isNotEmpty) selectTrack(_tracks.first);
  }

  void _safeTrackTap(Map<String, dynamic> track) {
    final callback = onTrackTap;
    if (callback != null) {
      callback(track);
      return;
    }
    selectTrack(track);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _collage(context),
                    _title(context),
                    _metadata(context),
                    _actions(context),
                    _addSongRow(context),
                    _trackList(context),
                  ],
                ),
              ),
            ),
            _miniPlayer(),
            JuicyNav(
              selectedIndex: 2,
              onDestinationSelected: (_) => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  /// Dos carátulas grandes lado a lado, con los iconos superpuestos.
  Widget _collage(BuildContext context) {
    final m = context.metrics;
    final tracks = _tracks;
    final seed = playlist['id']?.toString() ?? homeTitle(playlist);
    final first = tracks.isNotEmpty ? homeArtworkUrl(tracks.first) : null;
    final second = tracks.length > 1 ? homeArtworkUrl(tracks[1]) : null;

    return Stack(
      children: <Widget>[
        AspectRatio(
          aspectRatio: 2,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.maxWidth / 2;
              return Row(
                children: <Widget>[
                  JuicyArtwork(
                    url: first,
                    size: side,
                    seed: '$seed · 1',
                    borderRadius: BorderRadius.zero,
                  ),
                  JuicyArtwork(
                    url: second,
                    size: side,
                    seed: '$seed · 2',
                    borderRadius: BorderRadius.zero,
                  ),
                ],
              );
            },
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: <Color>[
                    context.colors.scrim.withValues(alpha: 0.45),
                    context.colors.scrim.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: m.xxs,
          left: m.xs,
          right: m.xs,
          child: Row(
            children: <Widget>[
              _overlayIcon(
                context,
                Icons.arrow_back_rounded,
                'Volver',
                onBack ?? () => Navigator.of(context).maybePop(),
              ),
              const Spacer(),
              _overlayIcon(context, Icons.cast_rounded, 'Emitir', onCast),
              _overlayIcon(context, Icons.play_arrow_rounded, 'Reproducir',
                  _safePlay),
              _overlayIcon(
                  context, Icons.auto_awesome_rounded, 'Sugerencias', onSparkle),
              _overlayIcon(
                  context, Icons.more_vert_rounded, 'Más opciones', onMore),
            ],
          ),
        ),
      ],
    );
  }

  Widget _overlayIcon(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback? onPressed,
  ) {
    final m = context.metrics;
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: InkWell(
          onTap: onPressed ?? () {},
          customBorder: const CircleBorder(),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.scrim.withValues(alpha: 0.45),
              shape: BoxShape.circle,
            ),
            child: SizedBox(
              width: m.touchTarget,
              height: m.touchTarget,
              child: Icon(icon, size: m.lg, color: context.colors.onSurface),
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context) {
    final m = context.metrics;
    return Padding(
      padding: EdgeInsets.fromLTRB(m.md, m.sm, m.md, m.xs),
      child: Semantics(
        header: true,
        child: Text(
          homeTitle(playlist, fallback: 'Playlist'),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.type.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _metadata(BuildContext context) {
    final m = context.metrics;
    final owner = (playlist['owner'] ?? playlist['author'] ?? '')
        .toString()
        .trim();
    final total = _tracks.fold<int>(
      0,
      (sum, track) => sum + _secondsOf(track['duration_secs']),
    );
    final line = <String>[
      owner.isEmpty ? 'Biblioteca local' : owner,
      'Public',
      _viewsLabel(playlist),
      _longDuration(total),
    ].join(' · ');

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: m.md, vertical: m.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          CircleAvatar(
            radius: m.xxs,
            backgroundColor: context.colors.surfaceContainerHigh,
            foregroundColor: context.colors.onSurfaceVariant,
            child: Icon(Icons.person_rounded, size: m.xxs),
          ),
          SizedBox(width: m.xs),
          Flexible(
            child: Text(
              line,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodySmall?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    VoidCallback? onPressed,
    bool large = false,
    bool filled = true,
    Color? background,
    Color? foreground,
  }) {
    final m = context.metrics;
    return Semantics(
      button: true,
      label: label,
      child: IconButton(
        tooltip: label,
        onPressed: onPressed ?? () {},
        icon: Icon(icon, size: large ? m.xl : m.lg),
        color: foreground ?? context.colors.onSurface,
        style: IconButton.styleFrom(
          backgroundColor:
              filled ? background ?? context.colors.surfaceContainerHigh : null,
          shape: const CircleBorder(),
          minimumSize: Size.square(
            large ? m.touchTarget + m.sm : m.touchTarget,
          ),
          padding: EdgeInsets.zero,
        ),
      ),
    );
  }

  Widget _actions(BuildContext context) {
    final m = context.metrics;
    return Padding(
      padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, m.sm),
      child: Row(
        children: <Widget>[
          _circleButton(
            context,
            icon: Icons.download_rounded,
            label: 'Descargar',
            onPressed: onDownload,
          ),
          SizedBox(width: m.xs),
          _circleButton(
            context,
            icon: Icons.edit_rounded,
            label: 'Editar',
            onPressed: onEdit,
          ),
          SizedBox(width: m.xs),
          _circleButton(
            context,
            icon: Icons.comment_outlined,
            label: 'Comentarios',
            onPressed: onComment,
          ),
          const Spacer(),
          _circleButton(
            context,
            icon: Icons.shuffle_rounded,
            label: 'Aleatorio',
            onPressed: onShuffle,
            filled: false,
            foreground: context.colors.onSurfaceVariant,
          ),
          SizedBox(width: m.xs),
          _circleButton(
            context,
            icon: Icons.play_arrow_rounded,
            label: 'Reproducir playlist',
            onPressed: _safePlay,
            large: true,
            background: context.colors.onSurface,
            foreground: context.colors.surface,
          ),
        ],
      ),
    );
  }

  Widget _addSongRow(BuildContext context) {
    final m = context.metrics;
    return Padding(
      padding: EdgeInsets.fromLTRB(m.md, m.xxs, m.md, m.sm),
      child: Row(
        children: <Widget>[
          Semantics(
            button: true,
            label: 'Añadir canción',
            child: InkWell(
              onTap: onAddSong ?? () {},
              borderRadius: BorderRadius.circular(m.cardRadius),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(m.cardRadius),
                ),
                child: SizedBox(
                  width: m.touchTarget,
                  height: m.touchTarget,
                  child: Icon(
                    Icons.add_rounded,
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: m.sm),
          Expanded(
            child: Text('Add a song', style: context.type.titleMedium),
          ),
          // «Refine» es un pill único, no un grupo que pueda envolverse:
          // altura fija y centrada en la misma fila que «Add a song».
          JuicyRailItem(
            child: OutlinedButton(
              onPressed: onRefine ?? () {},
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: context.colors.outline),
                foregroundColor: context.colors.onSurface,
                minimumSize: Size(m.touchTarget * 2, m.touchTarget),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(m.buttonRadius),
                ),
              ),
              child: const Text('Refine'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trackList(BuildContext context) {
    final tracks = _tracks;
    if (tracks.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(context.metrics.md),
        child: Text(
          'Todavía no hay canciones en esta playlist.',
          textAlign: TextAlign.center,
          style: context.type.bodyMedium?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: context.metrics.lg),
      itemCount: tracks.length,
      separatorBuilder: (_, _) => SizedBox(height: context.metrics.xxs),
      itemBuilder: (context, index) => _trackRow(context, tracks[index]),
    );
  }

  /// Espacio fijo para ✓ y E: mismo ancho, alto y línea base para todos los
  /// badges de la lista. Sin `Wrap`, ninguna fila cambia de altura.
  Widget _badge(BuildContext context, Widget child, String label) {
    final m = context.metrics;
    final side = m.sm + m.xxs;
    return Semantics(
      label: label,
      child: SizedBox.square(
        dimension: side,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(m.xxs),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }

  Widget _trackRow(BuildContext context, Map<String, dynamic> track) {
    final m = context.metrics;
    final title = homeTitle(track);
    final artist = homeArtist(track, fallback: 'Artista desconocido');
    final duration = _clock(_secondsOf(track['duration_secs']));
    final seed = track['id']?.toString() ?? title;

    return ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: m.md, vertical: m.xxs),
      minTileHeight: m.touchTarget + m.sm,
      leading: JuicyArtwork(
        url: homeArtworkUrl(track),
        size: m.touchTarget,
        seed: seed,
        borderRadius: BorderRadius.circular(m.cardRadius),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.titleSmall,
      ),
      subtitle: Row(
        // Los badges van en espacios fijos y separaciones constantes: nunca
        // se envuelven ni desplazan el texto del artista.
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (track['verified'] == true)
            _badge(
              context,
              Icon(
                Icons.check_rounded,
                size: m.sm,
                color: context.colors.onSurfaceVariant,
              ),
              'Verificado',
            ),
          if (track['verified'] == true && track['explicit'] == true)
            SizedBox(width: m.grid / 2),
          if (track['explicit'] == true)
            _badge(
              context,
              Text(
                'E',
                style: context.type.labelSmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                ),
              ),
              'Contenido explícito',
            ),
          if (track['verified'] == true || track['explicit'] == true)
            SizedBox(width: m.xs),
          Expanded(
            child: Text(
              '$artist · $duration',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodySmall?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      trailing: Semantics(
        button: true,
        label: 'Opciones de $title',
        child: IconButton(
          tooltip: 'Opciones de $title',
          onPressed: onTrackMore == null ? () {} : () => onTrackMore!(track),
          icon: const Icon(Icons.more_vert_rounded),
          color: context.colors.onSurfaceVariant,
          style: IconButton.styleFrom(
            minimumSize: Size.square(m.touchTarget),
          ),
        ),
      ),
      onTap: () => _safeTrackTap(track),
    );
  }

  /// Mini-player persistente: mismos notificadores que `NewReleasesScreen`.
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
