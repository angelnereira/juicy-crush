import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';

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

/// Arte a sangre completa de «Ahora suena»: la carátula ocupa todo el ancho y
/// la parte superior de la pantalla, con un degradado oscuro derivado de la
/// portada (`ColorScheme.fromImageProvider` + `HSVColor`). Si no hay carátula
/// legible, el degradado se construye sólo con tokens del tema/HSVColor, sin
/// colores literales. La cabecera queda superpuesta y el título abre detalles.
class NowPlayingHero extends StatefulWidget {
  const NowPlayingHero({
    super.key,
    required this.url,
    required this.title,
    required this.artist,
    required this.onCollapse,
    required this.onOutput,
    required this.onCast,
    required this.onDetails,
    required this.menuActions,
  });

  final String? url;
  final String title;
  final String artist;
  final VoidCallback onCollapse;
  final VoidCallback onOutput;
  final VoidCallback onCast;
  final VoidCallback onDetails;
  final List<NowPlayingHeroAction> menuActions;

  @override
  State<NowPlayingHero> createState() => _NowPlayingHeroState();
}

class _NowPlayingHeroState extends State<NowPlayingHero> {
  ColorScheme? _coverScheme;

  @override
  void initState() {
    super.initState();
    _loadCoverScheme();
  }

  @override
  void didUpdateWidget(covariant NowPlayingHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _coverScheme = null;
      _loadCoverScheme();
    }
  }

  /// Sólo se extrae paleta cuando hay carátula real. Sin URL, el degradado se
  /// construye con tokens/HSVColor (ningún color literal).
  ImageProvider? _paletteProvider() {
    final url = widget.url?.trim() ?? '';
    if (url.isEmpty) return null;
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return NetworkImage(url);
    }
    return AssetImage(url);
  }

  Future<void> _loadCoverScheme() async {
    final provider = _paletteProvider();
    if (provider == null) return;
    try {
      final scheme = await ColorScheme.fromImageProvider(
        provider: provider,
        brightness: Theme.of(context).colorScheme.brightness,
      ).timeout(const Duration(seconds: 4));
      if (!mounted) return;
      setState(() => _coverScheme = scheme);
    } catch (_) {
      // Portada remota sin red o imagen ilegible: se conserva el degradado
      // derivado de los tokens del tema. Nunca se finge una paleta.
    }
  }

  Widget _coverImage() {
    final url = widget.url?.trim() ?? '';
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    if (url.isNotEmpty) {
      return Image.asset(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() => Image.asset(
        'assets/images/logo.png',
        fit: BoxFit.cover,
      );

  /// Tono oscuro derivado de la portada (o de los tokens del tema). Se
  /// conserva el matiz y sólo se baja el brillo con `HSVColor`.
  Color _darkTone(ColorScheme colors) => HSVColor.fromColor(
        (_coverScheme ?? colors).primaryContainer,
      ).withValue(0.22).toColor();

  LinearGradient _gradient(ColorScheme colors) {
    final dark = _darkTone(colors);
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: const <double>[0, 0.5, 1],
      colors: <Color>[
        dark.withValues(alpha: 0.28),
        dark.withValues(alpha: 0.78),
        colors.surface,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final topInset = MediaQuery.paddingOf(context).top;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Relleno del mismo tono: las esquinas transparentes de una carátula
        // placeholder no dejan ver el fondo de la página («a sangre completa»).
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(color: _darkTone(colors)),
          ),
        ),
        Positioned.fill(
          child: Semantics(
            image: true,
            label: 'Carátula de ${widget.title}, ${widget.artist}',
            child: _coverImage(),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: _gradient(colors)),
            ),
          ),
        ),
        Positioned(
          top: topInset,
          left: m.xs,
          // Se reserva el ancho del botón de cierre que `main.dart` superpone
          // sobre esta capa cuando «Ahora suena» está abierto.
          right: m.touchTarget,
          child: Row(
            children: <Widget>[
              _headerIcon(
                icon: Icons.expand_more_rounded,
                label: 'Cerrar ahora suena',
                onPressed: widget.onCollapse,
              ),
              const Spacer(),
              _headerIcon(
                icon: Icons.headphones,
                label: 'Salida de audio y procedencia',
                onPressed: widget.onOutput,
              ),
              _headerIcon(
                icon: Icons.cast,
                label: 'Dispositivos de salida',
                onPressed: widget.onCast,
              ),
              _menu(m),
            ],
          ),
        ),
        Positioned(
          bottom: m.sm,
          left: m.margin,
          right: m.margin,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onDetails,
                child: Semantics(
                  button: true,
                  label: 'Ver detalles de ${widget.title}',
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.expand_more,
                        color: colors.onSurface,
                        size: m.lg,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: m.xxs),
              Text(
                widget.artist,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.type.titleMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _menu(JuicyMetrics m) {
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
          for (final action in widget.menuActions)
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

  Widget _headerIcon({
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
