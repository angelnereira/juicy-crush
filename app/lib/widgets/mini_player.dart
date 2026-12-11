import 'package:flutter/material.dart';

import '../theme.dart';
import 'juicy_artwork.dart';

/// Estado del mini-player compartido entre el reproductor global y la pantalla
/// «Ahora suena», que es la única dueña del audio real (`LocalAudio`).
final ValueNotifier<bool> miniPlayerPlaying = ValueNotifier<bool>(false);
final ValueNotifier<VoidCallback?> miniPlayerToggle =
    ValueNotifier<VoidCallback?>(null);

/// Acción «siguiente» del reproductor, compartida con el mini-player global.
final ValueNotifier<VoidCallback?> miniPlayerNext =
    ValueNotifier<VoidCallback?>(null);

/// Acción «anterior» del reproductor, compartida con el mini-player global.
final ValueNotifier<VoidCallback?> miniPlayerPrevious =
    ValueNotifier<VoidCallback?>(null);

/// Abrir «Ahora suena» desde cualquier superficie (incluidas rutas pushed):
/// lo registra `HomePage` y lo consumen los mini-players secundarios, que
/// antes cerraban su pantalla con `maybePop` en vez de abrir el reproductor.
final ValueNotifier<VoidCallback?> openNowPlaying =
    ValueNotifier<VoidCallback?>(null);

/// Ir a un destino del `HomePage` (0 Inicio, 1 Buscar, 2 Biblioteca) desde
/// rutas empujadas (Charts, Novedades, detalle): esas pantallas hacen
/// `popUntil(primera)` y el dueño de la raíz cambia el índice. Antes la nav
/// empujada solo hacía pop y mentía en todos los destinos.
final ValueNotifier<void Function(int)?> homeNavTo =
    ValueNotifier<void Function(int)?>(null);

/// Progreso real (0..1) del reproductor, compartido con el mini-player global.
final ValueNotifier<double> miniPlayerProgress = ValueNotifier<double>(0.0);

/// Mini-player: muestra arte, pista y progreso. El título abre «Ahora suena»
/// y un deslizamiento hacia abajo puede cerrar las fichas abiertas.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({
    super.key,
    required this.title,
    required this.artist,
    required this.playing,
    required this.onTogglePlay,
    this.progress = 0.0,
    this.onOpen,
    this.onNext,
    this.onSwipeDown,
    this.artworkUrl,
  });

  final String title;
  final String artist;
  final bool playing;
  final VoidCallback onTogglePlay;
  final double progress;
  final VoidCallback? onOpen;
  final VoidCallback? onNext;
  final VoidCallback? onSwipeDown;

  /// Carátula real de la pista; si falta, [JuicyArtwork] genera la suya.
  /// Nunca se usa una imagen fija por defecto.
  final String? artworkUrl;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final motion = context.motion;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final lines = scale > 1.3 ? 2 : 1;

    final playLabel = playing ? 'Pausar' : 'Reproducir';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(m.sm),
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Column(
            children: [
              Row(
                children: [
                  Semantics(
                    image: true,
                    label: 'Portada de la pista actual',
                    child: JuicyArtwork(
                      url: artworkUrl,
                      seed: title,
                      size: m.touchTarget,
                      borderRadius: BorderRadius.circular(m.xxs * 2),
                    ),
                  ),
                  SizedBox(width: m.xs),
                  Expanded(
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(1),
                      child: GestureDetector(
                        onVerticalDragEnd: onSwipeDown == null
                            ? null
                            : (details) {
                                if ((details.primaryVelocity ?? 0) > 300) {
                                  onSwipeDown!();
                                }
                              },
                        child: Semantics(
                          button: true,
                          label: 'Abrir ahora suena: $title',
                          hint: onSwipeDown == null
                              ? 'Toca para abrir la pantalla de reproducción'
                              : 'Toca para abrir; desliza hacia abajo para cerrar fichas',
                          child: Tooltip(
                            message: 'Abrir ahora suena',
                            child: InkWell(
                              onTap: onOpen,
                              borderRadius: BorderRadius.circular(m.xxs * 2),
                              child: SizedBox(
                                height: m.touchTarget,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      title,
                                      maxLines: lines,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.type.titleSmall,
                                    ),
                                    Text(
                                      artist,
                                      maxLines: lines,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.type.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: m.xs),
                  FocusTraversalOrder(
                    order: const NumericFocusOrder(2),
                    child: Semantics(
                      button: true,
                      label: playLabel,
                      hint: 'Toca para ${
                        playing ? 'pausar' : 'reproducir'
                      } la pista actual',
                      child: IconButton(
                        tooltip: playLabel,
                        onPressed: onTogglePlay,
                        icon: AnimatedSwitcher(
                          duration: context.motionDuration(motion.fast),
                          switchInCurve: motion.easeOut,
                          switchOutCurve: motion.easeInOut,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: animation,
                              child: child,
                            ),
                          ),
                          child: Icon(
                            playing ? Icons.pause : Icons.play_arrow,
                            key: ValueKey<bool>(playing),
                            size: m.xl,
                          ),
                        ),
                        color: colors.onPrimary,
                        style: IconButton.styleFrom(
                          backgroundColor: colors.primary,
                          minimumSize: Size(m.touchTarget, m.touchTarget),
                        ),
                      ),
                    ),
                  ),
                  if (onNext != null) ...[
                    SizedBox(width: m.xxs),
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(3),
                      child: Semantics(
                        button: true,
                        label: 'Siguiente pista',
                        hint: 'Toca para reproducir la siguiente pista de la cola',
                        child: IconButton(
                          tooltip: 'Siguiente pista',
                          onPressed: onNext,
                          icon: const Icon(Icons.skip_next),
                          color: colors.onSurfaceVariant,
                          style: IconButton.styleFrom(
                            minimumSize: Size(m.touchTarget, m.touchTarget),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              SizedBox(height: m.xs),
              Semantics(
                label: 'Progreso de la pista',
                value: '${(progress.clamp(0.0, 1.0) * 100).round()} %',
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: m.xxs,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
