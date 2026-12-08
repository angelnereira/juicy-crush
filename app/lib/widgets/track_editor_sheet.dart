import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../data/library_index.dart';
import '../data/provenance.dart';
import '../theme.dart';
import '../track_edits.dart';
import 'bpm_dial.dart';

/// Editor único de BPM, key y cues de una pista.
///
/// Biblioteca y «Ahora suena» comparten esta hoja: no hay un segundo campo de
/// texto para BPM ni un editor de cues propio en la biblioteca. Toda escritura
/// pasa por [JuicyApi.updateTrack] (`PATCH /tracks/{id}`).
class TrackEditorSheet extends StatefulWidget {
  const TrackEditorSheet({
    super.key,
    required this.api,
    required this.track,
    this.onSaved,
  });

  final JuicyApi api;
  final Map<String, dynamic> track;

  /// Se llama después de una respuesta correcta del servidor, con el mapa
  /// resultante (datos originales + parche aplicado + respuesta).
  final ValueChanged<Map<String, dynamic>>? onSaved;

  /// Atajo para abrir la hoja y recibir el mapa guardado.
  static Future<Map<String, dynamic>?> show({
    required BuildContext context,
    required JuicyApi api,
    required Map<String, dynamic> track,
  }) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => TrackEditorSheet(api: api, track: track),
    );
  }

  @override
  State<TrackEditorSheet> createState() => _TrackEditorSheetState();
}

class _CueSlot {
  _CueSlot(this.slot, {required String position, required this.label})
    : position = TextEditingController(text: position);

  final int slot;
  final TextEditingController position;
  final TextEditingController label;
  double positionSecs = 0;

  void dispose() {
    position.dispose();
    label.dispose();
  }
}

class _TrackEditorSheetState extends State<TrackEditorSheet> {
  late int _bpm;
  late final TextEditingController _key;
  late final TextEditingController _title;
  late final TextEditingController _genre;
  late final TextEditingController _notes;
  late final List<_CueSlot> _cues;

  bool _saving = false;
  String? _error;
  String? _savedNotice;

  bool _linking = false;
  bool _linkCancelled = false;
  double? _linkProgress;
  String? _linkError;
  String? _linkNotice;

  static const _slotLetters = 'ABCD';

  @override
  void initState() {
    super.initState();
    final track = widget.track;
    _bpm = (track['bpm'] is num ? (track['bpm'] as num).round() : null) ?? 120;
    _key = TextEditingController(text: track['musical_key']?.toString() ?? '');
    _title = TextEditingController(text: track['title']?.toString() ?? '');
    _genre = TextEditingController(text: track['genre']?.toString() ?? '');
    _notes = TextEditingController(text: track['notes']?.toString() ?? '');
    final cues = cuesFromTrack(track);
    _cues = List.generate(4, (index) {
      final slot = index + 1;
      final cue = cueAt(cues, slot);
      final raw = cue?['position_secs'] ?? cue?['position'];
      final seconds = raw is num ? raw.toDouble() : 0.0;
      final slotDraft = _CueSlot(
        slot,
        position: seconds > 0 ? _formatPosition(seconds) : '',
        label: TextEditingController(text: cue?['label']?.toString() ?? ''),
      );
      slotDraft.positionSecs = seconds;
      return slotDraft;
    });
  }

