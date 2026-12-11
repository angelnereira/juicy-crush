import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../design/tokens.g.dart';

/// Carátula real cuando hay URL; si no hay (o la carga falla), una carátula
/// generada: degradado de dos tonos derivado de un seed estable y un icono
/// musical tenue encima. No depende de que el asset del logo se decodifique.
class JuicyArtwork extends StatelessWidget {
  const JuicyArtwork({
    super.key,
    this.url,
    this.size = 48,
    this.borderRadius,
    this.fit = BoxFit.cover,
    this.seed,
  });

  final String? url;
  final double size;
  final BorderRadius? borderRadius;
  final BoxFit fit;

  /// Valor estable del que se deriva el degradado. Por defecto se usa [url],
  /// de modo que la misma carátula conserva siempre los mismos tonos.
  final String? seed;

  int get _seedValue =>
      (seed ?? url?.trim() ?? '').hashCode ^ size.round().hashCode;

  Widget _generatedCover(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final baseHue = HSVColor.fromColor(scheme.primary).hue;
    final hue = (baseHue + (_seedValue % 360).abs()) % 360;
    final companionHue = (hue + 46) % 360;
    final first = HSVColor.fromAHSV(1.0, hue, 0.66, 0.60).toColor();
    final second = HSVColor.fromAHSV(1.0, companionHue, 0.72, 0.28).toColor();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[first, second],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        size: size * 0.42,
        color: scheme.onPrimary.withValues(alpha: 0.30),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius =
        borderRadius ?? BorderRadius.circular(GeneratedTokens.radius['s']!);
    final source = url?.trim() ?? '';
    // La carátula generada se pinta siempre como capa base: así no depende de
    // que el asset/red haya terminado de decodificar. La imagen real, cuando
    // llega, la tapa; si nunca llega o falla, sigue viéndose el degradado.
    final cover = _generatedCover(context);
    Widget? image;
    if (source.startsWith('http://') || source.startsWith('https://')) {
      // Caché persistente en disco: las carátulas sobreviven reinicios y a
      // estar offline (antes Image.network las re-descargaba siempre).
      // Fades a cero: respeta reduce-motion y los goldens; el degradado
      // generado queda debajo mientras tanto / si falla.
      image = CachedNetworkImage(
        imageUrl: source,
        width: size,
        height: size,
        fit: fit,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
        memCacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        placeholder: (_, _) => const SizedBox.shrink(),
        errorWidget: (_, _, _) => const SizedBox.shrink(),
      );
    } else if (source.isNotEmpty) {
      image = Image.asset(
        source,
        width: size,
        height: size,
        fit: fit,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            cover,
            ?image,
          ],
        ),
      ),
    );
  }
}
