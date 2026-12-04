// Fila de pista: carátula + título/artista + chips, máximo 2 acciones.
// Estados: normal [play, ⋮] | selección [checkbox, ⋮] | reproduciendo (pausa)
// | reordenación (tirador es gesto, ↑/↓ van al ⋮) | cargando chips «…»
// | sin carátula (placeholder del tema).
// Semántica: «Reproducir <título>», «Más acciones de <título>», chips leídos.
import 'package:flutter/material.dart';

import '../design/design.dart';
import 'dj_metric_chip.dart';

class TrackRow extends StatelessWidget {
  const TrackRow({
    super.key,
    required this.track,
    this.mode = SelectionMode.normal,
    this.playing = false,
    this.onPlay,
    this.onMore,
    this.selected,
    this.onSelectionChanged,
    this.onReorder,
  });

  final TrackView track;
  final SelectionMode mode;
  final bool playing;
  final VoidCallback? onPlay;
  final VoidCallback? onMore;
  final bool? selected;
  final ValueChanged<bool>? onSelectionChanged;
  final VoidCallback? onReorder;

  @override
  Widget build(BuildContext context) {
    final t = context.juicy;
    final isSelection = mode == SelectionMode.selection;
    final isReorder = mode == SelectionMode.reordering;

    return Semantics(
      container: true,
      label: 'Pista ${track.title}${track.artist == null ? '' : ' de ${track.artist}'}',
      child: SizedBox(
        height: t.metrics.rowH,
        child: Row(
          children: <Widget>[
            if (isReorder) _dragHandle(t),
            if (isSelection)
              Checkbox(
                value: selected ?? false,
                onChanged: onSelectionChanged == null
                    ? null
                    : (value) => onSelectionChanged!(value ?? false),
              )
            else
              _artwork(t),
            SizedBox(width: t.metrics.s1),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.type.title.copyWith(color: t.colors.onSurface),
                  ),
                  if (track.artist != null && track.artist!.isNotEmpty)
                    Text(
                      track.artist!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.type.body.copyWith(
                        color: t.colors.onSurfaceVariant,
                      ),
                    ),
                  _metrics(t),
                ],
              ),
            ),
            if (!isSelection)
              IconButton(
                key: const ValueKey('trackrow-play'),
                tooltip: playing
                    ? 'Pausar ${track.title}'
                    : 'Reproducir ${track.title}',
                icon: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: t.metrics.icon,
                ),
                onPressed: onPlay,
              ),
            PopupMenuButton<String>(
              key: const ValueKey('trackrow-more'),
              tooltip: 'Más acciones de ${track.title}',
              onSelected: (_) => onMore?.call(),
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                  value: 'edit',
                  child: Text('Editar pista'),
                ),
                const PopupMenuItem<String>(
                  value: 'up',
                  child: Text('Mover arriba'),
                ),
                const PopupMenuItem<String>(
                  value: 'down',
                  child: Text('Mover abajo'),
                ),
                const PopupMenuItem<String>(
                  value: 'remove',
                  child: Text('Quitar del set'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dragHandle(JuicyTokens t) => Semantics(
        label: 'Arrastrar para reordenar ${track.title}',
        child: GestureDetector(
          onVerticalDragEnd: (_) => onReorder?.call(),
          child: SizedBox(
            width: t.metrics.touchMin,
            height: t.metrics.touchMin,
            child: Icon(
              Icons.drag_indicator,
              size: t.metrics.icon,
              color: t.colors.onSurfaceVariant,
            ),
          ),
        ),
      );

  Widget _artwork(JuicyTokens t) => Container(
        width: t.metrics.touchMin,
        height: t.metrics.touchMin,
        decoration: BoxDecoration(
          color: t.colors.surfaceContainerHigh,
          borderRadius: t.metrics.chipRadius,
        ),
        child: track.artworkPath == null
            ? Icon(
                Icons.music_note_rounded,
                size: t.metrics.icon,
                color: t.colors.onSurfaceVariant,
              )
            : ClipRRect(
                borderRadius: t.metrics.chipRadius,
                child: Image.asset(
                  track.artworkPath!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Icon(
                    Icons.music_note_rounded,
                    size: t.metrics.icon,
                    color: t.colors.onSurfaceVariant,
                  ),
                ),
              ),
      );

  Widget _metrics(JuicyTokens t) => Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final metric in track.metrics)
            Padding(
              padding: EdgeInsets.only(right: t.metrics.s1),
              child: track.metadataLoading
                  ? Text('…', style: t.type.numeric(t.type.label))
                  : MetricChip(
                      kind: metric.kind,
                      value: metric,
                      provenance: track.provenance[metric.kind.name],
                      compact: true,
                    ),
            ),
        ],
      );
}
