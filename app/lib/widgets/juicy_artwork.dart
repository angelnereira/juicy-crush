import 'package:flutter/material.dart';

/// Carátula real cuando hay URL; si no, el logo de la app como fallback.
class JuicyArtwork extends StatelessWidget {
  const JuicyArtwork({
    super.key,
    this.url,
    this.size = 48,
    this.borderRadius,
    this.fit = BoxFit.cover,
  });

  final String? url;
  final double size;
  final BorderRadius? borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(8);
    final fallback = Image.asset(
      'assets/images/logo.png',
      width: size,
      height: size,
      fit: fit,
    );
    final source = url?.trim() ?? '';
    Widget image = fallback;
    if (source.startsWith('http://') || source.startsWith('https://')) {
      image = Image.network(
        source,
        width: size,
        height: size,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            width: size,
            height: size,
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: Center(
              child: SizedBox(
                width: size / 3,
                height: size / 3,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        },
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (source.isNotEmpty) {
      image = Image.asset(
        source,
        width: size,
        height: size,
        fit: fit,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return ClipRRect(borderRadius: radius, child: image);
  }
}
