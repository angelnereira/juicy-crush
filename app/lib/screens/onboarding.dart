import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../theme.dart';

/// Calidad elegida en el onboarding (sóndalo informativo, sin ajustes de red).
enum OnboardingQuality { maxima, ligera, ambas }

extension _OnboardingQualityX on OnboardingQuality {
  String get label => switch (this) {
        OnboardingQuality.maxima => 'Máxima',
        OnboardingQuality.ligera => 'Ligera',
        OnboardingQuality.ambas => 'Ambas',
      };

  String get consequence => switch (this) {
        OnboardingQuality.maxima =>
          'El mejor sonido disponible (~320 kbps). Ocupa más espacio.',
        OnboardingQuality.ligera =>
          'Menos espacio (~192 kbps). Ideal para escuchar en el móvil.',
        OnboardingQuality.ambas =>
          'Guarda las dos versiones: ligera para el móvil, máxima para casa. '
          'Ocupa el doble de espacio.',
      };
}

/// Bienvenida de tres pasos. Se muestra una sola vez: guarda la marca
/// `onboarding_done` en almacenamiento seguro y también puede saltarse.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String doneKey = 'onboarding_done';

  static Future<bool> isDone() async =>
      await _storage.read(key: doneKey) == 'true';

  static Future<void> markDone() =>
      _storage.write(key: doneKey, value: 'true');

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  OnboardingQuality _quality = OnboardingQuality.ambas;

  static const int _steps = 3;

  Future<void> _finish() async {
    await OnboardingScreen.markDone();
    if (!mounted) return;
    widget.onFinished();
  }

  void _next() {
    if (_step == _steps - 1) {
      unawaited(_finish());
      return;
    }
    setState(() => _step += 1);
  }

  void _previous() {
    if (_step == 0) return;
    setState(() => _step -= 1);
  }

  /// Mantiene la navegación por gesto que ofrecía el PageView.
  void _onHorizontalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity <= -300 && _step < _steps - 1) {
      setState(() => _step += 1);
    } else if (velocity >= 300 && _step > 0) {
      setState(() => _step -= 1);
    }
  }

  Widget _stepView(JuicyMetrics m) => switch (_step) {
        0 => _stepOne(m),
        1 => _stepTwo(m),
        _ => _stepThree(m),
      };

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final motion = context.motion;
    final nextLabel = _step == _steps - 1 ? 'Empezar' : 'Siguiente';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(m.margin, m.xs, m.margin, m.xs),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(Icons.graphic_eq, color: colors.primary, size: m.xl),
                  ),
                  SizedBox(width: m.xs),
                  Text('juicy-crush', style: context.type.titleMedium),
                  const Spacer(),
                  Semantics(
                    button: true,
                    label: 'Saltar el tour',
                    hint: 'Cierra la bienvenida y usa la configuración actual',
                    child: Tooltip(
                      message: 'Saltar el tour',
                      child: TextButton(
                        onPressed: _finish,
                        child: const Text('Saltar'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                onHorizontalDragEnd: _onHorizontalDragEnd,
                child: Semantics(
                  label: 'Paso ${_step + 1} de $_steps',
                  child: AnimatedSwitcher(
                    duration: context.motionDuration(motion.medium),
                    switchInCurve: motion.easeOut,
                    switchOutCurve: motion.easeInOut,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position:
                            Tween<Offset>(
                              begin: const Offset(0.12, 0),
                              end: Offset.zero,
                            ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey<int>(_step),
                      child: _stepView(m),
                    ),
                  ),
                ),
              ),
            ),
            _indicator(m),
            Padding(
              padding: EdgeInsets.fromLTRB(
                m.margin,
                m.sm,
                m.margin,
                m.margin,
              ),
              child: FocusTraversalGroup(
                policy: OrderedTraversalPolicy(),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_step > 0)
                        FocusTraversalOrder(
                          order: const NumericFocusOrder(1),
                          child: Semantics(
                            button: true,
                            label: 'Paso anterior',
                            hint: 'Vuelve al paso anterior del tour',
                            child: Tooltip(
                              message: 'Paso anterior',
                              child: TextButton.icon(
                                onPressed: _previous,
                                icon: const Icon(Icons.arrow_back),
                                label: const Text('Atrás'),
                              ),
                            ),
                          ),
                        ),
                      SizedBox(width: m.sm),
                      FocusTraversalOrder(
                        order: const NumericFocusOrder(2),
                        child: Semantics(
                          button: true,
                          label: nextLabel,
                          hint: _step == _steps - 1
                              ? 'Guarda la bienvenida y abre la app'
                              : 'Avanza al siguiente paso del tour',
                          child: Tooltip(
                            message: nextLabel,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: FilledButton(
                                onPressed: _next,
                                child: Text(nextLabel),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepOne(JuicyMetrics m) {
    return _page(
      m: m,
      icon: Icons.queue_music,
      title: 'Trae tus listas',
      body: 'Pega tus enlaces favoritos, importa tus MP3 y ten todas tus '
          'canciones listas para mezclar en un mismo sitio.',
      children: [
        _bullet(Icons.link, 'Enlaces de YouTube y YouTube Music', m),
        _bullet(Icons.audio_file, 'Archivos de audio que ya tienes', m),
        _bullet(Icons.queue_music, 'Mezclas y listas ordenadas a tu gusto', m),
      ],
    );
  }

  Widget _stepTwo(JuicyMetrics m) {
    final colors = context.colors;
    return _page(
      m: m,
      icon: Icons.high_quality,
      title: 'Elige tu calidad',
      body: 'Tú decides cuánto espacio quieres usar. Podrás cambiarlo '
          'cuando quieras al descargar.',
      children: [
        Semantics(
          label: 'Calidad de descarga',
          value: _quality.label,
          hint: 'Elige la calidad que prefieres para tus canciones',
          child: SegmentedButton<OnboardingQuality>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: OnboardingQuality.maxima,
                label: Text('Máxima'),
              ),
              ButtonSegment(
                value: OnboardingQuality.ligera,
                label: Text('Ligera'),
              ),
              ButtonSegment(
                value: OnboardingQuality.ambas,
                label: Text('Ambas'),
              ),
            ],
            selected: {_quality},
            onSelectionChanged: (selection) =>
                setState(() => _quality = selection.first),
          ),
        ),
        SizedBox(height: m.sm),
        Semantics(
          liveRegion: true,
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(m.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.info_outline,
                      size: m.lg,
                      color: colors.primary,
                    ),
                  ),
                  SizedBox(width: m.xs),
                  Expanded(
                    child: Text(
                      _quality.consequence,
                      style: context.type.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stepThree(JuicyMetrics m) {
    final colors = context.colors;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final logoSize = 104.0 * scale;
    return _page(
      m: m,
      icon: Icons.celebration,
      title: 'Listo para pinchar',
      body: 'Tu biblioteca, tus cues y tu mezcla en un solo sitio. '
          'Pulsa «Empezar» y abre la pista que quieras.',
      children: [
        Semantics(
          image: true,
          label: 'Logo de juicy-crush',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(m.cardRadius),
            child: Image.asset(
              'assets/images/logo.png',
              width: logoSize,
              height: logoSize,
              fit: BoxFit.cover,
            ),
          ),
        ),
        SizedBox(height: m.sm),
        ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              _CueDot(color: AppColors.cueA, letter: 'A'),
              _CueDot(color: AppColors.cueB, letter: 'B'),
              _CueDot(color: AppColors.cueC, letter: 'C'),
              _CueDot(color: AppColors.cueD, letter: 'D'),
            ],
          ),
        ),
        SizedBox(height: m.sm),
        Text(
          'Calidad elegida: ${_quality.label}',
          style: context.type.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _page({
    required JuicyMetrics m,
    required IconData icon,
    required String title,
    required String body,
    required List<Widget> children,
  }) {
    final colors = context.colors;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final avatarRadius = m.xl * 2 * scale;
    return Padding(
      padding: EdgeInsets.fromLTRB(m.margin, m.md, m.margin, m.xs),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: m.xl),
            ExcludeSemantics(
              child: CircleAvatar(
                radius: avatarRadius,
                backgroundColor: colors.primaryContainer,
                child: Icon(
                  icon,
                  size: m.xl * 2 * scale,
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
            SizedBox(height: m.xl),
            Text(
              title,
              style: context.type.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: m.xs),
            Text(
              body,
              style: context.type.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: m.lg),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _bullet(IconData icon, String text, JuicyMetrics m) {
    final colors = context.colors;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: m.xxs),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(Icons.check_circle, size: m.lg, color: colors.primary),
          ),
          SizedBox(width: m.xs),
          ExcludeSemantics(
            child: Icon(icon, size: m.lg, color: colors.onSurfaceVariant),
          ),
          SizedBox(width: m.xs),
          Expanded(child: Text(text, style: context.type.bodyMedium)),
        ],
      ),
    );
  }

  Widget _indicator(JuicyMetrics m) {
    final colors = context.colors;
    final motion = context.motion;
    return Semantics(
      label: 'Paso ${_step + 1} de $_steps',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(_steps, (index) {
          final active = index == _step;
          return AnimatedContainer(
            duration: context.motionDuration(motion.medium),
            curve: motion.easeOut,
            margin: EdgeInsets.symmetric(horizontal: m.xxs),
            width: active ? m.lg : m.xxs * 2,
            height: m.xxs * 2,
            decoration: BoxDecoration(
              color: active ? colors.primary : colors.outlineVariant,
              borderRadius: BorderRadius.circular(m.buttonRadius),
            ),
          );
        }),
      ),
    );
  }
}

class _CueDot extends StatelessWidget {
  const _CueDot({required this.color, required this.letter});

  final Color color;
  final String letter;

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    return Container(
      width: m.touchTarget,
      height: m.touchTarget,
      margin: EdgeInsets.symmetric(horizontal: m.xxs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        shape: BoxShape.circle,
        border: Border.all(color: color),
      ),
      child: Center(
        child: Text(
          letter,
          style: context.type.labelLarge?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
