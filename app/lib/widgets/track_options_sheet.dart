// Modal de opciones por pista: forma de `UI_REFERENCIA_2026-12-09.md` §7
// (hoja inferior con asa, cabecera, 3 botones cuadrados y lista vertical),
// con las sustituciones reales de la tabla de adaptación.
//
// ADR-00Y: aquí no hay descarga de audio desde YouTube. Importar usa el flujo
// de grants de archivos del usuario; exportar copia sólo archivos disponibles.
// Las opciones sin función real (Play next sin audio conectado, Save to
// playlist, Go to album/artist, etc.) se omiten: nunca se muestran inertes.
library;

import 'dart:async' show StreamSubscription, unawaited;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../data/library_index.dart';
import '../local_audio.dart';
import '../theme.dart';
import '../track_edits.dart';
import 'juicy_artwork.dart';
import 'juicy_chip_rail.dart';
import 'local_status_chip.dart';
import 'local_status_dot.dart';

/// Hook de selección de archivo que aporta el integrador (depende de plataforma).
///
/// Devuelve la ruta de un archivo de audio que la persona eligió y autorizó, o
/// `null` si canceló. La hoja NO inventa un selector: la ruta se entrega tal
/// cual a [JuicyApi.importLocalFile], que emite el grant de un solo uso antes
/// de importar. Sin este hook la acción queda explicada, pero no copia nada.
typedef TrackOptionsAudioPicker = Future<String?> Function();

/// Quitar la referencia de la biblioteca, SIN borrar el archivo de audio.
/// Se exige confirmación reforzada antes de llamarlo; sin él la opción se omite.
typedef TrackOptionsRemoveFromLibrary = Future<void> Function(String trackId);

/// Traduce cualquier fallo a lenguaje humano: jamás IP, puerto, token, URI,
/// ruta interna ni stack. Los códigos conocidos tienen texto fijo; el resto
/// cae en [fallback], propio de cada operación.
String humanTrackOptionsError(Object error, {required String fallback}) {
  if (error is ApiException) return error.message;
  return switch (humanFault(error, '').code) {
    'E_TIMEOUT' =>
      'El servicio tardó demasiado en responder. Inténtalo en unos minutos.',
    'E_OFFLINE' =>
      'El motor local no responde. Tu biblioteca sigue guardada en el dispositivo.',
    'E_SCHEMA' => 'La respuesta no se pudo leer. Inténtalo de nuevo.',
    _ => fallback,
  };
}

/// Panel desplegado bajo la cabecera y las acciones (siempre visibles).
enum _Panel { none, metadata, tags, importAudio, exportAudio }

class _ActionOutcome {
  const _ActionOutcome(this.message, [this.patch]);

  final String message;

  /// Parche ya guardado: se aplica sobre el estado releído para no mostrar
  /// datos obsoletos tras un guardado correcto (patrón de TrackEditorSheet).
  final Map<String, dynamic>? patch;
}

/// Hoja modal de opciones de una pista (tap largo o menú de puntos).
///
/// Todas las escrituras pasan por [JuicyApi]: `updateTrack` (PATCH) para
/// metadata, `setTags` para etiquetas y «Me gusta», `importLocalFile` para
/// archivos del usuario y `exportPlaylistFiles` para copias autorizadas. Tras cada operación correcta se relee el estado con `trackInfo`
/// y se avisa a [onChanged] para que quien abrió la hoja refresque su vista.
class TrackOptionsSheet extends StatefulWidget {
  const TrackOptionsSheet({
    super.key,
    required this.api,
    required this.track,
    this.onChanged,
    this.pickAudioFile,
    this.onRemoveFromLibrary,
    this.audio,
  });

  final JuicyApi api;
  final Map<String, dynamic> track;

  /// Se llama después de releer el estado, cuando una acción se guardó.
  final VoidCallback? onChanged;

  /// Selector de archivos del integrador; véase [TrackOptionsAudioPicker].
  final TrackOptionsAudioPicker? pickAudioFile;

  /// Quitar la referencia sin borrar el archivo; véase
  /// [TrackOptionsRemoveFromLibrary]. Sin él la opción no aparece.
  final TrackOptionsRemoveFromLibrary? onRemoveFromLibrary;

