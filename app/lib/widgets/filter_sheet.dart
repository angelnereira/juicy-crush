import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../theme.dart';
import 'juicy_chip_rail.dart';

/// Origen declarado de una pista. No se mezcla con la identidad de la pista.
enum FilterOrigin { all, local, playlist, online }

/// Criterio individual de un filtro: permite retirar un chip sin tocar los
/// demás (una fila de activos con `onDeleted`).
enum FilterCriterion {
  downloaded,
  unanalyzed,
  withCues,
  minCues,
  bpm,
  key,
  duration,
  energy,
  tags,
  origin,
}

/// Un chip activo, con su etiqueta legible y el criterio que representa.
class ActiveFilter {
  const ActiveFilter(this.criterion, this.label);

  final FilterCriterion criterion;
  final String label;
}

/// Estado completo de los filtros, compartido por biblioteca y búsqueda.
///
/// Sustituye a los dos enums paralelos anteriores. Es inmutable: la hoja de
/// filtros trabaja sobre una copia y sólo devuelve el resultado al aplicar.
class TrackFilters {
  const TrackFilters({
    this.downloaded = false,
    this.unanalyzed = false,
    this.withCues = false,
    this.minCues = 0,
    this.bpmMin,
    this.bpmMax,
    this.key,
    this.minDurationSecs,
    this.maxDurationSecs,
    this.minEnergy = 0,
    this.tags = const <String>{},
    this.origin = FilterOrigin.all,
  });

  final bool downloaded;
  final bool unanalyzed;
  final bool withCues;
  final int minCues;
  final num? bpmMin;
  final num? bpmMax;
  final String? key;
  final int? minDurationSecs;
  final int? maxDurationSecs;

  /// Energía mínima en 0..100.
  final num minEnergy;
  final Set<String> tags;
  final FilterOrigin origin;

  bool get isActive =>
      downloaded ||
      unanalyzed ||
      withCues ||
      minCues > 0 ||
      bpmMin != null ||
      bpmMax != null ||
      (key != null && key!.trim().isNotEmpty) ||
      minDurationSecs != null ||
      maxDurationSecs != null ||
      minEnergy > 0 ||
      tags.isNotEmpty ||
      origin != FilterOrigin.all;

  /// Los filtros de estado/cues necesitan `trackInfo` para pistas que no lo
  /// traen en el listado; se carga bajo demanda y con un tope.
  bool get needsTrackInfo => downloaded || withCues || minCues > 0;

  TrackFilters copyWith({
    bool? downloaded,
    bool? unanalyzed,
    bool? withCues,
    int? minCues,
    num? bpmMin,
    num? bpmMax,
    String? key,
    int? minDurationSecs,
    int? maxDurationSecs,
    num? minEnergy,
    Set<String>? tags,
    FilterOrigin? origin,
    bool clearBpm = false,
    bool clearKey = false,
    bool clearDuration = false,
  }) {
    return TrackFilters(
      downloaded: downloaded ?? this.downloaded,
      unanalyzed: unanalyzed ?? this.unanalyzed,
      withCues: withCues ?? this.withCues,
      minCues: minCues ?? this.minCues,
      bpmMin: clearBpm ? null : bpmMin ?? this.bpmMin,
      bpmMax: clearBpm ? null : bpmMax ?? this.bpmMax,
      key: clearKey ? null : key ?? this.key,
      minDurationSecs:
          clearDuration ? null : minDurationSecs ?? this.minDurationSecs,
      maxDurationSecs:
          clearDuration ? null : maxDurationSecs ?? this.maxDurationSecs,
      minEnergy: minEnergy ?? this.minEnergy,
      tags: tags ?? this.tags,
      origin: origin ?? this.origin,
    );
  }

  TrackFilters without(FilterCriterion criterion) => switch (criterion) {
        FilterCriterion.downloaded => copyWith(downloaded: false),
        FilterCriterion.unanalyzed => copyWith(unanalyzed: false),
        FilterCriterion.withCues => copyWith(withCues: false),
        FilterCriterion.minCues => copyWith(minCues: 0),
        FilterCriterion.bpm => copyWith(clearBpm: true),
        FilterCriterion.key => copyWith(clearKey: true),
        FilterCriterion.duration => copyWith(clearDuration: true),
        FilterCriterion.energy => copyWith(minEnergy: 0),
        FilterCriterion.tags => copyWith(tags: const <String>{}),
        FilterCriterion.origin => copyWith(origin: FilterOrigin.all),
      };

