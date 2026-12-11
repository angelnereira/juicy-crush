// Detalle de playlist (captura 4 de `UI_REFERENCIA_2026-12-09.md` §4).
//
// Sólo presenta la biblioteca local: no descarga audio (ADR-00Y), no toca el
// catálogo y delega cada acción en un `VoidCallback` conectable por la ruta
// que abra esta pantalla. Carátulas, colores, tipografía y geometría salen de
// `JuicyArtwork`, `context.colors`, `context.type` y `context.metrics`.
library;

import 'dart:async' show StreamSubscription, unawaited;
import 'dart:io';
import 'dart:math' show Random;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../data/library_index.dart';
import '../design/design.dart' hide JuicyMetrics;
import '../local_library.dart' show LocalLibrary;
import '../theme.dart';
import '../widgets/dj_mini_player.dart';
import '../widgets/dj_nav.dart';
import '../widgets/home_cards.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/local_status_dot.dart';
import '../widgets/mini_player.dart';
import '../widgets/selected_track.dart';
import '../widgets/track_options_sheet.dart';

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

/// El conteo declarado manda; sin dato declarado no se inventa ninguno.
String _viewsLabel(Map<String, dynamic> playlist) {
  final raw = playlist['view_count'] ?? playlist['views'];
  final count = raw is num ? raw.toInt() : int.tryParse(raw?.toString() ?? '');
  return count == null ? '' : '${count.abs()} views';
}

/// Señal que ya trae el manifiesto cuando el índice no responde (offline).
LocalTrackStatus _derivedStatus(Map<String, dynamic> track) {
  final files = track['files'] as List? ?? const <dynamic>[];
  return files.isNotEmpty || track['downloaded'] == true
      ? LocalTrackStatus.available
      : LocalTrackStatus.missing;
}

/// Punto de estado con el estado real de la pista: consulta `factsOf` del
/// índice local y sigue sus cambios publicados, sin sondeo ni red.
class _TrackStatusDot extends StatefulWidget {
  const _TrackStatusDot({required this.trackId, required this.fallback});

  final String trackId;
  final LocalTrackStatus fallback;

  @override
  State<_TrackStatusDot> createState() => _TrackStatusDotState();
}

class _TrackStatusDotState extends State<_TrackStatusDot> {
  late LocalTrackStatus _status = widget.fallback;
  StreamSubscription<LocalTrackStatusEvent>? _sub;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (widget.trackId.isNotEmpty) {
      try {
        final facts = await LocalLibrary().statusFacts(widget.trackId);
        if (mounted) setState(() => _status = localTrackStatus(facts));
      } catch (_) {
        // Sin índice: se conserva la señal del manifiesto.
      }
    }
    try {
      final index = await LocalLibraryIndex.instance();
      if (!mounted) return;
      _sub = index.statusChanges.listen((event) {
        if (event.trackId != widget.trackId || !mounted) return;
        setState(() => _status = event.status);
      });
    } catch (_) {
      // Sin índice Drift: no hay flujo de cambios que escuchar.
    }
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: LocalStatusDot(status: _status, trackId: widget.trackId),
  );
}

/// Hueco fijo y alineado, del mismo tamaño que el de la cola del reproductor.
/// Va en la esquina de la miniatura: no resta ancho a `artista · duración`.
Widget _statusSlot(BuildContext context, Map<String, dynamic> track) {
  final m = context.metrics;
  return SizedBox.square(
    dimension: m.sm,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerHigh,
        shape: BoxShape.circle,
        border: Border.all(color: context.colors.outlineVariant),
      ),
      child: Center(
        child: _TrackStatusDot(
          trackId: track['id']?.toString() ?? '',
          fallback: _derivedStatus(track),
        ),
      ),
    ),
  );
}

