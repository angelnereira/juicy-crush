// Navegación de 4 destinos fijos. «Ahora suena» NO es destino: vive en la
// hoja del mini-player. La sesión de audio permanece montada (Offstage en el
// destino que la contiene); este widget no desmonta nada.
import 'package:flutter/material.dart';

import '../design/design.dart';

class JuicyNav extends StatelessWidget {
  const JuicyNav({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  static const List<String> labels = <String>[
    'Biblioteca',
    'Sets',
    'Añadir',
    'Ajustes',
  ];

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.juicy;
    return Semantics(
      container: true,
      label: 'Navegación principal: ${labels.join(', ')}',
      child: NavigationBar(
        selectedIndex: selectedIndex.clamp(0, labels.length - 1),
        onDestinationSelected: onDestinationSelected,
        destinations: <Widget>[
          NavigationDestination(
            icon: Icon(Icons.library_music_outlined, size: t.metrics.icon),
            selectedIcon: Icon(Icons.library_music, size: t.metrics.icon),
            label: labels[0],
          ),
          NavigationDestination(
            icon: Icon(Icons.queue_music_outlined, size: t.metrics.icon),
            selectedIcon: Icon(Icons.queue_music, size: t.metrics.icon),
            label: labels[1],
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline, size: t.metrics.icon),
            selectedIcon: Icon(Icons.add_circle, size: t.metrics.icon),
            label: labels[2],
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined, size: t.metrics.icon),
            selectedIcon: Icon(Icons.settings, size: t.metrics.icon),
            label: labels[3],
          ),
        ],
      ),
    );
  }
}