  String get bpmLabel {
    if (bpmMin == null && bpmMax == null) return '';
    if (bpmMin != null && bpmMax != null && bpmMin == bpmMax) {
      return '${bpmMin!.round()} BPM';
    }
    return '${bpmMin?.round() ?? 60}–${bpmMax?.round() ?? 220} BPM';
  }

  String get durationLabel {
    if (minDurationSecs == null && maxDurationSecs == null) return '';
    if (maxDurationSecs == null) return 'Desde ${_mmss(minDurationSecs!)}';
    if (minDurationSecs == null) return 'Hasta ${_mmss(maxDurationSecs!)}';
    return '${_mmss(minDurationSecs!)}–${_mmss(maxDurationSecs!)}';
  }

  List<ActiveFilter> get active {
    final result = <ActiveFilter>[];
    if (downloaded) {
      result.add(const ActiveFilter(FilterCriterion.downloaded, 'Descargada'));
    }
    if (unanalyzed) {
      result.add(const ActiveFilter(FilterCriterion.unanalyzed, 'Sin analizar'));
    }
    if (withCues) {
      result.add(const ActiveFilter(FilterCriterion.withCues, 'Con cues'));
    }
    if (minCues > 0) {
      result.add(ActiveFilter(FilterCriterion.minCues, '$minCues+ cues'));
    }
    if (bpmMin != null || bpmMax != null) {
      result.add(ActiveFilter(FilterCriterion.bpm, bpmLabel));
    }
    if (key != null && key!.trim().isNotEmpty) {
      result.add(ActiveFilter(FilterCriterion.key, 'Key $key'));
    }
    final duration = durationLabel;
    if (duration.isNotEmpty) {
      result.add(ActiveFilter(FilterCriterion.duration, duration));
    }
    if (minEnergy > 0) {
      result.add(
          ActiveFilter(FilterCriterion.energy, 'Energía ≥ ${minEnergy.round()}'));
    }
    if (tags.isNotEmpty) {
      result.add(
        ActiveFilter(FilterCriterion.tags, 'Etiquetas (${tags.length})'),
      );
    }
    if (origin != FilterOrigin.all) {
      result.add(ActiveFilter(FilterCriterion.origin, 'Origen: ${origin.name}'));
    }
    return result;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'downloaded': downloaded,
        'unanalyzed': unanalyzed,
        'withCues': withCues,
        'minCues': minCues,
        'bpmMin': bpmMin,
        'bpmMax': bpmMax,
        'key': key,
        'minDurationSecs': minDurationSecs,
        'maxDurationSecs': maxDurationSecs,
        'minEnergy': minEnergy,
        'tags': tags.toList(),
        'origin': origin.name,
      };

  factory TrackFilters.fromJson(Map<String, dynamic> json) => TrackFilters(
        downloaded: json['downloaded'] == true,
        unanalyzed: json['unanalyzed'] == true,
        withCues: json['withCues'] == true,
        minCues: (json['minCues'] as num?)?.toInt() ?? 0,
        bpmMin: json['bpmMin'] as num?,
        bpmMax: json['bpmMax'] as num?,
        key: json['key']?.toString(),
        minDurationSecs: (json['minDurationSecs'] as num?)?.toInt(),
        maxDurationSecs: (json['maxDurationSecs'] as num?)?.toInt(),
        minEnergy: (json['minEnergy'] as num?) ?? 0,
        tags: (json['tags'] as List? ?? [])
            .map((value) => value.toString())
            .toSet(),
        origin: FilterOrigin.values.firstWhere(
          (value) => value.name == json['origin'],
          orElse: () => FilterOrigin.all,
        ),
      );
}

