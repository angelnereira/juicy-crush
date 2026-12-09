import 'package:flutter/material.dart';

import '../design/design.dart';

/// Navegación principal de tres destinos, como la referencia de YouTube Music.
/// «Ahora suena» se abre desde el mini-player y no ocupa una pestaña; Ajustes
/// se abre por ruta desde el avatar de la cabecera.
class JuicyNav extends StatelessWidget {
  const JuicyNav({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  static const List<String> labels = <String>[
    'Home',
    'Search',
    'Library',
  ];

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final scheme = ColorScheme.fromSeed(
      seedColor: Theme.of(context).colorScheme.primary,
      brightness: Brightness.dark,
    );
    final darkTheme = base.copyWith(colorScheme: scheme);

    return Theme(
      data: darkTheme,
      child: Semantics(
        container: true,
        label: 'Navegación principal: ${labels.join(', ')}',
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>(
              (states) => IconThemeData(
                size: 26,
                color: states.contains(WidgetState.selected)
                    ? scheme.onPrimary
                    : scheme.onSurfaceVariant,
              ),
            ),
            labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
              (states) => TextStyle(
                fontSize: context.juicy.type.label.fontSize ?? 12,
                fontWeight: states.contains(WidgetState.selected)
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: states.contains(WidgetState.selected)
                    ? scheme.onSurface
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
          child: NavigationBar(
            height: context.juicy.metrics.miniPlayerH,
            elevation: 0,
            backgroundColor: Theme.of(context).colorScheme.surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: scheme.primary,
            selectedIndex: selectedIndex.clamp(0, labels.length - 1),
            onDestinationSelected: onDestinationSelected,
            destinations: const <Widget>[
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.search_outlined),
                selectedIcon: Icon(Icons.search_rounded),
                label: 'Search',
              ),
              NavigationDestination(
                icon: Icon(Icons.bookmark_border_rounded),
                selectedIcon: Icon(Icons.bookmark_rounded),
                label: 'Library',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
