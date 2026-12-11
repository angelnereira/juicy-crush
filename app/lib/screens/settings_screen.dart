import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../local_engine.dart';
import '../local_share_server.dart';
import '../theme.dart';
import '../data/quality_option.dart';
import '../widgets/appearance.dart';
import '../version.dart';
import '../widgets/quality_selector.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _version = '$appVersion ($appBuild)';

  String _theme = 'dark';
  String _quality = 'max';
  String _language = 'es';
  bool _localMode = false;
  bool _startingLocal = false;
  bool _haptics = true;

  /// Tema compartido con el resto de pantallas. El integrador puede
  /// sustituir `MaterialApp.theme` por [JuicyAppearanceScope] en `main.dart`.
  ThemeData get _themeData => JuicyAppearance.instance.themeData;

  String get _qualityDescription => switch (_quality) {
        'max' => 'Preferencia para fuentes autorizadas: el mejor sonido disponible.',
        'optimized' => 'Preferencia para fuentes autorizadas: ocupa menos espacio.',
        'both' => 'Preferencia para fuentes autorizadas: guarda las dos versiones.',
        'wav' => 'Sin pérdida, PCM sin comprimir para edición DJ.',
        _ => '',
      };

  @override
  void initState() {
    super.initState();
    _localMode = widget.settings.baseUrl == LocalEngine.baseUrl;
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    await JuicyAppearance.instance.load();
    if (!mounted) return;
    setState(() {
      _theme = JuicyAppearance.instance.theme;
      _quality = JuicyAppearance.instance.quality;
      _language = JuicyAppearance.instance.language;
      _haptics = JuicyAppearance.instance.hapticsEnabled;
    });
  }

  LocalShareServer? _shareServer;

  Future<void> _toggleShareServer(bool value) async {
    if (value) {
      _shareServer ??= LocalShareServer();
      await _shareServer!.start();
    } else {
      await _shareServer?.stop();
    }
    if (mounted) setState(() {});
  }

  Future<void> _shareMixxxLink() async {
    final server = _shareServer;
    if (server == null) return;
    final url = 'http://${server.displayHost}:${server.port}/mixxx.m3u';
    await SharePlus.instance.share(
      ShareParams(text: 'Abre esta playlist en Mixxx: $url'),
    );
  }

  Future<void> _shareAudioFiles() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/juicy-crush/offline');
    if (!dir.existsSync()) return;
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.mp3'))
        .map((f) => XFile(f.path))
        .toList();
    if (files.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(files: files, text: 'Audios de juicy-crush'),
    );
  }

  Future<void> _toggleLocal(bool value) async {
    if (!value) {
      LocalEngine.stop();
      widget.settings.localFirst = false;
      await widget.settings.save();
      setState(() => _localMode = false);
      return;
    }
    if (!await LocalEngine.isAvailable) {
      if (!mounted) return;
      setState(() => _localMode = false);
      _notice('El modo local solo está disponible en ordenador. '
          'En el móvil sigue usando la app con conexión.');
      return;
    }
    setState(() => _startingLocal = true);
    final base = await LocalEngine.start();
    if (!mounted) return;
    setState(() => _startingLocal = false);
    if (base != null) {
      widget.settings.localFirst = true;
      widget.settings.update(base: base, tokenValue: '');
      await widget.settings.save();
      setState(() => _localMode = true);
      _notice('Modo local activado. Funciona sin conexión.');
      return;
    }
    if (Platform.isAndroid) {
      // El motor embebido no arrancó (permisos del SO), pero la biblioteca
      // local en Dart sí funciona sin conexión: ese es el modo local útil
      // en el móvil y no debe presentarse como un fallo.
      widget.settings.localFirst = true;
      await widget.settings.save();
      if (!mounted) return;
      setState(() => _localMode = true);
      _notice('Modo local activado en el dispositivo. '
          'Tu biblioteca funciona sin conexión.');
      return;
    }
    _notice('No se pudo activar el modo local. Inténtalo de nuevo.');
  }

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Acerca de: 5 toques en la versión desbloquean el diagnóstico.
  void _showAbout() {
    var taps = 0;
    var diagnosticsUnlocked = false;
    showDialog<void>(
      context: context,
      builder: (context) => Theme(
        data: _themeData,
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            final m = context.metrics;
            final colors = context.colors;
            return AlertDialog(
              icon: ClipRRect(
                borderRadius: BorderRadius.circular(m.cardRadius),
                child: Image.asset(
                  'assets/images/logo.png',
                  width: m.touchTarget + m.sm,
                  height: m.touchTarget + m.sm,
                  fit: BoxFit.cover,
                ),
              ),
              title: const Text('juicy-crush'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Tu música, lista para mezclar.',
                      textAlign: TextAlign.center,
                      style: context.type.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(height: m.md),
                    GestureDetector(
                      onTap: () {
                        taps++;
                        if (taps >= 5 && !diagnosticsUnlocked) {
                          diagnosticsUnlocked = true;
                          setDialogState(() {});
                        }
                      },
                      child: Text(
                        'Versión $_version',
                        textAlign: TextAlign.center,
                        style: context.type.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (diagnosticsUnlocked) ...[
                      SizedBox(height: m.sm),
                      const Divider(),
                      SizedBox(height: m.xs),
                      Text('Diagnóstico', style: context.type.titleSmall),
                      SizedBox(height: m.xs),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _showDiagnostics();
                        },
                        icon: const Icon(Icons.build_outlined),
                        label: const Text('Abrir diagnóstico'),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cerrar'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Zona técnica: solo se alcanza desde Acerca de → 5 toques → Diagnóstico.
  void _showDiagnostics() {
    showDialog<void>(
      context: context,
      builder: (context) => Theme(
        data: _themeData,
        child: AlertDialog(
          title: const Text('Diagnóstico'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Datos técnicos. No los compartas públicamente.',
                  style: context.type.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: context.metrics.sm),
                _diagnosticRow('URL base', widget.settings.baseUrl),
                _diagnosticRow('Carpeta de salida', widget.settings.outDir),
                _diagnosticRow(
                  'Token',
                  // NFR-009: nunca mostrar ni registrar el valor del token.
                  widget.settings.token.isEmpty ? '—' : '••••',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _diagnosticRow(String label, String value) {
    final m = context.metrics;
    final colors = context.colors;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: m.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: context.type.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          SizedBox(height: m.xxs),
          SelectableText(value, style: context.type.bodyMedium),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => JuicyAppearanceScope(
        child: _buildContent(context),
      );

  Widget _buildContent(BuildContext context) {
    final m = context.metrics;
    return Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(m.margin, m.xl, m.margin, m.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                SizedBox(height: m.md),
                _buildPreferencesCard(),
                SizedBox(height: m.md),
                _buildAutomaticCard(),
                SizedBox(height: m.md),
                _buildShareCard(),
                SizedBox(height: m.md),
                _buildLocalCard(),
                SizedBox(height: m.md),
                _buildAboutCard(),
              ],
            ),
          ),
        ),
      );
  }

  Widget _buildHeader() {
    final m = context.metrics;
    final colors = context.colors;
    final s = context.strings;
    return Row(
      children: [
        Icon(Icons.settings_outlined, color: colors.primary, size: m.xl),
        SizedBox(width: m.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.settings,
                style: context.type.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                s.tagline,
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

  Widget _card({required Widget child}) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(context.metrics.sm),
        child: child,
      ),
    );
  }

  Widget _buildPreferencesCard() {
    final m = context.metrics;
    final s = context.strings;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.preferences, style: context.type.titleMedium),
          SizedBox(height: m.sm),
          Text(s.theme, style: context.type.labelLarge),
          SizedBox(height: m.xs),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: 'dark',
                label: Text(s.dark),
                icon: const Icon(Icons.dark_mode_outlined),
              ),
              ButtonSegment(
                value: 'light',
                label: Text(s.light),
                icon: const Icon(Icons.light_mode_outlined),
              ),
            ],
            selected: {_theme},
            onSelectionChanged: (values) async {
              setState(() => _theme = values.first);
              await JuicyAppearance.instance.setTheme(_theme);
            },
          ),
          SizedBox(height: m.md),
          Text(s.quality, style: context.type.labelLarge),
          SizedBox(height: m.xs),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'max', label: Text(s.maxQuality)),
              ButtonSegment(value: 'optimized', label: Text(s.optimizedQuality)),
              ButtonSegment(value: 'both', label: Text(s.bothQuality)),
              const ButtonSegment(value: 'wav', label: Text('WAV')),
            ],
            selected: {_quality},
            onSelectionChanged: (values) async {
              setState(() => _quality = values.first);
              await JuicyAppearance.instance.setQuality(_quality);
            },
          ),
          SizedBox(height: m.xs),
          // Calidades reales del catálogo local: sin procedencia autorizada
          // no hay opciones y el control lo dice explícitamente (B-9).
          QualitySelector(
            candidates: const <QualityOption>[],
            authorizationRef: null,
            catalog: QualityCatalog.unknown,
          ),
          SizedBox(height: m.xs),
          Text(
            _qualityDescription,
            style: context.type.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Vibración'),
            subtitle: const Text('Respuesta táctil en los controles'),
            value: _haptics,
            onChanged: (value) {
              setState(() => _haptics = value);
              unawaited(JuicyAppearance.instance.setHapticsEnabled(value));
            },
          ),
          // ADR-00Y: «Descarga automática» se retira. La importación ya no
          // baja audio de YouTube; sólo registra fuentes autorizadas.
          Text(s.languageLabel, style: context.type.labelLarge),
          SizedBox(height: m.xs),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'es', label: Text(s.spanish)),
              ButtonSegment(value: 'en', label: Text(s.english)),
            ],
            selected: {_language},
            onSelectionChanged: (values) async {
              setState(() => _language = values.first);
              await JuicyAppearance.instance.setLanguage(_language);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAutomaticCard() {
    final m = context.metrics;
    final settings = widget.settings;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Automático', style: context.type.titleMedium),
          SizedBox(height: m.xs),
          Text(
            'Estas acciones ocurren al importar archivos autorizados, sin que tengas que hacer nada.',
            style: context.type.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Analizar tempo y tonalidad'),
            subtitle: const Text('Sólo canciones de menos de 6 minutos.'),
            value: settings.autoAnalyzeOnDownload,
            onChanged: (value) {
              setState(() => settings.update(autoAnalyze: value));
              settings.save();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Buscar carátulas automáticamente'),
            subtitle: const Text('Muestra la portada real de cada canción.'),
            value: settings.autoFetchArtwork,
            onChanged: (value) {
              setState(() => settings.update(fetchArtwork: value));
              settings.save();
            },
          ),
          Text(
            'Duración máxima: ${settings.analysisMaxDurationSec ~/ 60} min',
            style: context.type.labelLarge,
          ),
          Slider(
            value: settings.analysisMaxDurationSec.toDouble(),
            min: 120,
            max: 600,
            divisions: 8,
            label: '${settings.analysisMaxDurationSec ~/ 60} min',
            onChanged: (value) {
              setState(() => settings.update(maxDuration: value.round()));
            },
            onChangeEnd: (_) => settings.save(),
          ),
          Text(
            'Confianza mínima del análisis: '
            '${(settings.analysisConfidenceMin * 100).toStringAsFixed(0)}%',
            style: context.type.labelLarge,
          ),
          Slider(
            value: settings.analysisConfidenceMin,
            min: 0.1,
            max: 0.9,
            divisions: 8,
            label: '${(settings.analysisConfidenceMin * 100).toStringAsFixed(0)}%',
            onChanged: (value) {
              setState(() => settings.update(minConfidence: value));
            },
            onChangeEnd: (_) => settings.save(),
          ),
        ],
      ),
    );
  }

  Widget _buildShareCard() {
    final m = context.metrics;
    final running = _shareServer?.isRunning ?? false;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Compartir y Mixxx', style: context.type.titleMedium),
          SizedBox(height: m.xs),
          Text(
            'Los audios quedan en este dispositivo. Comparte por Wi-Fi con '
            'Mixxx sin descargar en el PC, o por Bluetooth.',
            style: context.type.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Servidor local para Mixxx'),
            subtitle: Text(
              running ? 'Activo en ${_shareServer?.displayHost ?? '…'}:${_shareServer?.port ?? ''}'
                  : 'Apagado. Mixxx abre el enlace que aparece al activarlo.',
            ),
            value: running,
            onChanged: _toggleShareServer,
          ),
          if (running) ...[
            SelectableText(
              'http://${_shareServer?.displayHost}:${_shareServer?.port}/mixxx.m3u',
              style: context.type.bodySmall,
            ),
            SizedBox(height: m.xs),
            OutlinedButton.icon(
              onPressed: _shareMixxxLink,
              icon: const Icon(Icons.share),
              label: const Text('Compartir enlace M3U'),
            ),
            SizedBox(height: m.xs),
            OutlinedButton.icon(
              onPressed: _shareAudioFiles,
              icon: const Icon(Icons.bluetooth),
              label: const Text('Compartir MP3 por Bluetooth'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLocalCard() {
    final m = context.metrics;
    final s = context.strings;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.localMode, style: context.type.titleMedium),
          SizedBox(height: m.xs),
          Text(
            'Funciona sin conexión. Puedes seguir usando la app aunque no '
            'tengas internet.',
            style: context.type.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_startingLocal ? 'Activando…' : 'Modo local'),
            subtitle: const Text('Funciona sin conexión'),
            value: _localMode,
            onChanged: _startingLocal ? null : _toggleLocal,
          ),
        ],
      ),
    );
  }

  Widget _buildAboutCard() {
    final m = context.metrics;
    final colors = context.colors;
    final s = context.strings;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: colors.primary),
              SizedBox(width: m.xs),
              Text(s.moreInfo, style: context.type.titleMedium),
            ],
          ),
          SizedBox(height: m.sm),
          OutlinedButton.icon(
            onPressed: _showAbout,
            icon: const Icon(Icons.favorite_outline),
            label: Text(s.about),
          ),
        ],
      ),
    );
  }
}