String _mmss(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
    '${(seconds % 60).toString().padLeft(2, '0')}';

num? _asNum(dynamic value) =>
    value is num ? value : num.tryParse(value?.toString() ?? '');

/// Rueda armónica simple: relativos, quinta justa y Camelot se consideran
/// compatibles. Se comparte con el buscador estructurado para que `key:` y el
/// panel de filtros hablen el mismo lenguaje.
int? keyPitchClass(String key) {
  final normalized = key.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
  if (normalized.isEmpty) return null;

  final camelot = RegExp(r'^(\d{1,2})([ab])$').firstMatch(normalized);
  if (camelot != null) {
    final number = int.tryParse(camelot.group(1)!) ?? 0;
    if (number < 1 || number > 12) return null;
    const major = [0, 7, 2, 9, 4, 11, 6, 1, 8, 3, 10, 5];
    const minor = [8, 3, 10, 5, 0, 7, 2, 9, 4, 11, 6, 1];
    return camelot.group(2) == 'a'
        ? minor[number - 1]
        : major[number - 1];
  }

  final isMinor = normalized.endsWith('m') ||
      normalized.endsWith('min') ||
      normalized.endsWith('minor');
  var root = normalized;
  if (normalized.endsWith('minor')) {
    root = normalized.substring(0, normalized.length - 5);
  } else if (normalized.endsWith('min')) {
    root = normalized.substring(0, normalized.length - 3);
  } else if (isMinor) {
    root = normalized.substring(0, normalized.length - 1);
  }
  const roots = <String, int>{
    'c': 0,
    'c#': 1,
    'db': 1,
    'd': 2,
    'd#': 3,
    'eb': 3,
    'e': 4,
    'f': 5,
    'f#': 6,
    'gb': 6,
    'g': 7,
    'g#': 8,
    'ab': 8,
    'a': 9,
    'a#': 10,
    'bb': 10,
    'b': 11,
  };
  final base = roots[root];
  if (base == null) return null;
  return isMinor ? (base + 3) % 12 : base;
}

bool keysCompatible(String? trackKey, String? referenceKey) {
  final a = keyPitchClass(trackKey ?? '');
  final b = keyPitchClass(referenceKey ?? '');
  if (a == null || b == null) return false;
  final distance = (a - b).abs() % 12;
  return distance == 0 || distance == 5 || distance == 7;
}

/// Claves disponibles en el selector del panel (notación musical y Camelot).
const List<String> filterKeyOptions = <String>[
  'C',
  'C#',
  'D',
  'D#',
  'E',
  'F',
  'F#',
  'G',
  'G#',
  'A',
  'A#',
  'B',
  'Am',
  'C#m',
  'Dm',
  'D#m',
  'Em',
  'Fm',
  'F#m',
  'Gm',
  'G#m',
  'Am',
  'A#m',
  'Bm',
  '1A',
  '2A',
  '3A',
  '4A',
  '5A',
  '6A',
  '7A',
  '8A',
  '9A',
  '10A',
  '11A',
  '12A',
  '1B',
  '2B',
  '3B',
  '4B',
  '5B',
  '6B',
  '7B',
  '8B',
  '9B',
  '10B',
  '11B',
  '12B',
];

/// Aplica los filtros a una pista. Las pistas que no declaran un campo se
/// conservan: un dato ausente no es un motivo para ocultarlas, salvo en los
/// criterios explícitos (por ejemplo `descargada`).
bool trackMatchesFilters(
  Map<String, dynamic> track,
  TrackFilters filters, {
  bool Function(String id)? hasCues,
  bool Function(String id)? downloaded,
  String Function(Map<String, dynamic> track)? originOf,
}) {
  if (!filters.isActive) return true;
  final id = track['id']?.toString() ?? '';
  final bpm = _asNum(track['bpm']);
  final musicalKey = track['musical_key']?.toString() ?? '';
  final cues = (track['cue_points'] as List? ?? []).length;
  final cueCount = (hasCues?.call(id) ?? false) && cues < 1 ? 1 : cues;

  if (filters.downloaded &&
      track['downloaded'] != true &&
      downloaded?.call(id) != true) {
    return false;
  }
  if (filters.unanalyzed &&
      ((bpm != null && bpm > 0) || musicalKey.isNotEmpty)) {
    return false;
  }
  if (filters.withCues && cueCount < 1) return false;
  if (filters.minCues > 0 && cueCount < filters.minCues) return false;
  if (filters.bpmMin != null && (bpm == null || bpm < filters.bpmMin!)) {
    return false;
  }
  if (filters.bpmMax != null && (bpm == null || bpm > filters.bpmMax!)) {
    return false;
  }
  if (filters.key != null &&
      filters.key!.trim().isNotEmpty &&
      !keysCompatible(musicalKey, filters.key)) {
    return false;
  }
  final duration = _asNum(track['duration_secs'] ?? track['duration']);
  if (filters.minDurationSecs != null &&
      (duration == null || duration < filters.minDurationSecs!)) {
    return false;
  }
  if (filters.maxDurationSecs != null &&
      (duration == null || duration > filters.maxDurationSecs!)) {
    return false;
  }
  final energy = _asNum(track['energy']);
  if (filters.minEnergy > 0 &&
      (energy == null ||
          (energy <= 1 ? energy * 100 : energy) < filters.minEnergy)) {
    return false;
  }
  final tags = <String>[
    ...(track['tags'] as List? ?? []).map((value) => value.toString()),
    ...(track['auto_tags'] as List? ?? []).map((value) => value.toString()),
  ];
  if (filters.tags.isNotEmpty && !filters.tags.any(tags.contains)) {
    return false;
  }
  if (filters.origin != FilterOrigin.all &&
      originOf?.call(track) != filters.origin.name) {
    return false;
  }
  return true;
}

/// Consulta estructurada: `bpm:124-128 key:8A tag:house descargada cues:>=2`.
///
/// El texto libre se envía al backend; los tokens se evalúan sobre los
/// resultados locales. Así la procedencia online nunca se mezcla con la
/// biblioteca.
class SearchQuery {
  const SearchQuery({
    this.text = '',
    this.bpmMin,
    this.bpmMax,
    this.key,
    this.tags = const <String>{},
    this.downloaded = false,
    this.minCues = 0,
  });

  final String text;
  final num? bpmMin;
  final num? bpmMax;
  final String? key;
  final Set<String> tags;
  final bool downloaded;
  final int minCues;

  bool get isEmpty =>
      text.isEmpty &&
      bpmMin == null &&
      bpmMax == null &&
      (key == null || key!.isEmpty) &&
      tags.isEmpty &&
      !downloaded &&
      minCues == 0;

  TrackFilters get filters => TrackFilters(
        bpmMin: bpmMin,
        bpmMax: bpmMax,
        key: key,
        tags: tags,
        downloaded: downloaded,
        minCues: minCues,
      );

  factory SearchQuery.parse(String raw) {
    num? bpmMin;
    num? bpmMax;
    String? key;
    final tags = <String>{};
    var downloaded = false;
    var minCues = 0;

    final bpm = RegExp(r'(?:^|\s)bpm:(\d+(?:\.\d+)?)(?:\s*-\s*(\d+(?:\.\d+)?))?',
        caseSensitive: false);
    for (final match in bpm.allMatches(raw)) {
      bpmMin = num.tryParse(match.group(1) ?? '');
      bpmMax = num.tryParse(match.group(2) ?? '') ?? bpmMin;
    }
    final keyMatch = RegExp(r'(?:^|\s)key:(\S+)', caseSensitive: false)
        .firstMatch(raw);
    if (keyMatch != null) key = keyMatch.group(1);
    for (final match
        in RegExp(r'(?:^|\s)tag:(\S+)', caseSensitive: false).allMatches(raw)) {
      final tag = match.group(1);
      if (tag != null && tag.isNotEmpty) tags.add(tag);
    }
    downloaded = RegExp(r'(?:^|\s)descargada\b', caseSensitive: false)
        .hasMatch(raw);
    final cueMatch = RegExp(r'(?:^|\s)cues:(>=?|<=?|=)?(\d+)',
        caseSensitive: false).firstMatch(raw);
    if (cueMatch != null) {
      minCues = int.tryParse(cueMatch.group(2) ?? '') ?? 0;
    }

    final text = raw
        .replaceAll(
          RegExp(
            r'(?:^|\s)(?:bpm|key|tag|cues):\S+|(?:^|\s)descargada\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return SearchQuery(
      text: text,
      bpmMin: bpmMin,
      bpmMax: bpmMax,
      key: key,
      tags: tags,
      downloaded: downloaded,
      minCues: minCues,
    );
  }
}

/// Presets guardados en el dispositivo (JSON local, sin red).
class FilterPreset {
  const FilterPreset(this.name, this.filters);

  final String name;
  final TrackFilters filters;
}

class FilterPresetStore {
  FilterPresetStore._();

  static const _storage = FlutterSecureStorage();
  static const _key = 'pref_filter_presets';
  static List<FilterPreset> _cache = [];

  static List<FilterPreset> get cached => List.unmodifiable(_cache);

  static Future<List<FilterPreset>> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List;
        _cache = decoded
            .whereType<Map<String, dynamic>>()
            .map(
              (item) => FilterPreset(
                item['name']?.toString() ?? 'Preset',
                TrackFilters.fromJson(
                  (item['filters'] as Map? ?? const <String, dynamic>{})
                      .map((k, v) => MapEntry(k.toString(), v)),
                ),
              ),
            )
            .toList();
      }
    } catch (_) {
      // Sin almacenamiento: los presets viven sólo en memoria.
    }
    return cached;
  }

  static Future<List<FilterPreset>> save(List<FilterPreset> presets) async {
    _cache = List.unmodifiable(presets);
    try {
      await _storage.write(
        key: _key,
        value: jsonEncode(
          presets
              .map((preset) => <String, dynamic>{
                    'name': preset.name,
                    'filters': preset.filters.toJson(),
                  })
              .toList(),
        ),
      );
    } catch (_) {
      // Los presets siguen disponibles durante la sesión.
    }
    return cached;
  }

  /// Diálogo pequeño para guardar los filtros actuales desde la fila activa.
  static Future<List<FilterPreset>?> promptAndSave(
    BuildContext context,
    TrackFilters filters,
  ) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Guardar filtro'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return null;
    final next = [
      ...cached.where((preset) => preset.name != name),
      FilterPreset(name, filters),
    ];
    return save(next);
  }
}

