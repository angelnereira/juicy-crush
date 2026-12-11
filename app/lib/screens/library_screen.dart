import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../app_state.dart';
import '../data/data.dart' show writeLibraryExportFiles;
import '../download_notifications.dart';
import '../models.dart';
import '../design/tokens.g.dart';
import '../theme.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/juicy_chip_rail.dart';
import '../widgets/appearance.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/home_cards.dart' show LocalStatusDotSlot;
import '../widgets/open_settings.dart';
import '../widgets/selected_track.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_editor_sheet.dart';
import 'playlist_detail_screen.dart';

enum LibraryTab { downloads, mixes, songs, albums, artists }

enum _TrackAction { options, details, lyrics, tags, metrics }

enum _LibraryEntryKind { download, playlist, song, album, artist }

enum _PlaylistAction { import, open, edit, export }

extension _TrackActionX on _TrackAction {
  String get label => switch (this) {
    _TrackAction.options => 'Opciones',
    _TrackAction.details => 'Editar detalles',
    _TrackAction.lyrics => 'Letra',
    _TrackAction.tags => 'Etiquetas',
    _TrackAction.metrics => 'Métricas',
  };

  IconData get icon => switch (this) {
    _TrackAction.options => Icons.more_horiz,
    _TrackAction.details => Icons.tune,
    _TrackAction.lyrics => Icons.lyrics_outlined,
    _TrackAction.tags => Icons.label_outline,
    _TrackAction.metrics => Icons.query_stats,
  };
}

/// Datos derivados de una playlist para sus tarjetas.
class _PlaylistExtras {
  _PlaylistExtras({
    required this.total,
    this.downloaded = 0,
    this.bpmMin,
    this.bpmMax,
    this.duration,
  });

  final int total;
  final int downloaded;
  final num? bpmMin;
  final num? bpmMax;
  final String? duration;

  bool get fullyDownloaded => total > 0 && downloaded >= total;

  String get downloadLabel {
    if (total == 0) return 'Sin descargar';
    if (downloaded >= total) return 'Descargada';
    if (downloaded <= 0) return 'Sin descargar';
    return '$downloaded de $total';
  }

  String get rangeLabel {
    final parts = <String>[
      if (total > 0) '$total pistas',
      if (duration != null && duration!.isNotEmpty) duration!,
      if (bpmMin != null && bpmMax != null)
        bpmMin == bpmMax
            ? '${bpmMin!.round()} BPM'
            : '${bpmMin!.round()}–${bpmMax!.round()} BPM',
    ];
    return parts.join('  ·  ');
  }
}

/// Metadata pesada de una pista (cues / archivos), cargada bajo demanda.
class _TrackMeta {
  _TrackMeta({required this.hasCues, required this.downloaded});

  final bool hasCues;
  final bool downloaded;
}

/// Elemento homogéneo de la portada de biblioteca. La fuente original se
/// conserva para abrir detalles, editar pistas o exportar sin duplicar lógica.
class _LibraryEntry {
  const _LibraryEntry({
    required this.kind,
    required this.id,
    required this.title,
    required this.type,
    required this.meta,
    this.artworkUrl,
    this.playlist,
    this.track,
    this.file,
    this.tracks = const <Map<String, dynamic>>[],
    this.verified = false,
    this.explicit = false,
  });

  final _LibraryEntryKind kind;
  final String id;
  final String title;
  final String type;
  final String meta;
  final String? artworkUrl;
  final Map<String, dynamic>? playlist;
  final Map<String, dynamic>? track;
  final RemoteFile? file;
  final List<Map<String, dynamic>> tracks;
  final bool verified;
  final bool explicit;

  String get subtitle => meta.isEmpty ? type : '$type · $meta';
}

class _ProgressState {
  _ProgressState(this.label, this.done, this.total, {this.cancelable = false});

  final String label;
  final int done;
  final int total;
  final bool cancelable;
}

num? _asNum(dynamic value) =>
    value is num ? value : num.tryParse(value?.toString() ?? '');

/// Formatea una duración en segundos (o mm:ss) para mostrarla al usuario.
String _formatDuration(dynamic value) {
  final secs = _asNum(value);
  if (secs == null) return '';
  final total = secs.round();
  final minutes = total ~/ 60;
  final seconds = total % 60;
  return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}

String _formatLongDuration(dynamic value) {
  final secs = _asNum(value)?.round();
  if (secs == null) return '';
  final hours = secs ~/ 3600;
  final minutes = (secs ~/ 60) % 60;
  final seconds = secs % 60;
  final mmss =
      '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  return hours > 0 ? '$hours:$mmss' : mmss;
}

/// Convierte un valor JSON cualquiera en un mapa de strings seguros.
Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, v) => MapEntry(key.toString(), v));
  }
  return <String, dynamic>{};
}

/// Formatea contadores grandes (p. ej. 1200000 -> "1.2M").
String _formatCount(dynamic value) {
  final n = _asNum(value);
  if (n == null) return '—';
  if (n >= 1000000000) return '${(n / 1000000000).toStringAsFixed(1)}B';
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return n.round().toString();
}

/// Suscriptores de un artista: dato declarado si la fuente lo aporta; si la
/// semilla sólo trae métricas de reproducción, estimación derivada de ellas.
/// Nunca se presenta como una cifra consultada en YouTube.
String _subscriberLabel(List<Map<String, dynamic>> tracks) {
  for (final track in tracks) {
    for (final key in const <String>[
      'subscriber_count',
      'subscribers',
      'channel_subscribers',
      'subscriberCount',
    ]) {
      final declared = _asNum(track[key]);
      if (declared != null && declared > 0) {
        return '${_formatCount(declared)} subscribers';
      }
    }
  }
  final views = tracks.fold<num>(0, (sum, track) {
    final metrics = track['metrics'] as Map?;
    return sum +
        (_asNum(track['view_count']) ?? _asNum(metrics?['view_count']) ?? 0);
  });
  if (views <= 0) return '';
  final estimate = views / 1000;
  return '${_formatCount(estimate < 1000 ? 1000 : estimate)} subscribers (est.)';
}

/// Fecha legible de la última actualización de métricas.
String _formatFetchedAt(dynamic value) {
  if (value == null) return '—';
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) return value.toString();
  final local = parsed.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// Errores en lenguaje humano: nunca IPs, tokens, endpoints ni códigos.
String _friendlyError(Object error) {
  if (error is ApiException) {
    if (error.statusCode == 401 || error.statusCode == 403) {
      return 'No tienes acceso a esta biblioteca.';
    }
    if (error.statusCode == 404) return 'No encontramos ese contenido.';
    if (error.statusCode >= 500) {
      return 'El servicio no responde ahora. Inténtalo en unos minutos.';
    }
  }
  return 'No se pudo completar la acción. Inténtalo de nuevo.';
}

/// Normaliza títulos para compararlos con nombres de archivo.
String _normalizeName(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

Widget _trendLabel(BuildContext context, dynamic score) {
  final scheme = Theme.of(context).colorScheme;
  final value = _asNum(score) ?? 0;
  late final String label;
  late final IconData icon;
  late final Color color;
  if (value > 0) {
    label = 'Sube';
    icon = Icons.trending_up;
    color = scheme.tertiary;
  } else if (value < 0) {
    label = 'Baja';
    icon = Icons.trending_down;
    color = scheme.error;
  } else {
    label = 'Estable';
    icon = Icons.trending_flat;
    color = scheme.onSurfaceVariant;
  }
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 4),
      Text(
        '$label (${value > 0 ? '+' : ''}${value.toStringAsFixed(1)})',
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    ],
  );
}

/// Campo de búsqueda compartido por Biblioteca y Búsqueda: mismo patrón
/// visual (icono de búsqueda, botón de limpiar y borde del tema).
class JuicySearchField extends StatelessWidget {
  const JuicySearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
    this.focusNode,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: m.md),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: Icon(Icons.search, color: scheme.onSurfaceVariant),
          suffixIcon: controller.text.trim().isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpiar búsqueda',
                  icon: const Icon(Icons.close),
                  constraints: BoxConstraints(
                    minWidth: m.touchTarget,
                    minHeight: m.touchTarget,
                  ),
                  onPressed: onClear,
                ),
          filled: true,
          fillColor: scheme.surfaceContainerHigh,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(m.cardRadius),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(m.cardRadius),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(m.cardRadius),
            borderSide: BorderSide(color: scheme.primary, width: 2),
          ),
        ),
      ),
    );
  }
}

/// Etiqueta normalizada, con origen (manual/automática) y categoría.
class TagEntry {
  const TagEntry(
    this.name, {
    this.auto = false,
    this.category,
    this.count,
    String? raw,
  }) : raw = raw ?? name;

  /// Nombre para mostrar (sin el prefijo `auto:`).
  final String name;

  /// Nombre original, usado para consultar la etiqueta al backend.
  final String raw;
  final bool auto;
  final String? category;
  final int? count;

  String get label => count == null ? name : '$name · $count';
}

/// Convierte listas de etiquetas (strings o mapas) en entradas normalizadas.
/// El prefijo `auto:` y la lista `auto_tags` se consideran automáticas.
List<TagEntry> tagEntries(
  Iterable<dynamic>? values, [
  Iterable<dynamic>? autoValues,
]) {
  final result = <TagEntry>[];
  final seen = <String>{};

  void add(dynamic value, {required bool forcedAuto}) {
    var name = '';
    String? category;
    int? count;
    var auto = forcedAuto;
    if (value is Map) {
      final map = _asMap(value);
      name = (map['tag'] ?? map['name'] ?? map['label'] ?? '').toString();
      category = map['category']?.toString();
      count = _asNum(map['count'])?.toInt();
      if (map['auto'] == true || map['is_auto'] == true) auto = true;
    } else {
      name = value?.toString() ?? '';
    }
    if (name.startsWith('auto:')) {
      auto = true;
      name = name.substring(5).trim();
    }
    if (name.isEmpty) return;
    final raw = name;
    if (!seen.add('$auto:${name.toLowerCase()}')) return;
    result.add(
      TagEntry(name, auto: auto, category: category, count: count, raw: raw),
    );
  }

  for (final value in values ?? const <dynamic>[]) {
    add(value, forcedAuto: false);
  }
  for (final value in autoValues ?? const <dynamic>[]) {
    add(value, forcedAuto: true);
  }
  return result;
}

/// Manuales primero, automáticas después: nunca se mezclan en un mismo grupo.
({List<TagEntry> manual, List<TagEntry> auto}) splitTagEntries(
  List<TagEntry> entries,
) => (
  manual: entries.where((e) => !e.auto).toList(),
  auto: entries.where((e) => e.auto).toList(),
);

/// Agrupa por categoría cuando las etiquetas la aportan.
Map<String?, List<TagEntry>> groupByCategory(List<TagEntry> entries) {
  final groups = <String?, List<TagEntry>>{};
  for (final entry in entries) {
    final category = entry.category;
    final key = category == null || category.trim().isEmpty ? null : category;
    (groups[key] ??= <TagEntry>[]).add(entry);
  }
  return groups;
}

/// Chip de etiqueta: manual en superficie neutra, automática en
/// `tertiaryContainer` con sufijo discreto "auto" y sólo lectura.
class TagChip extends StatelessWidget {
  const TagChip({super.key, required this.tag, this.onTap, this.onDeleted});

