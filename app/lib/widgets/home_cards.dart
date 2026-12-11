import 'dart:async';

import 'package:flutter/material.dart';

import '../data/library_index.dart' show LocalLibraryIndex;
import '../local_audio.dart' show spoolProgress;
import '../local_library.dart';
import '../theme.dart';
import 'juicy_artwork.dart';
import 'juicy_chip_rail.dart';
import 'local_status_dot.dart';
import 'selected_track.dart';

String homeTitle(Map<String, dynamic> item, {String fallback = 'Sin título'}) {
  final title = item['title']?.toString().trim() ?? '';
  return title.isEmpty ? fallback : title;
}

String homeArtist(Map<String, dynamic> item, {String fallback = ''}) {
  for (final key in <String>[
    'artist',
    'channel',
    'channel_title',
    'author',
    'uploader',
    'playlist_title',
  ]) {
    final value = item[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) return value;
  }
  return fallback;
}

/// Busca la mejor carátula disponible, incluida la primera pista de un mix.
String? homeArtworkUrl(Map<String, dynamic> item) {
  for (final key in <String>[
    'thumbnail',
    'thumbnail_url',
    'artwork_url',
    'artwork',
    'image',
    'cover',
  ]) {
    final value = item[key]?.toString().trim() ?? '';
    if (value.isNotEmpty && value != 'null') return value;
  }

  final thumbnails = item['thumbnails'];
  if (thumbnails is List) {
    for (final thumbnail in thumbnails.reversed) {
      if (thumbnail is Map) {
        final url = thumbnail['url']?.toString().trim() ?? '';
        if (url.isNotEmpty) return url;
      }
    }
  }

  final tracks = item['tracks'];
  if (tracks is List) {
    for (final track in tracks.whereType<Map>().take(3)) {
      final url = homeArtworkUrl(Map<String, dynamic>.from(track));
      if (url != null) return url;
    }
  }
  return null;
}