/// Fila colapsada de filtros: 48 dp cuando no hay nada activo, chips
/// eliminables y contador cuando hay filtros. Es la única entrada al panel en
/// biblioteca y búsqueda.
class FilterSummaryRow extends StatelessWidget {
  const FilterSummaryRow({
    super.key,
    required this.filters,
    required this.onOpen,
    required this.onClear,
    required this.onRemoveCriterion,
    this.onSavePreset,
    this.online = false,
    this.visible,
    this.total,
  });

  final TrackFilters filters;
  final VoidCallback onOpen;
  final VoidCallback onClear;
  final ValueChanged<FilterCriterion> onRemoveCriterion;
  final VoidCallback? onSavePreset;
  final bool online;
  final int? visible;
  final int? total;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final active = filters.active;
    final counter = visible != null && total != null
        ? '$visible de $total'
        : null;
    final scopeNote = online ? ' Ámbito online.' : '';

    // Decisión de producto: se retira la nota «se aplican al importar» de esta
    // fila por redundante. `offlineReason`, en el panel de filtros, ya explica
    // el ámbito online; como texto largo dentro de una fila única sólo añadía
    // ruido visual y obligaba a deslizar hasta el final para llegar al resto.
    return Padding(
      padding: EdgeInsets.fromLTRB(m.md, m.xxs, m.md, m.xs),
      child: JuicyChipRail(
        spacing: m.xs,
        // Este Padding ya aplica el margen lateral del tema.
        padding: EdgeInsets.zero,
        semanticsLabel: (active.isEmpty
                ? 'Filtros, ninguno activo. Abrir panel de filtros.'
                : 'Filtros activos: ${active.map((item) => item.label).join(', ')}') +
            scopeNote,
        children: <Widget>[
          JuicyRailItem(
            child: OutlinedButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.filter_list),
              label: Text(
                active.isEmpty ? 'Filtros' : 'Filtros (${active.length})',
              ),
            ),
          ),
          for (final item in active)
            JuicyRailItem(
              child: InputChip(
                label: Text(item.label),
                onDeleted: () => onRemoveCriterion(item.criterion),
                tooltip: 'Quitar ${item.label}',
              ),
            ),
          if (onSavePreset != null)
            JuicyRailItem(
              child: TextButton.icon(
                onPressed: onSavePreset,
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Guardar filtro'),
              ),
            ),
          if (counter != null)
            JuicyRailItem(
              child: Text(
                counter,
                style: context.type.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Selector de ámbito de búsqueda: vive en su propia fila y no se parece a un
/// filtro. El modo online nunca mezcla sus resultados con la biblioteca.
class SearchScopeRow extends StatelessWidget {
  const SearchScopeRow({
    super.key,
    required this.online,
    required this.onChanged,
  });

  final bool online;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final scheme = context.colors;
    final type = context.type;

    return Semantics(
      label: 'Ámbito de búsqueda',
      child: Padding(
        padding: EdgeInsets.fromLTRB(m.md, m.xxs, m.md, m.xs),
        child: Row(
          children: [
            Text(
              'Buscar en',
              style: type.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(width: m.sm),
            SizedBox(
              height: m.touchTarget,
              child: Center(
                child: FilterChip(
                  avatar: Icon(
                    online ? Icons.public : Icons.library_music_outlined,
                    size: m.lg,
                  ),
                  label: Text(online ? 'YouTube' : 'Mi biblioteca'),
                  selected: online,
                  onSelected: onChanged,
                  selectedColor: scheme.secondaryContainer,
                  checkmarkColor: scheme.onSecondaryContainer,
                  labelStyle: type.labelMedium?.copyWith(
                    color: online
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Panel de filtros unificado. Se abre como bottom sheet y empieza con todas
/// sus secciones plegadas. Una sola implementación para biblioteca y búsqueda.
class FilterSheet extends StatefulWidget {
  const FilterSheet({
    super.key,
    required this.initial,
    required this.availableTags,
    required this.onApply,
    this.online = false,
  });

  final TrackFilters initial;
  final List<String> availableTags;
  final ValueChanged<TrackFilters> onApply;
  final bool online;

  static Future<TrackFilters?> show({
    required BuildContext context,
    required TrackFilters initial,
    required List<String> availableTags,
    bool online = false,
  }) {
    return showModalBottomSheet<TrackFilters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => FilterSheet(
        initial: initial,
        availableTags: availableTags,
        online: online,
        onApply: (filters) => Navigator.of(context).pop(filters),
      ),
    );
  }

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late TrackFilters _draft;
  List<FilterPreset> _presets = const [];

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
    FilterPresetStore.load().then((presets) {
      if (!mounted) return;
      setState(() => _presets = presets);
    });
  }

  void _update(TrackFilters next) => setState(() => _draft = next);

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
    bool disabled = false,
    String? reason,
  }) {
    final m = context.metrics;
    final colors = context.colors;
    return Card(
      margin: EdgeInsets.only(bottom: m.xs),
      child: ExpansionTile(
        title: Row(
          children: [
            Icon(icon, color: colors.primary),
            SizedBox(width: m.xs),
            Expanded(child: Text(title)),
          ],
        ),
        initiallyExpanded: false,
        childrenPadding: EdgeInsets.fromLTRB(m.sm, 0, m.sm, m.sm),
        children: [
          if (disabled)
            Padding(
              padding: EdgeInsets.all(m.sm),
              child: Semantics(
                label: reason,
                child: Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: m.lg, color: colors.onSurfaceVariant),
                    SizedBox(width: m.xs),
                    Expanded(
                      child: Text(
                        reason ?? '',
                        style: context.type.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
        ],
      ),
    );
  }

  Widget _toggleChip({
    required String label,
    required IconData icon,
    required bool selected,
    required ValueChanged<bool> onChanged,
  }) {
    // `JuicyRailItem` fija la altura de todas las capsulillas del rail.
    return JuicyRailItem(
      child: FilterChip(
        avatar: Icon(icon, size: context.metrics.lg),
        label: Text(label),
        selected: selected,
        onSelected: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final online = widget.online;
    const offlineReason =
        'Los resultados online no traen BPM, key, cues ni etiquetas locales. '
        'Estos criterios se aplican cuando importas la canción.';
    final active = _draft.active;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          m.md,
          m.xs,
          m.md,
          m.md + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Filtros', style: context.type.titleLarge),
              SizedBox(height: m.xs),
              if (active.isNotEmpty)
                // Fila activa: se desliza, nunca salta a una segunda línea.
                JuicyChipRail(
                  spacing: m.xs,
                  // El scroll exterior ya aplica el margen lateral del tema.
                  padding: EdgeInsets.zero,
                  semanticsLabel: 'Filtros activos en el panel',
                  children: <Widget>[
                    for (final item in active)
                      JuicyRailItem(
                        child: InputChip(
                          label: Text(item.label),
                          onDeleted: () =>
                              _update(_draft.without(item.criterion)),
                          tooltip: 'Quitar ${item.label}',
                        ),
                      ),
                  ],
                ),
              if (online) ...[
                SizedBox(height: m.xs),
                Text(
                  offlineReason,
                  style: context.type.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ],
              SizedBox(height: m.sm),
              _section(
                title: 'Estado',
                icon: Icons.filter_alt_outlined,
                disabled: online,
                reason: offlineReason,
                children: [
                  JuicyChipRail(
                    spacing: m.xs,
                    // La sección ya aplica su padding interior.
                    padding: EdgeInsets.zero,
                    semanticsLabel: 'Estado de la pista',
                    children: <Widget>[
                      _toggleChip(
                        label: 'Descargada',
                        icon: Icons.download_done_outlined,
                        selected: _draft.downloaded,
                        onChanged: (value) =>
                            _update(_draft.copyWith(downloaded: value)),
                      ),
                      _toggleChip(
                        label: 'Sin analizar',
                        icon: Icons.analytics_outlined,
                        selected: _draft.unanalyzed,
                        onChanged: (value) =>
                            _update(_draft.copyWith(unanalyzed: value)),
                      ),
                      _toggleChip(
                        label: 'Con cues',
                        icon: Icons.bookmark_border,
                        selected: _draft.withCues,
                        onChanged: (value) =>
                            _update(_draft.copyWith(withCues: value)),
                      ),
                    ],
                  ),
                  SizedBox(height: m.sm),
                  Text('Mínimo de cues', style: context.type.labelLarge),
                  Slider(
                    value: _draft.minCues.toDouble(),
                    min: 0,
                    max: 4,
                    divisions: 4,
                    label: '${_draft.minCues}',
                    onChanged: (value) =>
                        _update(_draft.copyWith(minCues: value.round())),
                  ),
                ],
              ),
              _section(
                title: 'Musical',
                icon: Icons.music_note_outlined,
                disabled: online,
                reason: offlineReason,
                children: [
                  Text(
                    'Rango de BPM',
                    style: context.type.labelLarge,
                  ),
                  RangeSlider(
                    values: RangeValues(
                      (_draft.bpmMin ?? 60).toDouble().clamp(60, 220),
                      (_draft.bpmMax ?? 220).toDouble().clamp(60, 220),
                    ),
                    min: 60,
                    max: 220,
                    divisions: 160,
                    labels: RangeLabels(
                      '${(_draft.bpmMin ?? 60).round()}',
                      '${(_draft.bpmMax ?? 220).round()}',
                    ),
                    onChanged: (values) => _update(_draft.copyWith(
                      bpmMin: values.start.round(),
                      bpmMax: values.end.round(),
                    )),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _update(_draft.copyWith(clearBpm: true)),
                      child: const Text('Quitar rango BPM'),
                    ),
                  ),
                  SizedBox(height: m.xs),
                  Text('Key', style: context.type.labelLarge),
                  SizedBox(height: m.xxs),
                  // Las tonalidades son un grupo lógico de una sola fila:
                  // se alcanzan deslizando, sin cuadrícula ni `Wrap`.
                  JuicyChipRail(
                    spacing: m.xxs,
                    padding: EdgeInsets.zero,
                    semanticsLabel: 'Tonalidades disponibles',
                    children: <Widget>[
                      for (final key in filterKeyOptions)
                        JuicyRailItem(
                          child: ChoiceChip(
                            label: Text(key),
                            selected: _draft.key == key,
                            onSelected: (selected) => _update(_draft.copyWith(
                              key: selected ? key : null,
                              clearKey: !selected,
                            )),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: m.sm),
                  Text('Duración', style: context.type.labelLarge),
                  JuicyChipRail(
                    spacing: m.xs,
                    padding: EdgeInsets.zero,
                    semanticsLabel: 'Presets de duración',
                    children: <Widget>[
                      for (final option in _durationOptions.entries)
                        _toggleChip(
                          label: option.key,
                          icon: Icons.schedule,
                          selected: _draft.minDurationSecs == option.value.$1 &&
                              _draft.maxDurationSecs == option.value.$2,
                          onChanged: (selected) => _update(_draft.copyWith(
                            minDurationSecs: selected ? option.value.$1 : null,
                            maxDurationSecs: selected ? option.value.$2 : null,
                            clearDuration: !selected,
                          )),
                        ),
                    ],
                  ),
                  SizedBox(height: m.sm),
                  Text('Energía mínima', style: context.type.labelLarge),
                  Slider(
                    value: _draft.minEnergy.toDouble().clamp(0, 100),
                    min: 0,
                    max: 100,
                    divisions: 10,
                    label: '${_draft.minEnergy.round()}',
                    onChanged: (value) =>
                        _update(_draft.copyWith(minEnergy: value.round())),
                  ),
                ],
              ),
              _section(
                title: 'Etiquetas',
                icon: Icons.label_outline,
                disabled: online,
                reason: offlineReason,
                children: [
                  if (widget.availableTags.isEmpty)
                    Text(
                      'Aún no hay etiquetas. Añádelas desde una pista.',
                      style: context.type.bodySmall?.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    )
                  else
                    // Etiquetas de la biblioteca: una fila deslizable, sin
                    // cuadrícula de varias alturas.
                    JuicyChipRail(
                      spacing: m.xs,
                      padding: EdgeInsets.zero,
                      semanticsLabel: 'Etiquetas de la biblioteca',
                      children: <Widget>[
                        for (final tag in widget.availableTags)
                          JuicyRailItem(
                            child: FilterChip(
                              avatar: Icon(Icons.label_outline,
                                  size: context.metrics.lg),
                              label: Text(tag),
                              selected: _draft.tags.contains(tag),
                              onSelected: (selected) {
                                final next = Set<String>.from(_draft.tags);
                                if (selected) {
                                  next.add(tag);
                                } else {
                                  next.remove(tag);
                                }
                                _update(_draft.copyWith(tags: next));
                              },
                            ),
                          ),
                      ],
                    ),
                ],
              ),
              _section(
                title: 'Origen',
                icon: Icons.source_outlined,
                disabled: online && _draft.origin != FilterOrigin.online,
                reason: 'Los resultados online proceden de YouTube.',
                children: [
                  JuicyChipRail(
                    spacing: m.xs,
                    padding: EdgeInsets.zero,
                    semanticsLabel: 'Origen de las pistas',
                    children: <Widget>[
                      for (final origin in FilterOrigin.values)
                        _toggleChip(
                          label: switch (origin) {
                            FilterOrigin.all => 'Todos',
                            FilterOrigin.local => 'Local',
                            FilterOrigin.playlist => 'Playlist',
                            FilterOrigin.online => 'YouTube',
                          },
                          icon: Icons.public_outlined,
                          selected: _draft.origin == origin,
                          onChanged: (_) =>
                              _update(_draft.copyWith(origin: origin)),
                        ),
                    ],
                  ),
                ],
              ),
              if (_presets.isNotEmpty) ...[
                SizedBox(height: m.xs),
                Text('Mis filtros guardados', style: context.type.labelLarge),
                JuicyChipRail(
                  spacing: m.xs,
                  padding: EdgeInsets.zero,
                  semanticsLabel: 'Filtros guardados',
                  children: <Widget>[
                    for (final preset in _presets)
                      JuicyRailItem(
                        child: ActionChip(
                          label: Text(preset.name),
                          avatar: const Icon(Icons.bookmark_outline),
                          onPressed: () => _update(preset.filters),
                        ),
                      ),
                  ],
                ),
              ],
              SizedBox(height: m.sm),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: _draft.isActive ? _savePreset : null,
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('Guardar filtro'),
                    ),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () =>
                          _update(const TrackFilters(origin: FilterOrigin.all)),
                      child: const Text('Limpiar'),
                    ),
                  ),
                ],
              ),
              FilledButton(
                onPressed: () => widget.onApply(_draft),
                child: const Text('Aplicar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const Map<String, (int?, int?)> _durationOptions =
      <String, (int?, int?)>{
    'Cualquiera': (null, null),
    '< 3 min': (null, 180),
    '3–6 min': (180, 360),
    '> 6 min': (360, null),
  };

  Future<void> _savePreset() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Guardar filtro'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    final next = [
      ..._presets.where((preset) => preset.name != name),
      FilterPreset(name, _draft),
    ];
    final saved = await FilterPresetStore.save(next);
    if (!mounted) return;
    setState(() => _presets = saved);
  }
}