  final TagEntry tag;
  final VoidCallback? onTap;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final background = tag.auto
        ? scheme.tertiaryContainer
        : scheme.surfaceContainerHighest;
    final labelStyle = context.type.labelSmall?.copyWith(
          color: tag.auto
              ? scheme.onTertiaryContainer
              : scheme.onSurfaceVariant,
        ) ??
        TextStyle(
          color: tag.auto
              ? scheme.onTertiaryContainer
              : scheme.onSurfaceVariant,
        );
    final border = BorderSide(
      color: tag.auto ? scheme.tertiary : scheme.outlineVariant,
    );
    final avatar = Icon(
      tag.auto ? Icons.auto_awesome : Icons.label_outline,
      size: 14,
    );
    final label = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: tag.label),
          if (tag.auto)
            TextSpan(
              text: '  auto',
              style: TextStyle(color: scheme.onTertiaryContainer),
            ),
        ],
      ),
    );

    // Las automáticas son de sólo lectura; las manuales se pueden pulsar
    // y/o borrar (InputChip) según el contexto.
    if (tag.auto) {
      if (onTap == null) {
        return Chip(
          avatar: avatar,
          label: label,
          backgroundColor: background,
          labelStyle: labelStyle,
          side: border,
          materialTapTargetSize: MaterialTapTargetSize.padded,
        );
      }
      return ActionChip(
        avatar: avatar,
        label: label,
        onPressed: onTap,
        backgroundColor: background,
        labelStyle: labelStyle,
        side: border,
        materialTapTargetSize: MaterialTapTargetSize.padded,
      );
    }
    return InputChip(
      avatar: avatar,
      label: label,
      onPressed: onTap,
      onDeleted: onDeleted,
      backgroundColor: background,
      labelStyle: labelStyle,
      side: border,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

/// Bloques separados para etiquetas manuales (por categoría) y automáticas.
class TagChipList extends StatelessWidget {
  const TagChipList({super.key, required this.entries, this.onTap});

  final List<TagEntry> entries;
  final ValueChanged<TagEntry>? onTap;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    final type = context.type;
    final groups = splitTagEntries(entries);
    final byCategory = groupByCategory(groups.manual);

    Widget heading(String text, {IconData? icon, Color? color}) => Padding(
      padding: EdgeInsets.only(bottom: m.xxs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            SizedBox(width: m.xxs),
          ],
          Text(
            text,
            style: type.labelSmall?.copyWith(
              color: color ?? scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in byCategory.entries) ...[
          if (group.key != null) heading(group.key!.toUpperCase()),
          Padding(
            padding: EdgeInsets.only(bottom: m.xs),
            child: JuicyChipRail(
              spacing: m.xs,
              // El contenedor ya aporta el margen lateral de la pantalla.
              padding: EdgeInsets.zero,
              semanticsLabel: group.key ?? 'Etiquetas',
              children: <Widget>[
                for (final tag in group.value)
                  JuicyRailItem(
                    child: TagChip(tag: tag, onTap: () => onTap?.call(tag)),
                  ),
              ],
            ),
          ),
        ],
        if (groups.auto.isNotEmpty) ...[
          heading(
            'Automáticas',
            icon: Icons.auto_awesome,
            color: scheme.primary,
          ),
          JuicyChipRail(
            spacing: m.xs,
            padding: EdgeInsets.zero,
            semanticsLabel: 'Etiquetas automáticas',
            children: <Widget>[
              for (final tag in groups.auto)
                JuicyRailItem(
                  child: TagChip(tag: tag, onTap: () => onTap?.call(tag)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

Widget _metricRow(
  BuildContext context,
  String label,
  String? value, {
  Widget? trailing,
}) {
  final style = Theme.of(context).textTheme.bodySmall;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Text('$label: ', style: style),
        if (value != null && value.isNotEmpty)
          Expanded(child: Text(value, style: style)),
        ?trailing,
      ],
    ),
  );
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  Timer? _searchDebounce;

  /// `null` es la vista mixta «Recent activity»; los chips filtran por tipo.
  LibraryTab? _tab;
  bool _isGrid = false;
  bool _searchOpen = false;
  bool _loading = false;
  String? _error;
  _ProgressState? _progress;

  List<dynamic> _playlists = [];
  List<RemoteFile> _files = [];
  List<dynamic> _tags = [];
  List<Map<String, dynamic>> _catalogTracks = [];
  final Map<String, List<Map<String, dynamic>>> _tracksByPlaylist = {};
  List<dynamic> _searchPlaylists = [];
  List<dynamic> _searchTracks = [];
  List<dynamic> _searchTags = [];

  Map<String, dynamic>? _playlistDetail;
  _LibraryEntry? _collectionDetail;
  List<dynamic>? _tagTracks;
  String? _lastTag;

  final Map<String, _PlaylistExtras> _extras = {};
  final Map<String, _TrackMeta> _trackMeta = {};

  /// Un único estado de filtros para biblioteca y búsqueda.
  TrackFilters _filters = const TrackFilters();
  SearchQuery _parsedQuery = const SearchQuery();

  /// Progreso determinado cancelable de importaciones largas.
  bool _cancelRequested = false;

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_onSettingsChanged);
    _load();
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    _extras.clear();
    _trackMeta.clear();
    _load();
  }

  String get _query => _searchController.text.trim();

  void _onSearchChanged() {
    // Refresca de inmediato el botón "Limpiar" del campo compartido.
    _parsedQuery = SearchQuery.parse(_query);
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), _load);
  }

  Future<void> _load() async {
    if (!mounted) return;
    _parsedQuery = SearchQuery.parse(_query);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_query.isNotEmpty) {
        // El texto libre se envía al backend primero; los tokens se aplican
        // sobre esos resultados locales, sin mezclar procedencia online.
        final backendQuery = _parsedQuery.text.isEmpty
            ? _query
            : _parsedQuery.text;
        final data = await widget.settings.api.search(backendQuery);
        if (!mounted) return;
        final tagData = await widget.settings.api.tags();
        if (!mounted) return;
        final needle = _parsedQuery.text.toLowerCase();
        final allTags = tagData['tags'] as List? ?? [];
        setState(() {
          _searchPlaylists = data['playlists'] as List? ?? [];
          _searchTracks = data['tracks'] as List? ?? [];
          _tags = allTags;
          _searchTags = needle.isEmpty
              ? allTags
              : allTags.where((t) {
                  final name = _asMap(t)['tag']?.toString().toLowerCase() ?? '';
                  return name.contains(needle);
                }).toList();
        });
        await _preloadMeta(
          _searchTracks.whereType<Map<String, dynamic>>().toList(),
        );
        return;
      }

      // La portada mezcla tipos, por lo que carga una sola vez las tres fuentes
      // existentes. Los chips sólo cambian la presentación, no repiten red.
      final responses = await Future.wait(<Future<Map<String, dynamic>>>[
        widget.settings.api.playlists(),
        widget.settings.api.files(dir: widget.settings.outDir),
        widget.settings.api.tags(),
      ]);
      if (!mounted) return;
      Map<String, dynamic> catalog = const <String, dynamic>{};
      try {
        catalog = await widget.settings.api.search('');
      } catch (_) {
        // Algunos motores no indexan una consulta vacía; las playlists cargadas
        // a continuación siguen aportando canciones, álbumes y artistas.
      }
      if (!mounted) return;
      final filesData = responses[1];
      setState(() {
        _playlists = responses[0]['playlists'] as List? ?? [];
        _files = (filesData['files'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(
              (f) => RemoteFile(
                path: f['path']?.toString() ?? '',
                size: _asNum(f['size'])?.toInt() ?? 0,
              ),
            )
            .toList();
        _tags = responses[2]['tags'] as List? ?? [];
        _catalogTracks = (catalog['tracks'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _tracksByPlaylist.clear();
      });
      // La portada ya es útil con los datos declarados; BPM, duración y
      // conteos detallados se completan sin mantenerla bloqueada.
      unawaited(_loadPlaylistExtras());
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Duración, rango de BPM y estado de descarga de las tarjetas. El detalle
  /// ya necesario para estas métricas también alimenta Songs/Albums/Artists.
  Future<void> _loadPlaylistExtras() async {
    final playlists = _playlists.whereType<Map<String, dynamic>>().toList();
    if (playlists.isEmpty) return;
    final downloadedNames = <String>[];
    for (final file in _files) {
      final base = file.path
          .split('/')
          .last
          .replaceAll(
            RegExp(r'\.(mp3|webm|m4a|wav|flac|ogg)$', caseSensitive: false),
            '',
          );
      final normalized = _normalizeName(base);
      if (normalized.isNotEmpty) downloadedNames.add(normalized);
    }

    _PlaylistExtras declaredFor(Map<String, dynamic> p) => _PlaylistExtras(
      total: _asNum(p['track_count'])?.toInt() ?? 0,
      downloaded: _asNum(p['downloaded_count'])?.toInt() ?? 0,
      bpmMin: _asNum(p['bpm_min']),
      bpmMax: _asNum(p['bpm_max']),
      duration: _formatLongDuration(p['duration_secs']),
    );

    final computed = <String, _PlaylistExtras>{
      for (final p in playlists)
        if ((p['id']?.toString() ?? '').isNotEmpty)
          p['id'].toString(): declaredFor(p),
    };
    for (final p in playlists.take(24)) {
      final id = p['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final declared = declaredFor(p);
      try {
        final detail = await widget.settings.api.playlist(id);
        final tracks = (detail['tracks'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _tracksByPlaylist[id] = tracks;
        final bpms = tracks
            .map((t) => _asNum(t['bpm']))
            .where((b) => b != null && b > 0)
            .map((b) => b!)
            .toList();
        var seconds = 0;
        var downloaded = 0;
        for (final t in tracks) {
          seconds += _asNum(t['duration_secs'])?.toInt() ?? 0;
          if (t['downloaded'] == true) {
            downloaded++;
            continue;
          }
          final title = _normalizeName(t['title']?.toString() ?? '');
          if (title.isNotEmpty &&
              downloadedNames.any((name) => name.contains(title))) {
            downloaded++;
          }
        }
        computed[id] = _PlaylistExtras(
          total: tracks.isEmpty ? declared.total : tracks.length,
          downloaded: tracks.isEmpty ? declared.downloaded : downloaded,
          bpmMin: bpms.isEmpty
              ? declared.bpmMin
              : bpms.reduce((a, b) => a < b ? a : b),
          bpmMax: bpms.isEmpty
              ? declared.bpmMax
              : bpms.reduce((a, b) => a > b ? a : b),
          duration: tracks.isEmpty
              ? declared.duration
              : _formatLongDuration(seconds),
        );
      } catch (_) {
        computed[id] = declared;
      }
      if (!mounted) return;
    }
    if (!mounted) return;
    setState(() {
      _extras
        ..clear()
        ..addAll(computed);
    });
  }

  /// Índice en memoria, deduplicado por ID y enriquecido con los detalles de
  /// playlist. No introduce almacenamiento ni una fuente de verdad paralela.
  List<Map<String, dynamic>> get _allLibraryTracks {
    final result = <Map<String, dynamic>>[];
    final positions = <String, int>{};
    for (final track in <Map<String, dynamic>>[
      ..._catalogTracks,
      for (final tracks in _tracksByPlaylist.values) ...tracks,
    ]) {
      final id = track['id']?.toString() ?? '';
      final fallbackKey = [
        track['title']?.toString() ?? '',
        track['artist']?.toString() ?? track['channel']?.toString() ?? '',
        track['duration_secs']?.toString() ?? '',
      ].join('|').toLowerCase();
      final key = id.isEmpty ? fallbackKey : id;
      if (key.isEmpty) continue;
      final existing = positions[key];
      if (existing != null) {
        result[existing] = <String, dynamic>{...result[existing], ...track};
      } else {
        positions[key] = result.length;
        result.add(track);
      }
    }
    return result;
  }

  /// Carga cues y archivos sólo cuando un filtro o token lo necesita.
  Future<void> _preloadMeta(List<Map<String, dynamic>> tracks) async {
    if (!_filters.needsTrackInfo && !_parsedQuery.filters.needsTrackInfo) {
      return;
    }
    final needed = tracks
        .where((t) {
          final id = t['id']?.toString() ?? '';
          return id.isNotEmpty && !_trackMeta.containsKey(id);
        })
        .take(60)
        .toList();
    if (needed.isEmpty) return;
    final pairs = await Future.wait(
      needed.map((t) async {
        final id = t['id']?.toString() ?? '';
        try {
          final info = await widget.settings.api.trackInfo(id);
          return MapEntry<String, _TrackMeta>(
            id,
            _TrackMeta(
              hasCues: (info['cue_points'] as List? ?? []).isNotEmpty,
              downloaded:
                  (info['files'] as List? ?? []).isNotEmpty ||
                  t['downloaded'] == true,
            ),
          );
        } catch (_) {
          return MapEntry<String, _TrackMeta>(
            id,
            _TrackMeta(
              hasCues: (t['cue_points'] as List? ?? []).isNotEmpty,
              downloaded: t['downloaded'] == true,
            ),
          );
        }
      }),
    );
    if (!mounted) return;
    setState(() {
      for (final pair in pairs) {
        _trackMeta[pair.key] = pair.value;
      }
    });
  }

  bool _matchesFilters(Map<String, dynamic> track) {
    bool hasCues(String id) => _trackMeta[id]?.hasCues ?? false;
    bool downloaded(String id) => _trackMeta[id]?.downloaded ?? false;
    return trackMatchesFilters(
          track,
          _filters,
          hasCues: hasCues,
          downloaded: downloaded,
        ) &&
        trackMatchesFilters(
          track,
          _parsedQuery.filters,
          hasCues: hasCues,
          downloaded: downloaded,
        );
  }

  List<Map<String, dynamic>> _visibleTracks(List<dynamic> source) =>
      source.whereType<Map<String, dynamic>>().where(_matchesFilters).toList();

  List<Map<String, dynamic>> _visiblePlaylists() {
    final lists = _playlists.whereType<Map<String, dynamic>>().toList();
    if (!_filters.isActive) return lists;
    return lists.where((p) {
      final extra = _extras[p['id']?.toString()];
      if (extra == null) return true;
      if (_filters.downloaded && extra.downloaded <= 0) return false;
      if (_filters.unanalyzed && extra.bpmMin != null) return false;
      if (_filters.bpmMin != null &&
          extra.bpmMin != null &&
          extra.bpmMin! < _filters.bpmMin!) {
        return false;
      }
      if (_filters.bpmMax != null &&
          extra.bpmMax != null &&
          extra.bpmMax! > _filters.bpmMax!) {
        return false;
      }
      return true;
    }).toList();
  }

  List<Map<String, dynamic>> _currentTracks() {
    if (_playlistDetail != null) {
      return (_playlistDetail!['tracks'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
    }
    if (_collectionDetail != null) {
      return _tracksForCollection(_collectionDetail!);
    }
    if (_query.isNotEmpty) {
      return _searchTracks.whereType<Map<String, dynamic>>().toList();
    }
    return _allLibraryTracks;
  }

  /// Abre el panel unificado de filtros (colapsado hasta este toque).
  Future<void> _openFilters() async {
    final tags = tagEntries(_tags).map((entry) => entry.raw).toList();
    final next = await FilterSheet.show(
      context: context,
      initial: _filters,
      availableTags: tags,
    );
    if (next == null || !mounted) return;
    setState(() => _filters = next);
    await _preloadMeta(_currentTracks());
  }

  void _clearFilters() {
    setState(() => _filters = const TrackFilters());
  }

  Future<void> _savePreset() async {
    final saved = await FilterPresetStore.promptAndSave(context, _filters);
    if (saved != null && mounted) _message('Filtro guardado');
  }

  Widget _filterRow({int? visible, int? total}) {
    return FilterSummaryRow(
      filters: _filters,
      onOpen: _openFilters,
      onClear: _clearFilters,
      onRemoveCriterion: (criterion) =>
          setState(() => _filters = _filters.without(criterion)),
      onSavePreset: _filters.isActive ? _savePreset : null,
      visible: visible,
      total: total,
    );
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _fail(Object error) {
    final message = _friendlyError(error);
    if (!mounted) return;
    setState(() => _error = message);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openPlaylist(String id) async {
    try {
      final data = await widget.settings.api.playlist(id);
      if (!mounted) return;
      setState(() => _playlistDetail = data);
      await _preloadMeta(
        (data['tracks'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList(),
      );
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _openTag(String tag) async {
    try {
      final data = await widget.settings.api.tracksByTag(tag);
      if (!mounted) return;
      setState(() {
        _lastTag = tag;
        _tagTracks = data['tracks'] as List? ?? [];
      });
      await _preloadMeta(
        _tagTracks!.whereType<Map<String, dynamic>>().toList(),
      );
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _reloadCurrent() async {
    if (_playlistDetail != null) {
      final id = _playlistDetail!['id']?.toString() ?? '';
      if (id.isNotEmpty) await _openPlaylist(id);
    }
    await _load();
  }

  /// Reordena guardando la lista completa de IDs (autoguardado).
  Future<void> _saveOrder(String id, List<String> ids) async {
    if (id.isEmpty || ids.isEmpty || ids.any((value) => value.isEmpty)) return;
    try {
      await widget.settings.api.reorderPlaylist(id, ids);
      await _openPlaylist(id);
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _moveTrack(String id, int index, int delta) async {
    final detail = _playlistDetail;
    if (detail == null) return;
    final tracks = (detail['tracks'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final target = index + delta;
    if (index < 0 || target < 0 || target >= tracks.length) return;
    final ids = tracks.map((t) => t['id']?.toString() ?? '').toList();
    final moved = ids.removeAt(index);
    ids.insert(target, moved);
    await _saveOrder(id, ids);
  }

  /// Arrastre dentro de la vista filtrada, reordenando la lista completa.
  Future<void> _reorderVisible(
    String id,
    List<Map<String, dynamic>> all,
    List<Map<String, dynamic>> visible,
    int oldIndex,
    int newIndex,
  ) async {
    // onReorderItem ya ajusta newIndex tras eliminar el elemento original.
    if (newIndex == oldIndex ||
        oldIndex < 0 ||
        newIndex < 0 ||
        oldIndex >= visible.length ||
        newIndex >= visible.length) {
      return;
    }
    final reordered = List<Map<String, dynamic>>.from(visible);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);
    var cursor = 0;
    final ids = <String>[];
    for (final track in all) {
      if (_matchesFilters(track)) {
        ids.add(reordered[cursor]['id']?.toString() ?? '');
        cursor++;
      } else {
        ids.add(track['id']?.toString() ?? '');
      }
    }
    await _saveOrder(id, ids);
  }

  int _originalIndex(Map<String, dynamic> track) {
    for (final key in [
      'original_index',
      'source_index',
      'index',
      'position',
      'order',
    ]) {
      final raw = track[key];
      final value = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
      if (value != null) return value;
    }
    return 0;
  }

  /// Restaura el orden de la fuente. Usa el endpoint nuevo si ya existe.
  Future<void> _restoreOrder() async {
    final detail = _playlistDetail;
    if (detail == null) return;
    final id = detail['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      await widget.settings.api.restorePlaylistOrder(id);
      await _openPlaylist(id);
      _message('Orden original restaurado');
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        await _restoreOrderFallback(id);
      } else {
        _fail(e);
      }
    } catch (e) {
      _fail(e);
    }
  }

  /// Sin el endpoint nuevo, recupera el orden por el índice original.
  Future<void> _restoreOrderFallback(String id) async {
    try {
      final data = await widget.settings.api.playlist(id);
      final tracks = (data['tracks'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final sorted = List<Map<String, dynamic>>.from(tracks);
      sorted.sort((a, b) => _originalIndex(a).compareTo(_originalIndex(b)));
      final ids = sorted
          .map((t) => t['id']?.toString() ?? '')
          .where((value) => value.isNotEmpty)
          .toList();
      if (ids.isEmpty) return;
      await widget.settings.api.reorderPlaylist(id, ids);
      await _openPlaylist(id);
      _message('Orden original restaurado');
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _refreshMetrics() async {
    final detail = _playlistDetail;
    if (detail == null) return;
    final ids = (detail['tracks'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((t) => t['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();
    if (ids.isEmpty) return;
    setState(
      () => _progress = _ProgressState('Actualizando métricas', 0, ids.length),
    );
    try {
      final result = await widget.settings.api.refreshMetrics(ids: ids);
      if (!mounted) return;
      setState(() {
        _progress = _ProgressState(
          'Actualizando métricas',
          ids.length,
          ids.length,
        );
      });
      await _openPlaylist(detail['id']?.toString() ?? '');
      _message('Métricas actualizadas: ${result['updated'] ?? ids.length}');
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _generateAutoTags() async {
    final detail = _playlistDetail;
    if (detail == null) return;
    final playlistId = detail['id']?.toString() ?? '';
    try {
      final result = await widget.settings.api.generateAutoTags(
        playlistId: playlistId.isEmpty ? null : playlistId,
      );
      if (playlistId.isNotEmpty) await _openPlaylist(playlistId);
      await _load();
      _message('Etiquetas automáticas: ${result['tagged'] ?? 0}');
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _syncPlaylist() async {
    final detail = _playlistDetail;
    if (detail == null) return;
    final id = detail['id']?.toString() ?? '';
    if (id.isEmpty) return;
    setState(() => _progress = _ProgressState('Sincronizando playlist', 0, 1));
    try {
      final result = await widget.settings.api.syncPlaylist(id);
      if (!mounted) return;
      setState(() {
        _progress = _ProgressState('Sincronizando playlist', 1, 1);
      });
      await _openPlaylist(id);
      _message('Sincronizada: +${result['added'] ?? 0} canciones');
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _watchPlaylist() async {
    final detail = _playlistDetail;
    if (detail == null) return;
    try {
      await widget.settings.api.addWatch(detail['url']?.toString() ?? '');
      _message('Playlist vigilada');
    } catch (e) {
      _fail(e);
    }
  }

  /// Descarga el texto exportado, lo guarda en Documentos y lo comparte.
  Future<void> _exportPlaylistText(
    String format, {
    Map<String, dynamic>? playlist,
  }) async {
    final detail = playlist ?? _playlistDetail;
    final id = detail?['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      final text = await widget.settings.api.exportPlaylistText(id, format);
      final directory = await getApplicationDocumentsDirectory();
      final name = (detail?['title']?.toString() ?? 'playlist').replaceAll(
        RegExp(r'[^\w\-]+'),
        '_',
      );
      final extension = format == 'json' ? 'json' : 'm3u';
      final file = File('${directory.path}/juicy_${name}_$id.$extension');
      await file.writeAsString(text);
      try {
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], subject: 'Playlist $name'),
        );
      } catch (_) {
        // En plataformas sin hoja de compartir el archivo queda guardado.
      }
      _message('Playlist exportada y guardada');
    } catch (e) {
      _fail(e);
    }
  }

  /// Exporta la biblioteca local Drift en el formato portable versionado de
  /// `data/export.dart` (internamente usa `buildLibraryExportFrom` y escribe
  /// JSON + M3U8 con backup atómico). No pasa por el motor.
  Future<void> _exportPortableLibrary() async {
    final data = widget.settings.data;
    if (data == null) {
      _message('La biblioteca local no está disponible en este dispositivo.');
      return;
    }
    try {
      final directory = await getApplicationDocumentsDirectory();
      const baseName = 'juicy_library_portable';
      final manifest = await writeLibraryExportFiles(
        data.db,
        directory: directory.path,
        baseName: baseName,
      );
      final files = <XFile>[
        for (final name in manifest.files) XFile('${directory.path}/$name'),
      ];
      try {
        await SharePlus.instance.share(
          ShareParams(
            files: files,
            subject: 'Biblioteca portable juicy-crush',
          ),
        );
      } catch (_) {
        // Sin hoja de compartir: los archivos quedan guardados en Documentos.
      }
      _message(
        'Biblioteca portable exportada: ${manifest.tracks} pistas'
        '${manifest.degraded ? ' (con avisos)' : ''}',
      );
    } catch (e) {
      _fail(e);
    }
  }

  /// Pide al servidor que escriba los archivos de exportación.
  Future<void> _exportPlaylistFiles({Map<String, dynamic>? playlist}) async {
    final id = (playlist ?? _playlistDetail)?['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      await widget.settings.api.exportPlaylistFiles(id);
      _message('Playlist guardada en tu biblioteca');
    } catch (e) {
      _fail(e);
    }
  }

  /// Punto de entrada único: enlace de YouTube (playlist o canción suelta) y
  /// archivo local. Sólo se usan los endpoints ya existentes en `JuicyApi`.
  Future<void> _createPlaylistFlow() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nueva playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre'),
          onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || name == null || name.isEmpty) return;
    try {
      final created = await widget.settings.api.createPlaylist(name);
      await _reloadCurrent();
      if (!mounted) return;
      final playlistMap = <String, dynamic>{
        ...created,
        'tracks': created['tracks'] is List
            ? created['tracks']
            : <dynamic>[],
      };
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PlaylistDetailScreen(
            settings: widget.settings,
            playlist: playlistMap,
          ),
        ),
      );
      if (mounted) await _reloadCurrent();
    } catch (_) {
      if (mounted) {
        _message('No se pudo crear la playlist. Inténtalo de nuevo.');
      }
    }
  }

  Future<void> _showImportSheet() async {
    final m = context.metrics;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(m.md, m.xxs, m.md, m.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Nuevo', style: context.type.titleLarge),
              SizedBox(height: m.xs),
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: context.metrics.touchTarget,
                leading: const Icon(Icons.playlist_add_rounded),
                title: const Text('Nueva playlist'),
                subtitle: const Text('Crea una lista vacía y añade canciones'),
                onTap: () => Navigator.pop(context, 'create'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: context.metrics.touchTarget,
                leading: const Icon(Icons.playlist_play),
                title: const Text('Enlace de YouTube Music'),
                subtitle: const Text(
                  'Pega un enlace a una playlist o un mix',
                ),
                onTap: () => Navigator.pop(context, 'playlist'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: context.metrics.touchTarget,
                leading: const Icon(Icons.link),
                title: const Text('Canción por enlace'),
                subtitle: const Text('Un vídeo suelto de YouTube'),
                onTap: () => Navigator.pop(context, 'track'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: context.metrics.touchTarget,
                leading: const Icon(Icons.audio_file),
                title: const Text('Archivo local'),
                subtitle: const Text('Añade audio desde tu dispositivo'),
                onTap: () => Navigator.pop(context, 'files'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'create':
        await _createPlaylistFlow();
      case 'playlist':
        await _importPlaylist();
      case 'track':
        await _importTrackLink();
      default:
        await _importLocalFiles();
    }
  }

  /// Importa uno o varios archivos de audio locales a la biblioteca.
  /// El progreso es determinado y se puede cancelar entre archivos.
  Future<void> _importLocalFiles() async {
    final picked = await FilePicker.pickFiles(type: FileType.audio);
    final paths = picked
        .map((file) => file.path)
        .whereType<String>()
        .where((path) => path.isNotEmpty)
        .toList();
    if (paths.isEmpty || !mounted) return;

    _cancelRequested = false;
    setState(() {
      _progress = _ProgressState(
        'Importando archivos',
        0,
        paths.length,
        cancelable: true,
      );
    });
    await DownloadNotifications.showProgress(
      title: 'Importando archivos',
      percent: 0,
    );
    var imported = 0;
    var failed = 0;
    var cancelled = false;
    for (var i = 0; i < paths.length; i++) {
      if (_cancelRequested) {
        cancelled = true;
        break;
      }
      try {
        // El servidor copia el archivo a la biblioteca de la app; nunca se
        // guarda una ruta externa como referencia permanente.
        await widget.settings.api.importLocalFile(path: paths[i]);
        imported++;
      } catch (_) {
        failed++;
      }
      if (!mounted) {
        await DownloadNotifications.close();
        return;
      }
      setState(() {
        _progress = _ProgressState(
          'Importando archivos',
          i + 1,
          paths.length,
          cancelable: true,
        );
      });
      await DownloadNotifications.showProgress(
        title: 'Importando archivos',
        body: '${i + 1} de ${paths.length}',
        percent: ((i + 1) * 100 / paths.length).round(),
      );
    }
    await DownloadNotifications.close();
    await _load();
    if (!mounted) return;
    setState(() => _progress = null);
    _message(
      cancelled
          ? 'Importación cancelada. Se añadieron $imported archivos.'
          : failed == 0
          ? 'Importados $imported de ${paths.length}'
          : 'Importados $imported de ${paths.length}. Algunos archivos no se pudieron añadir.',
    );
  }

  /// Diálogo para importar una playlist desde un enlace de YouTube.
  Future<void> _importPlaylist() async {
    final urlController = TextEditingController();
    final titleController = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Importar enlace de YouTube'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: urlController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Enlace de la playlist',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Nombre (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    urlController.dispose();
    titleController.dispose();
    if (accepted != true || !mounted) return;

    final url = urlController.text.trim();
    if (url.isEmpty) {
      _message('Pega un enlace para continuar.');
      return;
    }
    final title = titleController.text.trim();
    _cancelRequested = false;
    setState(() {
      _progress = _ProgressState('Importando playlist', 0, 1, cancelable: true);
    });
    try {
      final data = await widget.settings.api.importPlaylist(
        url,
        title: title.isEmpty ? null : title,
      );
      if (!mounted) return;
      setState(() {
        _progress = _ProgressState(
          'Importando playlist',
          1,
          1,
          cancelable: true,
        );
      });
      await _load();
      final id = data['id']?.toString() ?? '';
      if (id.isNotEmpty) {
        await _openPlaylist(id);
      } else if (mounted) {
        setState(() => _playlistDetail = data);
      }
      _message('Playlist importada');
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  /// Importa una canción suelta desde un enlace (`/tracks/import-url`).
  Future<void> _importTrackLink() async {
    final urlController = TextEditingController();
    final titleController = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Importar canción desde enlace'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: urlController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Enlace de la canción',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Nombre (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    final url = urlController.text.trim();
    final title = titleController.text.trim();
    urlController.dispose();
    titleController.dispose();
    if (url.isEmpty) {
      _message('Pega un enlace para continuar.');
      return;
    }
    _cancelRequested = false;
    setState(() {
      _progress = _ProgressState('Importando canción', 0, 1, cancelable: true);
    });
    await DownloadNotifications.showProgress(
      title: 'Guardando referencia',
      percent: 0,
    );
    try {
      await widget.settings.api.importFoundTrack(
        url,
        title: title.isEmpty ? null : title,
      );
      await DownloadNotifications.showDone(
        ok: true,
        body: 'Referencia en Hallados online (sin descarga de audio)',
      );
      if (!mounted) return;
      setState(() {
        _progress = _ProgressState(
          'Importando canción',
          1,
          1,
          cancelable: true,
        );
      });
      await _load();
      _message('Referencia guardada en Hallados online (sin descarga de audio)');
    } catch (e) {
      await DownloadNotifications.showDone(
        ok: false,
        body: 'Revisa tu conexión e inténtalo otra vez.',
      );
      _fail(e);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  /// ADR-00Y: la descarga automática de YouTube fue retirada. La importación
  /// sólo registra referencias y archivos autorizados del usuario.
  Future<void> _openTrackSheet(
    _TrackAction action,
    Map<String, dynamic> track,
  ) async {
    switch (action) {
      case _TrackAction.options:
        await _showTrackOptions(track);
      case _TrackAction.details:
        await _showDetailsSheet(track);
      case _TrackAction.lyrics:
        await _showLyricsSheet(track);
      case _TrackAction.tags:
        await _showTagsSheet(track);
      case _TrackAction.metrics:
        await _showMetricsSheet(track);
    }
  }

  /// Abre el editor único de pista (BPM, key, cues) compartido con «Ahora
  /// suena». Ya no existe una hoja duplicada con campo de texto para BPM.
  Future<void> _showDetailsSheet(Map<String, dynamic> track) async {
    final id = track['id']?.toString() ?? '';
    Map<String, dynamic> info = {};
    if (id.isNotEmpty) {
      try {
        info = await widget.settings.api.trackInfo(id);
      } catch (_) {
        // Sin detalle disponible: usamos los datos del listado.
      }
    }
    if (!mounted) return;
    final merged = <String, dynamic>{...track, ...info};
    final saved = await TrackEditorSheet.show(
      context: context,
      api: widget.settings.api,
      track: merged,
    );
    if (saved == null || !mounted) return;
    await _reloadCurrent();
  }

  /// Hoja "Letra": edita sólo la letra, sin tocar otros metadatos.
  Future<void> _showLyricsSheet(Map<String, dynamic> track) async {
    final id = track['id']?.toString() ?? '';
    Map<String, dynamic> info = {};
    if (id.isNotEmpty) {
      try {
        info = await widget.settings.api.trackInfo(id);
      } catch (_) {}
    }
    if (!mounted) return;
    final raw = info['lyrics'] ?? track['lyrics'];
    final controller = TextEditingController(
      text: raw is List ? raw.join('\n') : raw?.toString() ?? '',
    );
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Letra', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Letra de la canción',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Guardar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final text = controller.text;
    controller.dispose();
    if (!mounted || saved != true) return;
    try {
      await widget.settings.api.updateTrack(id, {'lyrics': text});
      await _reloadCurrent();
      _message('Letra guardada');
    } catch (e) {
      _fail(e);
    }
  }

  /// Etiquetas manuales (editables) y automáticas (sólo lectura) en bloques
  /// separados, con las automáticas en `tertiaryContainer`.
  Widget _tagEditorChips(
    List<String> tags,
    List<dynamic> autoTags,
    StateSetter setSheetState,
  ) {
    final m = context.metrics;
    final scheme = context.colors;
    final type = context.type;
    final split = splitTagEntries(tagEntries(tags, autoTags));

    Widget heading(String text, {IconData? icon, Color? color}) => Padding(
      padding: EdgeInsets.only(bottom: m.xxs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            SizedBox(width: m.xxs),
          ],
          Text(
            text,
            style: type.labelSmall?.copyWith(
              color: color ?? scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (split.manual.isNotEmpty) ...[
          heading('Manuales'),
          Padding(
            padding: EdgeInsets.only(bottom: m.xs),
            child: JuicyChipRail(
              spacing: m.xs,
              padding: EdgeInsets.zero,
              semanticsLabel: 'Etiquetas manuales',
              children: <Widget>[
                for (final tag in split.manual)
                  JuicyRailItem(
                    child: TagChip(
                      tag: tag,
                      onDeleted: () =>
                          setSheetState(() => tags.remove(tag.name)),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (split.auto.isNotEmpty) ...[
          heading(
            'Automáticas',
            icon: Icons.auto_awesome,
            color: scheme.primary,
          ),
          JuicyChipRail(
            spacing: m.xs,
            padding: EdgeInsets.zero,
            semanticsLabel: 'Etiquetas automáticas',
            children: <Widget>[
              for (final tag in split.auto)
                JuicyRailItem(child: TagChip(tag: tag)),
            ],
          ),
        ],
        if (split.manual.isEmpty && split.auto.isEmpty)
          Text(
            'Sin etiquetas todavía. Añade la primera abajo.',
            style: type.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
      ],
    );
  }

  /// Hoja "Etiquetas": manuales editables y automáticas de sólo lectura.
  Future<void> _showTagsSheet(Map<String, dynamic> track) async {
    final id = track['id']?.toString() ?? '';
    final title = track['title']?.toString() ?? 'canción';
    Map<String, dynamic> info = {};
    if (id.isNotEmpty) {
      try {
        info = await widget.settings.api.trackInfo(id);
      } catch (_) {}
    }
    if (!mounted) return;
    final rawTags = info['tags'] ?? track['tags'];
    var tags = (rawTags as List? ?? []).map((t) => t.toString()).toList();
    final rawAutoTags = info['auto_tags'] ?? track['auto_tags'];
    final autoTags = (rawAutoTags as List? ?? []);
    final controller = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              20 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Etiquetas · $title',
                  style: Theme.of(context).textTheme.titleLarge,
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                _tagEditorChips(tags, autoTags, setSheetState),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        decoration: InputDecoration(
                          labelText: 'Nueva etiqueta',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              context.metrics.cardRadius,
                            ),
                          ),
                        ),
                        onSubmitted: (value) {
                          final v = value.trim().toLowerCase();
                          if (v.isNotEmpty && !tags.contains(v)) {
                            setSheetState(() => tags.add(v));
                            controller.clear();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        final v = controller.text.trim().toLowerCase();
                        if (v.isNotEmpty && !tags.contains(v)) {
                          setSheetState(() => tags.add(v));
                          controller.clear();
                        }
                      },
                      style: TextButton.styleFrom(
                        minimumSize: Size(64, context.metrics.touchTarget),
                      ),
                      child: const Text('Añadir'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Guardar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    controller.dispose();
    if (!mounted || saved != true) return;
    try {
      await widget.settings.api.setTags(id, tags);
      await _reloadCurrent();
      _message('Etiquetas guardadas');
    } catch (e) {
      _fail(e);
    }
  }

  /// Hoja "Métricas": sólo lectura, con actualización bajo demanda.
  Future<void> _showMetricsSheet(Map<String, dynamic> track) async {
    final id = track['id']?.toString() ?? '';
    Map<String, dynamic> data = {};
    if (id.isNotEmpty) {
      try {
        data = await widget.settings.api.trackMetrics(id);
      } catch (_) {}
    }
    if (!mounted) return;
    var current = _asMap(data['current']);
    var history = (data['history'] as List? ?? []).toList();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Métricas',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Card(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    elevation: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: current.isEmpty
                          ? Text(
                              'Sin métricas disponibles',
                              style: Theme.of(context).textTheme.bodySmall,
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _metricRow(
                                  context,
                                  'Visualizaciones',
                                  _formatCount(current['view_count']),
                                ),
                                _metricRow(
                                  context,
                                  'Likes',
                                  _formatCount(current['like_count']),
                                ),
                                _metricRow(
                                  context,
                                  'Comentarios',
                                  _formatCount(current['comment_count']),
                                ),
                                _metricRow(
                                  context,
                                  'Chart',
                                  [
                                    if (current['chart_title'] != null)
                                      current['chart_title'].toString(),
                                    if (current['chart_rank'] != null)
                                      '#${current['chart_rank']}',
                                  ].join(' · '),
                                ),
                                _metricRow(
                                  context,
                                  'Tendencia',
                                  null,
                                  trailing: _trendLabel(
                                    context,
                                    current['trend_score'],
                                  ),
                                ),
                                _metricRow(
                                  context,
                                  'Actualizado',
                                  _formatFetchedAt(current['fetched_at']),
                                ),
                              ],
                            ),
                    ),
                  ),
                  if (history.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Historial',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    for (final item in history.take(5))
                      _metricRow(
                        context,
                        _formatFetchedAt(_asMap(item)['fetched_at']),
                        _formatCount(_asMap(item)['view_count']),
                      ),
                  ],
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await widget.settings.api.refreshMetrics(ids: [id]);
                        final refreshed = await widget.settings.api
                            .trackMetrics(id);
                        if (!mounted) return;
                        setSheetState(() {
                          current = _asMap(refreshed['current']);
                          history = (refreshed['history'] as List? ?? [])
                              .toList();
                        });
                        _message('Métricas actualizadas');
                      } catch (e) {
                        _fail(e);
                      }
                    },
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Actualizar métricas'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || saved != true) return;
    await _reloadCurrent();
  }

  Widget _metaChip(String text) {
    final theme = Theme.of(context);
    final m = context.metrics;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: m.xs, vertical: m.xxs / 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(m.xs),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  /// Fila densa: título+versión / artista / chips BPM·key·duración·cues.
  Widget _trackTile(
    Map<String, dynamic> track,
    ThemeData theme, {
    Key? key,
    bool reorderable = false,
    VoidCallback? onMoveUp,
    VoidCallback? onMoveDown,
  }) {
    final scheme = theme.colorScheme;
    final id = track['id']?.toString() ?? '';
    final title = track['title']?.toString() ?? 'Sin título';
    final version =
        (track['version'] ?? track['title_version'] ?? track['subtitle'])
            ?.toString() ??
        '';
    final artist = _artistOf(track).isNotEmpty
        ? _artistOf(track)
        : track['playlist_title']?.toString() ?? '';

    final chips = <Widget>[];
    final bpm = _asNum(track['bpm']);
    if (bpm != null && bpm > 0) {
      chips.add(_metaChip('${bpm.toStringAsFixed(bpm % 1 == 0 ? 0 : 1)} BPM'));
    }
    final musicalKey = track['musical_key']?.toString() ?? '';
    if (musicalKey.isNotEmpty) chips.add(_metaChip(musicalKey));
    final duration = _formatDuration(
      track['duration_secs'] ?? track['duration'],
    );
    if (duration.isNotEmpty) chips.add(_metaChip(duration));
    final cueCount = (track['cue_points'] as List? ?? []).length;
    if (cueCount > 0) {
      chips.add(_metaChip('$cueCount cues'));
    } else if (_trackMeta[id]?.hasCues == true) {
      chips.add(_metaChip('cues'));
    }
    final m = context.metrics;
    final tagGroups = splitTagEntries(
      tagEntries(track['tags'], track['auto_tags']),
    );
    // Una única fila deslizable: metadatos y etiquetas no se reparten en
    // varios bloques que se envuelven y desalinean la fila densa.
    final railChips = <Widget>[
      ...chips,
      for (final tag in tagGroups.manual.take(3)) TagChip(tag: tag),
      if (tagGroups.manual.length > 3)
        _metaChip('+${tagGroups.manual.length - 3}'),
      for (final tag in tagGroups.auto.take(2)) TagChip(tag: tag),
      if (tagGroups.auto.length > 2)
        _metaChip('+${tagGroups.auto.length - 2} auto'),
    ];

    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(context.metrics.cardRadius),
      ),
      child: Row(
        children: [
          if (reorderable) ...[
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  label: 'Arrastrar para reordenar $title',
                  child: Icon(
                    Icons.drag_indicator,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                SizedBox.square(
                  dimension: m.touchTarget,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: 'Subir $title',
                    icon: Icon(
                      Icons.arrow_upward,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    onPressed: onMoveUp,
                  ),
                ),
                SizedBox.square(
                  dimension: m.touchTarget,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: 'Bajar $title',
                    icon: Icon(
                      Icons.arrow_downward,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    onPressed: onMoveDown,
                  ),
                ),
              ],
            ),
          ],
          Padding(
            padding: EdgeInsets.only(left: reorderable ? 4 : 8, right: 8),
            child: JuicyArtwork(
              url: _artworkUrl(track),
              size: 56,
              borderRadius: BorderRadius.circular(m.xs),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 4, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (version.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 100),
                          child: Text(
                            version,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (artist.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (railChips.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: m.xxs / 2),
                      child: JuicyChipRail(
                        spacing: m.xs,
                        padding: EdgeInsets.zero,
                        semanticsLabel: 'Metadatos y etiquetas de $title',
                        children: <Widget>[
                          for (final chip in railChips)
                            JuicyRailItem(child: chip),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Ahora suena',
            icon: Icon(Icons.play_circle_outline, color: scheme.primary),
            onPressed: () {
              selectTrack(track);
              requestPlayback(track);
            },
          ),
          // Hueco fijo justo antes del menú: sustituye al chip «Descargada»
          // del rail de metadatos para no repetir el mismo estado dos veces.
          LocalStatusDotSlot(trackId: id),
          PopupMenuButton<_TrackAction>(
            tooltip: 'Acciones de la pista',
            onSelected: (action) => _openTrackSheet(action, track),
            itemBuilder: (context) => [
              for (final action in _TrackAction.values)
                PopupMenuItem<_TrackAction>(
                  value: action,
                  child: Row(
                    children: [
                      Icon(action.icon, size: 18),
                      const SizedBox(width: 8),
                      Text(action.label),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _progressCard(ThemeData theme) {
    final progress = _progress!;
    final m = context.metrics;
    final value = progress.total > 0
        ? (progress.done / progress.total).clamp(0.0, 1.0)
        : null;
    return Padding(
      padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, 0),
      child: Card(
        color: theme.colorScheme.surfaceContainer,
        elevation: 0,
        child: Padding(
          padding: EdgeInsets.all(m.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label:
                    '${progress.label}: ${progress.done} de ${progress.total}',
                child: Text(
                  '${progress.label} · ${progress.done} de ${progress.total}',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              SizedBox(height: m.xs),
              LinearProgressIndicator(
                value: value,
                minHeight: m.xxs + 2,
                semanticsLabel: 'Progreso de ${progress.label}',
                semanticsValue: progress.total > 0
                    ? '${((value ?? 0) * 100).round()} %'
                    : null,
              ),
              if (progress.cancelable && !_cancelRequested)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _cancelRequested = true),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancelar'),
                  ),
                ),
              if (_cancelRequested)
                Text(
                  'Cancelando después de esta operación…',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String? _artworkUrl(Map<String, dynamic> value) {
    String? read(dynamic candidate) {
      if (candidate is String && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
      if (candidate is List) {
        for (final item in candidate) {
          final url = read(item);
          if (url != null) return url;
        }
      }
      if (candidate is Map) {
        final map = _asMap(candidate);
        for (final key in ['url', 'src', 'thumbnail', 'image']) {
          final url = read(map[key]);
          if (url != null) return url;
        }
      }
      return null;
    }

    for (final key in [
      'thumbnail',
      'thumbnail_url',
      'artwork_url',
      'artwork',
      'cover_url',
      'cover',
      'image',
      'thumbnails',
    ]) {
      final url = read(value[key]);
      if (url != null) return url;
    }
    return null;
  }

  String _artistOf(Map<String, dynamic> track) {
    final artist = track['artist'];
    if (artist is Map) {
      return (_asMap(artist)['name'] ?? _asMap(artist)['title'] ?? '')
          .toString();
    }
    if (artist is List) return artist.map((value) => '$value').join(', ');
    return (artist ?? track['channel'] ?? track['uploader'] ?? '').toString();
  }

  String _albumOf(Map<String, dynamic> track) {
    final album = track['album'] ?? track['album_title'];
    if (album is Map) {
      return (_asMap(album)['title'] ?? _asMap(album)['name'] ?? '').toString();
    }
    return album?.toString() ?? '';
  }

  String _fileTitle(RemoteFile file) => file.path
      .split(RegExp(r'[/\\]'))
      .last
      .replaceAll(
        RegExp(r'\.(mp3|webm|m4a|wav|flac|ogg)$', caseSensitive: false),
        '',
      );

  Map<String, dynamic>? _trackFromFile(RemoteFile file) {
    final filename = _normalizeName(_fileTitle(file));
    if (filename.isEmpty) return null;
    for (final track in _allLibraryTracks) {
      final title = _normalizeName(track['title']?.toString() ?? '');
      if (title.isNotEmpty &&
          (filename.contains(title) || title.contains(filename))) {
        return track;
      }
    }
    return null;
  }

  Map<String, dynamic> _trackForFile(RemoteFile file) =>
      _trackFromFile(file) ??
      <String, dynamic>{
        'id': file.path,
        'title': _fileTitle(file),
        'path': file.path,
        'localPath': file.path,
        'url': file.path,
        'downloaded': true,
      };

  _LibraryEntry _downloadEntry(RemoteFile file) {
    final track = _trackFromFile(file);
    return _LibraryEntry(
      kind: _LibraryEntryKind.download,
      id: file.path,
      title: track?['title']?.toString() ?? _fileTitle(file),
      type: 'Download',
      meta: file.sizeLabel,
      artworkUrl: track == null ? null : _artworkUrl(track),
      track: _trackForFile(file),
      file: file,
      verified: track?['verified'] == true,
      explicit: track?['explicit'] == true,
    );
  }

  _LibraryEntry _playlistEntry(Map<String, dynamic> playlist) {
    final id = playlist['id']?.toString() ?? '';
    final extra = _extras[id];
    final tracks = _tracksByPlaylist[id] ?? const <Map<String, dynamic>>[];
    // La semilla declara `owner` y `track_count`; los extras sólo completan
    // el dato cuando la fuente no lo trae.
    final owner = playlist['owner']?.toString().trim() ?? '';
    final total =
        _asNum(playlist['track_count'])?.toInt() ??
        extra?.total ??
        tracks.length;
    final kind = (playlist['kind'] ?? playlist['type'] ?? '')
        .toString()
        .toLowerCase();
    final isAuto =
        playlist['is_auto'] == true ||
        playlist['auto'] == true ||
        playlist['is_mix'] == true ||
        kind.contains('auto');
    return _LibraryEntry(
      kind: _LibraryEntryKind.playlist,
      id: id,
      title: playlist['title']?.toString() ?? 'Playlist',
      type: isAuto ? 'Auto playlist' : 'Playlist',
      meta: isAuto
          ? ''
          : <String>[
              if (owner.isNotEmpty) owner,
              '$total ${total == 1 ? 'track' : 'tracks'}',
            ].join(' · '),
      artworkUrl: _artworkUrl(playlist),
      playlist: playlist,
      tracks: tracks,
    );
  }

  _LibraryEntry _songEntry(Map<String, dynamic> track) {
    final artist = _artistOf(track);
    final duration = _formatDuration(
      track['duration_secs'] ?? track['duration'],
    );
    return _LibraryEntry(
      kind: _LibraryEntryKind.song,
      id: track['id']?.toString() ?? track['url']?.toString() ?? '',
      title: track['title']?.toString() ?? 'Sin título',
      type: 'Song',
      meta: <String>[
        if (artist.isNotEmpty) artist,
        if (duration.isNotEmpty) duration,
      ].join(' · '),
      artworkUrl: _artworkUrl(track),
      track: track,
      verified: track['verified'] == true,
      explicit: track['explicit'] == true,
    );
  }

  List<_LibraryEntry> _albumEntries(List<Map<String, dynamic>> source) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final track in source) {
      final album = _albumOf(track).trim();
      if (album.isNotEmpty) (groups[album] ??= []).add(track);
    }
    return groups.entries.map((group) {
      final artwork = group.value
          .map(_artworkUrl)
          .whereType<String>()
          .firstOrNull;
      return _LibraryEntry(
        kind: _LibraryEntryKind.album,
        id: 'album:${group.key.toLowerCase()}',
        title: group.key,
        type: 'Album',
        meta:
            '${group.value.length} '
            '${group.value.length == 1 ? 'song' : 'songs'}',
        artworkUrl: artwork,
        tracks: group.value,
      );
    }).toList();
  }

  List<_LibraryEntry> _artistEntries(List<Map<String, dynamic>> source) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final track in source) {
      final artist = _artistOf(track).trim();
      if (artist.isNotEmpty) (groups[artist] ??= []).add(track);
    }
    return groups.entries.map((group) {
      final artwork = group.value
          .map(_artworkUrl)
          .whereType<String>()
          .firstOrNull;
      final subscribers = _subscriberLabel(group.value);
      return _LibraryEntry(
        kind: _LibraryEntryKind.artist,
        id: 'artist:${group.key.toLowerCase()}',
        title: group.key,
        type: 'Artist',
        meta: subscribers.isNotEmpty
            ? subscribers
            : '${group.value.length} '
                  '${group.value.length == 1 ? 'song' : 'songs'}',
        artworkUrl: artwork,
        tracks: group.value,
      );
    }).toList();
  }

  List<Map<String, dynamic>> _tracksForCollection(_LibraryEntry entry) {
    final tracks = _allLibraryTracks;
    final filtered = switch (entry.kind) {
      _LibraryEntryKind.album =>
        tracks.where((track) => _albumOf(track) == entry.title).toList(),
      _LibraryEntryKind.artist =>
        tracks.where((track) => _artistOf(track) == entry.title).toList(),
      _ => entry.tracks,
    };
    return filtered.isEmpty ? entry.tracks : filtered;
  }

  List<_LibraryEntry> _activityEntries() {
    final allTracks = _allLibraryTracks;
    final visibleTracks = _visibleTracks(allTracks);
    final songTracks = allTracks.isEmpty
        ? _visibleTracks(_files.map(_trackForFile).toList())
        : visibleTracks;
    final songs = songTracks.map(_songEntry).toList();
    final playlists = _visiblePlaylists().map(_playlistEntry).toList();
    return switch (_tab) {
      LibraryTab.downloads => _files.map(_downloadEntry).toList(),
      LibraryTab.mixes => playlists,
      LibraryTab.songs => songs,
      LibraryTab.albums => _albumEntries(visibleTracks),
      LibraryTab.artists => _artistEntries(visibleTracks),
      null => <_LibraryEntry>[
        ...playlists,
        ..._albumEntries(visibleTracks),
        ..._artistEntries(visibleTracks),
        ...songs,
      ].take(60).toList(),
    };
  }

  /// Detalle de playlist de la captura 4: ruta propia, desacoplada del panel
  /// de edición/reordenación que sigue disponible desde el menú «Editar».
  void _openPlaylistDetail(_LibraryEntry entry) {
    final playlist = entry.playlist;
    if (playlist == null) {
      if (entry.id.isNotEmpty) {
        _openPlaylist(entry.id);
      } else {
        _message('Esta playlist todavía no tiene un detalle disponible.');
      }
      return;
    }
    unawaited(
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PlaylistDetailScreen(
            settings: widget.settings,
            playlist: playlist,
          ),
        ),
      ),
    );
  }

  void _openEntry(_LibraryEntry entry) {
    switch (entry.kind) {
      case _LibraryEntryKind.playlist:
        _openPlaylistDetail(entry);
      case _LibraryEntryKind.album || _LibraryEntryKind.artist:
        setState(() => _collectionDetail = entry);
      case _LibraryEntryKind.song:
        final track = entry.track;
        if (track != null) {
          selectTrack(track);
          requestPlayback(track);
        }
      case _LibraryEntryKind.download:
        final track = entry.track;
        if ((track?['id']?.toString() ?? '').isNotEmpty) {
          selectTrack(track!);
          requestPlayback(track);
        } else {
          _message('${entry.title} está disponible en Descargas.');
        }
    }
  }

  Future<void> _showPlaylistExportSheet(Map<String, dynamic> playlist) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              minTileHeight: context.metrics.touchTarget,
              leading: const Icon(Icons.code),
              title: const Text('Exportar JSON'),
              onTap: () => Navigator.pop(sheetContext, 'json'),
            ),
            ListTile(
              minTileHeight: context.metrics.touchTarget,
              leading: const Icon(Icons.playlist_play),
              title: const Text('Exportar M3U'),
              onTap: () => Navigator.pop(sheetContext, 'm3u'),
            ),
            ListTile(
              minTileHeight: context.metrics.touchTarget,
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Exportar biblioteca portable'),
              subtitle: const Text('JSON + M3U8 de la biblioteca local'),
              onTap: () => Navigator.pop(sheetContext, 'portable'),
            ),
            ListTile(
              minTileHeight: context.metrics.touchTarget,
              leading: const Icon(Icons.save_alt),
              title: const Text('Guardar en la biblioteca'),
              onTap: () => Navigator.pop(sheetContext, 'files'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'portable') {
      await _exportPortableLibrary();
    } else if (choice == 'files') {
      await _exportPlaylistFiles(playlist: playlist);
    } else {
      await _exportPlaylistText(choice, playlist: playlist);
    }
  }

  Future<void> _onPlaylistAction(
    _PlaylistAction action,
    _LibraryEntry entry,
  ) async {
    switch (action) {
      case _PlaylistAction.import:
        await _showImportSheet();
      case _PlaylistAction.open:
        _openPlaylistDetail(entry);
      case _PlaylistAction.edit:
        if (entry.id.isNotEmpty) await _openPlaylist(entry.id);
      case _PlaylistAction.export:
        final playlist = entry.playlist;
        if (playlist != null) await _showPlaylistExportSheet(playlist);
    }
  }

  Widget _entryMenu(_LibraryEntry entry) {
    if (entry.kind == _LibraryEntryKind.playlist) {
      return PopupMenuButton<_PlaylistAction>(
        tooltip: 'Acciones de ${entry.title}',
        onSelected: (action) => _onPlaylistAction(action, entry),
        itemBuilder: (context) => const [
          PopupMenuItem(
            value: _PlaylistAction.import,
            child: ListTile(
              leading: Icon(Icons.add),
              title: Text('Importar'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: _PlaylistAction.open,
            child: ListTile(
              leading: Icon(Icons.open_in_new),
              title: Text('Abrir'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: _PlaylistAction.edit,
            child: ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text('Editar'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: _PlaylistAction.export,
            child: ListTile(
              leading: Icon(Icons.ios_share),
              title: Text('Exportar'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      );
    }
    if (entry.kind == _LibraryEntryKind.song && entry.track != null) {
      final track = entry.track!;
      return PopupMenuButton<_TrackAction>(
        tooltip: 'Acciones de ${entry.title}',
        onSelected: (action) => _openTrackSheet(action, track),
        itemBuilder: (context) => [
          for (final action in _TrackAction.values)
            PopupMenuItem<_TrackAction>(
              value: action,
              child: Row(
                children: [
                  Icon(action.icon, size: 18),
                  const SizedBox(width: 8),
                  Text(action.label),
                ],
              ),
            ),
        ],
      );
    }
    return PopupMenuButton<String>(
      tooltip: 'Acciones de ${entry.title}',
      onSelected: (action) {
        if (action == 'options') {
          final track = entry.track;
          if (track != null) unawaited(_showTrackOptions(track));
        } else if (action == 'import') {
          _showImportSheet();
        } else {
          _openEntry(entry);
        }
      },
      itemBuilder: (context) => [
        if (entry.track != null)
          const PopupMenuItem(value: 'options', child: Text('Opciones')),
        const PopupMenuItem(value: 'open', child: Text('Abrir')),
        const PopupMenuItem(value: 'import', child: Text('Importar')),
      ],
    );
  }

  void _showRecentActivity() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _tab = null;
      _searchOpen = false;
      _collectionDetail = null;
    });
    _load();
  }

  void _toggleSearch() {
    if (_searchOpen) {
      _searchDebounce?.cancel();
      _searchController.clear();
      setState(() => _searchOpen = false);
      _load();
      return;
    }
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) =>
      JuicyAppearanceScope(child: _buildContent(context));

  Widget _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    if (_playlistDetail != null) return _buildPlaylistDetail(theme);
    if (_collectionDetail != null) return _buildCollectionDetail(theme);
    if (_tagTracks != null) return _buildTagTracks(theme);

    int? visibleCount;
    int? totalCount;
    if (_query.isNotEmpty) {
      final playlists = _visiblePlaylistsFromSearch();
      final tracks = _visibleTracks(_searchTracks);
      visibleCount = playlists.length + tracks.length + _searchTags.length;
      totalCount =
          _searchPlaylists.length + _searchTracks.length + _searchTags.length;
    }
    final entries = _activityEntries();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(theme),
            if (_progress != null) _progressCard(theme),
            AnimatedSize(
              duration: context.motionDuration(context.motion.fast),
              curve: context.motion.easeOut,
              child: _searchOpen
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: JuicySearchField(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        hintText: 'Buscar en tu biblioteca…',
                        onChanged: (_) => _onSearchChanged(),
                        onClear: () {
                          _searchDebounce?.cancel();
                          _searchController.clear();
                          _load();
                        },
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            if (_query.isEmpty) _buildTypeChips(theme),
            if (_filters.isActive)
              _filterRow(visible: visibleCount, total: totalCount),
            _buildActivityHeading(theme),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: _buildBody(theme, entries),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showImportSheet,
        tooltip: 'Nuevo: importar música',
        backgroundColor: theme.colorScheme.inverseSurface,
        foregroundColor: theme.colorScheme.onInverseSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.metrics.buttonRadius),
        ),
        icon: const Icon(Icons.add),
        label: const Text('New'),
      ),
    );
  }

  Widget _headerIcon({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon, color: context.colors.onSurface),
    style: IconButton.styleFrom(
      minimumSize: Size.square(context.metrics.touchTarget),
      maximumSize: Size.square(context.metrics.touchTarget),
    ),
  );

  Widget _buildHeader(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Library',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineLarge?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
          _headerIcon(
            tooltip: 'Actividad reciente',
            icon: Icons.history_rounded,
            onPressed: _showRecentActivity,
          ),
          _headerIcon(
            tooltip: _searchOpen ? 'Cerrar búsqueda' : 'Buscar en Library',
            icon: _searchOpen ? Icons.close_rounded : Icons.search_rounded,
            onPressed: _toggleSearch,
          ),
          _headerIcon(
            tooltip: 'Filtrar biblioteca',
            icon: Icons.tune_rounded,
            onPressed: _openFilters,
          ),
          Semantics(
            button: true,
            label: 'Ajustes',
            child: IconButton(
              tooltip: 'Ajustes',
              onPressed: () => openSettings(context, widget.settings),
              icon: CircleAvatar(
                radius: context.metrics.touchTarget / 2,
                backgroundColor: scheme.primaryContainer,
                child: Icon(
                  Icons.person_rounded,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              style: IconButton.styleFrom(
                minimumSize: Size.square(context.metrics.touchTarget),
                maximumSize: Size.square(context.metrics.touchTarget),
                padding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Pestañas en una sola fila deslizable, de altura constante y sin barra
  /// visible. El margen final evita que la última capsulilla quede pegada
  /// al borde; los colores oscuros mantienen el contraste alto.
  Widget _buildTypeChips(ThemeData theme) {
    const tabs = <(LibraryTab, String)>[
      (LibraryTab.downloads, 'Downloads'),
      (LibraryTab.mixes, 'Playlists'),
      (LibraryTab.songs, 'Songs'),
      (LibraryTab.albums, 'Albums'),
      (LibraryTab.artists, 'Artists'),
    ];
    final scheme = theme.colorScheme;
    final m = context.metrics;
    return JuicyChipRail(
      spacing: m.grid,
      padding: EdgeInsets.fromLTRB(m.margin, m.grid / 2, m.lg, m.grid / 2),
      semanticsLabel: 'Tipos de biblioteca',
      children: <Widget>[
        for (final (tab, label) in tabs)
          JuicyRailItem(
            child: ChoiceChip(
              label: Text(label),
              selected: _tab == tab,
              showCheckmark: false,
              onSelected: (value) => setState(() => _tab = value ? tab : null),
              backgroundColor: scheme.surfaceContainerHigh,
              selectedColor: scheme.primaryContainer,
              side: BorderSide(color: scheme.outlineVariant),
              labelStyle: theme.textTheme.labelLarge?.copyWith(
                color: _tab == tab
                    ? scheme.onPrimaryContainer
                    : scheme.onSurface,
                fontWeight: _tab == tab ? FontWeight.w600 : FontWeight.w500,
              ),
              padding: EdgeInsets.symmetric(horizontal: m.xs + m.grid / 2),
              materialTapTargetSize: MaterialTapTargetSize.padded,
            ),
          ),
      ],
    );
  }

  Widget _buildActivityHeading(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          InkWell(
            onTap: _query.isEmpty ? _showRecentActivity : null,
            borderRadius: BorderRadius.circular(context.metrics.cardRadius),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _query.isEmpty ? 'Recent activity' : 'Search results',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_query.isEmpty)
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
          const Spacer(),
          if (_query.isEmpty)
            IconButton(
              tooltip: _isGrid ? 'Ver como lista' : 'Ver como cuadrícula',
              onPressed: () => setState(() => _isGrid = !_isGrid),
              icon: Icon(
                _isGrid ? Icons.view_list_rounded : Icons.grid_view_rounded,
              ),
              style: IconButton.styleFrom(
                minimumSize: Size.square(context.metrics.touchTarget),
                foregroundColor: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(ThemeData theme, List<_LibraryEntry> entries) {
    final m = context.metrics;
    if (_error != null) {
      return _scrollableEmpty(
        _empty(
          theme,
          Icons.cloud_off,
          _error!,
          ctaLabel: 'Reintentar',
          cta: _load,
        ),
      );
    }
    if (_loading &&
        _playlists.isEmpty &&
        _files.isEmpty &&
        _catalogTracks.isEmpty &&
        _searchTracks.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_query.isNotEmpty) {
      final playlists = _visiblePlaylistsFromSearch();
      final tracks = _visibleTracks(_searchTracks);
      final tags = _searchTags.whereType<Map<String, dynamic>>().toList();
      if (playlists.isEmpty && tracks.isEmpty && tags.isEmpty) {
        return _scrollableEmpty(
          _empty(
            theme,
            Icons.search_off,
            'No encontramos nada para "$_query"',
            ctaLabel: 'Limpiar búsqueda',
            cta: () {
              _searchController.clear();
              _load();
            },
          ),
        );
      }
      return ListView(
        padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, 96),
        children: [
          if (playlists.isNotEmpty) ...[
            _sectionTitle(theme, 'Playlists'),
            ...playlists.map((p) => _playlistCard(p, theme)),
            SizedBox(height: m.xs),
          ],
          if (tracks.isNotEmpty) ...[
            _sectionTitle(theme, 'Canciones'),
            ...tracks.map((t) => _trackTile(t, theme)),
            SizedBox(height: m.xs),
          ],
          if (tags.isNotEmpty) ...[
            _sectionTitle(theme, 'Etiquetas'),
            Padding(
              padding: EdgeInsets.only(bottom: m.xs),
              child: TagChipList(
                entries: tagEntries(tags),
                onTap: (tag) => _openTag(tag.raw),
              ),
            ),
          ],
        ],
      );
    }

    if (entries.isEmpty) {
      final hasFilters = _filters.isActive;
      final emptyText = switch (_tab) {
        LibraryTab.downloads => 'Aún no hay descargas en tu biblioteca.',
        LibraryTab.mixes => 'Aún no tienes playlists. Importa la primera.',
        LibraryTab.songs => 'Aún no hay canciones en tu biblioteca.',
        LibraryTab.albums => 'No encontramos álbumes con estos datos.',
        LibraryTab.artists => 'No encontramos artistas con estos datos.',
        null => 'Tu actividad reciente aparecerá aquí.',
      };
      return _scrollableEmpty(
        _empty(
          theme,
          hasFilters
              ? Icons.filter_alt_off_outlined
              : Icons.library_music_outlined,
          hasFilters ? 'Nada cumple estos filtros.' : emptyText,
          ctaLabel: hasFilters ? 'Limpiar filtros' : '+ New',
          cta: hasFilters ? _clearFilters : _showImportSheet,
        ),
      );
    }

    return AnimatedSwitcher(
      duration: context.motionDuration(context.motion.fast),
      switchInCurve: context.motion.easeOut,
      switchOutCurve: context.motion.easeInOut,
      child: _isGrid ? _activityGrid(entries) : _activityList(entries),
    );
  }

  Widget _scrollableEmpty(Widget child) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: child,
      ),
    ),
  );

  Widget _activityList(List<_LibraryEntry> entries) => ListView.separated(
    key: ValueKey('activity-list-${_tab?.name ?? 'recent'}'),
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 4, 8, 96),
    itemCount: entries.length,
    separatorBuilder: (_, _) => const SizedBox(height: 4),
    itemBuilder: (context, index) => _activityRow(entries[index]),
  );

  /// Punto de estado en un hueco fijo y alineado al final de la fila, antes
  /// del menú: las señales reales del índice (`LocalLibrary.statusFacts` →
  /// `LocalLibraryIndex.factsOf` → `localTrackStatus`) deciden el color, con
  /// degradación a `missing` si la BD no abre. Se reserva aunque la entrada
  /// no sea una pista, para que todas las filas queden alineadas; el punto
  /// nunca comparte la línea de metadatos ni parte el subtítulo.
  Widget? _entryStatusDot(_LibraryEntry entry) {
    final track = entry.track;
    if (track == null) return null;
    return LocalStatusDotSlot(
      trackId: track['id']?.toString() ?? entry.id,
    );
  }

  Widget _localStatusDot(_LibraryEntry entry) {
    final m = context.metrics;
    return SizedBox(
      width: m.touchTarget * 2,
      height: m.touchTarget,
      child: Align(
        alignment: Alignment.centerRight,
        child: _entryStatusDot(entry),
      ),
    );
  }

  /// Abre el modal de opciones de la pista sin implementarlo aquí.
  Future<void> _showTrackOptions(Map<String, dynamic> track) =>
      TrackOptionsSheet.show(
        context,
        api: widget.settings.api,
        track: track,
        onChanged: _load,
      );

  /// Insignias ✓ (verificado) y E (explícito) cuando la pista las declara.
  Widget _entryBadges(_LibraryEntry entry) {
    if (!entry.verified && !entry.explicit) return const SizedBox.shrink();
    final scheme = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (entry.verified)
          Padding(
            padding: EdgeInsets.only(right: context.metrics.xxs / 2),
            child: Semantics(
              label: 'Verificado',
              child: Icon(
                Icons.verified,
                size: context.metrics.sm,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        if (entry.explicit)
          Padding(
            padding: EdgeInsets.only(right: context.metrics.xxs / 2),
            child: Semantics(
              label: 'Contenido explícito',
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(context.metrics.xxs / 2),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.metrics.xxs / 2,
                  ),
                  child: Text(
                    'E',
                    style: context.type.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _activityRow(_LibraryEntry entry) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      button: true,
      label: 'Abrir ${entry.title}, ${entry.subtitle}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openEntry(entry),
          onLongPress: entry.track == null
              ? null
              : () => unawaited(_showTrackOptions(entry.track!)),
          borderRadius: BorderRadius.circular(context.metrics.cardRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 80),
            child: Row(
              children: [
                JuicyArtwork(
                  url: entry.artworkUrl,
                  size: 64,
                  borderRadius: BorderRadius.circular(GeneratedTokens.radius['m']!),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _entryBadges(entry),
                          Flexible(
                            child: Text(
                              entry.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _localStatusDot(entry),
                _entryMenu(entry),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _activityGrid(List<_LibraryEntry> entries) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1100
          ? 6
          : constraints.maxWidth >= 850
          ? 5
          : constraints.maxWidth >= 650
          ? 4
          : constraints.maxWidth >= 440
          ? 3
          : 2;
      final itemWidth =
          (constraints.maxWidth - 32 - (columns - 1) * 16) / columns;
      final textScale = MediaQuery.textScalerOf(context).scale(12) / 12;
      final footerHeight = 88 * textScale;
      return GridView.builder(
        key: ValueKey('activity-grid-${_tab?.name ?? 'recent'}'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 16,
          mainAxisSpacing: 20,
          childAspectRatio: itemWidth / (itemWidth + footerHeight),
        ),
        itemCount: entries.length,
        itemBuilder: (context, index) => _activityGridCard(entries[index]),
      );
    },
  );

  Widget _activityGridCard(_LibraryEntry entry) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(12) / 12;
    return Semantics(
      container: true,
      button: true,
      label: 'Abrir ${entry.title}, ${entry.subtitle}',
      child: InkWell(
        onTap: () => _openEntry(entry),
        onLongPress: entry.track == null
            ? null
            : () => unawaited(_showTrackOptions(entry.track!)),
        borderRadius: BorderRadius.circular(context.metrics.cardRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: <Widget>[
                  LayoutBuilder(
                    builder: (context, constraints) => JuicyArtwork(
                      url: entry.artworkUrl,
                      size: constraints.maxWidth,
                      borderRadius: BorderRadius.circular(
                        context.metrics.cardRadius,
                      ),
                    ),
                  ),
                  // Esquina fija de la carátula: mismo tamaño y posición que
                  // en las tarjetas del Inicio, sin recortar el subtítulo.
                  Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: EdgeInsets.all(context.metrics.grid),
                      child: _entryStatusDot(entry),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: context.metrics.touchTarget * textScale,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        entry.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: context.metrics.touchTarget,
                    height: context.metrics.touchTarget,
                    child: _entryMenu(entry),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                _entryBadges(entry),
                Flexible(
                  child: Text(
                    entry.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                // El dot va en la esquina de la carátula: la línea del
                // subtítulo conserva todo su espacio en la cuadrícula.
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _visiblePlaylistsFromSearch() {
    final lists = _searchPlaylists.whereType<Map<String, dynamic>>().toList();
    if (_filters.downloaded) {
      return lists.where((p) {
        final extra = _extras[p['id']?.toString()];
        return extra == null || extra.downloaded > 0;
      }).toList();
    }
    if (_filters.unanalyzed) {
      return lists.where((p) {
        final extra = _extras[p['id']?.toString()];
        return extra == null || extra.bpmMin == null;
      }).toList();
    }
    return lists;
  }

  Widget _sectionTitle(ThemeData theme, String text) => Padding(
    padding: EdgeInsets.only(bottom: context.metrics.xs),
    child: Text(
      text,
      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  Widget _playlistCard(dynamic value, ThemeData theme) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: _activityRow(_playlistEntry(_asMap(value))),
  );

  Widget _empty(
    ThemeData theme,
    IconData icon,
    String text, {
    String? ctaLabel,
    VoidCallback? cta,
  }) {
    final scheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                ),
                Icon(icon, size: 44, color: scheme.onPrimaryContainer),
              ],
            ),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
            if (cta != null && ctaLabel != null) ...[
              const SizedBox(height: 14),
              FilledButton(onPressed: cta, child: Text(ctaLabel)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCollectionDetail(ThemeData theme) {
    final entry = _collectionDetail!;
    final allTracks = _tracksForCollection(entry);
    final tracks = _visibleTracks(allTracks);
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => setState(() => _collectionDetail = null),
        ),
        title: Row(
          children: [
            JuicyArtwork(
              url: entry.artworkUrl,
              size: 40,
              borderRadius: BorderRadius.circular(GeneratedTokens.radius['s']!),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _filterRow(visible: tracks.length, total: allTracks.length),
            Expanded(
              child: tracks.isEmpty
                  ? _empty(
                      theme,
                      Icons.music_off,
                      'Ninguna canción cumple estos filtros.',
                      ctaLabel: 'Limpiar filtros',
                      cta: _clearFilters,
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: tracks
                          .map((track) => _trackTile(track, theme))
                          .toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaylistDetail(ThemeData theme) {
    final detail = _playlistDetail!;
    final id = detail['id']?.toString() ?? '';
    final allTracks = (detail['tracks'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final tracks = _visibleTracks(allTracks);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(detail['title']?.toString() ?? 'Playlist', maxLines: 1),
        leading: BackButton(
          onPressed: () => setState(() => _playlistDetail = null),
        ),
        actions: [
          IconButton(
            tooltip: 'Sincronizar',
            icon: const Icon(Icons.sync),
            onPressed: _syncPlaylist,
          ),
          IconButton(
            tooltip: 'Vigilar nuevas canciones',
            icon: const Icon(Icons.visibility_outlined),
            onPressed: _watchPlaylist,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_progress != null) _progressCard(theme),
            _filterRow(visible: tracks.length, total: allTracks.length),
            JuicyChipRail(
              spacing: context.metrics.grid,
              semanticsLabel: 'Acciones de la playlist',
              children: <Widget>[
                JuicyRailItem(
                  child: OutlinedButton.icon(
                    onPressed: () => _exportPlaylistText('json'),
                    icon: const Icon(Icons.code, size: 16),
                    label: const Text('JSON'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                ),
                JuicyRailItem(
                  child: OutlinedButton.icon(
                    onPressed: () => _exportPlaylistText('m3u'),
                    icon: const Icon(Icons.playlist_play, size: 16),
                    label: const Text('M3U'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                ),
                JuicyRailItem(
                  child: OutlinedButton.icon(
                    onPressed: _exportPlaylistFiles,
                    icon: const Icon(Icons.save_alt, size: 16),
                    label: const Text('Guardar'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                ),
                JuicyRailItem(
                  child: OutlinedButton.icon(
                    onPressed: _refreshMetrics,
                    icon: const Icon(Icons.analytics_outlined, size: 16),
                    label: const Text('Métricas'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                ),
                JuicyRailItem(
                  child: OutlinedButton.icon(
                    onPressed: _generateAutoTags,
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text('Auto etiquetas'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                ),
                JuicyRailItem(
                  child: OutlinedButton.icon(
                    onPressed: _restoreOrder,
                    icon: const Icon(Icons.restore, size: 16),
                    label: const Text('Restaurar orden original'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
              child: Row(
                children: [
                  Icon(
                    Icons.swap_vert,
                    size: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Arrastra o usa las flechas · el orden se guarda solo',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: tracks.isEmpty
                  ? _empty(
                      theme,
                      Icons.music_off,
                      allTracks.isEmpty
                          ? 'Esta playlist aún no tiene canciones.'
                          : 'Ninguna canción cumple estos filtros.',
                      ctaLabel: allTracks.isEmpty
                          ? 'Sincronizar playlist'
                          : 'Limpiar filtros',
                      cta: allTracks.isEmpty ? _syncPlaylist : _clearFilters,
                    )
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: tracks.length,
                      onReorderItem: (oldIndex, newIndex) => _reorderVisible(
                        id,
                        allTracks,
                        tracks,
                        oldIndex,
                        newIndex,
                      ),
                      itemBuilder: (context, index) {
                        final track = tracks[index];
                        final fullIndex = allTracks.indexWhere(
                          (t) => t['id'] == track['id'],
                        );
                        return _trackTile(
                          track,
                          theme,
                          key: ValueKey('${track['id']}-$index'),
                          reorderable: true,
                          onMoveUp: fullIndex > 0
                              ? () => _moveTrack(id, fullIndex, -1)
                              : null,
                          onMoveDown:
                              fullIndex >= 0 && fullIndex < allTracks.length - 1
                              ? () => _moveTrack(id, fullIndex, 1)
                              : null,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTagTracks(ThemeData theme) {
    final tracks = _visibleTracks(_tagTracks!);
    final allTracks = _tagTracks!.whereType<Map<String, dynamic>>().toList();
    return Scaffold(
      appBar: AppBar(
        title: Text('Etiqueta: ${_lastTag ?? ''}'),
        leading: BackButton(onPressed: () => setState(() => _tagTracks = null)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _filterRow(visible: tracks.length, total: allTracks.length),
            Expanded(
              child: tracks.isEmpty
                  ? _empty(
                      theme,
                      Icons.music_off,
                      'No hay canciones con esta etiqueta que cumplan los filtros.',
                      ctaLabel: 'Limpiar filtros',
                      cta: _clearFilters,
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: tracks
                          .map((t) => _trackTile(t, theme))
                          .toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
