// Cola de trabajos: «n de m» determinado + cancelación efectiva, sin falso
// error tras guardar y sin sustituir nunca la pantalla.
// Estados: idle | ejecutando | hecho | fallido | conflicto (gana lo manual).
import 'package:flutter/material.dart';

import '../design/design.dart';

class JobQueueBanner extends StatelessWidget {
  const JobQueueBanner({
    super.key,
    required this.jobs,
    this.onCancel,
    this.onRetry,
    this.expanded = false,
    this.onToggleExpanded,
  });

  final List<JobView> jobs;
  final ValueChanged<String>? onCancel;
  final ValueChanged<String>? onRetry;
  final bool expanded;
  final VoidCallback? onToggleExpanded;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) return const SizedBox.shrink();
    final t = context.juicy;
    final active = jobs.firstWhere(
      (job) => !job.isTerminal,
      orElse: () => jobs.last,
    );
    final failed = jobs.where((job) => job.status == JobStatus.failed).toList();
    final conflict = jobs.where((job) => job.conflict).toList();
    final color = active.status == JobStatus.failed || conflict.isNotEmpty
        ? t.colors.accentAlert
        : t.colors.primary;

    return Semantics(
      liveRegion: true,
      container: true,
      label: 'Cola de trabajos: ${active.status.label}. '
          '${active.progressLabel}${failed.isEmpty ? '' : ', con errores'}',
      child: Container(
        padding: EdgeInsets.all(t.metrics.s1),
        decoration: BoxDecoration(
          color: t.colors.surfaceContainerLow,
          borderRadius: t.metrics.cardRadius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    active.status == JobStatus.done
                        ? 'Importación terminada'
                        : '${active.status.label} · ${active.progressLabel}',
                    style: t.type.title.copyWith(color: color),
                  ),
                ),
                if (!active.isTerminal && active.canCancel)
                  TextButton(
                    key: ValueKey('job-cancel-${active.id}'),
                    onPressed: () => onCancel?.call(active.id),
                    child: const Text('Cancelar'),
                  ),
              ],
            ),
            if (!active.isTerminal)
              LinearProgressIndicator(
                value: active.progress,
                color: t.colors.accentProgress,
                backgroundColor: t.colors.surfaceContainerHigh,
              ),
            for (final job in failed)
              Text(
                '${job.reason ?? 'No se pudo completar'}. '
                'Revisa la conexión y vuelve a intentarlo.',
                style: t.type.label.copyWith(color: t.colors.accentAlert),
              ),
            for (final job in conflict)
              Text(
                'Conflicto: se conserva el valor manual de ${job.title ?? 'la pista'}.',
                style: t.type.label.copyWith(color: t.colors.accentAlert),
              ),
            if (failed.isNotEmpty)
              TextButton(
                key: const ValueKey('job-retry'),
                onPressed: () => onRetry?.call(failed.first.id),
                child: const Text('Reintentar'),
              ),
            if (onToggleExpanded != null)
              TextButton(
                key: const ValueKey('job-toggle'),
                onPressed: onToggleExpanded,
                child: Text(expanded ? 'Ocultar detalles' : 'Ver detalles'),
              ),
            if (expanded)
              for (final job in jobs)
                Text(
                  '${job.title ?? job.id}: ${job.status.label} · '
                  '${job.progressLabel}',
                  style: t.type.label.copyWith(
                    color: t.colors.onSurfaceVariant,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
