// Selector de calidad (B-9): una sola fila horizontal, barra invisible,
// habilitado SOLO con procedencia autorizada y catálogo local.
library;

import 'package:flutter/material.dart';

import '../theme.dart';

import '../data/quality_option.dart';
import 'juicy_chip_rail.dart';

class QualitySelector extends StatelessWidget {
  const QualitySelector({
    super.key,
    required this.candidates,
    required this.authorizationRef,
    this.selected,
    this.onSelected,
    this.catalog = QualityCatalog.unknown,
    this.deniedIds = const <String>{},
  });

  final Iterable<QualityOption> candidates;
  final String? authorizationRef;
  final String? selected;
  final ValueChanged<QualityOption>? onSelected;
  final QualityCatalog catalog;
  final Set<String> deniedIds;

  @override
  Widget build(BuildContext context) {
    final policy = QualityPolicy(catalog: catalog, deniedIds: deniedIds);
    final options = policy.list(candidates, authorizationRef: authorizationRef);
    if (options.isEmpty) {
      return Semantics(
        container: true,
        label: 'Sin fuente autorizada',
        child: Text(
          'Sin fuente autorizada',
          style: context.type.bodySmall?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
      );
    }
    return JuicyChipRail(
      semanticsLabel: 'Calidades disponibles de la fuente autorizada',
      children: <Widget>[
        for (final option in options)
          JuicyRailItem(
            child: ChoiceChip(
              label: Text(option.label ?? 'Sin etiqueta'),
              selected: option.id == selected,
              onSelected: onSelected == null
                  ? null
                  : (_) => onSelected!(option),
            ),
          ),
      ],
    );
  }
}
