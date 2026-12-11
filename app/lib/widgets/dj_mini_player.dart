import 'package:flutter/material.dart';

import '../design/design.dart';
import 'juicy_artwork.dart';

/// Mini-player global compacto: carátula pequeña, metadata, icono cast y
/// pausa/play plano sobre barra gris oscura. La referencia no incluye
/// «siguiente» ni botón circular relleno de color.
class JuicyMiniPlayer extends StatelessWidget {
  const JuicyMiniPlayer({
    super.key,
    this.track,
    required this.playing,
    required this.progress,
    this.onToggle,
    this.onExpand,
    this.onCast,
    this.onNext,
    this.onPrevious,
    this.statusDot,
    this.downloadLabel,
    this.loading = false,
    this.offline = false,
  });

  final TrackView? track;
  final bool playing;
  final double progress;
  final VoidCallback? onToggle;
  final VoidCallback? onExpand;
  final VoidCallback? onCast;

  /// Deslizar a la izquierda = siguiente; a la derecha = anterior.
  /// La UI ya no muestra botón de siguiente (como la referencia), pero el
  /// gesto lo conserva vivo.
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;

  /// Punto de estado del archivo (gris/ámbar/violeta), inyectado por la
  /// superficie con la señal real del índice local. Visible sin abrir la
  /// canción; si es null, el mini-player no muestra marca alguna.
  final Widget? statusDot;

  /// «Descargando N %» mientras el búfer temporal se llena; null en reposo.
  final String? downloadLabel;
  final bool loading;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final current = track;
    if (current == null) return const SizedBox.shrink();

    final base = Theme.of(context);
    final scheme = ColorScheme.fromSeed(
      seedColor: Theme.of(context).colorScheme.primary,
      brightness: Brightness.dark,
    );
    final fraction = progress.clamp(0.0, 1.0).toDouble();
    final title = current.title;
    final artist = current.artist?.trim().isNotEmpty == true
        ? current.artist!.trim()
        : 'Artista desconocido';
    final playLabel = playing ? 'Pausar $title' : 'Reproducir $title';

    return Theme(
      data: base.copyWith(colorScheme: scheme),
      child: Semantics(
        container: true,
        label:
            'Mini-player: $title, $artist. '
            '${playing ? 'Reproduciendo' : 'Pausado'}'
            '${loading ? ', preparando audio' : ''}'
            '${offline ? ', sin conexión' : ''}',
        child: SizedBox(
          height: context.juicy.metrics.miniPlayerH,
          child: Column(
            children: <Widget>[
              SizedBox(
                height: context.juicy.metrics.progressH,
                child: Semantics(
                  label: 'Progreso de la pista',
                  value: '${(fraction * 100).round()} %',
                  child: LinearProgressIndicator(
                    value: loading ? null : fraction,
                    minHeight: 2,
                    color: scheme.primary,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragEnd: (details) {
                    final velocity = details.primaryVelocity ?? 0;
                    if (velocity < -300) {
                      onNext?.call();
                    } else if (velocity > 300) {
                      onPrevious?.call();
                    }
                  },
                  onVerticalDragEnd: (details) {
                    // Deslizar arriba sobre la barra abre «Ahora suena»
                    // (el toque tambien lo abre); abajo no hace nada aqui:
                    // cerrar es gesto del reproductor, no del mini-player.
                    if ((details.primaryVelocity ?? 0) < -300) onExpand?.call();
                  },
                  child: Material(
                  color: scheme.surfaceContainerHighest,
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Semantics(
                          button: true,
                          label: 'Abrir ahora suena: $title',
                          hint: 'Toca para abrir la pantalla de reproducción',
                          child: InkWell(
                            key: const Key('mini-player-open'),
                            onTap: onExpand,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: context.juicy.metrics.s1,
                              ),
                              child: Row(
                                children: <Widget>[
                                  Stack(
                                    children: <Widget>[
                                  Semantics(
                                    image: true,
                                    label: 'Carátula de $title',
                                    child: AnimatedSwitcher(
                                      duration: MediaQuery.disableAnimationsOf(context)
                                          ? Duration.zero
                                          : context.juicy.motion.fast,
                                      child: KeyedSubtree(
                                        key: ValueKey<String>(current.id),
                                        child: JuicyArtwork(
                                      url: current.artworkPath,
                                      size: context.juicy.metrics.touchMin,
                                      borderRadius: BorderRadius.circular(context.juicy.metrics.s1),
                                        ),
                                      ),
                                    ),
                                  ),
                                      if (statusDot != null)
                                        Positioned(
                                          right: context.juicy.metrics.s0,
                                          bottom: context.juicy.metrics.s0,
                                          child: statusDot!,
                                        ),
                                    ],
                                  ),
                                  SizedBox(width: context.juicy.metrics.s3),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                color: scheme.onSurface,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        Text(
                                          artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                        if (downloadLabel != null)
                                          Text(
                                            downloadLabel!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: scheme.primary,
                                                ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (onCast != null)
                      Semantics(
                        button: true,
                        label: 'Dispositivos de salida',
                        child: IconButton(
                          key: const ValueKey('miniplayer-cast'),
                          tooltip: 'Dispositivos de salida',
                          onPressed: onCast,
                          icon: Icon(
                            Icons.cast_rounded,
                            size: context.juicy.metrics.icon,
                          ),
                          color: scheme.onSurface,
                          style: IconButton.styleFrom(
                            minimumSize: context.juicy.metrics.touchSize,
                            disabledForegroundColor: scheme.onSurface,
                          ),
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: playLabel,
                        child: IconButton(
                          key: const ValueKey('miniplayer-toggle'),
                          tooltip: playLabel,
                          onPressed: onToggle,
                          icon: Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: context.juicy.metrics.icon,
                          ),
                          color: scheme.onSurface,
                          style: IconButton.styleFrom(
                            minimumSize: context.juicy.metrics.touchSize,
                          ),
                        ),
                      ),
                      SizedBox(width: context.juicy.metrics.s1),
                    ],
                  ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