class PlaylistDetailScreen extends StatefulWidget {
  const PlaylistDetailScreen({
    super.key,
    required this.settings,
    required this.playlist,
    this.onBack,
    this.onCast,
    this.onSparkle,
    this.onMore,
    this.onDownload,
    this.onShuffle,
    this.onPlay,
    this.onAddSong,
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
  final VoidCallback? onShuffle;
  final VoidCallback? onPlay;
  final VoidCallback? onAddSong;

  final ValueChanged<Map<String, dynamic>>? onTrackTap;
  final ValueChanged<Map<String, dynamic>>? onTrackMore;

  @override
  State<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  late List<Map<String, dynamic>> _tracks;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _tracks = _maps(widget.playlist['tracks']);
    // Autosync de metadatos (sin audio): al abrir una playlist con fuente
    // YouTube se aplica el orden remoto conservando ediciones locales.
    final sourceUrl = widget.playlist['source_url']?.toString() ??
        widget.playlist['url']?.toString() ??
        '';
    if (sourceUrl.contains('youtube')) {
      unawaited(_syncPlaylist());
    }
  }

  /// Sin callback, «play» sólo publica la selección: jamás descarga audio.
  void _safePlay() {
    final callback = widget.onPlay;
    if (callback != null) {
      callback();
      return;
    }
    if (_tracks.isNotEmpty) {
      selectTrack(_tracks.first);
      requestPlayback(_tracks.first);
    }
  }

  void _playRandom() {
    if (_tracks.isEmpty) return;
    final track = _tracks[Random().nextInt(_tracks.length)];
    selectTrack(track);
    requestPlayback(track);
  }

  /// Exportar = descargar la playlist como JSON/M3U/archivos (no audio):
  /// mismo patrón que Biblioteca, con hoja de compartir del sistema.
  Future<void> _exportDefault() async {
    final id = widget.playlist['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.code),
              title: const Text('Exportar JSON'),
              onTap: () => Navigator.pop(sheetContext, 'json'),
            ),
            ListTile(
              leading: const Icon(Icons.playlist_play),
              title: const Text('Exportar M3U'),
              onTap: () => Navigator.pop(sheetContext, 'm3u'),
              ),
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Exportar archivos'),
              onTap: () => Navigator.pop(sheetContext, 'files'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    try {
      if (choice == 'files') {
        await widget.settings.api.exportPlaylistFiles(id);
      } else {
        final text =
            await widget.settings.api.exportPlaylistText(id, choice);
        final directory = await getApplicationDocumentsDirectory();
        final name = homeTitle(widget.playlist, fallback: 'playlist')
            .replaceAll(RegExp(r'[^\w-]+'), '_');
        final file = File(
          '${directory.path}/juicy_${name}_$id.$choice',
        );
        await file.writeAsString(text);
        try {
          await SharePlus.instance.share(
            ShareParams(files: [XFile(file.path)], subject: 'Playlist $name'),
          );
        } catch (_) {
          // Sin hoja de compartir el archivo queda guardado igualmente.
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Playlist exportada y guardada')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pudimos exportar esta playlist')),
      );
    }
  }

  void _safeTrackTap(Map<String, dynamic> track) {
    final callback = widget.onTrackTap;
    if (callback != null) {
      callback(track);
      return;
    }
    selectTrack(track);
    requestPlayback(track);
  }

  void _openTrackOptions(Map<String, dynamic> track) {
    final callback = widget.onTrackMore;
    if (callback != null) {
      callback(track);
      return;
    }
    unawaited(
      TrackOptionsSheet.show(
        context,
        api: widget.settings.api,
        track: track,
      ),
    );
  }

  Future<void> _reorderTracks(int oldIndex, int newIndex) async {
    if (!mounted || oldIndex < 0 || oldIndex >= _tracks.length) return;
    final target = newIndex;
    if (target < 0 || target >= _tracks.length || target == oldIndex) return;
    final previous = List<Map<String, dynamic>>.from(_tracks);
    setState(() {
      final moved = _tracks.removeAt(oldIndex);
      _tracks.insert(target, moved);
    });
    final playlistId = widget.playlist['id']?.toString() ?? '';
    if (playlistId.isEmpty) return;
    try {
      await widget.settings.api.reorderPlaylist(
        playlistId,
        _tracks.map((t) => t['id']?.toString() ?? '').toList(),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _tracks = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo reordenar la playlist')),
      );
    }
  }

  /// Sincroniza la playlist con su fuente online: el motor aplica el orden
  /// remoto y conserva las ediciones locales (sync honesto, sin descargar).
  Future<void> _syncPlaylist() async {
    if (_syncing) return;
    final playlistId = widget.playlist['id']?.toString() ?? '';
    if (playlistId.isEmpty) return;
    setState(() => _syncing = true);
    try {
      final result = await widget.settings.api.syncPlaylist(playlistId);
      final fresh = await widget.settings.api.playlist(playlistId);
      if (!mounted) return;
      setState(() {
        _tracks = _maps(fresh['tracks']);
        _syncing = false;
      });
      final added = result['added'];
      final removed = result['removed'];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Playlist sincronizada'
            '${added is num ? ' · +$added' : ''}'
            '${removed is num ? ' · −$removed' : ''}',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _syncing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo sincronizar la playlist. Revisa tu conexión.',
          ),
        ),
      );
    }
  }

  Future<void> _removeTrackAt(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    final removedTrack = _tracks[index];
    final playlistId = widget.playlist['id']?.toString() ?? '';
    setState(() => _tracks.removeAt(index));
    if (playlistId.isEmpty) return;
    try {
      await widget.settings.api.removeTrackFromPlaylist(
        playlistId,
        removedTrack['id']?.toString() ?? '',
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _tracks.insert(index, removedTrack));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo quitar la canción')),
      );
    }
  }

  Future<void> _openAddSong() async {
    final callback = widget.onAddSong;
    if (callback != null) {
      callback();
      return;
    }
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      builder: (_) => _AddSongSheet(settings: widget.settings),
    );
    if (picked == null || !mounted) return;
    final pickedId = picked['id']?.toString() ?? '';
    if (pickedId.isEmpty) return;
    if (_tracks.any((t) => t['id']?.toString() == pickedId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Esa canción ya está en la playlist')),
      );
      return;
    }
    final playlistId = widget.playlist['id']?.toString() ?? '';
    if (playlistId.isEmpty) return;
    try {
      final result = await widget.settings.api.addTrackToPlaylist(
        playlistId,
        picked,
      );
      if (!mounted) return;
      if (result['added'] == false) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Esa canción ya está en la playlist')),
        );
        return;
      }
      setState(() => _tracks.add(picked));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo añadir la canción')),
      );
    }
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

  /// Dos carátulas grandes lado a lado, con los iconos superpuestos.
  Widget _collage(BuildContext context) {
    final m = context.metrics;
    final tracks = _tracks;
    final seed = widget.playlist['id']?.toString() ?? homeTitle(widget.playlist);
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
                widget.onBack ?? () => Navigator.of(context).maybePop(),
              ),
              const Spacer(),
              if (widget.onCast != null)
                _overlayIcon(context, Icons.cast_rounded, 'Emitir', widget.onCast),
              _overlayIcon(context, Icons.play_arrow_rounded, 'Reproducir',
                  _safePlay),
              if (widget.onSparkle != null)
                _overlayIcon(
                    context, Icons.auto_awesome_rounded, 'Sugerencias', widget.onSparkle),
              if (widget.onMore != null)
                _overlayIcon(
                    context, Icons.more_vert_rounded, 'Más opciones', widget.onMore),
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
          onTap: onPressed,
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
          homeTitle(widget.playlist, fallback: 'Playlist'),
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
    final owner = (widget.playlist['owner'] ?? widget.playlist['author'] ?? '')
        .toString()
        .trim();
    final total = _tracks.fold<int>(
      0,
      (sum, track) => sum + _secondsOf(track['duration_secs']),
    );
    final line = <String>[
      owner.isEmpty ? 'Biblioteca local' : owner,
      if (_viewsLabel(widget.playlist).isNotEmpty) _viewsLabel(widget.playlist),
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
        onPressed: onPressed,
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
            label: 'Exportar playlist',
            onPressed: widget.onDownload ?? _exportDefault,
          ),
          const Spacer(),
          _circleButton(
            context,
            icon: Icons.sync_rounded,
            label: 'Sincronizar playlist',
            onPressed: _syncing ? null : _syncPlaylist,
            filled: false,
            foreground: context.colors.onSurfaceVariant,
          ),
          SizedBox(width: m.xs),
          _circleButton(
            context,
            icon: Icons.shuffle_rounded,
            label: 'Reproducir una al azar',
            onPressed: widget.onShuffle ?? _playRandom,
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
              onTap: _openAddSong,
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
            child: Text('Añadir canción', style: context.type.titleMedium),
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
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: context.metrics.lg),
      itemCount: tracks.length,
      onReorderItem: _reorderTracks,
      itemBuilder: (context, index) {
        final track = tracks[index];
        return KeyedSubtree(
          key: ValueKey<String>(
            'detail-track-${track['id'] ?? index}',
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: context.metrics.xxs),
            child: _trackRow(context, track, index),
          ),
        );
      },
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

  Widget _trackRow(BuildContext context, Map<String, dynamic> track, [int index = 0]) {
    final m = context.metrics;
    final title = homeTitle(track);
    final artist = homeArtist(track, fallback: 'Artista desconocido');
    final duration = _clock(_secondsOf(track['duration_secs']));
    final seed = track['id']?.toString() ?? title;

    return ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: m.md, vertical: m.xxs),
      minTileHeight: m.touchTarget + m.sm,
      leading: ReorderableDragStartListener(
        index: index,
        child: SizedBox.square(
        dimension: m.touchTarget,
        child: Stack(
          children: <Widget>[
            JuicyArtwork(
              url: homeArtworkUrl(track),
              size: m.touchTarget,
              seed: seed,
              borderRadius: BorderRadius.circular(m.cardRadius),
            ),
            // Un punto por pista, siempre en el mismo hueco alineado.
            Positioned(right: 0, bottom: 0, child: _statusSlot(context, track)),
          ],
        ),
        ),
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
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            button: true,
            label: 'Quitar $title de la playlist',
            child: IconButton(
              tooltip: 'Quitar de la playlist',
              onPressed: () => _removeTrackAt(index),
              icon: const Icon(Icons.remove_circle_outline_rounded),
              color: context.colors.onSurfaceVariant,
              style: IconButton.styleFrom(
                minimumSize: Size.square(m.touchTarget),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Opciones de $title',
            child: IconButton(
              tooltip: 'Opciones de $title',
              onPressed: () => _openTrackOptions(track),
              icon: const Icon(Icons.more_vert_rounded),
              color: context.colors.onSurfaceVariant,
              style: IconButton.styleFrom(
                minimumSize: Size.square(m.touchTarget),
              ),
            ),
          ),
        ],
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


/// Buscador para añadir una referencia a la playlist (sin audio).
class _AddSongSheet extends StatefulWidget {
  const _AddSongSheet({required this.settings});

  final AppSettings settings;

  @override
  State<_AddSongSheet> createState() => _AddSongSheetState();
}

class _AddSongSheetState extends State<_AddSongSheet> {
  final TextEditingController _controller = TextEditingController();
  Future<List<Map<String, dynamic>>>? _future;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    setState(() {
      _future = widget.settings.api.search(q).then((data) {
        final raw = data['tracks'] ?? data['results'];
        if (raw is! List) return <Map<String, dynamic>>[];
        return raw
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .where((m) => (m['id']?.toString() ?? '').isNotEmpty)
            .toList();
      });
    });
  }

  Map<String, dynamic> _picked(Map<String, dynamic> track) => <String, dynamic>{
        'id': track['id']?.toString() ?? '',
        'title': homeTitle(track),
        'channel': track['channel']?.toString() ??
            track['artist']?.toString(),
        'url': track['url']?.toString() ??
            'https://www.youtube.com/watch?v=${track['id']}',
        'duration_secs': track['duration_secs'],
        'thumbnail': homeArtworkUrl(track),
        if (track['is_song'] != null) 'is_song': track['is_song'],
        if (track['media_type'] != null) 'media_type': track['media_type'],
      };

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(m.md, m.sm, m.md, m.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                'Añadir a la playlist',
                style: context.type.titleMedium,
              ),
            ),
            SizedBox(height: m.sm),
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Buscar canciones',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onSubmitted: _search,
            ),
            SizedBox(height: m.sm),
            Expanded(child: _results(context)),
          ],
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final future = _future;
    if (future == null) {
      return Text(
        'Escribe un título o un artista y pulsa Enter.',
        style: context.type.bodyMedium?.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      );
    }
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Text(
            'No se pudo buscar ahora. Revisa tu conexión e inténtalo de nuevo.',
            style: context.type.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          );
        }
        final results = snapshot.data ?? const <Map<String, dynamic>>[];
        if (results.isEmpty) {
          return Text(
            'Sin resultados para esa búsqueda.',
            style: context.type.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          );
        }
        return ListView.builder(
          itemCount: results.length,
          itemBuilder: (context, index) {
            final track = results[index];
            return ListTile(
              leading: JuicyArtwork(
                url: homeArtworkUrl(track),
                seed: track['id']?.toString() ?? '',
                size: context.metrics.touchTarget,
                borderRadius:
                    BorderRadius.circular(context.metrics.cardRadius),
              ),
              title: Text(
                homeTitle(track),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                homeArtist(track, fallback: 'Artista desconocido'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.add_rounded),
              onTap: () => Navigator.of(context).pop(_picked(track)),
            );
          },
        );
      },
    );
  }
}
