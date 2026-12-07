import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'juicy_artwork.dart';
import 'selected_track.dart';

/// Capa de reproducción dentro de la app (`JuicyNowPlayingOverlay`).
///
/// Complementa —no sustituye— a la notificación nativa de `audio_service`.
/// Todo su estado es local: la carátula procede de la pista seleccionada y el
/// progreso llega del notificador real del reproductor. El control ampliado
/// permite buscar una posición real; no dibuja análisis de audio ficticios.
///
/// Formatos: **112 dp** compacta (arte 48 + título/artista + progreso + 5
/// botones de 48 dp) y **168 dp** expandida (añade mini-onda de 32 dp y cues
/// A-D). Son alturas *mínimas*: crecen si `textScaler` o los objetivos táctiles
/// lo exigen, en lugar de recortar texto.
class JuicyNowPlayingOverlay extends StatefulWidget {
  const JuicyNowPlayingOverlay({
    super.key,
    required this.title,
    required this.artist,
    required this.playing,
    required this.progress,
    required this.onTogglePlay,
    required this.onOpen,
    required this.onClose,
    this.onPrevious,
    this.onNext,
    this.onSeek,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.seed = '',
    this.cues = const <Map<String, dynamic>>[],
    this.onCueTap,
  });

  final String title;
  final String artist;
  final bool playing;

  /// Progreso real (0..1) publicado por `miniPlayerProgress`.
  final double progress;
  final Duration position;
  final Duration duration;

  /// Identificador semántico conservado para compatibilidad con el integrador.
  final String seed;

  /// Cues del track (`cue_points`), ya leídos de metadatos locales.
  final List<Map<String, dynamic>> cues;

  final VoidCallback onTogglePlay;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<Duration>? onSeek;
  final ValueChanged<int>? onCueTap;

  @override
  State<JuicyNowPlayingOverlay> createState() => _JuicyNowPlayingOverlayState();
}

class _JuicyNowPlayingOverlayState extends State<JuicyNowPlayingOverlay> {
  bool _expanded = false;

  List<String> get _cueLabels {
    final labels = List<String>.filled(4, '');
    for (final cue in widget.cues) {
      final raw = cue['slot'];
      final slot = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
      if (slot == null || slot < 1 || slot > 4) continue;
      labels[slot - 1] =
          cue['label']?.toString().trim() ?? 'Cue ${'ABCD'[slot - 1]}';
    }
    return labels;
  }

  double _cueSeconds(Map<String, dynamic> cue) {
    final raw = cue['position_secs'];
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }

  void _onCueTap(int index) {
    Map<String, dynamic>? cue;
    for (final candidate in widget.cues) {
      final raw = candidate['slot'];
      final slot = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
      if (slot == index + 1) {
        cue = candidate;
        break;
      }
    }
    if (cue == null) return;
    final target = widget.onCueTap;
    if (target != null) {
      target(index);
      return;
    }
    final seek = widget.onSeek;
    if (seek != null) {
      seek(Duration(milliseconds: (_cueSeconds(cue) * 1000).round()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final motion = context.motion;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final lines = scale > 1.3 ? 2 : 1;
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = math.min<double>(400, width - 2 * m.margin);
    final progress = widget.progress.clamp(0.0, 1.0);

    return SafeArea(
      // La NavigationBar que sigue a esta tarjeta ya consume el inset inferior.
      top: false,
      left: false,
      right: false,
      bottom: false,
      minimum: EdgeInsets.fromLTRB(m.margin, m.xxs, m.margin, m.xxs),
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Card(
            margin: EdgeInsets.zero,
            child: GestureDetector(
              onVerticalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (velocity < -300 && !_expanded) {
                  setState(() => _expanded = true);
                } else if (velocity > 300 && _expanded) {
                  setState(() => _expanded = false);
                }
              },
              child: AnimatedSize(
                duration: context.motionDuration(motion.fast),
                curve: motion.easeOut,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: _expanded ? 168 : 112),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: m.xs,
                      vertical: m.xxs,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _body(context, m, colors, lines),
                        SizedBox(height: m.xxs),
                        _progressBar(context, m, progress),
                        SizedBox(height: m.xs),
                        _transport(m, colors, motion),
                        if (_expanded) ...[
                          SizedBox(height: m.xs),
                          _miniWave(context, m, colors, progress),
                          SizedBox(height: m.xxs),
                          _cueRow(m, colors),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Alterna el formato extendido; no cuenta entre los cinco botones de
  /// transporte y comparte la fila del cuerpo para no engordar la tarjeta.
  Widget _handle(JuicyMetrics m, ColorScheme colors) {
    return Semantics(
      button: true,
      label: _expanded ? 'Contraer controles' : 'Expandir controles',
      child: IconButton(
        tooltip: _expanded ? 'Contraer controles' : 'Expandir controles',
        onPressed: () => setState(() => _expanded = !_expanded),
        icon: Icon(
          _expanded ? Icons.expand_less : Icons.expand_more,
          size: m.xl,
        ),
        color: colors.onSurfaceVariant,
        style: IconButton.styleFrom(
          minimumSize: Size(m.touchTarget, m.touchTarget),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    JuicyMetrics m,
    ColorScheme colors,
    int lines,
  ) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'Abrir ahora suena: ${widget.title}',
            hint: 'Toca para ver la canción completa',
            child: InkWell(
              onTap: widget.onOpen,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: m.touchTarget),
                child: Row(
                  children: [
                    Semantics(
                      image: true,
                      label: 'Carátula de ${widget.title}',
                      child: JuicyArtwork(
                        url:
                            (selectedTrack.value?['thumbnail'] ??
                                    selectedTrack.value?['artwork'] ??
                                    selectedTrack.value?['cover'])
                                ?.toString(),
                        size: m.touchTarget,
                        borderRadius: BorderRadius.circular(m.xs),
                      ),
                    ),
                    SizedBox(width: m.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            widget.title,
                            maxLines: lines,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.titleSmall,
                          ),
                          Text(
                            widget.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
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
        _handle(m, colors),
      ],
    );
  }

  Widget _progressBar(BuildContext context, JuicyMetrics m, double progress) {
    return Semantics(
      label: 'Progreso de la pista',
      value: '${(progress * 100).round()} %',
      child: LinearProgressIndicator(value: progress, minHeight: m.xxs * 0.75),
    );
  }

  Widget _transport(JuicyMetrics m, ColorScheme colors, JuicyMotion motion) {
    final playLabel = widget.playing ? 'Pausar' : 'Reproducir';
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _button(
            m,
            index: 1,
            label: 'Pista anterior',
            icon: Icons.skip_previous,
            onPressed: widget.onPrevious,
            color: colors.onSurfaceVariant,
          ),
          _button(
            m,
            index: 2,
            label: playLabel,
            icon: widget.playing ? Icons.pause : Icons.play_arrow,
            onPressed: widget.onTogglePlay,
            color: colors.onPrimary,
            background: colors.primary,
            animated: true,
            motion: motion,
          ),
          _button(
            m,
            index: 3,
            label: 'Siguiente pista',
            icon: Icons.skip_next,
            onPressed: widget.onNext,
            color: colors.onSurfaceVariant,
          ),
          _button(
            m,
            index: 4,
            label: 'Abrir ahora suena',
            icon: Icons.open_in_full,
            onPressed: widget.onOpen,
            color: colors.onSurfaceVariant,
          ),
          _button(
            m,
            index: 5,
            label: 'Cerrar reproductor',
            icon: Icons.close,
            onPressed: widget.onClose,
            color: colors.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  Widget _button(
    JuicyMetrics m, {
    required int index,
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    required Color color,
    Color? background,
    bool animated = false,
    JuicyMotion? motion,
  }) {
    Widget child = Icon(
      icon,
      key: animated ? ValueKey<bool>(widget.playing) : null,
      size: m.xl,
    );
    if (animated && motion != null) {
      child = AnimatedSwitcher(
        duration: context.motionDuration(motion.fast),
        switchInCurve: motion.easeOut,
        switchOutCurve: motion.easeInOut,
        child: child,
      );
    }
    return FocusTraversalOrder(
      order: NumericFocusOrder(index.toDouble()),
      child: Semantics(
        button: true,
        label: label,
        enabled: onPressed != null,
        child: IconButton(
          tooltip: label,
          onPressed: onPressed,
          icon: child,
          color: color,
          style: IconButton.styleFrom(
            backgroundColor: background,
            minimumSize: Size(m.touchTarget, m.touchTarget),
          ),
        ),
      ),
    );
  }

  /// Control de posición conectado al mismo seek que la pantalla completa.
  Widget _miniWave(
    BuildContext context,
    JuicyMetrics m,
    ColorScheme colors,
    double progress,
  ) {
    final total = widget.duration.inMilliseconds;
    Duration shifted(int delta) => Duration(
      milliseconds: (widget.position.inMilliseconds + delta)
          .clamp(0, total > 0 ? total : 0)
          .round(),
    );
    final canSeek = widget.onSeek != null && total > 0;
    return Semantics(
      slider: true,
      label: 'Buscar posición en la pista',
      value: '${(progress * 100).round()} %',
      increasedValue: '+5 segundos',
      decreasedValue: '-5 segundos',
      enabled: canSeek,
      onIncrease: canSeek ? () => widget.onSeek!(shifted(5000)) : null,
      onDecrease: canSeek ? () => widget.onSeek!(shifted(-5000)) : null,
      child: SizedBox(
        height: m.touchTarget,
        width: double.infinity,
        child: Slider(
          value: progress,
          activeColor: colors.primary,
          inactiveColor: colors.surfaceContainerHighest,
          onChanged: canSeek
              ? (value) => widget.onSeek!(
                  Duration(milliseconds: (value * total).round()),
                )
              : null,
        ),
      ),
    );
  }

  Widget _cueRow(JuicyMetrics m, ColorScheme colors) {
    final labels = _cueLabels;
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var i = 0; i < labels.length; i++)
            FocusTraversalOrder(
              order: NumericFocusOrder(i.toDouble()),
              child: Semantics(
                button: true,
                label: 'Cue ${'ABCD'[i]}',
                value: labels[i].isEmpty ? 'Sin fijar' : labels[i],
                child: SizedBox(
                  width: m.touchTarget,
                  height: m.touchTarget,
                  child: InkWell(
                    onTap: () => _onCueTap(i),
                    child: Container(
                      margin: EdgeInsets.all(m.xxs),
                      decoration: BoxDecoration(
                        color: labels[i].isEmpty
                            ? colors.surfaceContainerHighest
                            : colors.secondaryContainer,
                        borderRadius: BorderRadius.circular(m.xs),
                      ),
                      child: Center(
                        child: Text(
                          'ABCD'[i],
                          style: context.type.labelMedium?.copyWith(
                            color: colors.onSurface,
                            fontWeight: FontWeight.bold,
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
    );
  }
}