  /// Reproductor real opcional: habilita «Reproducir a continuación»,
  /// «Añadir a la cola» e «Iniciar mix» sobre su cola verdadera. Sin él esas
  /// opciones se omiten (no hay filas decorativas).
  final LocalAudio? audio;

  static Future<void> show(
    BuildContext context, {
    required JuicyApi api,
    required Map<String, dynamic> track,
    VoidCallback? onChanged,
    TrackOptionsAudioPicker? pickAudioFile,
    TrackOptionsRemoveFromLibrary? onRemoveFromLibrary,
    LocalAudio? audio,
  }) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(context.metrics.cardRadius),
          ),
        ),
        builder: (_) => TrackOptionsSheet(
          api: api,
          track: track,
          onChanged: onChanged,
          pickAudioFile: pickAudioFile,
          onRemoveFromLibrary: onRemoveFromLibrary,
          audio: audio,
        ),
      );

  @override
  State<TrackOptionsSheet> createState() => _TrackOptionsSheetState();
}

class _TrackOptionsSheetState extends State<TrackOptionsSheet> {
  static const _likeTag = 'me gusta';

  late Map<String, dynamic> _track;
  late final TextEditingController _title;
  late final TextEditingController _artist;
  late final TextEditingController _genre;
  late final TextEditingController _bpm;
  late final TextEditingController _key;
  late final TextEditingController _notes;
  late final TextEditingController _tagInput;
  late Future<LocalTrackStatus> _statusFuture;
  StreamSubscription<LocalTrackStatusEvent>? _statusChangesSub;

  List<String> _tags = <String>[];
  List<String> _knownTags = <String>[];
  _Panel _panel = _Panel.none;
  bool _busy = false;
  String? _notice;
  String? _error;

