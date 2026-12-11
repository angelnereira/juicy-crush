import 'package:flutter/material.dart';

import '../theme.dart';
import 'bpm_dial.dart';

/// Hoja modal «Editar detalles». Es el único lugar de la app donde aparece el
/// dial de BPM; la ficha «Ahora suena» sólo muestra los valores como contexto.
///
/// Devuelve `{'bpm': int, 'musical_key': String}` al cerrar con Guardar.
class TrackDetailsSheet extends StatefulWidget {
  const TrackDetailsSheet({
    super.key,
    required this.title,
    required this.initialBpm,
    required this.initialKey,
  });

  final String title;

  /// Nulo cuando la pista no trae BPM: nunca se inventa un 120 de respaldo.
  final int? initialBpm;
  final String initialKey;

  @override
  State<TrackDetailsSheet> createState() => _TrackDetailsSheetState();
}

class _TrackDetailsSheetState extends State<TrackDetailsSheet> {
  late int? _bpm = widget.initialBpm;
  late bool _bpmTouched = widget.initialBpm != null;
  late final TextEditingController _key;

  @override
  void initState() {
    super.initState();
    _key = TextEditingController(text: widget.initialKey);
  }

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(<String, dynamic>{
      'bpm': _bpmTouched ? _bpm : null,
      'musical_key': _key.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          m.margin,
          m.xs,
          m.margin,
          m.xl + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Metadata · ${widget.title}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleLarge,
                ),
              ),
              SizedBox(height: m.sm),
              if (widget.initialBpm == null) ...<Widget>[
                Text(
                  'Sin BPM en el archivo. Ajústalo para guardarlo.',
                  style: context.type.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: m.xs),
              ],
              BpmDial(
                value: _bpm ?? 120,
                onChanged: (value) => setState(() {
                  _bpm = value;
                  _bpmTouched = true;
                }),
              ),
              SizedBox(height: m.md),
              TextField(
                controller: _key,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Key musical',
                  hintText: 'Ej. Am, F#m, 8A',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(m.cardRadius),
                  ),
                ),
              ),
              SizedBox(height: m.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  SizedBox(width: m.xs),
                  Expanded(
                    child: FilledButton(
                      onPressed: _save,
                      child: const Text('Guardar'),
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
