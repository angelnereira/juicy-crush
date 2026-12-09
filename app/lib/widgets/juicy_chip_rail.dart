// Fila única de chips/capsulillas: altura constante, scroll horizontal y
// barra de desplazamiento invisible (patrón de YouTube Music).
//
// Regla de producto: los grupos de chips NUNCA se envuelven en varias filas
// (`Wrap`). Si no caben, se deslizan lateralmente; si un botón no aporta, se
// quita en lugar de añadir ruido visual. `chip_rail_guard_test.dart` lo vigila.
library;

import 'package:flutter/material.dart';

import '../theme.dart';

class JuicyChipRail extends StatelessWidget {
  const JuicyChipRail({
    super.key,
    required this.children,
    this.spacing,
    this.padding,
    this.height,
    this.semanticsLabel,
    this.physics,
  });

  final List<Widget> children;

  /// Separación uniforme entre capsulillas. Por defecto, una unidad de rejilla.
  final double? spacing;

  /// Margen interior del scroll. Por defecto, el margen lateral del tema.
  final EdgeInsetsGeometry? padding;

  /// Altura fija de la fila. Por defecto, el objetivo táctil (48 dp).
  final double? height;

  final String? semanticsLabel;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final gap = spacing ?? m.grid;
    return Semantics(
      container: true,
      label: semanticsLabel,
      child: ScrollConfiguration(
        // ScrollBehavior base: no pinta Scrollbar. Nunca barra visible.
        behavior: const ScrollBehavior(),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: physics ?? const BouncingScrollPhysics(),
          padding: padding ?? EdgeInsets.symmetric(horizontal: m.margin),
          child: SizedBox(
            height: height ?? m.touchTarget,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                for (var i = 0; i < children.length; i++) ...<Widget>[
                  if (i > 0) SizedBox(width: gap),
                  Center(child: children[i]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Normaliza la altura de una capsulilla para que todas las de una misma
/// [JuicyChipRail] queden alineadas aunque su contenido difiera.
class JuicyRailItem extends StatelessWidget {
  const JuicyRailItem({
    super.key,
    required this.child,
    this.height,
  });

  final Widget child;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height ?? context.metrics.touchTarget,
      child: Center(child: child),
    );
  }
}
