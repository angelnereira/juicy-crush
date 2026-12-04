import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/appearance.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/selected_track.dart';

// Campo de búsqueda y chips de etiquetas compartidos con la biblioteca.
import 'library_screen.dart';

class _TrackMeta {
  _TrackMeta({required this.hasCues, required this.downloaded});

  final bool hasCues;
  final bool downloaded;
}

num? _asNum(dynamic value) =>
    value is num ? value : num.tryParse(value?.toString() ?? '');

String _formatDuration(dynamic value) {
  final secs = _asNum(value);
  if (secs == null) return '';
  final total = secs.round();
  return '${(total ~/ 60).toString().padLeft(2, '0')}:'
      '${(total % 60).toString().padLeft(2, '0')}';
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
  return 'No se pudo completar la búsqueda. Inténtalo de nuevo.';
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;

  bool _loading = false;
  String? _error;
  List<dynamic> _playlists = [];
  List<dynamic> _tracks = [];
  List<dynamic> _tags = [];

  final Map<String, _TrackMeta> _meta = {};

  /// El mismo estado de filtros que usa la biblioteca (un solo componente).
  TrackFilters _filters = const TrackFilters();
  SearchQuery _parsedQuery = const SearchQuery();

  String get _query => _controller.text.trim();

  bool _online = false;
  List<dynamic> _onlineResults = [];

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    _meta.clear();
    if (_query.isNotEmpty) _search();
  }

  void _onChanged() {
    _parsedQuery = SearchQuery.parse(_query);
    // Refresca de inmediato el botón "Limpiar" del campo compartido.
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _search);
  }

  Future<void> _search() async {
    _parsedQuery = SearchQuery.parse(_query);
    final query = _parsedQuery.text.isEmpty ? _query : _parsedQuery.text;
    if (query.isEmpty) {
      if (!mounted) return;
      setState(() {
        _playlists = [];
        _tracks = [];
        _tags = [];
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    if (_online) {
      try {
        final data = await widget.settings.api.onlineSearch(query);
        if (!mounted) return;
        setState(() {
          _onlineResults = data['results'] as List? ?? [];
          _loading = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _error = 'No pudimos buscar en ese momento.';
          _loading = false;
        });
      }
      return;
    }
    try {
      final results = await widget.settings.api.search(query);
      if (!mounted) return;
      final tagData = await widget.settings.api.tags();
      if (!mounted) return;
      setState(() {
        _playlists = results['playlists'] as List? ?? [];
        _tracks = results['tracks'] as List? ?? [];
        _tags = tagData['tags'] as List? ?? [];
      });
      await _preloadMeta(_tracks.whereType<Map<String, dynamic>>().toList());
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _preloadMeta(List<Map<String, dynamic>> tracks) async {
    if (!_filters.needsTrackInfo && !_parsedQuery.filters.needsTrackInfo) {
      return;
    }
    final needed = tracks
        .where((track) {
          final id = track['id']?.toString() ?? '';
          return id.isNotEmpty && !_meta.containsKey(id);
        })
        .take(60)
        .toList();
    if (needed.isEmpty) return;
    final pairs = await Future.wait(needed.map((track) async {
      final id = track['id']?.toString() ?? '';
      try {
        final info = await widget.settings.api.trackInfo(id);
        return MapEntry<String, _TrackMeta>(
          id,
          _TrackMeta(
            hasCues: (info['cue_points'] as List? ?? []).isNotEmpty,
            downloaded: (info['files'] as List? ?? []).isNotEmpty ||
                track['downloaded'] == true,
          ),
        );
      } catch (_) {
        return MapEntry<String, _TrackMeta>(
          id,
          _TrackMeta(
            hasCues: (track['cue_points'] as List? ?? []).isNotEmpty,
            downloaded: track['downloaded'] == true,
          ),
        );
      }
    }));
    if (!mounted) return;
    setState(() {
      for (final pair in pairs) {
        _meta[pair.key] = pair.value;
      }
    });
  }

  bool _matches(Map<String, dynamic> track) {
    bool hasCues(String id) => _meta[id]?.hasCues ?? false;
    bool downloaded(String id) => _meta[id]?.downloaded ?? false;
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

  List<Map<String, dynamic>> get _visibleTracks => _tracks
      .whereType<Map<String, dynamic>>()
      .where(_matches)
      .toList();

  List<Map<String, dynamic>> get _visibleTags {
    final lists = _tags.whereType<Map<String, dynamic>>().toList();
    if (_filters.tags.isEmpty) return lists;
    return lists
        .where((tag) => _filters.tags.contains(tag['tag']?.toString()))
        .toList();
  }

  /// Abre el panel unificado de filtros, compartido con la biblioteca.
  Future<void> _openFilters() async {
    final tags = tagEntries(_tags).map((entry) => entry.raw).toList();
    final next = await FilterSheet.show(
      context: context,
      initial: _filters,
      availableTags: tags,
      online: _online,
    );
    if (next == null || !mounted) return;
    setState(() => _filters = next);
    await _preloadMeta(_tracks.whereType<Map<String, dynamic>>().toList());
  }

  void _clearFilters() {
    setState(() => _filters = const TrackFilters());
  }

  Future<void> _savePreset() async {
    final saved = await FilterPresetStore.promptAndSave(context, _filters);
    if (saved != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Filtro guardado')),
      );
    }
  }

  Widget _filterRow({int? visible, int? total}) {
    return FilterSummaryRow(
      filters: _filters,
      onOpen: _openFilters,
      onClear: _clearFilters,
      onRemoveCriterion: (criterion) =>
          setState(() => _filters = _filters.without(criterion)),
      onSavePreset: _filters.isActive && !_online ? _savePreset : null,
      online: _online,
      visible: visible,
      total: total,
    );
  }

  /// Las playlists y etiquetas se abren en una hoja de sólo lectura.
  Future<void> _showPlaylist(String id, String title) async {
    if (id.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.75,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                Expanded(
                  child: FutureBuilder<Map<String, dynamic>>(
                    future: widget.settings.api.playlist(id),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return _empty(
                          Icons.cloud_off,
                          _friendlyError(snapshot.error!),
                        );
                      }
                      final tracks = (snapshot.data?['tracks'] as List? ?? [])
                          .whereType<Map<String, dynamic>>()
                          .toList();
                      if (tracks.isEmpty) {
                        return _empty(Icons.music_off, 'Sin canciones');
                      }
                      return ListView(
                        children: tracks
                            .map((t) => _trackTile(t, Theme.of(context)))
                            .toList(),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showTag(String tag) async {
    if (tag.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.75,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Etiqueta: $tag',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                Expanded(
                  child: FutureBuilder<Map<String, dynamic>>(
                    future: widget.settings.api.tracksByTag(tag),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return _empty(
                          Icons.cloud_off,
                          _friendlyError(snapshot.error!),
                        );
                      }
                      final tracks = (snapshot.data?['tracks'] as List? ?? [])
                          .whereType<Map<String, dynamic>>()
                          .toList();
                      if (tracks.isEmpty) {
                        return _empty(Icons.music_off, 'Sin canciones');
                      }
                      return ListView(
                        children: tracks
                            .map((t) => _trackTile(t, Theme.of(context)))
                            .toList(),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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

  /// Fila densa con título+versión / artista / chips técnicos.
  Widget _trackTile(Map<String, dynamic> track, ThemeData theme) {
    final scheme = theme.colorScheme;
    final id = track['id']?.toString() ?? '';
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
    final key = track['musical_key']?.toString() ?? '';
    if (key.isNotEmpty) chips.add(_metaChip(key));
    final duration = _formatDuration(track['duration_secs'] ?? track['duration']);
    if (duration.isNotEmpty) chips.add(_metaChip(duration));
    final cues = (track['cue_points'] as List? ?? []).length;
    if (cues > 0) {
      chips.add(_metaChip('$cues cues'));
    } else if (_meta[id]?.hasCues == true) {
      chips.add(_metaChip('cues'));
    }
    if (track['downloaded'] == true || _meta[id]?.downloaded == true) {
      chips.add(_metaChip('Descargada'));
    }
    final m = context.metrics;
    final tagGroups = splitTagEntries(
      tagEntries(track['tags'], track['auto_tags']),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(context.metrics.cardRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          track['title']?.toString() ?? 'Sin título',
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
        ],
      ),
    );
  }

  Widget _empty(IconData icon, String text, {VoidCallback? cta, String? label}) {
    final theme = Theme.of(context);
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
            if (cta != null && label != null) ...[
              const SizedBox(height: 14),
              FilledButton(onPressed: cta, child: Text(label)),
            ],
          ],
        ),
      ),
    );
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

  @override
  Widget build(BuildContext context) =>
      JuicyAppearanceScope(child: _buildContent(context));

  Widget _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    final m = context.metrics;
    final playlists = _playlists.whereType<Map<String, dynamic>>().toList();
    final tracks = _visibleTracks;
    final tags = _visibleTags;
    final visibleCount = _online
        ? _onlineResults.length
        : playlists.length + tracks.length + tags.length;
    final totalCount = _online
        ? _onlineResults.length
        : _playlists.length + _tracks.length + _tags.length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            JuicySearchField(
              controller: _controller,
              focusNode: _focus,
              hintText: 'bpm: key: tag: descargada cues: o texto libre…',
              onChanged: (_) => _onChanged(),
              onClear: () {
                _debounce?.cancel();
                _controller.clear();
                _search();
              },
            ),
            Divider(
              height: m.md,
              thickness: 1,
              indent: m.md,
              endIndent: m.md,
              color: theme.colorScheme.outlineVariant,
            ),
            SearchScopeRow(
              online: _online,
              onChanged: (value) {
                setState(() => _online = value);
                if (_query.isNotEmpty) _search();
              },
            ),
            Divider(
              height: m.xxs,
              thickness: 1,
              indent: m.md,
              endIndent: m.md,
              color: theme.colorScheme.outlineVariant,
            ),
            _filterRow(visible: visibleCount, total: totalCount),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _search,
                child: _online
                    ? _buildOnlineResults(theme)
                    : _buildResults(theme, playlists, tracks, tags),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _importOnline(Map<String, dynamic> item) async {
    try {
      await widget.settings.api.importFoundTrack(
        item['url']?.toString() ?? '',
        title: item['title']?.toString(),
      );
      if (!mounted) return;
      setState(() => _online = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Canción añadida a tu biblioteca')),
      );
      _search();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pudimos añadir esa canción')),
      );
    }
  }

  Widget _buildOnlineResults(ThemeData theme) {
    final m = context.metrics;
    if (_error != null) {
      return _empty(Icons.cloud_off, _error!, cta: _search, label: 'Reintentar');
    }
    if (_query.isEmpty) {
      return _empty(
        Icons.search,
        'Busca una canción en YouTube Music.',
        cta: () => _focus.requestFocus(),
        label: 'Buscar',
      );
    }
    if (_loading && _onlineResults.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    final items = _onlineResults.whereType<Map<String, dynamic>>().toList();
    if (items.isEmpty) {
      return _empty(Icons.search_off, 'Sin resultados para "$_query".');
    }
    return ListView.separated(
      padding: EdgeInsets.all(m.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => SizedBox(height: m.xs),
      itemBuilder: (context, index) {
        final item = items[index];
        final views = item['view_count'];
        final subtitle = [
          item['channel']?.toString() ?? '',
          if (views is int) '$views vistas',
        ].where((s) => s.isNotEmpty).join(' · ');
        return Card(
          child: ListTile(
            title: Text(
              item['title']?.toString() ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              tooltip: 'Añadir a mi biblioteca',
              icon: const Icon(Icons.add),
              onPressed: () => _importOnline(item),
            ),
          ),
        );
      },
    );
  }

  Widget _buildResults(
    ThemeData theme,
    List<Map<String, dynamic>> playlists,
    List<Map<String, dynamic>> tracks,
    List<Map<String, dynamic>> tags,
  ) {
    if (_error != null) {
      return _empty(
        Icons.cloud_off,
        _error!,
        cta: _search,
        label: 'Reintentar',
      );
    }
    if (_query.isEmpty) {
      return _empty(
        Icons.search,
        'Busca por título, artista o etiqueta.',
        cta: () => _focus.requestFocus(),
        label: 'Buscar',
      );
    }
    if (_loading && playlists.isEmpty && tracks.isEmpty && tags.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (playlists.isEmpty && tracks.isEmpty && tags.isEmpty) {
      final hasFilters = _filters.isActive;
      return _empty(
        Icons.search_off,
        'No encontramos resultados para "$_query".',
        cta: hasFilters
            ? _clearFilters
            : () {
                _controller.clear();
                _search();
              },
        label: hasFilters ? 'Limpiar filtros' : 'Limpiar búsqueda',
      );
    }

    final scheme = theme.colorScheme;
    final m = context.metrics;
    return ListView(
      padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, m.xl),
      children: [
        if (playlists.isNotEmpty) ...[
          _sectionTitle(theme, 'Playlists'),
          ...playlists.map(
            (p) => Card(
              color: scheme.surfaceContainer,
              elevation: 0,
              margin: EdgeInsets.only(bottom: m.xs),
              child: ListTile(
                dense: true,
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(m.xxs + 2),
                  child: JuicyArtwork(
                    url: p['thumbnail']?.toString(),
                    size: 40,
                    borderRadius: BorderRadius.circular(m.xxs + 2),
                  ),
                ),
                title: Text(
                  p['title']?.toString() ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('${p['track_count'] ?? 0} pistas'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showPlaylist(
                  p['id']?.toString() ?? '',
                  p['title']?.toString() ?? 'Playlist',
                ),
              ),
            ),
          ),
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
              onTap: (tag) => _showTag(tag.raw),
            ),
          ),
        ],
      ],
    );
  }
}
