import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import 'charts_screen.dart';
import 'playlist_detail_screen.dart';
import 'new_releases_screen.dart';
import '../app_state.dart';
import '../data/library_index.dart' show LocalLibraryIndex, LocalTrackStatusEvent;
import '../data/search.dart' show MetadataField, MetadataHit, searchMetadata;
import '../data/db/database.dart' show LocalDatabase;
import '../local_library.dart' show LocalLibrary, LocalTrackStatus;
import '../theme.dart';
import '../widgets/appearance.dart';
import '../widgets/juicy_artwork.dart';
import '../widgets/juicy_chip_rail.dart';
import '../widgets/local_status_dot.dart';
import '../widgets/selected_track.dart';

num? _asNum(dynamic value) =>
    value is num ? value : num.tryParse(value?.toString() ?? '');

String _formatDuration(dynamic value) {
  final seconds = _asNum(value)?.round();
  if (seconds == null || seconds < 0) return '';
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String _artworkOf(Map<String, dynamic> item) =>
    (item['thumbnail'] ?? item['artwork'] ?? item['cover'])?.toString() ?? '';

/// Identificador con el que el índice local reconoce la pista (si lo tiene).
String _trackIdOf(Map<String, dynamic> item) =>
    (item['id'] ?? item['track_id'] ?? item['video_id'])?.toString().trim() ?? '';

String _metadataFieldLabel(MetadataField field) => switch (field) {
      MetadataField.title => 'Título',
      MetadataField.artist => 'Artista',
      MetadataField.tags => 'Etiquetas',
      MetadataField.notes => 'Notas',
      MetadataField.path => 'Ruta',
      MetadataField.lyrics => 'Letra',
    };

String _artistOf(Map<String, dynamic> item) {
  for (final key in const [
    'artist',
    'channel',
    'channel_title',
    'author',
    'playlist_title',
  ]) {
    final value = item[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) return value;
  }
  return 'Artista desconocido';
}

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
  static const _recentStorageKey = 'juicy_search_recent_v2';

  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  int _searchGeneration = 0;

  bool _loading = false;
  bool _videosLoading = false;
  String? _localError;
  String? _onlineError;
  String? _videosError;

  List<Map<String, dynamic>> _onlineResults = const [];
  List<Map<String, dynamic>> _onlinePlaylists = const [];
  List<Map<String, dynamic>> _playlists = const [];
  List<Map<String, dynamic>> _tracks = const [];
  List<Map<String, dynamic>> _tags = const [];
  List<Map<String, dynamic>> _videos = const [];
  List<Map<String, dynamic>> _recent = const [];
  List<Map<String, dynamic>> _localTracks = const [];
  List<MetadataHit> _metadataHits = const [];

  String get _query => _controller.text.trim();

  bool get _hasRecentHistory => _recent.isNotEmpty;

  /// Sólo el historial real guardado por el usuario. Sin historial no se
  /// inventan consultas: las pistas locales alimentan los tres tiles de
  /// imagen y la fila «New music videos».
  List<Map<String, dynamic>> get _recentItems => _recent;

  List<Map<String, dynamic>> get _recentArtwork =>
      _localTracks.take(3).toList();

  /// La biblioteca local manda; los resultados online son el fallback cuando
  /// todavía no hay pistas locales cargadas.
  List<Map<String, dynamic>> get _videoItems => _localTracks.isNotEmpty
      ? _localTracks.reversed.take(6).toList()
      : _videos;

  /// Metadatos que aún no están en «Mi biblioteca»: fuente local adicional,
  /// nunca un sustituto de la búsqueda online ni de los fallbacks offline.
  List<MetadataHit> get _metadataItems {
    final known = _tracks.map(_trackIdOf).where((id) => id.isNotEmpty).toSet();
    return _metadataHits.where((hit) => !known.contains(hit.trackId)).toList();
  }

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_onSettingsChanged);
    _loadRecent();
    _loadVideos();
    _loadLocalTracks();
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
    if (_query.isEmpty) {
      _loadVideos();
      _loadLocalTracks();
    } else {
      _search();
    }
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 350), () => _search());
  }

  List<Map<String, dynamic>> _maps(dynamic value) =>
      (value as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .toList();

  Future<void> _search({bool remember = false}) async {
    final generation = ++_searchGeneration;
    _debounce?.cancel();
    final query = _query;
    if (query.isEmpty) {
      setState(() {
        _loading = false;
        _localError = null;
        _onlineError = null;
        _onlineResults = const [];
        _onlinePlaylists = const [];
        _playlists = const [];
        _tracks = const [];
        _tags = const [];
        _metadataHits = const [];
      });
      return;
    }

    setState(() {
      _loading = true;
      _localError = null;
      _onlineError = null;
    });

    Map<String, dynamic> local = const {};
    Map<String, dynamic> online = const {};
    Map<String, dynamic> tagData = const {};
    List<MetadataHit> metadata = const [];
    Object? localFailure;
    Object? onlineFailure;
    List<Map<String, dynamic>> onlinePlaylists = const [];

    await Future.wait<void>([
      widget.settings.api
          .search(query)
          .then<void>((value) => local = value)
          .catchError((Object error) {
            localFailure = error;
          }),
      widget.settings.api
          .onlineSearch(query)
          .then<void>((value) => online = value)
          .catchError((Object error) {
            onlineFailure = error;
          }),
      widget.settings.api
          .tags()
          .then<void>((value) => tagData = value)
          .catchError((Object _) {}),
      _metadataSearch(query)
          .then<void>((value) => metadata = value)
          .catchError((Object _) {}),
      widget.settings.api
          .searchPlaylists(query)
          .then<void>((value) => onlinePlaylists = _maps(value['playlists']))
          .catchError((Object _) {}),
    ]);

    if (!mounted || generation != _searchGeneration) return;
    final normalizedQuery = query.toLowerCase();
    final resultTags = <String, Map<String, dynamic>>{};
    for (final tag in [..._maps(local['tags']), ..._maps(tagData['tags'])]) {
      final name =
          (tag['tag'] ?? tag['name'] ?? tag['title'])?.toString() ?? '';
      if (name.toLowerCase().contains(normalizedQuery)) resultTags[name] = tag;
    }

    setState(() {
      _onlineResults = _maps(online['results']);
      _onlinePlaylists = onlinePlaylists;
      _playlists = _maps(local['playlists']);
      _tracks = _maps(local['tracks']);
      _metadataHits = metadata;
      _tags = resultTags.values.toList();
      _localError = localFailure == null ? null : _friendlyError(localFailure!);
      _onlineError = onlineFailure == null
          ? null
          : 'YouTube no está disponible ahora. Inténtalo de nuevo.';
      _loading = false;
    });
    if (remember) unawaited(_rememberSearch(query));
  }

  Future<void> _loadVideos() async {
    setState(() {
      _videosLoading = true;
      _videosError = null;
    });
    try {
      final data = await widget.settings.api.onlineSearch(
        'new music videos 2026',
      );
      if (!mounted) return;
      setState(() => _videos = _maps(data['results']).take(12).toList());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _videos = const [];
        _videosError = 'No pudimos cargar los vídeos. Desliza para reintentar.';
      });
    } finally {
      if (mounted) setState(() => _videosLoading = false);
    }
  }

  /// Pistas de la biblioteca local para «Recent searches» y «New music videos»
  /// cuando no hay historial ni resultados online. No toca la búsqueda online.
  Future<void> _loadLocalTracks() async {
    try {
      final data = await widget.settings.api.search('');
      if (!mounted) return;
      setState(() => _localTracks = _maps(data['tracks']));
    } catch (_) {
      // Sin biblioteca local se mantienen los fallbacks online/offline.
    }
  }

  /// Fuente local adicional: `searchMetadata` sobre los índices FTS y la letra
  /// efectiva. Falla de forma aislada (sin BD, sin índice o sin FTS activo):
  /// la búsqueda online y los fallbacks offline siguen igual que antes.
  Future<List<MetadataHit>> _metadataSearch(String query) async {
    LocalDatabase? db = widget.settings.data?.db;
    if (db == null) {
      try {
        db = (await LocalLibraryIndex.instance()).db;
      } catch (_) {
        return const <MetadataHit>[];
      }
    }
    try {
      return await searchMetadata(db, query);
    } catch (_) {
      return const <MetadataHit>[];
    }
  }

  Future<void> _loadRecent() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_recentStorageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final items = decoded
          .whereType<Map>()
          .map(
            (item) => item.map((key, value) => MapEntry(key.toString(), value)),
          )
          .take(8)
          .toList();
      if (mounted) setState(() => _recent = items);
    } catch (_) {
      // Las búsquedas recientes son opcionales; la búsqueda sigue disponible.
    }
  }

  Future<void> _saveRecent() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_recentStorageKey, jsonEncode(_recent));
    } catch (_) {
      // No se muestra un falso estado de persistencia si el almacenamiento falla.
    }
  }

  Future<void> _rememberSearch(String query) async {
    final first = _tracks.isNotEmpty
        ? _tracks.first
        : _onlineResults.isNotEmpty
        ? _onlineResults.first
        : null;
    final item = <String, dynamic>{
      'query': query,
      'title': query,
      'artist': first == null
          ? 'Búsqueda reciente'
          : '${first['title'] ?? 'Resultado'} · ${_artistOf(first)}',
      'thumbnail': first == null ? '' : _artworkOf(first),
    };
    await _addRecent(item, key: query.toLowerCase());
  }

  Future<void> _rememberTrack(Map<String, dynamic> track) async {
    final id =
        (track['id'] ?? track['url'] ?? track['title'])?.toString() ?? '';
    await _addRecent(<String, dynamic>{
      ...track,
      'query': '',
      'artist': _artistOf(track),
    }, key: id.toLowerCase());
  }

  Future<void> _addRecent(
    Map<String, dynamic> item, {
    required String key,
  }) async {
    if (!mounted) return;
    final next = _recent.where((recent) {
      final recentKey =
          (recent['query']?.toString().isNotEmpty == true
                  ? recent['query']
                  : recent['id'] ?? recent['url'] ?? recent['title'])
              ?.toString()
              .toLowerCase();
      return recentKey != key;
    }).toList();
    next.insert(0, item);
    setState(() => _recent = next.take(8).toList());
    await _saveRecent();
  }

  void _openRecent(Map<String, dynamic> item) {
    final query = item['query']?.toString().trim() ?? '';
    if (query.isNotEmpty) {
      _controller.text = query;
      _controller.selection = TextSelection.collapsed(offset: query.length);
      _search();
      return;
    }
    final track = Map<String, dynamic>.from(item)..remove('query');
    selectTrack(track);
    requestPlayback(track);
    _focus.unfocus();
  }

  void _removeRecent(Map<String, dynamic> item) {
    setState(() => _recent = _recent.where((entry) => entry != item).toList());
    unawaited(_saveRecent());
  }

  void _selectOnline(Map<String, dynamic> item) {
    selectTrack(item);
    requestPlayback(item);
    unawaited(_rememberTrack(item));
    _focus.unfocus();
  }

  Future<void> _importOnline(Map<String, dynamic> item) async {
    try {
      await widget.settings.api.importFoundTrack(
        item['url']?.toString() ?? '',
        title: item['title']?.toString(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Canción añadida a tu biblioteca')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pudimos añadir esa canción')),
      );
    }
  }

  Future<void> _showPlaylist(String id, String title) async {
    if (id.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _TrackCollectionSheet(
        title: title,
        future: widget.settings.api.playlist(id),
        artworkBuilder: _artworkOf,
        onSelected: (track) {
          selectTrack(track);
          requestPlayback(track);
          unawaited(_rememberTrack(track));
        },
      ),
    );
  }

  Future<void> _showTag(String tag) async {
    if (tag.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _TrackCollectionSheet(
        title: 'Etiqueta: $tag',
        future: widget.settings.api.tracksByTag(tag),
        artworkBuilder: _artworkOf,
        onSelected: (track) {
          selectTrack(track);
          requestPlayback(track);
          unawaited(_rememberTrack(track));
        },
      ),
    );
  }

  void _goBack() {
    if (_query.isNotEmpty) {
      _controller.clear();
      _focus.unfocus();
      _search();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      _focus.unfocus();
    }
  }

  /// La flecha `↗` rellena el campo con la consulta sin lanzar la búsqueda.
  void _fillQuery(Map<String, dynamic> item) {
    final query = (item['query'] ?? item['title'])?.toString().trim() ?? '';
    if (query.isEmpty) {
      _openRecent(item);
      return;
    }
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    setState(() {});
    _focus.requestFocus();
  }

  void _searchShortcut(String query) {
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    _focus.unfocus();
    _search(remember: true);
  }

  Future<void> _refresh() =>
      _query.isEmpty ? _loadVideos() : _search(remember: false);

  @override
  Widget build(BuildContext context) =>
      JuicyAppearanceScope(child: _buildContent(context));

  Widget _buildContent(BuildContext context) {
    final m = context.metrics;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(m.xs, m.xs, m.xs, m.sm),
              child: _searchField(),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: _query.isEmpty ? _discovery() : _results(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchField() {
    final m = context.metrics;
    final colors = context.colors;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            label: 'Buscar música',
            child: Container(
              constraints: BoxConstraints(minHeight: m.touchTarget + m.xs),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(m.buttonRadius + m.xs),
                border: Border.all(
                  color: _focus.hasFocus ? colors.primary : colors.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Volver',
                    hint: 'Limpia la búsqueda o cierra esta pantalla',
                    child: IconButton(
                      tooltip: 'Volver',
                      onPressed: _goBack,
                      icon: const Icon(Icons.arrow_back),
                      style: IconButton.styleFrom(
                        minimumSize: Size(m.touchTarget, m.touchTarget),
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      onChanged: _onChanged,
                      onSubmitted: (_) => _search(remember: true),
                      textInputAction: TextInputAction.search,
                      textCapitalization: TextCapitalization.none,
                      style: context.type.bodyLarge?.copyWith(
                        color: colors.onSurface,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Type to search',
                        hintStyle: context.type.bodyLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        suffixIcon: _query.isEmpty
                            ? null
                            : Semantics(
                                button: true,
                                label: 'Limpiar búsqueda',
                                child: IconButton(
                                  tooltip: 'Limpiar búsqueda',
                                  onPressed: () {
                                    _controller.clear();
                                    _search();
                                    _focus.requestFocus();
                                  },
                                  icon: const Icon(Icons.close),
                                  style: IconButton.styleFrom(
                                    minimumSize: Size(
                                      m.touchTarget,
                                      m.touchTarget,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Buscar por voz',
                    hint: 'Comprueba si la entrada por voz está disponible',
                    child: IconButton(
                      tooltip: 'Buscar por voz',
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'La búsqueda por voz no está disponible en este dispositivo.',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.mic_none),
                      color: colors.primary,
                      style: IconButton.styleFrom(
                        minimumSize: Size(m.touchTarget, m.touchTarget),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(width: m.xs),
        Semantics(
          button: true,
          label: 'Filtros de búsqueda',
          child: IconButton(
            tooltip: 'Filtros de búsqueda',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Los filtros de búsqueda aún no están disponibles.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.tune),
            color: colors.primary,
            style: IconButton.styleFrom(
              backgroundColor: colors.surfaceContainerHigh,
              shape: const CircleBorder(),
              minimumSize: Size(m.touchTarget, m.touchTarget),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
      ],
    );
  }

  Widget _discovery() {
    final m = context.metrics;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, m.xl),
      children: [
        _sectionLabel('Recent searches'),
        SizedBox(height: m.xs),
        _recentArtworkRow(),
        SizedBox(height: m.sm),
        for (final item in _recentItems)
          _recentTile(item, removable: _hasRecentHistory),
        SizedBox(height: m.md),
        SizedBox(
          height: m.touchTarget * 2 * scale.clamp(1.0, 1.6),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Las tres tarjetas caben completas: se elimina el mínimo que
              // recortaba la tercera y se deja que el ancho se ajuste al viewport.
              final cardWidth = ((constraints.maxWidth - 2 * m.xs) / 3)
                  .clamp(0.0, 184.0)
                  .toDouble();
              return ListView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _shortcut(
                    'New releases',
                    Icons.new_releases_outlined,
                    () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => NewReleasesScreen(
                          settings: widget.settings,
                        ),
                      ),
                    ),
                    cardWidth,
                  ),
                  SizedBox(width: m.xs),
                  _shortcut(
                    'Charts',
                    Icons.bar_chart_rounded,
                    () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ChartsScreen(
                          settings: widget.settings,
                        ),
                      ),
                    ),
                    cardWidth,
                  ),
                  SizedBox(width: m.xs),
                  _shortcut(
                    'Moods & genres',
                    Icons.mood_outlined,
                    () => _searchShortcut('moods and genres'),
                    cardWidth,
                  ),
                ],
              );
            },
          ),
        ),
        SizedBox(height: m.lg),
        Row(
          children: [
            Expanded(child: _heading('New music videos')),
            if (_videosLoading && _videoItems.isEmpty)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ExcludeSemantics(
              child: Icon(
                Icons.chevron_right,
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        SizedBox(height: m.xs),
        _videosBody(),
      ],
    );
  }

  /// Etiqueta pequeña y gris de sección, como «Recent searches» en la captura.
  Widget _sectionLabel(String text) => Text(
    text,
    style: context.type.labelLarge?.copyWith(
      color: context.colors.onSurfaceVariant,
    ),
  );

  /// Tres tiles de imagen horizontales con su etiqueta, desde la biblioteca local.
  Widget _recentArtworkRow() {
    final m = context.metrics;
    final items = _recentArtwork;
    if (items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 2 * m.xs) / 3;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) SizedBox(width: m.xs),
              Expanded(child: _recentArtworkTile(items[i], width)),
            ],
          ],
        );
      },
    );
  }

  Widget _recentArtworkTile(Map<String, dynamic> item, double width) {
    final m = context.metrics;
    final title = item['title']?.toString() ?? 'Sin título';
    return Semantics(
      button: true,
      label: 'Reproducir $title de ${_artistOf(item)}',
      child: InkWell(
        onTap: () {
          selectTrack(item);
          requestPlayback(item);
          unawaited(_rememberTrack(item));
          _focus.unfocus();
        },
        borderRadius: BorderRadius.circular(m.cardRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            JuicyArtwork(
              url: _artworkOf(item),
              size: width,
              borderRadius: BorderRadius.circular(m.cardRadius),
            ),
            SizedBox(height: m.xxs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.labelMedium?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ),
                _LocalStatusSlot(trackId: _trackIdOf(item)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _videosBody() {
    final m = context.metrics;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final items = _videoItems;
    if (items.isEmpty) {
      return Text(
        _videosError ?? 'No hay vídeos nuevos disponibles.',
        style: context.type.bodyMedium?.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      );
    }
    return SizedBox(
      height: 224 * scale.clamp(1.0, 1.35),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => SizedBox(width: m.sm),
        itemBuilder: (context, index) => _videoCard(items[index]),
      ),
    );
  }

  Widget _recentTile(Map<String, dynamic> item, {bool removable = true}) {
    final m = context.metrics;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final title = item['query']?.toString().isNotEmpty == true
        ? item['query'].toString()
        : (item['title']?.toString() ?? 'Búsqueda reciente');
    return Semantics(
      button: true,
      label: 'Abrir búsqueda reciente $title',
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        minVerticalPadding: 0,
        leading: ExcludeSemantics(
          child: Icon(
            Icons.history_rounded,
            color: context.colors.onSurfaceVariant,
          ),
        ),
        title: Text(
          title,
          maxLines: scale > 1.3 ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.bodyLarge,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Hueco fijo alineado: el punto no parte el título ni añade fila.
            _LocalStatusSlot(trackId: _trackIdOf(item)),
            Semantics(
              button: true,
              label: 'Completar la búsqueda $title',
              child: IconButton(
                tooltip: 'Completar la búsqueda',
                onPressed: () => _fillQuery(item),
                icon: const Icon(Icons.north_east_rounded),
                color: context.colors.onSurfaceVariant,
                style: IconButton.styleFrom(
                  minimumSize: Size(m.touchTarget, m.touchTarget),
                ),
              ),
            ),
          ],
        ),
        onLongPress: removable ? () => _removeRecent(item) : null,
        onTap: () => _openRecent(item),
      ),
    );
  }

  Widget _shortcut(
    String label,
    IconData icon,
    VoidCallback onTap,
    double width,
  ) {
    final m = context.metrics;
    final colors = context.colors;
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: width,
        child: Card(
          margin: EdgeInsets.zero,
          color: colors.surfaceContainerLow,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(m.cardRadius),
            child: Padding(
              padding: EdgeInsets.all(m.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      icon,
                      color: colors.onSurfaceVariant,
                      size: m.lg,
                    ),
                  ),
                  SizedBox(height: m.xs),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _videoCard(Map<String, dynamic> item) {
    final m = context.metrics;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final title = item['title']?.toString() ?? 'Sin título';
    return Semantics(
      button: true,
      label: 'Reproducir vídeo $title de ${_artistOf(item)}',
      child: SizedBox(
        width: 156,
        child: InkWell(
          onTap: () => _selectOnline(item),
          borderRadius: BorderRadius.circular(m.cardRadius),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  JuicyArtwork(
                    url: _artworkOf(item),
                    size: 156,
                    borderRadius: BorderRadius.circular(m.cardRadius),
                  ),
                  Positioned(
                    right: m.xxs,
                    bottom: m.xxs,
                    child: ExcludeSemantics(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.colors.scrim.withValues(alpha: 0.72),
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(m.xxs),
                          child: Icon(
                            Icons.play_arrow,
                            color: context.colors.onPrimary,
                            size: m.lg,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: m.xs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: scale > 1.3 ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _LocalStatusSlot(trackId: _trackIdOf(item)),
                ],
              ),
              Text(
                _artistOf(item),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _results() {
    final m = context.metrics;
    final count =
        _onlineResults.length +
        _onlinePlaylists.length +
        _tracks.length +
        _metadataItems.length +
        _playlists.length +
        _tags.length;
    final hasFailure = _localError != null || _onlineError != null;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, m.xl),
      children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: LinearProgressIndicator(minHeight: 3),
          ),
        if (hasFailure)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: EdgeInsets.only(bottom: m.sm),
              child: Text(
                [_localError, _onlineError].whereType<String>().join('\n'),
                style: context.type.bodySmall?.copyWith(
                  color: context.colors.error,
                ),
              ),
            ),
          ),
        if (!_loading && count == 0 && !hasFailure)
          _empty(Icons.search_off, 'No encontramos resultados para "$_query".'),
        if (_onlineResults.isNotEmpty) ...[
          _groupHeading('YouTube', _onlineResults.length),
          for (final item in _onlineResults) _onlineTile(item),
          SizedBox(height: m.md),
        ],
        if (_onlinePlaylists.isNotEmpty) ...[
          _groupHeading(
            'Playlists de YouTube Music',
            _onlinePlaylists.length,
          ),
          for (final item in _onlinePlaylists) _onlinePlaylistTile(item),
          SizedBox(height: m.md),
        ],
        if (_tracks.isNotEmpty) ...[
          _groupHeading('Mi biblioteca', _tracks.length),
          for (final track in _tracks) _trackTile(track),
          SizedBox(height: m.md),
        ],
        if (_metadataItems.isNotEmpty) ...[
          _groupHeading('Metadata local', _metadataItems.length),
          for (final hit in _metadataItems) _metadataTile(hit),
          SizedBox(height: m.md),
        ],
        if (_playlists.isNotEmpty) ...[
          _groupHeading('Playlists', _playlists.length),
          for (final playlist in _playlists) _playlistTile(playlist),
          SizedBox(height: m.md),
        ],
        if (_tags.isNotEmpty) ...[
          _groupHeading('Etiquetas', _tags.length),
          JuicyChipRail(
            spacing: m.xs,
            // El `ListView` ya aporta el margen lateral de la pantalla.
            padding: EdgeInsets.zero,
            semanticsLabel: 'Etiquetas',
            children: <Widget>[
              for (final tag in _tags) JuicyRailItem(child: _tagChip(tag)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _groupHeading(String title, int count) {
    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsets.only(bottom: context.metrics.xs),
        child: Row(
          children: [
            Expanded(child: _heading(title)),
            Text(
              '$count',
              style: context.type.labelLarge?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heading(String text) => Text(
    text,
    style: context.type.titleLarge?.copyWith(fontWeight: FontWeight.w800),
  );

  Widget _onlineTile(Map<String, dynamic> item) {
    final title = item['title']?.toString() ?? 'Sin título';
    return _resultTile(
      item: item,
      title: title,
      subtitle: _artistOf(item),
      onTap: () => _selectOnline(item),
      actionLabel: 'Añadir $title a mi biblioteca',
      actionIcon: Icons.add_circle_outline,
      onAction: () => _importOnline(item),
    );
  }

  Widget _trackTile(Map<String, dynamic> track) {
    final title = track['title']?.toString() ?? 'Sin título';
    final duration = _formatDuration(
      track['duration_secs'] ?? track['duration'],
    );
    final bpm = _asNum(track['bpm']);
    final key = track['musical_key']?.toString() ?? '';
    final details = [
      _artistOf(track),
      if (bpm != null && bpm > 0) '${bpm.round()} BPM',
      if (key.isNotEmpty) key,
      if (duration.isNotEmpty) duration,
      if (track['downloaded'] == true) 'Descargada',
    ].join(' · ');
    return _resultTile(
      item: track,
      title: title,
      subtitle: details,
      onTap: () {
        selectTrack(track);
        requestPlayback(track);
        unawaited(_rememberTrack(track));
      },
      actionLabel: 'Reproducir $title',
      actionIcon: Icons.play_circle_outline,
      onAction: () {
        selectTrack(track);
        requestPlayback(track);
        unawaited(_rememberTrack(track));
      },
    );
  }

  Widget _metadataTile(MetadataHit hit) {
    final track = <String, dynamic>{
      'id': hit.trackId,
      'title': hit.title,
      'channel': hit.channel,
    };
    final where = hit.fields.map(_metadataFieldLabel).join(' · ');
    return _resultTile(
      item: track,
      title: hit.title,
      subtitle: 'Coincide en $where',
      onTap: () {
        selectTrack(track);
        requestPlayback(track);
        unawaited(_rememberTrack(track));
      },
      actionLabel: 'Reproducir ${hit.title}',
      actionIcon: Icons.play_circle_outline,
      onAction: () {
        selectTrack(track);
        requestPlayback(track);
        unawaited(_rememberTrack(track));
      },
    );
  }

  Widget _onlinePlaylistTile(Map<String, dynamic> item) {
    final title = item['title']?.toString() ?? 'Playlist';
    final count = item['video_count'];
    return _resultTile(
      item: item,
      title: title,
      subtitle: count is num && count > 0 ? '$count canciones' : 'Playlist pública',
      onTap: () => _importOnlinePlaylist(item),
      actionLabel: 'Importar $title',
      actionIcon: Icons.add_circle_outline,
      onAction: () => _importOnlinePlaylist(item),
    );
  }

  Future<void> _importOnlinePlaylist(Map<String, dynamic> item) async {
    final url = item['url']?.toString() ?? '';
    if (url.isEmpty) return;
    try {
      final imported = await widget.settings.api.importPlaylist(
        url,
        title: item['title']?.toString(),
      );
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PlaylistDetailScreen(
            settings: widget.settings,
            playlist: imported,
          ),
        ),
      );
      if (mounted) unawaited(_search());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo importar esa playlist ahora'),
        ),
      );
    }
  }

  Widget _playlistTile(Map<String, dynamic> playlist) {
    final title = playlist['title']?.toString() ?? 'Playlist';
    return _resultTile(
      item: playlist,
      title: title,
      subtitle: '${playlist['track_count'] ?? 0} pistas',
      onTap: () => _showPlaylist(playlist['id']?.toString() ?? '', title),
      actionLabel: 'Abrir $title',
      actionIcon: Icons.chevron_right,
      onAction: () => _showPlaylist(playlist['id']?.toString() ?? '', title),
    );
  }

  Widget _resultTile({
    required Map<String, dynamic> item,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required String actionLabel,
    required IconData actionIcon,
    required VoidCallback onAction,
  }) {
    final m = context.metrics;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    return Semantics(
      button: true,
      label: '$title, $subtitle',
      child: Card(
        margin: EdgeInsets.only(bottom: m.xs),
        color: context.colors.surfaceContainerLow,
        child: ListTile(
          contentPadding: EdgeInsets.fromLTRB(m.xs, m.xxs, 0, m.xxs),
          leading: JuicyArtwork(
            url: _artworkOf(item),
            size: m.touchTarget + m.xs,
            borderRadius: BorderRadius.circular(m.xs),
          ),
          title: Text(
            title,
            maxLines: scale > 1.3 ? 2 : 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            subtitle,
            maxLines: scale > 1.5 ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.colors.onSurfaceVariant),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Espacio reservado y alineado en todas las filas de resultados.
              _LocalStatusSlot(trackId: _trackIdOf(item)),
              Semantics(
                button: true,
                label: actionLabel,
                child: IconButton(
                  tooltip: actionLabel,
                  onPressed: onAction,
                  icon: Icon(actionIcon),
                  color: context.colors.primary,
                  style: IconButton.styleFrom(
                    minimumSize: Size(m.touchTarget, m.touchTarget),
                  ),
                ),
              ),
            ],
          ),
          onTap: onTap,
        ),
      ),
    );
  }

  Widget _tagChip(Map<String, dynamic> tag) {
    final name = (tag['tag'] ?? tag['name'] ?? tag['title'])?.toString() ?? '';
    final count = tag['count'];
    return Semantics(
      button: true,
      label: 'Abrir etiqueta $name${count == null ? '' : ', $count pistas'}',
      child: ActionChip(
        avatar: const Icon(Icons.sell_outlined, size: 18),
        label: Text(count == null ? name : '$name ($count)'),
        onPressed: () => _showTag(name),
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),
    );
  }

  Widget _empty(IconData icon, String text) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.metrics.lg,
        vertical: context.metrics.xl,
      ),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: 48, color: context.colors.primary),
          ),
          SizedBox(height: context.metrics.sm),
          Text(text, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _TrackCollectionSheet extends StatelessWidget {
  const _TrackCollectionSheet({
    required this.title,
    required this.future,
    required this.artworkBuilder,
    required this.onSelected,
  });

  final String title;
  final Future<Map<String, dynamic>> future;
  final String Function(Map<String, dynamic>) artworkBuilder;
  final ValueChanged<Map<String, dynamic>> onSelected;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Padding(
          padding: EdgeInsets.fromLTRB(m.md, m.xs, m.md, m.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: context.type.titleLarge),
              ),
              SizedBox(height: m.sm),
              Expanded(
                child: FutureBuilder<Map<String, dynamic>>(
                  future: future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(_friendlyError(snapshot.error!)),
                      );
                    }
                    final tracks =
                        (snapshot.data?['tracks'] as List? ?? const <dynamic>[])
                            .whereType<Map<String, dynamic>>()
                            .toList();
                    if (tracks.isEmpty) {
                      return const Center(child: Text('Sin canciones'));
                    }
                    return ListView.builder(
                      itemCount: tracks.length,
                      itemBuilder: (context, index) {
                        final track = tracks[index];
                        final trackTitle =
                            track['title']?.toString() ?? 'Sin título';
                        return Semantics(
                          button: true,
                          label: 'Reproducir $trackTitle',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: JuicyArtwork(
                              url: artworkBuilder(track),
                              size: m.touchTarget,
                              borderRadius: BorderRadius.circular(m.xs),
                            ),
                            title: Text(
                              trackTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(_artistOf(track)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _LocalStatusSlot(trackId: _trackIdOf(track)),
                                const Icon(Icons.play_arrow),
                              ],
                            ),
                            onTap: () {
                              onSelected(track);
                              Navigator.of(context).pop();
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hueco fijo para el punto de estado: el espacio se reserva aunque el índice
/// no esté disponible, para que todos los dots queden en la misma columna.
class _LocalStatusSlot extends StatefulWidget {
  const _LocalStatusSlot({required this.trackId});

  final String trackId;

  @override
  State<_LocalStatusSlot> createState() => _LocalStatusSlotState();
}

class _LocalStatusSlotState extends State<_LocalStatusSlot> {
  final LocalLibrary _library = LocalLibrary();
  StreamSubscription<LocalTrackStatusEvent>? _subscription;
  Future<LocalTrackStatus>? _status;

  @override
  void initState() {
    super.initState();
    _status = _readStatus();
    unawaited(_listen());
  }

  /// `LocalLibrary.statusOf` deriva de `LocalLibraryIndex.factsOf`
  /// (`downloaded_file`, `source_ref`, `jobs`). Ante cualquier fallo: `missing`.
  Future<LocalTrackStatus> _readStatus() async {
    if (widget.trackId.isEmpty) return LocalTrackStatus.missing;
    try {
      return await _library.statusOf(widget.trackId);
    } catch (_) {
      return LocalTrackStatus.missing;
    }
  }

  /// El punto se actualiza cuando cambia el estado de ESA pista, sin sondeo.
  Future<void> _listen() async {
    try {
      final index = await LocalLibraryIndex.instance();
      _subscription = index.statusChanges.listen((event) {
        if (!mounted || event.trackId != widget.trackId) return;
        setState(() => _status = _readStatus());
      });
    } catch (_) {
      // Sin índice el punto permanece en `missing`.
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return SizedBox(
      width: m.sm,
      height: m.sm,
      child: Center(
        child: FutureBuilder<LocalTrackStatus>(
          future: _status,
          initialData: LocalTrackStatus.missing,
          builder: (context, snapshot) => LocalStatusDot(
            status: snapshot.data ?? LocalTrackStatus.missing,
            trackId: widget.trackId,
            size: m.grid,
          ),
        ),
      ),
    );
  }
}
