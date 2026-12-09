import 'package:flutter/material.dart';

import 'juicy_artwork.dart';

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

String? homeViewsLabel(Map<String, dynamic> item) {
  final raw = item['view_count'];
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

/// Los mixes no traen `view_count` propio: se toma el de su primera pista
/// para que «Quick picks» muestre el conteo formateado por [homeViewsLabel].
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
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4),
            ),
          ),
        ),
        ?action,
      ],
    );
  }
}

class HomeMixCarousel extends StatelessWidget {
  const HomeMixCarousel({
    super.key,
    required this.mixes,
    required this.cardWidth,
    required this.onTap,
  });

  final List<Map<String, dynamic>> mixes;
  final double cardWidth;
  final ValueChanged<Map<String, dynamic>> onTap;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final mix in mixes)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: HomeMixCard(
                mix: mix,
                width: cardWidth,
                onTap: () => onTap(mix),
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
    required this.mix,
    required this.width,
    required this.onTap,
  });

  final Map<String, dynamic> mix;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = homeTitle(mix, fallback: 'Mix sin título');
    final artist = homeArtist(mix, fallback: 'Mix para ti');
    final views = homeMixViewsLabel(mix);
    final subtitle = <String>[artist, ?views].join(' · ');
    final radius = BorderRadius.circular(18);

    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        label: 'Abrir mix $title. $subtitle',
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
                  child: JuicyArtwork(
                    url: homeArtworkUrl(mix),
                    size: width,
                    borderRadius: BorderRadius.zero,
                    seed: title,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.3,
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
        const spacing = 14.0;
        final width = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: 18,
          children: <Widget>[
            for (final item in items)
              HomeSpeedDialCard(
                item: item,
                width: width,
                onTap: () => onTap(item),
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
    final scheme = Theme.of(context).colorScheme;
    final title = homeTitle(item);
    final artist = homeArtist(item);
    final radius = BorderRadius.circular(16);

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
                      stops: const <double>[0.5, 1.0],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 11, 12, 13),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w600,
                                height: 1.25,
                              ),
                        ),
                        if (artist.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: scheme.onSurface
                                      .withValues(alpha: 0.85),
                                ),
                          ),
                        ],
                      ],
                    ),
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