  @override
  void dispose() {
    for (final cue in _cues) {
      cue.dispose();
    }
    _key.dispose();
    _title.dispose();
    _genre.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Acepta segundos ("12.5") o mm:ss ("1:30").
  double? _parsePosition(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final parts = text.split(':');
    if (parts.length == 2 || parts.length == 3) {
      final numbers = parts
          .map((part) => double.tryParse(part.trim()))
          .toList();
      if (numbers.every((number) => number != null)) {
        var result = 0.0;
        for (final number in numbers) {
          result = result * 60 + number!;
        }
        return result;
      }
    }
    return double.tryParse(text);
  }

  String _formatPosition(double seconds) {
    final total = seconds.round();
    final minutes = total ~/ 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${(total % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    final id = widget.track['id']?.toString() ?? '';
    if (id.isEmpty) {
      setState(() => _error = 'Esta pista aún no tiene identificador.');
      return;
    }
    final cueList = cuesFromTrack(widget.track);
    for (final cue in _cues) {
      final label = cue.label.text.trim();
      final seconds = _parsePosition(cue.position.text) ?? 0;
      if (seconds <= 0 && label.isEmpty) {
        cueList.removeWhere((item) => item['slot'] == cue.slot);
        continue;
      }
      final next = setCue(
        cueList,
        cue.slot,
        seconds,
        label.isEmpty ? 'Cue ${_slotLetters[cue.slot - 1]}' : label,
      );
      cueList
        ..clear()
        ..addAll(next);
    }
    final patch = <String, dynamic>{
      ...buildDetailsPatch(bpm: _bpm, key: _key.text),
      'title': _title.text.trim(),
      'genre': _genre.text.trim(),
      'notes': _notes.text.trim(),
      'cue_points': cueList.isEmpty ? null : cueList,
    };
    setState(() {
      _saving = true;
      _error = null;
      _savedNotice = null;
    });
    try {
      final response = await widget.api.updateTrack(id, patch);
      if (!mounted) return;
      final saved = <String, dynamic>{...widget.track, ...patch, ...response};
      widget.onSaved?.call(saved);
      Navigator.of(context).pop(saved);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo guardar la pista. Inténtalo de nuevo.';
        _saving = false;
      });
    }
  }

  /// Añade un MP3 local a la biblioteca de la app para esta pista.
  ///
  /// Se usa únicamente `/library/import` (ya existente). El archivo se copia
  /// al almacenamiento de la app; nunca se guarda una ruta externa. No se
  /// envían BPM, key ni cues leídos del MP3: la edición del usuario gana y no
  /// puede ser sobrescrita por metadatos importados.
  Future<void> _linkMp3() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.audio,
      allowedExtensions: const ['mp3'],
    );
    final path = picked.isEmpty ? null : picked.first.path;
    if (path == null || path.isEmpty || !mounted) return;

