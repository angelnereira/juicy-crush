import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/appearance.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/selected_track.dart';
import '../widgets/track_editor_sheet.dart';

enum LibraryTab { mixes, songs, tags }

enum _TrackAction { details, lyrics, tags, metrics }

extension _TrackActionX on _TrackAction {
  String get label => switch (this) {
        _TrackAction.details => 'Editar detalles',
        _TrackAction.lyrics => 'Letra',
        _TrackAction.tags => 'Etiquetas',
        _TrackAction.metrics => 'Métricas',
      };

  IconData get icon => switch (this) {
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
String _normalizeName(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .trim();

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
) =>
    (
      manual: entries.where((e) => !e.auto).toList(),
      auto: entries.where((e) => e.auto).toList(),
    );

/// Agrupa por categoría cuando las etiquetas la aportan.
Map<String?, List<TagEntry>> groupByCategory(List<TagEntry> entries) {
  final groups = <String?, List<TagEntry>>{};
  for (final entry in entries) {
    final category = entry.category;
    final key =
        category == null || category.trim().isEmpty ? null : category;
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
    final background =
        tag.auto ? scheme.tertiaryContainer : scheme.surfaceContainerHighest;
    final labelStyle = TextStyle(
      fontSize: 11,
      color: tag.auto ? scheme.onTertiaryContainer : scheme.onSurfaceVariant,
    );
    final border =
        BorderSide(color: tag.auto ? scheme.tertiary : scheme.outlineVariant);
    final avatar =
        Icon(tag.auto ? Icons.auto_awesome : Icons.label_outline, size: 14);
    final label = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: tag.label),
          if (tag.auto)
            TextSpan(
              text: '  auto',
              style: TextStyle(fontSize: 10, color: scheme.onTertiaryContainer),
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
            child: Wrap(
              spacing: m.xs,
              runSpacing: m.xxs,
              children: [
                for (final tag in group.value)
                  TagChip(tag: tag, onTap: () => onTap?.call(tag)),
              ],
            ),
          ),
        ],
        if (groups.auto.isNotEmpty) ...[
          heading('Automáticas', icon: Icons.auto_awesome, color: scheme.primary),
          Wrap(
            spacing: m.xs,
            runSpacing: m.xxs,
            children: [
              for (final tag in groups.auto)
                TagChip(tag: tag, onTap: () => onTap?.call(tag)),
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
  Timer? _searchDebounce;

  LibraryTab _tab = LibraryTab.mixes;
  bool _loading = false;
  String? _error;
  _ProgressState? _progress;

  List<dynamic> _playlists = [];
  List<RemoteFile> _files = [];
  List<dynamic> _tags = [];
  List<dynamic> _searchPlaylists = [];
  List<dynamic> _searchTracks = [];
  List<dynamic> _searchTags = [];

  Map<String, dynamic>? _playlistDetail;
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
      switch (_tab) {
        case LibraryTab.mixes:
          final data = await widget.settings.api.playlists();
          if (!mounted) return;
          setState(() {
            _playlists = data['playlists'] as List? ?? [];
          });
          await _loadPlaylistExtras();
        case LibraryTab.songs:
          final data = await widget.settings.api.files(dir: widget.settings.outDir);
          if (!mounted) return;
          setState(() {
            _files = (data['files'] as List? ?? [])
                .whereType<Map<String, dynamic>>()
                .map(
                  (f) => RemoteFile(
                    path: f['path']?.toString() ?? '',
                    size: f['size'] is int ? f['size'] : 0,
                  ),
                )
                .toList();
          });
        case LibraryTab.tags:
          final data = await widget.settings.api.tags();
          if (!mounted) return;
          setState(() {
            _tags = data['tags'] as List? ?? [];
          });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Duración, rango de BPM y estado de descarga de las tarjetas.
  Future<void> _loadPlaylistExtras() async {
    final playlists = _playlists.whereType<Map<String, dynamic>>().toList();
    if (playlists.isEmpty) return;
    final downloadedNames = <String>[];
    try {
      final data = await widget.settings.api.files(dir: widget.settings.outDir);
      for (final f in data['files'] as List? ?? []) {
        final name = _asMap(f)['path']?.toString() ?? '';
        final base = name.split('/').last.replaceAll(RegExp(r'\.mp3$', caseSensitive: false), '');
        final normalized = _normalizeName(base);
        if (normalized.isNotEmpty) downloadedNames.add(normalized);
      }
    } catch (_) {
      // El estado de descarga es opcional en la tarjeta.
    }
    final computed = <String, _PlaylistExtras>{};
    for (final p in playlists.take(24)) {
      final id = p['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final declared = _PlaylistExtras(
        total: _asNum(p['track_count'])?.toInt() ?? 0,
        downloaded: _asNum(p['downloaded_count'])?.toInt() ?? 0,
        bpmMin: _asNum(p['bpm_min']),
        bpmMax: _asNum(p['bpm_max']),
        duration: _formatLongDuration(p['duration_secs']),
      );
      if (declared.downloaded > 0 ||
          declared.bpmMin != null ||
          declared.duration != null) {
        computed[id] = declared;
        continue;
      }
      try {
        final detail = await widget.settings.api.playlist(id);
        final tracks = (detail['tracks'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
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
          total: tracks.length,
          downloaded: downloaded,
          bpmMin: bpms.isEmpty ? null : bpms.reduce((a, b) => a < b ? a : b),
          bpmMax: bpms.isEmpty ? null : bpms.reduce((a, b) => a > b ? a : b),
          duration: _formatLongDuration(seconds),
        );
      } catch (_) {
        computed[id] = declared;
      }
    }
    if (!mounted) return;
    setState(() {
      _extras
        ..clear()
        ..addAll(computed);
    });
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
    final pairs = await Future.wait(needed.map((t) async {
      final id = t['id']?.toString() ?? '';
      try {
        final info = await widget.settings.api.trackInfo(id);
        return MapEntry<String, _TrackMeta>(
          id,
          _TrackMeta(
            hasCues: (info['cue_points'] as List? ?? []).isNotEmpty,
            downloaded: (info['files'] as List? ?? []).isNotEmpty ||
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
    }));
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
    if (_query.isNotEmpty) {
      return _searchTracks.whereType<Map<String, dynamic>>().toList();
    }
    return const <Map<String, dynamic>>[];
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _openPlaylist(String id) async {
    try {
      final data = await widget.settings.api.playlist(id);
      if (!mounted) return;
      setState(() => _playlistDetail = data);
      await _preloadMeta(
        (data['tracks'] as List? ?? []).whereType<Map<String, dynamic>>().toList(),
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
      await _preloadMeta(_tagTracks!.whereType<Map<String, dynamic>>().toList());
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
    setState(() => _progress = _ProgressState('Actualizando métricas', 0, ids.length));
    try {
      final result = await widget.settings.api.refreshMetrics(ids: ids);
      if (!mounted) return;
      setState(() {
        _progress = _ProgressState('Actualizando métricas', ids.length, ids.length);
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
  Future<void> _exportPlaylistText(String format) async {
    final detail = _playlistDetail;
    final id = detail?['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      final text = await widget.settings.api.exportPlaylistText(id, format);
      final directory = await getApplicationDocumentsDirectory();
      final name = (detail?['title']?.toString() ?? 'playlist')
          .replaceAll(RegExp(r'[^\w\-]+'), '_');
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

  /// Pide al servidor que escriba los archivos de exportación.
  Future<void> _exportPlaylistFiles() async {
    final id = _playlistDetail?['id']?.toString() ?? '';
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
              Text('Importar', style: context.type.titleLarge),
              SizedBox(height: m.xs),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.playlist_play),
                title: const Text('Importar enlace de YouTube'),
                subtitle: const Text('Pega un enlace a una playlist o un mix'),
                onTap: () => Navigator.pop(context, 'playlist'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.link),
                title: const Text('Importar canción desde enlace'),
                subtitle: const Text('Un vídeo suelto de YouTube'),
                onTap: () => Navigator.pop(context, 'track'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.audio_file),
                title: const Text('Importar archivo local'),
                subtitle: const Text('Añade MP3 desde tu dispositivo'),
                onTap: () => Navigator.pop(context, 'files'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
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
      if (!mounted) return;
      setState(() {
        _progress = _ProgressState(
          'Importando archivos',
          i + 1,
          paths.length,
          cancelable: true,
        );
      });
    }
    await _load();
    if (!mounted) return;
    setState(() => _progress = null);
    _message(cancelled
        ? 'Importación cancelada. Se añadieron $imported archivos.'
        : failed == 0
            ? 'Importados $imported de ${paths.length}'
            : 'Importados $imported de ${paths.length}. Algunos archivos no se pudieron añadir.');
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
    var importedOk = false;
    setState(() {
      _progress = _ProgressState(
        'Importando playlist',
        0,
        1,
        cancelable: true,
      );
    });
    try {
      final data = await widget.settings.api.importPlaylist(
        url,
        title: title.isEmpty ? null : title,
      );
      if (!mounted) return;
      setState(() {
        _progress =
            _ProgressState('Importando playlist', 1, 1, cancelable: true);
      });
      await _load();
      final id = data['id']?.toString() ?? '';
      if (id.isNotEmpty) {
        await _openPlaylist(id);
      } else if (mounted) {
        setState(() => _playlistDetail = data);
      }
      importedOk = true;
      _message('Playlist importada');
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
    if (importedOk && !_cancelRequested) await _startAutoDownload(url);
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
    var importedOk = false;
    setState(() {
      _progress = _ProgressState(
        'Importando canción',
        0,
        1,
        cancelable: true,
      );
    });
    try {
      await widget.settings.api.importFoundTrack(
        url,
        title: title.isEmpty ? null : title,
      );
      if (!mounted) return;
      setState(() {
        _progress = _ProgressState('Importando canción', 1, 1, cancelable: true);
      });
      await _load();
      importedOk = true;
      _message('Canción añadida a tu biblioteca');
    } catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
    if (importedOk && !_cancelRequested) await _startAutoDownload(url);
  }

  /// Conecta la preferencia «Descarga automática» con la importación.
  /// Usa el endpoint existente `/download` y nunca toca credenciales.
  Future<void> _startAutoDownload(String url) async {
    await JuicyAppearance.instance.load();
    if (!JuicyAppearance.instance.autoDownload || _cancelRequested) return;
    if (!mounted) return;
    setState(() {
      _progress = _ProgressState(
        'Descarga automática',
        0,
        1,
        cancelable: true,
      );
    });
    try {
      await widget.settings.api.startDownload(<String, dynamic>{
        'urls': <String>[url],
        'quality': JuicyAppearance.instance.quality,
        'out_dir': widget.settings.outDir,
        'playlist_subdir': widget.settings.playlistSubdir,
        'jobs': widget.settings.jobs,
      });
      if (!mounted) return;
      setState(() {
        _progress =
            _ProgressState('Descarga automática', 1, 1, cancelable: true);
      });
      _message('Descarga automática iniciada');
    } catch (_) {
      _message(
        'La descarga automática no se pudo iniciar. '
        'Puedes iniciarla desde la playlist.',
      );
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _openTrackSheet(_TrackAction action, Map<String, dynamic> track) async {
    switch (action) {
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
            child: Wrap(
              spacing: m.xs,
              runSpacing: m.xxs,
              children: [
                for (final tag in split.manual)
                  TagChip(
                    tag: tag,
                    onDeleted: () => setSheetState(() => tags.remove(tag.name)),
                  ),
              ],
            ),
          ),
        ],
        if (split.auto.isNotEmpty) ...[
          heading('Automáticas',
              icon: Icons.auto_awesome, color: scheme.primary),
          Wrap(
            spacing: m.xs,
            runSpacing: m.xxs,
            children: [for (final tag in split.auto) TagChip(tag: tag)],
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
                Text('Etiquetas · $title',
                    style: Theme.of(context).textTheme.titleLarge,
                    maxLines: 2),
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
                                context.metrics.cardRadius),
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
                  Text('Métricas',
                      style: Theme.of(context).textTheme.titleLarge),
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
                    Text('Historial',
                        style: Theme.of(context).textTheme.titleSmall),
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
                        final refreshed =
                            await widget.settings.api.trackMetrics(id);
                        if (!mounted) return;
                        setSheetState(() {
                          current = _asMap(refreshed['current']);
                          history = (refreshed['history'] as List? ?? []).toList();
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
    final version = (track['version'] ??
            track['title_version'] ??
            track['subtitle'])
        ?.toString() ?? '';
    final artist = (track['artist'] ??
            track['channel'] ??
            track['playlist_title'])
        ?.toString() ?? '';

    final chips = <Widget>[];
    final bpm = _asNum(track['bpm']);
    if (bpm != null && bpm > 0) {
      chips.add(_metaChip(
        '${bpm.toStringAsFixed(bpm % 1 == 0 ? 0 : 1)} BPM',
      ));
    }
    final musicalKey = track['musical_key']?.toString() ?? '';
    if (musicalKey.isNotEmpty) chips.add(_metaChip(musicalKey));
    final duration = _formatDuration(track['duration_secs'] ?? track['duration']);
    if (duration.isNotEmpty) chips.add(_metaChip(duration));
    final cueCount = (track['cue_points'] as List? ?? []).length;
    if (cueCount > 0) {
      chips.add(_metaChip('$cueCount cues'));
    } else if (_trackMeta[id]?.hasCues == true) {
      chips.add(_metaChip('cues'));
    }
    if (track['downloaded'] == true || _trackMeta[id]?.downloaded == true) {
      chips.add(_metaChip('Descargada'));
    }
    final m = context.metrics;
    final tagGroups = splitTagEntries(
      tagEntries(track['tags'], track['auto_tags']),
    );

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
                Icon(Icons.drag_indicator,
                    size: 18, color: scheme.onSurfaceVariant),
                SizedBox(
                  width: 30,
                  height: 26,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: 'Subir',
                    icon: Icon(Icons.arrow_upward,
                        size: 18, color: scheme.onSurfaceVariant),
                    onPressed: onMoveUp,
                  ),
                ),
                SizedBox(
                  width: 30,
                  height: 26,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: 'Bajar',
                    icon: Icon(Icons.arrow_downward,
                        size: 18, color: scheme.onSurfaceVariant),
                    onPressed: onMoveDown,
                  ),
                ),
              ],
            ),
          ],
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(reorderable ? 4 : 12, 8, 4, 8),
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
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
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
                  if (chips.isNotEmpty) const SizedBox(height: 4),
                  if (chips.isNotEmpty)
                    Wrap(spacing: 6, runSpacing: 2, children: chips),
                  if (tagGroups.manual.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: m.xxs),
                      child: Wrap(
                        spacing: m.xs,
                        runSpacing: m.xxs / 2,
                        children: [
                          for (final tag in tagGroups.manual.take(3))
                            TagChip(tag: tag),
                          if (tagGroups.manual.length > 3)
                            _metaChip('+${tagGroups.manual.length - 3}'),
                        ],
                      ),
                    ),
                  if (tagGroups.auto.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: m.xxs),
                      child: Wrap(
                        spacing: m.xs,
                        runSpacing: m.xxs / 2,
                        children: [
                          for (final tag in tagGroups.auto.take(2))
                            TagChip(tag: tag),
                          if (tagGroups.auto.length > 2)
                            _metaChip('+${tagGroups.auto.length - 2} auto'),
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
            onPressed: () => selectTrack(track),
          ),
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
                label: '${progress.label}: ${progress.done} de ${progress.total}',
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

  @override
  Widget build(BuildContext context) =>
      JuicyAppearanceScope(child: _buildContent(context));

  Widget _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    final m = context.metrics;
    if (_playlistDetail != null) return _buildPlaylistDetail(theme);
    if (_tagTracks != null) return _buildTagTracks(theme);

    int? visibleCount;
    int? totalCount;
    if (_query.isNotEmpty) {
      final playlists = _visiblePlaylistsFromSearch();
      final tracks = _visibleTracks(_searchTracks);
      visibleCount = playlists.length + tracks.length + _searchTags.length;
      totalCount = _searchPlaylists.length +
          _searchTracks.length +
          _searchTags.length;
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(theme),
            if (_progress != null) _progressCard(theme),
            JuicySearchField(
              controller: _searchController,
              hintText: 'Buscar en tu biblioteca…',
              onChanged: (_) => _onSearchChanged(),
              onClear: () {
                _searchDebounce?.cancel();
                _searchController.clear();
                _load();
              },
            ),
            Divider(
              height: m.md,
              thickness: 1,
              indent: m.md,
              endIndent: m.md,
              color: theme.colorScheme.outlineVariant,
            ),
            if (_query.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: SegmentedButton<LibraryTab>(
                  segments: const [
                    ButtonSegment(
                      value: LibraryTab.mixes,
                      label: Text('Playlists'),
                      icon: Icon(Icons.queue_music),
                    ),
                    ButtonSegment(
                      value: LibraryTab.songs,
                      label: Text('Canciones'),
                      icon: Icon(Icons.audiotrack),
                    ),
                    ButtonSegment(
                      value: LibraryTab.tags,
                      label: Text('Etiquetas'),
                      icon: Icon(Icons.label),
                    ),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (values) {
                    setState(() => _tab = values.first);
                    _load();
                  },
                ),
              ),
            _filterRow(visible: visibleCount, total: totalCount),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: _buildBody(theme),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(context.metrics.cardRadius),
            child: Image.asset(
              'assets/images/logo.png',
              width: 44,
              height: 44,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Biblioteca',
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Ordena, enriquece y ten lista tu música',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _showImportSheet,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Importar'),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
    final m = context.metrics;
    if (_error != null) {
      return _empty(
        theme,
        Icons.cloud_off,
        _error!,
        ctaLabel: 'Reintentar',
        cta: _load,
      );
    }
    if (_loading &&
        _playlists.isEmpty &&
        _files.isEmpty &&
        _searchTracks.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_query.isNotEmpty) {
      final playlists = _visiblePlaylistsFromSearch();
      final tracks = _visibleTracks(_searchTracks);
      final tags = _searchTags.whereType<Map<String, dynamic>>().toList();
      if (playlists.isEmpty && tracks.isEmpty && tags.isEmpty) {
        return _empty(
          theme,
          Icons.search_off,
          'No encontramos nada para "$_query"',
          ctaLabel: 'Limpiar búsqueda',
          cta: () {
            _searchController.clear();
            _load();
          },
        );
      }
      return ListView(
        padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, m.xl),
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

    switch (_tab) {
      case LibraryTab.mixes:
        final playlists = _visiblePlaylists();
        if (playlists.isEmpty) {
          return _empty(
            theme,
            Icons.queue_music,
            _playlists.isEmpty
                ? 'Aún no tienes playlists. Importa la primera.'
                : 'Ninguna playlist cumple estos filtros.',
            ctaLabel: _playlists.isEmpty ? 'Importar playlist' : 'Limpiar filtros',
            cta: _playlists.isEmpty ? _importPlaylist : _clearFilters,
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: playlists.map((p) => _playlistCard(p, theme)).toList(),
        );
      case LibraryTab.songs:
        if (_files.isEmpty) {
          return _empty(
            theme,
            Icons.audiotrack,
            'Aún no hay archivos en tu biblioteca.',
            ctaLabel: 'Importar archivos',
            cta: _importLocalFiles,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: _files.length,
          separatorBuilder: (_, _) => const SizedBox(height: 4),
          itemBuilder: (context, index) {
            final file = _files[index];
            final name = file.path.split('/').last;
            return Card(
              color: theme.colorScheme.surfaceContainer,
              elevation: 0,
              child: ListTile(
                dense: true,
                leading: Icon(Icons.audiotrack,
                    color: theme.colorScheme.onSurfaceVariant),
                title: Text(name,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(file.sizeLabel),
              ),
            );
          },
        );
      case LibraryTab.tags:
        if (_tags.isEmpty) {
          return _empty(
            theme,
            Icons.label_outline,
            'Todavía no hay etiquetas.',
            ctaLabel: 'Ver playlists',
            cta: () => setState(() => _tab = LibraryTab.mixes),
          );
        }
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, m.xl),
          child: TagChipList(
            entries: tagEntries(_tags),
            onTap: (tag) => _openTag(tag.raw),
          ),
        );
    }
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
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  Widget _playlistCard(dynamic value, ThemeData theme) {
    final map = _asMap(value);
    final scheme = theme.colorScheme;
    final id = map['id']?.toString() ?? '';
    final extra = _extras[id];
    final isMix = map['is_mix'] == true ||
        (map['title']?.toString().toLowerCase().contains('mix') ?? false);
    final downloaded = extra?.downloadLabel ?? 'Descargas';
    final fully = extra?.fullyDownloaded ?? false;
    return Card(
      color: scheme.surfaceContainer,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.metrics.cardRadius),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(context.metrics.xs),
          child: Stack(
            alignment: Alignment.bottomRight,
            children: [
              JuicyArtwork(
                url: map['thumbnail']?.toString(),
                size: 48,
                borderRadius: BorderRadius.circular(context.metrics.xs),
              ),
              if (isMix)
                Container(
                  padding: const EdgeInsets.all(2),
                  color: scheme.primaryContainer,
                  child: Icon(Icons.graphic_eq,
                      size: 12, color: scheme.onPrimaryContainer),
                ),
            ],
          ),
        ),
        title: Text(
          map['title']?.toString() ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          extra?.rangeLabel ?? '${map['track_count'] ?? 0} pistas',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        trailing: Chip(
          avatar: Icon(
            fully ? Icons.download_done : Icons.download_outlined,
            size: 14,
          ),
          label: Text(downloaded),
          backgroundColor:
              fully ? scheme.primaryContainer : scheme.surfaceContainerHighest,
          labelStyle: TextStyle(
            color: fully ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
        onTap: () => _openPlaylist(id),
      ),
    );
  }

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
        leading: BackButton(onPressed: () => setState(() => _playlistDetail = null)),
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _exportPlaylistText('json'),
                    icon: const Icon(Icons.code, size: 16),
                    label: const Text('JSON'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _exportPlaylistText('m3u'),
                    icon: const Icon(Icons.playlist_play, size: 16),
                    label: const Text('M3U'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _exportPlaylistFiles,
                    icon: const Icon(Icons.save_alt, size: 16),
                    label: const Text('Guardar'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _refreshMetrics,
                    icon: const Icon(Icons.analytics_outlined, size: 16),
                    label: const Text('Métricas'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _generateAutoTags,
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text('Auto etiquetas'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _restoreOrder,
                    icon: const Icon(Icons.restore, size: 16),
                    label: const Text('Restaurar orden original'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, context.metrics.touchTarget),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
              child: Row(
                children: [
                  Icon(Icons.swap_vert, size: 14, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text(
                    'Arrastra o usa las flechas · el orden se guarda solo',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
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
                      onReorderItem: (oldIndex, newIndex) =>
                          _reorderVisible(id, allTracks, tracks, oldIndex, newIndex),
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
                          onMoveUp:
                              fullIndex > 0 ? () => _moveTrack(id, fullIndex, -1) : null,
                          onMoveDown: fullIndex >= 0 && fullIndex < allTracks.length - 1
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
                      children: tracks.map((t) => _trackTile(t, theme)).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
