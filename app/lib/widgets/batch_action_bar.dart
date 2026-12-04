// Barra de acciones por lotes: oculta con 0 seleccionadas; 1 primaria
// «Aplicar» + ⋮ con el resto; aparece entre mini-player y nav.
// Estados: visible | busy | éxito con deshacer | error con deshacer.
// Objetivo K6: 5/5 acciones con deshacer atómico.
import 'package:flutter/material.dart';

import '../design/design.dart';

class BatchActionBar extends StatelessWidget {
  const BatchActionBar({
    super.key,
    required this.selectedCount,
    required this.actions,
    this.busy = false,
    this.error,
    this.successMessage,
    this.onApply,
    this.onAction,
    this.onUndo,
  });

  final int selectedCount;
  final List<BatchAction> actions;
  final bool busy;
  final String? error;
  final String? successMessage;
  final VoidCallback? onApply;
  final ValueChanged<String>? onAction;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    if (selectedCount <= 0) return const SizedBox.shrink();
    final t = context.juicy;
    final status = error ?? successMessage;
    return Semantics(
      liveRegion: true,
      container: true,
      label: '$selectedCount pistas seleccionadas'
          '${status == null ? '' : '. $status'}',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.metrics.s2,
          vertical: t.metrics.s1,
        ),
        decoration: BoxDecoration(
          color: t.colors.surfaceContainer,
          borderRadius: t.metrics.cardRadius,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '$selectedCount pistas seleccionadas',
                    style: t.type.title.copyWith(color: t.colors.onSurface),
                  ),
                ),
                if (busy)
                  SizedBox(
                    width: t.metrics.icon,
                    height: t.metrics.icon,
                    child: CircularProgressIndicator(
                      strokeWidth: t.metrics.progressH,
                      color: t.colors.accentProgress,
                    ),
                  ),
                if (onUndo != null)
                  TextButton(
                    key: const ValueKey('batch-undo'),
                    onPressed: busy ? null : onUndo,
                    child: const Text('Deshacer'),
                  ),
                PopupMenuButton<String>(
                  key: const ValueKey('batch-more'),
                  tooltip: 'Más acciones',
                  onSelected: busy ? null : (id) => onAction?.call(id),
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                    for (final action in actions)
                      PopupMenuItem<String>(
                        value: action.id,
                        child: Text(action.label),
                      ),
                  ],
                ),
                FilledButton(
                  key: const ValueKey('batch-apply'),
                  onPressed: busy ? null : onApply,
                  child: const Text('Aplicar'),
                ),
              ],
            ),
            if (status != null)
              Text(
                status,
                style: t.type.label.copyWith(
                  color: error == null
                      ? t.colors.onSurfaceVariant
                      : t.colors.accentAlert,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
