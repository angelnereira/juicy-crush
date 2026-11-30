import 'package:flutter/material.dart';

import '../theme.dart';

/// Fondo ambiental discreto que va detrás de todo el contenido.
///
/// La superficie base se pinta opaca (para no perder contraste) y encima se
/// añaden dos halos tonales y una rejilla de puntos muy tenue. Todos los
/// colores se derivan del [ColorScheme] del tema; no hay colores literales.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final spacing = context.metrics.xl * 1.5;

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _AmbientPainter(
                    scheme: context.colors,
                    spacing: spacing,
                  ),
                ),
              ),
            ),
          ),
        ),
        ?child,
      ],
    );
  }
}

class _AmbientPainter extends CustomPainter {
  const _AmbientPainter({required this.scheme, required this.spacing});

  final ColorScheme scheme;
  final double spacing;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = scheme.surface);

    // Halo violeta arriba a la derecha.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.topRight,
          radius: 1.0,
          colors: [
            scheme.primary.withValues(alpha: 0.11),
            scheme.primary.withValues(alpha: 0.035),
            scheme.surface.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(rect),
    );

    // Halo secundario abajo a la izquierda, todavía más suave.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.bottomLeft,
          radius: 0.9,
          colors: [
            scheme.secondary.withValues(alpha: 0.07),
            scheme.surface.withValues(alpha: 0),
          ],
          stops: const [0.0, 1.0],
        ).createShader(rect),
    );

    // Textura de puntos: apenas perceptible, no compite con el texto.
    final dotPaint = Paint()
      ..color = scheme.onSurface.withValues(alpha: 0.045)
      ..style = PaintingStyle.fill;
    for (var x = spacing / 2; x < size.width; x += spacing) {
      for (var y = spacing / 2; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter oldDelegate) =>
      oldDelegate.scheme != scheme || oldDelegate.spacing != spacing;
}
