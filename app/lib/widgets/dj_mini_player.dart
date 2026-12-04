// Mini-player de altura total ≤72 dp (inset incluido), sobre la NavigationBar y
// visible en los 4 destinos. 2 acciones: play/pausa y expandir.
// Estados: oculto (sin pista) | compacto | reproduciendo | pausado |
// cargando | sin conexión (la hoja expandida es modal, no una barra alta).
import 'package:flutter/material.dart';

import '../design/design.dart';

class JuicyMiniPlayer extends StatelessWidget {
  const JuicyMiniPlayer({
    super.key,
    this.track,
    required this.playing,
    required this.progress,
    this.onToggle,
    this.onExpand,
    this.loading = false,
    this.offline = false,
  });

  final TrackView? track;
  final bool playing;
  final double progress;
  final VoidCallback? onToggle;
  final VoidCallback? onExpand;
  final bool loading;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    if (track == null) return const SizedBox.shrink();
    final t = context.juicy;
    final fraction = progress.clamp(0.0, 1.0);
    final title = track!.title;
    return Semantics(
      container: true,
      label: 'Mini-player: $title. '
          '${playing ? 'reproduciendo' : 'pausado'}${offline ? ', sin conexión' : ''}',
      child: SizedBox(
        height: t.metrics.miniPlayerH,
        child: Column(
          children: <Widget>[
            SizedBox(
              height: t.metrics.progressH,
              child: LinearProgressIndicator(
                value: loading ? null : fraction,
                color: t.colors.accentPlay,
                backgroundColor: t.colors.surfaceContainerHigh,
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: t.metrics.s2),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.type.title.copyWith(
                              color: t.colors.onSurface,
                            ),
                          ),
                          Text(
                            offline
                                ? 'Sin conexión · disponible localmente'
                                : loading
                                    ? 'Preparando audio'
                                    : _timeLabel(t, fraction),
                            maxLines: 1,
                            style: t.type.numeric(t.type.label).copyWith(
                                  color: t.colors.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('miniplayer-toggle'),
                      tooltip: playing ? 'Pausar $title' : 'Reproducir $title',
                      icon: Icon(
                        playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        size: t.metrics.icon,
                      ),
                      onPressed: onToggle,
                    ),
                    IconButton(
                      key: const ValueKey('miniplayer-expand'),
                      tooltip: 'Expandir reproductor',
                      icon: Icon(
                        Icons.expand_less_rounded,
                        size: t.metrics.icon,
                      ),
                      onPressed: onExpand,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _timeLabel(JuicyTokens t, double fraction) {
    final total = track!.duration ?? Duration.zero;
    final current = Duration(
      milliseconds: (fraction * total.inMilliseconds).round(),
    );
    return '${_clock(current)} / ${_clock(total)}';
  }

  String _clock(Duration d) {
    final minutes = d.inMinutes.toString();
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