/// Conteo compacto de `view_count` en la unidad pedida por cada sección
/// (`41M plays` para la lista de pistas, `1.4K views` para las tarjetas).
/// Un conteo ausente o cero no inventa cifras: devuelve `null`.
String? _compactCount(Map<String, dynamic> item, String unit) {
  // El motor anida el conteo en `metrics.view_count`; el fallback local lo
  // trae plano. Se lee primero el plano y luego el anidado.
  final metrics = item['metrics'] as Map?;
  final raw = item['view_count'] ?? metrics?['view_count'];
  final count = raw is num
      ? raw
      : num.tryParse(raw?.toString().replaceAll(',', '').trim() ?? '');
  if (count == null || count <= 0) return null;

  String compact(double value) {
    final text = value.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  if (count >= 1000000000) {
    return '${compact(count / 1000000000)}B $unit';
  }
  if (count >= 1000000) return '${compact(count / 1000000)}M $unit';
  if (count >= 1000) return '${compact(count / 1000)}K $unit';
  return '${count.round()} $unit';
}

String? homePlaysLabel(Map<String, dynamic> item) =>
    _compactCount(item, 'plays');

String? homeCompactViewsLabel(Map<String, dynamic> item) =>
    _compactCount(item, 'views');

String? homeViewsLabel(Map<String, dynamic> item) {
  final metrics = item['metrics'] as Map?;
  final raw = item['view_count'] ?? metrics?['view_count'];
  final count = raw is num
      ? raw
      : num.tryParse(raw?.toString().replaceAll(',', '').trim() ?? '');
  if (count == null || count < 0) return null;

  String compact(double value) {
    final text = value.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  if (count >= 1000000000) {
    return '${compact(count / 1000000000)} B reproducciones';
  }
  if (count >= 1000000) {
    return '${compact(count / 1000000)} M reproducciones';
  }
  if (count >= 1000) {
    return '${compact(count / 1000)} K reproducciones';
  }
  return '${count.round()} reproducciones';
}

/// Los mixes no traen `view_count` propio: se toma el de su primera pista.
String? homeMixViewsLabel(Map<String, dynamic> mix) {
  final direct = homeViewsLabel(mix);
  if (direct != null) return direct;
  final tracks = mix['tracks'];
  if (tracks is List) {
    for (final track in tracks.whereType<Map>()) {
      final views = homeViewsLabel(Map<String, dynamic>.from(track));
      if (views != null) return views;
    }
  }
  return null;
}

/// Insignia de la línea de metadatos de una pista: verificado ✓ o explícito E.
enum HomeBadge { verified, explicit }

HomeBadge? homeBadgeOf(Map<String, dynamic> item) {
  if (item['verified'] == true || item['verified']?.toString() == 'true') {
    return HomeBadge.verified;
  }
  if (item['explicit'] == true || item['explicit']?.toString() == 'true') {
    return HomeBadge.explicit;
  }
  return null;
}

double homeTrackRowHeight(BuildContext context) =>
    context.metrics.touchTarget + context.metrics.sm;

/// Hueco fijo y compartido por TODAS las superficies con pistas: mismo
/// diámetro (`LocalStatusDot` usa la unidad de rejilla) y misma posición
/// relativa, sin ocupar la línea de metadatos ni empujar el texto.
///
/// El estado sale de señales reales: `LocalLibrary.statusFacts` consulta
/// `LocalLibraryIndex.factsOf` y [localTrackStatus] combina esas señales.
/// Si la BD no abre, se degrada a `missing` y el punto sigue presente desde
/// el primer frame. `LocalLibraryIndex.statusChanges` lo mantiene al día sin
/// sondeo. Sin tooltip: así la pulsación larga de la fila llega intacta al
/// `TrackOptionsSheet` (la semántica del dot ya nombra el estado).
class LocalStatusDotSlot extends StatefulWidget {
  const LocalStatusDotSlot({
    super.key,
    required this.trackId,
    this.size,
    this.alignment = Alignment.center,
    this.showLabel = false,
  });

  final String trackId;
  final double? size;
  final AlignmentGeometry alignment;

  /// Punto + etiqueta textual legible («Local»/«Descargando…»/«Sin
  /// descargar»); si esta pista es la que se esta bufando, muestra el
  /// «Descargando N %» real del spool.
  final bool showLabel;

  @override
  State<LocalStatusDotSlot> createState() => _LocalStatusDotSlotState();
}

class _LocalStatusDotSlotState extends State<LocalStatusDotSlot> {
  late LocalTrackStatusFacts _facts;
  StreamSubscription<LocalTrackStatusEvent>? _subscription;

  @override
  void initState() {
    super.initState();
    _facts = LocalTrackStatusFacts(trackId: widget.trackId);
    spoolProgress.addListener(_onExternalChange);
    selectedTrack.addListener(_onExternalChange);
    unawaited(_refresh());
    unawaited(_subscribe());
  }

  void _onExternalChange() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant LocalStatusDotSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackId != widget.trackId) {
      _facts = LocalTrackStatusFacts(trackId: widget.trackId);
      unawaited(_refresh());
    }
  }

  @override
  void dispose() {
    spoolProgress.removeListener(_onExternalChange);
    selectedTrack.removeListener(_onExternalChange);
    _subscription?.cancel();
    super.dispose();
  }

  /// Degradación segura: sin índice (o con la BD cerrada) no hay copia local
  /// verificable, así que `missing` es el único estado honesto.
  static Future<LocalTrackStatusFacts> _readFacts(String trackId) async {
    if (trackId.isEmpty) return LocalTrackStatusFacts(trackId: trackId);
    try {
      return await LocalLibrary().statusFacts(trackId);
    } catch (_) {
      return LocalTrackStatusFacts(trackId: trackId);
    }
  }

  Future<void> _refresh() async {
    final id = widget.trackId;
    final facts = await _readFacts(id);
    if (!mounted || id != widget.trackId) return;
    setState(() => _facts = facts);
  }

  Future<void> _subscribe() async {
    try {
      final index = await LocalLibraryIndex.instance();
      if (!mounted) return;
      _subscription = index.statusChanges.listen((event) {
        if (event.trackId == widget.trackId) unawaited(_refresh());
      });
    } catch (_) {
      // Sin índice disponible el punto permanece en `missing`.
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final spool = spoolProgress.value;
    final spoolingThis = spool != null &&
        widget.trackId.isNotEmpty &&
        (selectedTrack.value?['id']?.toString() ?? '') == widget.trackId;
    final status =
        spoolingThis ? LocalTrackStatus.importing : localTrackStatus(_facts);
    final dot = LocalStatusDot(
      status: status,
      trackId: widget.trackId,
      size: widget.size,
      tooltip: false,
    );
    if (!widget.showLabel) {
      return SizedBox(
        width: m.sm,
        height: m.sm,
        child: Align(alignment: widget.alignment, child: dot),
      );
    }
    final label = spoolingThis
        ? 'Descargando ${(spool * 100).round()} %'
        : switch (status) {
            LocalTrackStatus.available => 'Local',
            LocalTrackStatus.importing => 'Descargando…',
            LocalTrackStatus.missing => 'Sin descargar',
          };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        dot,
        SizedBox(width: m.xxs),
        Text(
          label,
          style: context.type.labelSmall?.copyWith(
            color: status == LocalTrackStatus.available
                ? context.colors.primary
                : status == LocalTrackStatus.importing
                    ? context.colors.tertiary
                    : context.colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class HomeSectionHeader extends StatelessWidget {
  const HomeSectionHeader({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: context.type.headlineSmall?.copyWith(
                color: context.colors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        ?action,
      ],
    );
  }
}

/// Pill pequeño contorneado, sin relleno, para «Play all».
class HomePlayAllButton extends StatelessWidget {
  const HomePlayAllButton({super.key, required this.onPressed, this.busy = false});

  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    final height = m.touchTarget - m.grid;
    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: Size(0, height),
          padding: EdgeInsets.symmetric(horizontal: m.sm),
          shape: const StadiumBorder(),
          side: BorderSide(color: scheme.outline),
          foregroundColor: scheme.onSurface,
        ),
        child: busy
            ? SizedBox.square(
                dimension: m.sm,
                child: CircularProgressIndicator(strokeWidth: m.grid / 4),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.play_arrow_rounded, size: m.sm),
                  SizedBox(width: m.grid / 2),
                  Text(
                    'Play all',
                    style: context.type.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class HomeTrackBadge extends StatelessWidget {
  const HomeTrackBadge({super.key, required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    return switch (homeBadgeOf(item)) {
      HomeBadge.verified => Semantics(
          label: 'Verificado',
          child: Icon(
            Icons.check_circle_rounded,
            size: m.sm,
            color: scheme.onSurfaceVariant,
          ),
        ),
      HomeBadge.explicit => Semantics(
          label: 'Explícito',
          child: Container(
            width: m.sm,
            height: m.sm,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(m.grid / 2),
            ),
            alignment: Alignment.center,
            child: Text(
              'E',
              style: context.type.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      null => const SizedBox.shrink(),
    };
  }
}

/// Lista vertical de pistas de «Song mixes»: miniatura pequeña, título,
/// badge + artista + reproducciones y menú de tres puntos. La primera fila
/// queda resaltada, como en la captura de referencia.
class HomeTrackList extends StatelessWidget {
  const HomeTrackList({
    super.key,
    required this.tracks,
    required this.onTap,
    required this.onOptions,
  });

  final List<Map<String, dynamic>> tracks;
  final ValueChanged<Map<String, dynamic>> onTap;
  final ValueChanged<Map<String, dynamic>> onOptions;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    final type = context.type;
    final rowHeight = homeTrackRowHeight(context);
    final artworkSize = m.touchTarget + m.grid;

    return Column(
      children: <Widget>[
        for (final (index, track) in tracks.indexed)
          SizedBox(
            height: rowHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: index == 0
                    ? scheme.surfaceContainerHigh
                    : scheme.surface.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(m.cardRadius),
              ),
              child: InkWell(
                onTap: () => onTap(track),
                onLongPress: () => onOptions(track),
                borderRadius: BorderRadius.circular(m.cardRadius),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: m.grid / 2,
                    vertical: m.grid / 2,
                  ),
                  child: Row(
                    children: <Widget>[
                      JuicyArtwork(
                        url: homeArtworkUrl(track),
                        size: artworkSize,
                        borderRadius:
                            BorderRadius.circular(m.cardRadius / 2),
                        seed: homeTitle(track),
                      ),
                      SizedBox(width: m.grid),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              homeTitle(track),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.titleSmall?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: m.grid / 2),
                            Row(
                              children: <Widget>[
                                HomeTrackBadge(item: track),
                                if (homeBadgeOf(track) != null)
                                  SizedBox(width: m.grid / 2),
                                Expanded(
                                  child: Text(
                                    <String>[
                                      homeArtist(
                                        track,
                                        fallback: 'Artista desconocido',
                                      ),
                                      ?homePlaysLabel(track),
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: type.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      LocalStatusDotSlot(
                        trackId: track['id']?.toString() ?? '',
                      ),
                      SizedBox(
                        width: m.touchTarget - m.grid,
                        child: IconButton(
                          tooltip: 'Más opciones',
                          padding: EdgeInsets.zero,
                          constraints: BoxConstraints.tightFor(
                            width: m.touchTarget - m.grid,
                            height: m.touchTarget - m.grid,
                          ),
                          color: scheme.onSurfaceVariant,
                          icon: Icon(Icons.more_vert_rounded, size: m.lg),
                          onPressed: () => onOptions(track),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// La lista vertical es la primera página de un carrusel horizontal: a la
/// derecha se asoma la tarjeta del siguiente mix (paginación de mixes).
class HomeSongMixesCarousel extends StatelessWidget {
  const HomeSongMixesCarousel({
    super.key,
    required this.tracks,
    required this.width,
    required this.onTap,
    required this.onOptions,
    this.next,
    this.onNextTap,
  });

  final List<Map<String, dynamic>> tracks;
  final double width;
  final ValueChanged<Map<String, dynamic>> onTap;
  final ValueChanged<Map<String, dynamic>> onOptions;
  final Map<String, dynamic>? next;
  final ValueChanged<Map<String, dynamic>>? onNextTap;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final peek = m.grid * 2;
    final listWidth = (width - m.margin * 2 - peek).clamp(
      m.touchTarget * 2,
      width,
    );
    final height = homeTrackRowHeight(context) * tracks.length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: m.margin),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: listWidth,
              child: HomeTrackList(
                tracks: tracks,
                onTap: onTap,
                onOptions: onOptions,
              ),
            ),
            if (next != null && onNextTap != null) ...<Widget>[
              SizedBox(width: m.sm),
              SizedBox(
                width: m.touchTarget * 3,
                child: _MixPeekCard(
                  mix: next!,
                  onTap: () {
                    onNextTap!(next!);
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MixPeekCard extends StatelessWidget {
  const _MixPeekCard({required this.mix, required this.onTap});

  final Map<String, dynamic> mix;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    final title = homeTitle(mix, fallback: 'Mix');
    final radius = BorderRadius.circular(m.cardRadius);
    return Semantics(
      button: true,
      label: 'Abrir mix $title',
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              JuicyArtwork(
                url: homeArtworkUrl(mix),
                size: m.touchTarget * 3,
                borderRadius: BorderRadius.zero,
                seed: title,
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(m.grid),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.titleSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: m.grid / 2),
                      Text(
                        homeArtist(mix, fallback: 'Sin artista'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Carrusel horizontal de tarjetas grandes (carátula, título y metadatos).
class HomeMixCarousel extends StatelessWidget {
  const HomeMixCarousel({
    super.key,
    required this.items,
    required this.cardWidth,
    required this.onTap,
  });

  final List<Map<String, dynamic>> items;
  final double cardWidth;
  final ValueChanged<Map<String, dynamic>> onTap;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: m.margin),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final item in items)
            Padding(
              padding: EdgeInsets.only(right: m.sm),
              child: HomeMixCard(
                item: item,
                width: cardWidth,
                onTap: () => onTap(item),
              ),
            ),
        ],
      ),
    );
  }
}

class HomeMixCard extends StatelessWidget {
  const HomeMixCard({
    super.key,
    required this.item,
    required this.width,
    required this.onTap,
  });

  final Map<String, dynamic> item;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    final title = homeTitle(item, fallback: 'Mix sin título');
    final artist = homeArtist(item, fallback: 'Sin artista');
    final views = homeCompactViewsLabel(item) ??
        (item['tracks'] is List ? homeMixViewsLabel(item) : null);
    final subtitle = <String>[artist, ?views].join(' · ');
    final radius = BorderRadius.circular(m.cardRadius);
    final trackId = item['id']?.toString() ?? '';

    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        label: 'Abrir $title. $subtitle',
        child: Material(
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    children: <Widget>[
                      JuicyArtwork(
                        url: homeArtworkUrl(item),
                        size: width,
                        borderRadius: BorderRadius.zero,
                        seed: title,
                      ),
                      Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: EdgeInsets.all(m.grid),
                          child: LocalStatusDotSlot(trackId: trackId),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(m.grid * 1.5, m.grid, m.grid * 1.5, m.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      SizedBox(height: m.grid / 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Carrusel heredado de «Speed dial»: se conserva como componente público
/// por si otra pantalla vuelve a necesitarlo; el Inicio ya no lo usa. Como todo
/// grupo de tarjetas, es UNA sola fila deslizable con barra invisible: nunca
/// un `Wrap` de varias filas.
class HomeSpeedDialGrid extends StatelessWidget {
  const HomeSpeedDialGrid({
    super.key,
    required this.items,
    required this.onTap,
  });

  final List<Map<String, dynamic>> items;
  final ValueChanged<Map<String, dynamic>> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = context.metrics.sm;
        final width = (constraints.maxWidth - spacing) / 2;
        return JuicyChipRail(
          spacing: spacing,
          height: width,
          semanticsLabel: 'Speed dial',
          children: <Widget>[
            for (final item in items)
              JuicyRailItem(
                height: width,
                child: HomeSpeedDialCard(
                  item: item,
                  width: width,
                  onTap: () => onTap(item),
                ),
              ),
          ],
        );
      },
    );
  }
}

class HomeSpeedDialCard extends StatelessWidget {
  const HomeSpeedDialCard({
    super.key,
    required this.item,
    required this.width,
    required this.onTap,
  });

  final Map<String, dynamic> item;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    final title = homeTitle(item);
    final artist = homeArtist(item);
    final radius = BorderRadius.circular(m.cardRadius);
    final trackId = item['id']?.toString() ?? '';

    return SizedBox(
      width: width,
      height: width,
      child: Semantics(
        button: true,
        label: 'Reproducir $title${artist.isEmpty ? '' : ', $artist'}',
        child: Material(
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                JuicyArtwork(
                  url: homeArtworkUrl(item),
                  size: width,
                  borderRadius: BorderRadius.zero,
                  seed: title,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        scheme.surface.withValues(alpha: 0),
                        scheme.surface.withValues(alpha: 0.78),
                      ],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: EdgeInsets.all(m.grid * 1.5),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.titleSmall?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (artist.isNotEmpty) ...<Widget>[
                          SizedBox(height: m.grid / 2),
                          Text(
                            artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.bodySmall?.copyWith(
                              color: scheme.onSurface.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: EdgeInsets.all(m.grid),
                    child: LocalStatusDotSlot(trackId: trackId),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