  String get _id => _track['id']?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    _track = widget.track;
    _title = TextEditingController();
    _artist = TextEditingController();
    _genre = TextEditingController();
    _bpm = TextEditingController();
    _key = TextEditingController();
    _notes = TextEditingController();
    _tagInput = TextEditingController();
    _tags = _stringList(_track['tags']);
    _resetForm();
    _statusFuture = _readLocalStatus();
    unawaited(_loadInitial());
    unawaited(_subscribeStatusChanges());
  }

  @override
  void dispose() {
    unawaited(_statusChangesSub?.cancel());
    _title.dispose();
    _artist.dispose();
    _genre.dispose();
    _bpm.dispose();
    _key.dispose();
    _notes.dispose();
    _tagInput.dispose();
    super.dispose();
  }

  static List<String> _stringList(Object? raw) => (raw as List? ?? const [])
      .map((value) => value.toString().trim())
      .where((value) => value.isNotEmpty)
      .toList();

  static String _text(Map<String, dynamic> source, List<String> keys) {
    for (final key in keys) {
      final value = source[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  /// Campos de la pista, con las mismas claves que usa `TrackEditorSheet`.
  void _resetForm() {
    _title.text = _text(_track, const ['title']);
    _artist.text = _text(_track, const ['artist', 'channel', 'uploader']);
    _genre.text = _text(_track, const ['genre']);
    final rawBpm = _track['bpm'];
    _bpm.text = rawBpm is num ? '${rawBpm.round()}' : '';
    _key.text = _text(_track, const ['musical_key', 'key']);
    _notes.text = _text(_track, const ['notes']);
  }

  int? _draftBpm() {
    final raw = _bpm.text.trim();
    if (raw.isEmpty) return null;
    return int.tryParse(raw) ?? double.tryParse(raw)?.round();
  }

  /// Estado honesto del chip: señales del índice Drift, o las que trae
  /// `trackInfo` cuando el índice no está disponible (pruebas/offline).
  LocalTrackStatus _derivedLocalStatus() {
    final files = _track['files'] as List? ?? const [];
    if (files.isNotEmpty || _track['downloaded'] == true) {
      return LocalTrackStatus.available;
    }
    if (_busy && _panel == _Panel.importAudio) {
      return LocalTrackStatus.importing;
    }
    return LocalTrackStatus.missing;
  }

  Future<LocalTrackStatus> _readLocalStatus() async {
    if (_id.isEmpty) return _derivedLocalStatus();
    try {
      final index = await LocalLibraryIndex.instance();
      // `factsOf` + la función pura: las mismas señales que el punto.
      return localTrackStatus(await index.factsOf(_id));
    } catch (_) {
      return _derivedLocalStatus();
    }
  }

  /// El punto y el chip siguen los cambios del índice mientras la hoja vive.
  Future<void> _subscribeStatusChanges() async {
    try {
      final index = await LocalLibraryIndex.instance();
      if (!mounted) return;
      _statusChangesSub = index.statusChanges.listen((event) {
        if (event.trackId != _id || !mounted) return;
        setState(
          () => _statusFuture = Future<LocalTrackStatus>.value(event.status),
        );
      });
    } catch (_) {
      // Sin índice Drift: el estado derivado sigue siendo honesto.
    }
  }

  /// Relee el estado actual antes de mostrar/editar, sin perder lo guardado.
  Future<Map<String, dynamic>> _readState() async {
    if (_id.isEmpty) return _track;
    try {
      final info = await widget.api.trackInfo(_id);
      return <String, dynamic>{..._track, ...info};
    } catch (_) {
      // Sin motor local: se conserva el estado que ya tenemos en la hoja.
      return _track;
    }
  }

  Future<void> _loadInitial() async {
    if (_id.isEmpty) return;
    try {
      final info = await widget.api.trackInfo(_id);
      if (!mounted) return;
      setState(() {
        _track = <String, dynamic>{..._track, ...info};
        _statusFuture = _readLocalStatus();
      });
      _resetForm();
      _tags = _stringList(_track['tags']);
    } catch (_) {
      // La hoja funciona con los datos recibidos al abrirla.
    }
  }

  Future<void> _loadKnownTags() async {
    try {
      final result = await widget.api.tags();
      final entries = result['tags'] as List? ?? const [];
      final names = entries
          .map((entry) => entry is Map
              ? entry['tag']?.toString().trim() ?? ''
              : entry.toString().trim())
          .where((name) => name.isNotEmpty)
          .toList();
      if (mounted) setState(() => _knownTags = names);
    } catch (_) {
      // Las sugerencias son opcionales: las actuales siempre se muestran.
    }
  }

  void _open(_Panel panel) {
    if (_busy) return;
    setState(() {
      _panel = panel;
      _notice = null;
      _error = null;
    });
    if (panel == _Panel.metadata) _resetForm();
    if (panel == _Panel.tags) {
      _tags = _stringList(_track['tags']);
      unawaited(_loadKnownTags());
    }
  }

  void _closePanel() {
    if (_busy) return;
    setState(() => _panel = _Panel.none);
  }

  /// Ejecuta una acción, da feedback humano y releva el estado tras el éxito.
  Future<void> _execute(
    Future<_ActionOutcome> Function() action, {
    required String failure,
  }) async {
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
      _statusFuture = _readLocalStatus();
    });
    try {
      final outcome = await action();
      final fresh = await _readState();
      final merged = <String, dynamic>{...fresh, ...?outcome.patch};
      if (!mounted) return;
      setState(() {
        _track = merged;
        _tags = _stringList(merged['tags']);
        _resetForm();
        _busy = false;
        _notice = outcome.message;
        _statusFuture = _readLocalStatus();
      });
      try {
        widget.onChanged?.call();
      } catch (_) {
        // Un fallo al refrescar la vista padre no convierte el guardado en error.
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = humanTrackOptionsError(error, fallback: failure);
        _statusFuture = _readLocalStatus();
      });
    }
  }

  /// Guarda con `PATCH /tracks/{id}` y el patrón de `track_edits.dart`:
  /// `buildDetailsPatch` normaliza BPM/key y el resto viaja como cadenas.
  Future<_ActionOutcome> _saveMetadata() async {
    if (_id.isEmpty) {
      throw StateError('Esta pista aún no tiene identificador.');
    }
    final draftBpm = _draftBpm();
    final patch = <String, dynamic>{
      if (draftBpm != null)
        ...buildDetailsPatch(bpm: draftBpm, key: _key.text)
      else
        'musical_key': _key.text.trim().isEmpty ? null : _key.text.trim(),
      'title': _title.text.trim(),
      'artist': _artist.text.trim(),
      'genre': _genre.text.trim(),
      'notes': _notes.text.trim(),
    };
    final response = await widget.api.updateTrack(_id, patch);
    return _ActionOutcome(
      'Cambios guardados en tu biblioteca.',
      <String, dynamic>{...patch, ...response},
    );
  }

  Future<_ActionOutcome> _saveTags() async {
    if (_id.isEmpty) {
      throw StateError('Esta pista aún no tiene identificador.');
    }
    final tags = List<String>.of(_tags);
    await widget.api.setTags(_id, tags);
    return _ActionOutcome(
      'Etiquetas guardadas.',
      <String, dynamic>{'tags': tags},
    );
  }

  /// «Me gusta» es real y persistente: una etiqueta más de la pista.
  Future<_ActionOutcome> _toggleLike() async {
    if (_id.isEmpty) {
      throw StateError('Esta pista aún no tiene identificador.');
    }
    final current = _stringList(_track['tags']);
    final liked = current.contains(_likeTag);
    final next = liked
        ? current.where((tag) => tag != _likeTag).toList()
        : <String>[...current, _likeTag];
    await widget.api.setTags(_id, next);
    return _ActionOutcome(
      liked ? 'Quitada de «Me gusta».' : 'Añadida a «Me gusta».',
      <String, dynamic>{'tags': next},
    );
  }

  void _addTag(String raw) {
    final tag = raw.trim().toLowerCase();
    if (tag.isEmpty || _tags.contains(tag)) return;
    setState(() => _tags = <String>[..._tags, tag]);
    _tagInput.clear();
  }

  void _removeTag(String tag) =>
      setState(() => _tags = _tags.where((item) => item != tag).toList());

  /// Importación explícita y autorizada: el usuario elige un archivo suyo y
  /// `importLocalFile` pide el grant antes de copiarlo. Nunca YouTube (ADR-00Y).
  Future<_ActionOutcome> _importAudio() async {
    // Picker real por defecto: pedir un archivo de audio del usuario.
    final picker = widget.pickAudioFile ??
        () async {
          final result = await FilePicker.pickFiles(type: FileType.audio);
          return result.isEmpty ? null : result.first.path;
        };
    final path = await picker();
    if (path == null || path.trim().isEmpty) {
      return const _ActionOutcome('Importación cancelada.');
    }
    await widget.api.importLocalFile(
      path: path,
      trackId: _id.isEmpty ? null : _id,
    );
    return const _ActionOutcome('Archivo añadido a esta pista.');
  }

  /// Playlist real que contiene la pista: la exportación existente trabaja
  /// por playlist (referencias ordenadas, sin duplicar audio).
  Future<String> _owningPlaylistId() async {
    try {
      final result = await widget.api.playlists();
      final entries = (result['playlists'] as List? ?? const [])
          .whereType<Map<String, dynamic>>();
      for (final entry in entries) {
        final id = entry['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final detail = await widget.api.playlist(id);
        final tracks = detail['tracks'] as List? ?? const [];
        if (tracks.any((item) =>
            item is Map && item['id']?.toString() == _id)) {
          return id;
        }
      }
    } catch (_) {
      // Sin índice de playlists disponible: se informa, no se copia nada.
    }
    return '';
  }

  /// Copia únicamente archivos disponibles y autorizados de esta pista, con el
  /// mecanismo de exportación existente (`POST /playlists/{id}/export`).
  /// Nunca adquiere audio nuevo: ADR-00Y, sin descarga desde YouTube.
  Future<_ActionOutcome> _exportAudio() async {
    if (_id.isEmpty) {
      throw StateError('Esta pista aún no tiene identificador.');
    }
    final info = await widget.api.trackInfo(_id);
    final files = (info['files'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((file) => (file['path']?.toString() ?? '').isNotEmpty)
        .toList();
    if (files.isEmpty) {
      return const _ActionOutcome(
        'No hay archivos disponibles y autorizados para esta pista.',
      );
    }
    var playlistId = _text(_track, const ['playlist_id', 'playlistId']);
    if (playlistId.isEmpty) playlistId = await _owningPlaylistId();
    if (playlistId.isEmpty) {
      return const _ActionOutcome(
        'Esta pista no pertenece a una playlist exportable. '
        'Añádela a una y vuelve a intentarlo.',
      );
    }
    await widget.api.exportPlaylistFiles(playlistId);
    return _ActionOutcome(
      'Se copiaron ${files.length} archivos disponibles y autorizados.',
    );
  }

  // ---------------------------------------------------------------------
  // Reproducción real opcional (sólo sobre LocalAudio, sin tocar ese archivo)
  // ---------------------------------------------------------------------

  Future<void> _playNext() => _execute(() async {
        final audio = widget.audio;
        if (audio == null) throw StateError('Sin reproductor.');
        final currentId = audio.currentTrack?['id']?.toString();
        final queue = audio.queue
            .where((item) => item['id']?.toString() != _id)
            .toList();
        final anchor =
            queue.indexWhere((item) => item['id']?.toString() == currentId);
        queue.insert(anchor >= 0 ? anchor + 1 : queue.length, _track);
        audio.setQueue(queue);
        if (anchor < 0) await audio.playIndex(0);
        return const _ActionOutcome('La pista suena a continuación.');
      }, failure: 'No pudimos cambiar la cola. Inténtalo de nuevo.');

  Future<void> _addToQueue() => _execute(() async {
        final audio = widget.audio;
        if (audio == null) throw StateError('Sin reproductor.');
        final queue = audio.queue.toList();
        if (!queue.any((item) => item['id']?.toString() == _id)) {
          queue.add(_track);
          audio.setQueue(queue);
        }
        return const _ActionOutcome('Pista añadida a la cola.');
      }, failure: 'No pudimos añadir la pista a la cola. Inténtalo de nuevo.');

  Future<void> _startMix() => _execute(() async {
        final audio = widget.audio;
        if (audio == null) throw StateError('Sin reproductor.');
        await audio.playTrack(_track);
        return const _ActionOutcome('Reproduciendo esta pista.');
      }, failure: 'No pudimos iniciar la reproducción. Inténtalo de nuevo.');

  /// Confirmación reforzada (aviso + casilla explícita + botón final) y sin
  /// borrar el archivo: sólo se quita la referencia de la biblioteca.
  Future<void> _confirmRemoval() async {
    final hook = widget.onRemoveFromLibrary;
    if (hook == null || _busy) return;
    var understood = false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (sheetContext, setDialogState) => AlertDialog(
          title: const Text('Quitar de la biblioteca'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'La pista dejará de aparecer en tu biblioteca. El archivo de '
                'audio NO se borra del dispositivo.',
              ),
              CheckboxListTile(
                value: understood,
                contentPadding: EdgeInsets.zero,
                title: const Text('Entiendo que el archivo se conserva'),
                onChanged: (value) =>
                    setDialogState(() => understood = value ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: understood
                  ? () => Navigator.of(dialogContext).pop(true)
                  : null,
              child: const Text('Sí, quitar'),
            ),
          ],
        ),
      ),
    );
    if (accepted != true || !mounted) return;
    await _execute(() async {
      await hook(_id);
      return const _ActionOutcome(
        'Pista quitada de la biblioteca. El archivo se conserva.',
      );
    }, failure: 'No pudimos quitar la pista. Inténtalo de nuevo.');
  }

  // ---------------------------------------------------------------------
  // Cabecera, botones cuadrados y lista vertical
  // ---------------------------------------------------------------------

  Widget _header(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final rawTitle = _text(_track, const ['title']);
    final title = rawTitle.isEmpty ? 'Pista' : rawTitle;
    final artist = _text(_track, const ['artist', 'channel', 'uploader']);
    final artwork = _text(_track, const ['thumbnail', 'artwork', 'cover']);
    final liked = _stringList(_track['tags']).contains(_likeTag);
    return Semantics(
      key: const Key('track-options-header'),
      container: true,
      label: 'Pista: $title${artist.isEmpty ? '' : ', $artist'}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          JuicyArtwork(
            url: artwork.isEmpty ? null : artwork,
            size: m.touchTarget,
            borderRadius: BorderRadius.circular(m.cardRadius),
            seed: _id,
          ),
          SizedBox(width: m.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.titleMedium,
                      ),
                      if (artist.isNotEmpty)
                        Text(
                          artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                // Punto + chip comparten el borde izquierdo de título y artista
                // y una altura fija: el rail nunca abre otra línea desalineada.
                // Sólo el texto queda excluido de la semántica, para que el
                // estado del archivo de audio siga siendo accesible.
                FutureBuilder<LocalTrackStatus>(
                  key: const Key('track-options-status'),
                  future: _statusFuture,
                  initialData: _derivedLocalStatus(),
                  builder: (context, snapshot) {
                    final status = snapshot.data ?? _derivedLocalStatus();
                    return JuicyChipRail(
                      // La columna de texto ya está alineada tras la carátula.
                      padding: EdgeInsets.zero,
                      spacing: m.grid / 2,
                      semanticsLabel: 'Estado local de la pista',
                      children: <Widget>[
                        JuicyRailItem(
                          child: Semantics(
                            container: true,
                            child: SizedBox.square(
                              dimension: m.sm,
                              child: Center(
                                child: LocalStatusDot(
                                  status: status,
                                  trackId: _id,
                                ),
                              ),
                            ),
                          ),
                        ),
                        JuicyRailItem(
                          child: LocalStatusChip(
                            status: status,
                            trackId: _id,
                            compact: true,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: liked ? 'Quitar me gusta' : 'Me gusta',
            child: IconButton(
              key: const Key('track-options-like'),
              tooltip: liked ? 'Quitar me gusta' : 'Me gusta',
              onPressed: _busy
                  ? null
                  : () => _execute(
                        _toggleLike,
                        failure: 'No pudimos guardar «Me gusta». Inténtalo de nuevo.',
                      ),
              icon: Icon(liked ? Icons.thumb_up : Icons.thumb_up_outlined),
              color: colors.primary,
              style: IconButton.styleFrom(
                minimumSize: Size(m.touchTarget, m.touchTarget),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Cerrar opciones',
            child: IconButton(
              key: const Key('track-options-close'),
              tooltip: 'Cerrar',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
              style: IconButton.styleFrom(
                minimumSize: Size(m.touchTarget, m.touchTarget),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _feedback(BuildContext context) {
    final message = _error ?? _notice;
    if (message == null) return const SizedBox.shrink();
    final colors = context.colors;
    return Padding(
      padding: EdgeInsets.only(top: context.metrics.xs),
      child: Semantics(
        key: const Key('track-options-feedback'),
        liveRegion: true,
        child: Text(
          message,
          style: context.type.bodySmall?.copyWith(
            color: _error == null ? colors.primary : colors.error,
          ),
        ),
      ),
    );
  }

  /// Botón cuadrado grande: icono centrado y etiqueta debajo (§7 de la guía).
  Widget _squareAction({
    required String key,
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    final m = context.metrics;
    final colors = context.colors;
    return Expanded(
      child: Semantics(
        key: Key(key),
        container: true,
        button: true,
        label: label,
        child: ExcludeSemantics(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: m.grid / 2),
            child: InkWell(
              onTap: _busy ? null : onPressed,
              borderRadius: BorderRadius.circular(m.cardRadius),
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(m.cardRadius),
                  ),
                  padding: EdgeInsets.all(m.xs),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: m.lg, color: colors.primary),
                      SizedBox(height: m.xs),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.labelMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _squareRow(BuildContext context) {
    final m = context.metrics;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: m.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _squareAction(
            key: 'track-options-action-metadata',
            label: 'Editar metadata',
            icon: Icons.edit_outlined,
            onPressed: () => _open(_Panel.metadata),
          ),
          _squareAction(
            key: 'track-options-action-tags',
            label: 'Editar etiquetas',
            icon: Icons.label_outline,
            onPressed: () => _open(_Panel.tags),
          ),
          // Tercer botón de la referencia («Share»): copia autorizada real.
          _squareAction(
            key: 'track-options-action-export',
            label: 'Exportar audio',
            icon: Icons.drive_file_move_outlined,
            onPressed: () => _open(_Panel.exportAudio),
          ),
        ],
      ),
    );
  }

  Widget _actionTile({
    required String key,
    required String label,
    required String hint,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final m = context.metrics;
    final colors = context.colors;
    return Semantics(
      key: Key(key),
      container: true,
      button: true,
      label: label,
      hint: hint,
      child: ExcludeSemantics(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          minTileHeight: m.touchTarget,
          leading: Icon(icon, color: colors.primary),
          title: Text(label),
          subtitle: hint.isEmpty
              ? null
              : Text(
                  hint,
                  style: context.type.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
          onTap: _busy ? null : onTap,
        ),
      ),
    );
  }

  Widget _optionsList(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // «Download» de la referencia: archivo del usuario autorizado.
          _actionTile(
            key: 'track-options-action-import',
            label: 'Importar audio',
            hint: 'Añade un archivo tuyo autorizado; sin descargas de YouTube',
            icon: Icons.audio_file_outlined,
            onTap: () => _open(_Panel.importAudio),
          ),
          if (widget.audio != null) ...[
            _actionTile(
              key: 'track-options-action-play-next',
              label: 'Reproducir a continuación',
              hint: 'Coloca la pista después de la que suena',
              icon: Icons.play_arrow_outlined,
              onTap: _playNext,
            ),
            _actionTile(
              key: 'track-options-action-queue',
              label: 'Añadir a la cola',
              hint: 'Añade la pista al final de la cola real',
              icon: Icons.queue_music_outlined,
              onTap: _addToQueue,
            ),
            _actionTile(
              key: 'track-options-action-mix',
              label: 'Iniciar mix',
              hint: 'Empieza la reproducción desde esta pista',
              icon: Icons.graphic_eq,
              onTap: _startMix,
            ),
          ],
          if (widget.onRemoveFromLibrary != null)
            _actionTile(
              key: 'track-options-action-remove',
              label: 'Quitar de la biblioteca',
              hint: 'Sólo quita la referencia; el archivo se conserva',
              icon: Icons.playlist_remove_outlined,
              onTap: _confirmRemoval,
            ),
        ],
      );

  Widget _field({
    required String key,
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    final m = context.metrics;
    return Padding(
      padding: EdgeInsets.only(bottom: m.sm),
      child: Semantics(
        container: true,
        label: label,
        child: TextField(
          key: Key(key),
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          decoration: InputDecoration(
            labelText: label,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(m.cardRadius),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panelActions({
    required String saveLabel,
    required VoidCallback onSave,
  }) {
    final m = context.metrics;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            key: const Key('track-options-back'),
            onPressed: _busy ? null : _closePanel,
            child: const Text('Volver'),
          ),
        ),
        SizedBox(width: m.xs),
        Expanded(
          child: FilledButton(
            onPressed: _busy ? null : onSave,
            child: Text(_busy ? 'Guardando…' : saveLabel),
          ),
        ),
      ],
    );
  }

  Widget _metadataPanel(BuildContext context) {
    final m = context.metrics;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('Editar metadata', style: context.type.titleMedium),
        ),
        SizedBox(height: m.sm),
        _field(
          key: 'track-options-field-title',
          label: 'Título',
          controller: _title,
        ),
        _field(
          key: 'track-options-field-artist',
          label: 'Artista',
          controller: _artist,
        ),
        _field(
          key: 'track-options-field-genre',
          label: 'Género',
          controller: _genre,
        ),
        _field(
          key: 'track-options-field-bpm',
          label: 'BPM',
          controller: _bpm,
          keyboardType: TextInputType.number,
        ),
        _field(
          key: 'track-options-field-key',
          label: 'Tonalidad',
          controller: _key,
        ),
        _field(
          key: 'track-options-field-notes',
          label: 'Notas',
          controller: _notes,
          maxLines: 3,
        ),
        _panelActions(
          saveLabel: 'Guardar cambios',
          onSave: () => _execute(
            _saveMetadata,
            failure: 'No pudimos guardar los cambios. Inténtalo de nuevo.',
          ),
        ),
      ],
    );
  }

  Widget _tagsPanel(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final suggestions =
        _knownTags.where((tag) => !_tags.contains(tag)).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('Editar etiquetas', style: context.type.titleMedium),
        ),
        SizedBox(height: m.xs),
        // Patrón de una sola fila deslizable: las etiquetas nunca se envuelven.
        JuicyChipRail(
          spacing: m.xs,
          // El panel ya aplica el margen lateral del tema.
          padding: EdgeInsets.zero,
          semanticsLabel: _tags.isEmpty
              ? 'Esta pista no tiene etiquetas'
              : 'Etiquetas actuales: ${_tags.join(', ')}',
          children: <Widget>[
            for (final tag in _tags)
              JuicyRailItem(
                child: InputChip(
                  key: Key('track-options-tag-$tag'),
                  label: Text(tag),
                  onDeleted: _busy ? null : () => _removeTag(tag),
                  tooltip: 'Quitar $tag',
                ),
              ),
            if (_tags.isEmpty)
              JuicyRailItem(
                child: Text(
                  'Esta pista no tiene etiquetas.',
                  style: context.type.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: m.sm),
        Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                label: 'Nueva etiqueta',
                child: TextField(
                  key: const Key('track-options-tag-input'),
                  controller: _tagInput,
                  onSubmitted: _busy ? null : _addTag,
                  decoration: InputDecoration(
                    labelText: 'Nueva etiqueta',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(m.cardRadius),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: m.xs),
            TextButton(
              key: const Key('track-options-add-tag'),
              onPressed: _busy ? null : () => _addTag(_tagInput.text),
              child: const Text('Añadir'),
            ),
          ],
        ),
        if (suggestions.isNotEmpty) ...[
          SizedBox(height: m.sm),
          Text(
            'Etiquetas de tu biblioteca',
            style: context.type.labelLarge,
          ),
          SizedBox(height: m.xxs),
          // Sugerencias en la misma fila, con barra invisible; si sobran, se
          // deslizan en lugar de saltar a otra línea desalineada.
          JuicyChipRail(
            spacing: m.xs,
            padding: EdgeInsets.zero,
            semanticsLabel: 'Etiquetas disponibles para añadir',
            children: <Widget>[
              for (final tag in suggestions)
                JuicyRailItem(
                  child: ActionChip(
                    key: Key('track-options-suggestion-$tag'),
                    label: Text(tag),
                    onPressed: _busy ? null : () => _addTag(tag),
                    tooltip: 'Añadir $tag',
                  ),
                ),
            ],
          ),
        ],
        SizedBox(height: m.sm),
        _panelActions(
          saveLabel: 'Guardar etiquetas',
          onSave: () => _execute(
            _saveTags,
            failure: 'No pudimos guardar las etiquetas. Inténtalo de nuevo.',
          ),
        ),
      ],
    );
  }

  Widget _explainPanel({
    required String key,
    required String explanation,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    final m = context.metrics;
    final colors = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            explanation,
            style: context.type.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        SizedBox(height: m.sm),
        FilledButton.tonal(
          key: Key(key),
          onPressed: _busy ? null : onPressed,
          child: Text(_busy ? 'Trabajando…' : buttonLabel),
        ),
        SizedBox(height: m.xs),
        OutlinedButton(
          key: const Key('track-options-back'),
          onPressed: _busy ? null : _closePanel,
          child: const Text('Volver'),
        ),
      ],
    );
  }

  Widget _activePanel(BuildContext context) {
    final m = context.metrics;
    if (_panel == _Panel.none) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: m.sm),
      child: switch (_panel) {
        _Panel.metadata => _metadataPanel(context),
        _Panel.tags => _tagsPanel(context),
        _Panel.importAudio => _explainPanel(
            key: 'track-options-import-button',
            explanation:
                'Añade un archivo de audio que tú elijas y autorices. Se copia '
                'a tu biblioteca mediante un permiso de un solo uso; no se '
                'descarga nada de YouTube ni se modifica el original.',
            buttonLabel: 'Elegir y añadir audio',
            onPressed: () => _execute(
              _importAudio,
              failure: 'No pudimos añadir el archivo. Inténtalo de nuevo.',
            ),
          ),
        _Panel.exportAudio => _explainPanel(
            key: 'track-options-export-button',
            explanation:
                'Sólo se copian los archivos de audio disponibles y autorizados '
                'de tu biblioteca. Los originales se conservan; no se obtiene '
                'audio nuevo de YouTube.',
            buttonLabel: 'Copiar audio disponible',
            onPressed: () => _execute(
              _exportAudio,
              failure: 'No pudimos copiar los archivos. Inténtalo de nuevo.',
            ),
          ),
        _Panel.none => const SizedBox.shrink(),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          m.md,
          m.xs,
          m.md,
          m.md + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context),
              _feedback(context),
              _squareRow(context),
              _optionsList(context),
              _activePanel(context),
            ],
          ),
        ),
      ),
    );
  }
}
