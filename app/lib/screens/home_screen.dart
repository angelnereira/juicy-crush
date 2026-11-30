import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';

enum QualityChoice { maximum, optimized, both }

extension QualityChoiceX on QualityChoice {
  String get value => switch (this) {
        QualityChoice.maximum => 'max',
        QualityChoice.optimized => 'optimized',
        QualityChoice.both => 'both',
      };

  String get description => switch (this) {
        QualityChoice.maximum => 'El mejor sonido disponible.',
        QualityChoice.optimized => 'Ocupa menos espacio en tu dispositivo.',
        QualityChoice.both => 'Guarda las dos versiones: mejor sonido y menos espacio.',
      };
}

/// Pantalla de importación: un enlace, una calidad y un botón. Sin datos
/// técnicos ni estados de conexión en la interfaz del DJ.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _storage = FlutterSecureStorage();
  static const _importError =
      'No pudimos importar el enlace. Comprueba que sea de YouTube o '
      'YouTube Music e inténtalo de nuevo.';

  final _urlController = TextEditingController();
  QualityChoice _quality = QualityChoice.maximum;

  bool _busy = false;
  String? _summary;
  String? _error;
  int _done = 0;
  int _total = 0;
  bool _showProgress = false;
  StreamSubscription<Map<String, dynamic>>? _eventsSub;

  AppSettings get settings => widget.settings;

  @override
  void initState() {
    super.initState();
    _loadDefaultQuality();
  }

  /// La calidad elegida en Ajustes se aplica también aquí, sin mostrar datos
  /// técnicos al DJ.
  Future<void> _loadDefaultQuality() async {
    try {
      final saved = await _storage.read(key: 'pref_quality');
      if (!mounted || saved == null || saved.isEmpty) return;
      setState(() {
        _quality = switch (saved) {
          'max' => QualityChoice.maximum,
          'optimized' => QualityChoice.optimized,
          'both' => QualityChoice.both,
          _ => _quality,
        };
      });
    } catch (_) {
      // La preferencia es opcional.
    }
  }

  @override
  void dispose() {
    _eventsSub?.cancel();
    _urlController.dispose();
    super.dispose();
  }

  List<String> get _urls => _urlController.text
      .split(RegExp(r'\s+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty && mounted) {
      setState(() => _urlController.text = text);
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    final urls = _urls;
    if (urls.isEmpty) {
      _message('Pega un enlace de YouTube o YouTube Music');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _summary = null;
      _done = 0;
      _total = 0;
      _showProgress = false;
    });

    try {
      // Solo pedimos lo que le interesa al DJ: cuántas canciones hay y cómo
      // se llama la lista. Nunca mostramos detalles técnicos.
      final preview = await settings.api.list(urls);
      if (!mounted) return;

      final playlistId = preview['playlist_id']?.toString() ??
          preview['id']?.toString() ?? '';
      Map<String, dynamic> detail = preview;
      if (playlistId.isNotEmpty) {
        try {
          detail = await settings.api.playlist(playlistId);
        } catch (_) {
          // El resumen es opcional: seguimos con lo que devolvió la lista.
        }
      }
      if (!mounted) return;

      final count = (detail['tracks'] as List? ?? const []).length;
      final title = detail['title']?.toString() ?? '';
      setState(() {
        _summary = title.isNotEmpty
            ? '$title · $count canciones listas'
            : '$count canciones listas para importar';
      });

      final created = await settings.api.startDownload({
        'urls': urls,
        'out_dir': settings.outDir,
        'quality': _quality.value,
        'jobs': settings.jobs,
        'playlist_subdir': settings.playlistSubdir,
      });
      if (!mounted) return;
      final jobId = created['job_id']?.toString() ?? '';
      if (jobId.isEmpty) throw StateError('job');

      setState(() {
        _total = count;
        _showProgress = true;
      });
      _listenJob(jobId);
    } catch (_) {
      // Los errores de red pueden contener direcciones o puertos: jamás se
      // muestran tal cual.
      _fail();
    }
  }

  void _listenJob(String jobId) {
    _eventsSub = settings.api
        .jobEvents(jobId)
        .timeout(const Duration(minutes: 60))
        .listen(
      (event) {
        if (!mounted) return;
        final line = ProgressLine.fromEvent(event);
        setState(() {
          if (line.total > 0) _total = line.total;
          if (const ['ok', 'skipped', 'failed'].contains(line.status)) {
            _done++;
          }
        });
        if (_total > 0 && _done >= _total) _finish(ok: true);
      },
      onError: (_) => _fail(),
      onDone: () => _finish(ok: true),
      cancelOnError: true,
    );
  }

  void _finish({required bool ok}) {
    if (_eventsSub == null) return;
    _eventsSub!.cancel();
    _eventsSub = null;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _showProgress = false;
    });
    if (ok) _message('Importación completada');
  }

  void _fail() {
    _eventsSub?.cancel();
    _eventsSub = null;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _showProgress = false;
      _error = _importError;
    });
  }

  /// Cancelar oculta el banner de progreso y detiene la importación.
  void _cancel() {
    _eventsSub?.cancel();
    _eventsSub = null;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _showProgress = false;
      _done = 0;
      _total = 0;
    });
    _message('Importación cancelada');
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(m.margin, m.xl, m.margin, m.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              SizedBox(height: m.xl),
              _buildLinkCard(),
              SizedBox(height: m.md),
              _buildQualityCard(),
              SizedBox(height: m.lg),
              _buildImportButton(),
              if (_error != null) ...[
                SizedBox(height: m.md),
                _buildNotice(Icons.info_outline, _error!, isError: true),
              ],
              if (_summary != null && _error == null) ...[
                SizedBox(height: m.md),
                _buildNotice(Icons.check_circle_outline, _summary!),
              ],
              if (_showProgress) ...[
                SizedBox(height: m.md),
                _buildProgressBanner(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final m = context.metrics;
    final colors = context.colors;
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(m.cardRadius),
          child: Image.asset(
            'assets/images/logo.png',
            width: m.touchTarget + m.lg,
            height: m.touchTarget + m.lg,
            fit: BoxFit.cover,
          ),
        ),
        SizedBox(width: m.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Importa tu música',
                style: context.type.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: m.xxs),
              Text(
                'Pega un enlace y nosotros hacemos el resto.',
                style: context.type.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLinkCard() {
    final m = context.metrics;
    final colors = context.colors;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(m.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.link, color: colors.primary),
                SizedBox(width: m.xs),
                Text('Tu enlace', style: context.type.titleMedium),
              ],
            ),
            SizedBox(height: m.sm),
            TextField(
              controller: _urlController,
              maxLines: 4,
              minLines: 3,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: 'Pega aquí un video o una playlist de YouTube '
                    'o YouTube Music',
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Pegar',
                      onPressed: _paste,
                      icon: const Icon(Icons.content_paste_go),
                    ),
                    IconButton(
                      tooltip: 'Limpiar',
                      onPressed: () => setState(() => _urlController.clear()),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: m.xs),
            Text(
              'Sirve para videos, playlists y música de YouTube.',
              style: context.type.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQualityCard() {
    final m = context.metrics;
    final colors = context.colors;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(m.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.high_quality, color: colors.primary),
                SizedBox(width: m.xs),
                Text('¿Cómo quieres la música?',
                    style: context.type.titleMedium),
              ],
            ),
            SizedBox(height: m.sm),
            SegmentedButton<QualityChoice>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: QualityChoice.maximum, label: Text('Máxima')),
                ButtonSegment(value: QualityChoice.optimized, label: Text('Ligera')),
                ButtonSegment(value: QualityChoice.both, label: Text('Ambas')),
              ],
              selected: {_quality},
              onSelectionChanged: (values) =>
                  setState(() => _quality = values.first),
            ),
            SizedBox(height: m.sm),
            Text(
              _quality.description,
              style: context.type.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportButton() {
    final m = context.metrics;
    return FilledButton.icon(
      onPressed: _busy ? null : _import,
      icon: const Icon(Icons.download_rounded),
      label: Text(_busy ? 'Importando…' : 'Importar'),
      style: FilledButton.styleFrom(
        minimumSize: Size.fromHeight(m.touchTarget + m.sm),
      ),
    );
  }

  Widget _buildNotice(IconData icon, String text, {bool isError = false}) {
    final m = context.metrics;
    final colors = context.colors;
    final background = isError
        ? colors.errorContainer
        : colors.primaryContainer;
    final foreground = isError
        ? colors.onErrorContainer
        : colors.onPrimaryContainer;
    return Container(
      padding: EdgeInsets.all(m.sm),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(m.cardRadius),
      ),
      child: Row(
        children: [
          Icon(icon, color: foreground),
          SizedBox(width: m.xs),
          Expanded(child: Text(text, style: TextStyle(color: foreground))),
        ],
      ),
    );
  }

  Widget _buildProgressBanner() {
    final m = context.metrics;
    final colors = context.colors;
    final foreground = colors.onSecondaryContainer;
    final progress =
        _total > 0 ? (_done / _total).clamp(0.0, 1.0).toDouble() : 0.0;
    return Container(
      padding: EdgeInsets.all(m.sm),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(m.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (_busy)
                SizedBox(
                  width: m.lg,
                  height: m.lg,
                  child: const CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(Icons.check_circle, color: foreground),
              SizedBox(width: m.xs),
              Expanded(
                child: Text(
                  _total > 0 ? '$_done de $_total' : 'Preparando…',
                  style: context.type.titleMedium?.copyWith(color: foreground),
                ),
              ),
              TextButton(onPressed: _cancel, child: const Text('Cancelar')),
            ],
          ),
          SizedBox(height: m.sm),
          LinearProgressIndicator(
            value: _total > 0 ? progress : null,
            minHeight: m.xxs * 2,
          ),
          SizedBox(height: m.xs),
          Text(
            'Importando canciones…',
            style: context.type.bodySmall?.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}