    setState(() {
      _linking = true;
      _linkCancelled = false;
      _linkProgress = 0;
      _linkError = null;
      _linkNotice = null;
    });
    try {
      // Paso 1: el servidor copia el archivo y calcula su SHA-256.
      // El backend vincula el archivo a esta pista por track_id sin duplicarla.
      await widget.api.importLocalFile(
        path: path,
        trackId: widget.track['id']?.toString(),
      );
      if (_linkCancelled || !mounted) return;
      setState(() {
        _linkProgress = 1;
        _linkNotice =
            'El archivo quedó vinculado a esta canción. '
            'Tus BPM, key y cues se han conservado.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _linkError = 'No se pudo añadir el archivo. Inténtalo de nuevo.';
      });
    } finally {
      if (mounted) setState(() => _linking = false);
    }
  }

  Widget _cueTile(_CueSlot cue) {
    final m = context.metrics;
    final colors = context.colors;
    final letter = _slotLetters[cue.slot - 1];
    return Semantics(
      container: true,
      label: 'Cue $letter',
      value: cue.positionSecs > 0
          ? '${_formatPosition(cue.positionSecs)}, ${cue.label.text}'
          : 'Sin fijar',
      child: Card(
        margin: EdgeInsets.only(bottom: m.xs),
        color: colors.surfaceContainerLow,
        child: Padding(
          padding: EdgeInsets.all(m.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    child: Text(
                      letter,
                      style: TextStyle(color: colors.onPrimaryContainer),
                    ),
                  ),
                  SizedBox(width: m.xs),
                  Text('Cue $letter', style: context.type.titleSmall),
                  const Spacer(),
                  TextButton(
                    onPressed: cue.positionSecs <= 0 && cue.label.text.isEmpty
                        ? null
                        : () => setState(() {
                            cue.positionSecs = 0;
                            cue.position.clear();
                            cue.label.clear();
                          }),
                    child: const Text('Quitar'),
                  ),
                ],
              ),
              SizedBox(height: m.xs),
              LayoutBuilder(
                builder: (context, constraints) {
                  final positionField = TextField(
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    controller: cue.position,
                    onChanged: (value) => setState(() {
                      cue.positionSecs = _parsePosition(value) ?? 0;
                    }),
                    decoration: InputDecoration(
                      labelText: 'Posición (mm:ss)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(m.cardRadius),
                      ),
                    ),
                  );
                  final labelField = TextField(
                    controller: cue.label,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Etiqueta',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(m.cardRadius),
                      ),
                    ),
                  );
                  final stacked =
                      constraints.maxWidth < 360 ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.3;
                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        positionField,
                        SizedBox(height: m.xs),
                        labelField,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: positionField),
                      SizedBox(width: m.xs),
                      Expanded(flex: 2, child: labelField),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text('Editar pista', style: context.type.titleLarge),
              ),
              SizedBox(height: m.sm),
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Título',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(m.cardRadius),
                  ),
                ),
              ),
              SizedBox(height: m.sm),
              BpmDial(
                value: _bpm,
                onChanged: (value) => setState(() => _bpm = value),
              ),
              SizedBox(height: m.md),
              TextField(
                controller: _key,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Key musical',
                  hintText: 'Ej. 8A, Am, F#m',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(m.cardRadius),
                  ),
                ),
              ),
              SizedBox(height: m.sm),
              TextField(
                controller: _genre,
                decoration: InputDecoration(
                  labelText: 'Género',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(m.cardRadius),
                  ),
                ),
              ),
              SizedBox(height: m.sm),
              TextField(
                controller: _notes,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Notas',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(m.cardRadius),
                  ),
                ),
              ),
              SizedBox(height: m.md),
              _ProvenanceSection(
                trackId: widget.track['id']?.toString() ?? '',
              ),
              SizedBox(height: m.md),
              Text('Cue points (hasta 4)', style: context.type.titleSmall),
              SizedBox(height: m.xs),
              for (final cue in _cues) _cueTile(cue),
              SizedBox(height: m.xs),
              OutlinedButton.icon(
                onPressed: _linking || _saving ? null : _linkMp3,
                icon: const Icon(Icons.attach_file),
                label: const Text('Vincular MP3 a esta canción'),
              ),
              if (_linkProgress != null) ...[
                SizedBox(height: m.xs),
                Semantics(
                  label: 'Vinculando MP3',
                  value: '${(_linkProgress! * 100).round()} por ciento',
                  child: LinearProgressIndicator(
                    value: _linkProgress,
                    minHeight: m.xxs + 2,
                  ),
                ),
                if (!_linkCancelled)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() => _linkCancelled = true),
                      child: const Text('Cancelar'),
                    ),
                  ),
              ],
              if (_linkError != null) ...[
                SizedBox(height: m.xs),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _linkError!,
                    style: context.type.bodySmall?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ),
              ],
              if (_linkNotice != null) ...[
                SizedBox(height: m.xs),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _linkNotice!,
                    style: context.type.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
              if (_error != null) ...[
                SizedBox(height: m.xs),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: context.type.bodySmall?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ),
              ],
              if (_savedNotice != null) ...[
                SizedBox(height: m.xs),
                Text(_savedNotice!, style: context.type.bodySmall),
              ],
              SizedBox(height: m.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  SizedBox(width: m.xs),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Guardando…' : 'Guardar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// FR-002: procedencia de la copia local, sólo lectura. Nunca muestra ni
/// sugiere una acción de adquisición: la política es deny-by-default.
class _ProvenanceSection extends StatelessWidget {
  const _ProvenanceSection({required this.trackId});

  final String trackId;

  static String _label(TrackProvenanceInfo info) {
    switch (info.originKind) {
      case 'user_file':
        return 'Archivo del usuario · licencia: ${info.license ?? 'no declarada'}';
      case 'authorized_source':
        return 'Fuente autorizada · licencia: ${info.license ?? 'no declarada'}';
      case 'youtube_reference':
        return 'Referencia de YouTube · no es un archivo local';
      default:
        return 'Origen desconocido · no se trata como archivo adquirido';
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Semantics(
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Procedencia', style: context.type.titleSmall),
          SizedBox(height: m.xxs),
          FutureBuilder<TrackProvenanceInfo>(
            future: LocalLibraryIndex.instance().then(
              (index) => TrackProvenanceApi(index.db).read(trackId),
            ),
            builder: (context, snapshot) {
              final info = snapshot.data ??
                  TrackProvenanceInfo(trackId: trackId);
              return Text(
                _label(info),
                style: context.type.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
