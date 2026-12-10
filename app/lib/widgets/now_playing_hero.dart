import 'package:flutter/material.dart';

import '../theme.dart';
import 'juicy_artwork.dart';

/// Acción del menú de tres puntos de la cabecera del reproductor.
class NowPlayingHeroAction {
  const NowPlayingHeroAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// Fracción del ancho de pantalla de la carátula cuadrada (captura 5).
const double _artworkWidthRatio = 0.85;

/// Cabecera y carátula centrada de «Ahora suena» (capturas 5/6): chevron
/// abajo, pill central con auriculares y vídeo, cast, sparkle y menú; carátula
/// cuadrada (~85 % del ancho), sin sangrado ni esquinas superiores
/// redondeadas; `Título >` grande y artista debajo, con un hueco fijo para el
/// punto de estado del archivo de audio junto al título. El fondo granate
/// derivado de la portada lo pinta la pantalla con
/// `ColorScheme.fromImageProvider` y `HSVColor`, para que cubra toda la vista
/// y no sólo esta cabecera.
class NowPlayingHero extends StatelessWidget {
  const NowPlayingHero({
    super.key,
    required this.url,
    required this.title,
    required this.artist,
    required this.onCollapse,
    required this.onOutput,
    required this.onCast,
    required this.onSparkle,
    required this.onDetails,
    required this.onOptions,
    required this.menuActions,
    this.status,
    this.statusDot,
    this.onSwipeDown,
  });

  final String? url;
  final String title;
  final String artist;
  final VoidCallback onCollapse;
  final VoidCallback onOutput;
  final VoidCallback onCast;
  final VoidCallback onSparkle;
  final VoidCallback onDetails;
  final VoidCallback onOptions;
  final List<NowPlayingHeroAction> menuActions;

  /// Estado de persistencia local de la pista, publicado por la pantalla.
  final Widget? status;

  /// Deslizar hacia abajo sobre la carátula cierra «Ahora suena».
  final VoidCallback? onSwipeDown;

  /// Punto de estado del archivo de audio, inyectado por la pantalla: este
  /// widget sólo le reserva un hueco fijo y alineado junto al título.
  final Widget? statusDot;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final artworkSize = MediaQuery.sizeOf(context).width * _artworkWidthRatio;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _header(context, m),
        SizedBox(height: m.sm),
        Center(
          child: Semantics(
            image: true,
            label: 'Carátula de $title, $artist',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) > 300) onSwipeDown?.call();
              },
              child: AnimatedSwitcher(
                duration: context.motionDuration(context.motion.medium),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.98, end: 1).animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey<String>('hero-art-${url ?? ''}-$title'),
                  child: JuicyArtwork(
                    url: url,
                    size: artworkSize,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: m.sm),
        _titleBlock(context, m, colors, statusDot),
        if (status != null) ...<Widget>[SizedBox(height: m.xxs), status!],
      ],
    );
  }

  /// La pill queda centrada de verdad: los dos lados comparten el espacio
  /// sobrante a partes iguales.
  Widget _header(BuildContext context, JuicyMetrics m) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: _headerIcon(
              context,
              icon: Icons.expand_more_rounded,
              label: 'Cerrar ahora suena',
              onPressed: onCollapse,
            ),
          ),
        ),
        _outputPill(context, m),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              _headerIcon(
                context,
                icon: Icons.cast,
                label: 'Dispositivos de salida',
                onPressed: onCast,
              ),
              _headerIcon(
                context,
                icon: Icons.auto_awesome,
                label: 'Sugerencias y métricas (sólo metadatos)',
                onPressed: onSparkle,
              ),
              _menu(context, m),
            ],
          ),
        ),
      ],
    );
  }

  /// Pill translúcida: auriculares (audio local) + icono de vídeo (sólo
  /// formato/metadatos). Al tocarla se explica la salida y la procedencia;
  /// nunca inicia una descarga ni finge un dispositivo remoto.
  Widget _outputPill(BuildContext context, JuicyMetrics m) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: 'Audio y vídeo · salida y procedencia',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOutput,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.onSurface.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(m.buttonRadius),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: m.xs,
              vertical: m.xxs / 2,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.headphones, size: m.lg, color: colors.onSurface),
                SizedBox(width: m.xs),
                Icon(
                  Icons.smart_display_outlined,
                  size: m.lg,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Título con chevron: abre los detalles (BPM/key); mantener pulsado
  /// abre las opciones de la pista.
  Widget _titleBlock(
    BuildContext context,
    JuicyMetrics m,
    ColorScheme colors,
    Widget? statusDot,
  ) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onDetails,
      onLongPress: onOptions,
      child: Semantics(
        button: true,
        label: 'Ver detalles de $title',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                // Hueco fijo y centrado: el punto nunca desplaza el título
                // ni el chevron, esté o no disponible el indicador.
                if (statusDot != null) ...<Widget>[
                  SizedBox(width: m.grid / 2),
                  SizedBox.square(
                    dimension: m.sm,
                    child: Center(child: statusDot),
                  ),
                  SizedBox(width: m.grid / 2),
                ],
                Icon(Icons.chevron_right, color: colors.onSurface, size: m.lg),
              ],
            ),
            SizedBox(height: m.xxs),
            Text(
              artist,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.type.titleMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menu(BuildContext context, JuicyMetrics m) {
    return Semantics(
      button: true,
      label: 'Más acciones de la pista',
      child: PopupMenuButton<NowPlayingHeroAction>(
        tooltip: 'Más acciones',
        icon: Icon(Icons.more_vert, color: context.colors.onSurface),
        iconSize: m.lg,
        padding: EdgeInsets.zero,
        onSelected: (action) => action.onTap(),
        itemBuilder: (menuContext) => <PopupMenuEntry<NowPlayingHeroAction>>[
          for (final action in menuActions)
            PopupMenuItem<NowPlayingHeroAction>(
              value: action,
              child: Row(
                children: <Widget>[
                  Icon(action.icon, size: menuContext.metrics.lg),
                  SizedBox(width: menuContext.metrics.xs),
                  Text(action.label),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _headerIcon(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    final m = context.metrics;
    return Semantics(
      button: true,
      label: label,
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon, color: context.colors.onSurface),
        iconSize: m.lg,
        style: IconButton.styleFrom(
          minimumSize: Size(m.touchTarget, m.touchTarget),
        ),
      ),
    );
  }
}
