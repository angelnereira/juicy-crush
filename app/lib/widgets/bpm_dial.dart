import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Aro violeta de BPM: arrastra el aro, toca el número para escribir un valor
/// exacto o usa los botones laterales para ajustar de uno en uno.
class BpmDial extends StatefulWidget {
  const BpmDial({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 60,
    this.max = 220,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  State<BpmDial> createState() => _BpmDialState();
}

class _BpmDialState extends State<BpmDial> {
  /// Píxeles arrastrados acumulados mientras no se completa un paso.
  double _dragUnits = 0.0;

  int _clamp(int number) =>
      number < widget.min ? widget.min : number > widget.max ? widget.max : number;

  void _resetDrag() => _dragUnits = 0.0;

  /// Un paso cada 12 dp, tanto en vertical (arriba suma) como en horizontal
  /// (derecha suma). El gesto es adicional a los botones +/-.
  void _accumulateDrag(double amount) {
    const stepPx = 12.0;
    _dragUnits += amount;
    while (_dragUnits.abs() >= stepPx) {
      final steps = (_dragUnits / stepPx).truncate();
      if (steps == 0) break;
      _dragUnits -= steps * stepPx;
      widget.onChanged(_clamp(widget.value + steps));
    }
  }

  Future<void> _editExact(BuildContext context) async {
    final controller = TextEditingController(text: '${widget.value}');
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        final dialogColors = dialogContext.colors;
        final dialogMetrics = dialogContext.metrics;
        return AlertDialog(
          title: const Text('BPM exacto'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'BPM',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  dialogMetrics.cardRadius,
                ),
              ),
            ),
            onSubmitted: (_) => Navigator.of(dialogContext).pop(
              int.tryParse(controller.text.trim()),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(
                int.tryParse(controller.text.trim()),
              ),
              child: const Text('Aplicar'),
            ),
          ],
          backgroundColor: dialogColors.surfaceContainerHigh,
        );
      },
    );
    controller.dispose();
    if (result == null) return;
    widget.onChanged(_clamp(result));
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final motion = context.motion;
    final progress =
        ((widget.value - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final size = (m.touchTarget * 3.75 * scale)
        .clamp(m.touchTarget * 3.0, m.touchTarget * 6.0)
        .toDouble();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: m.xs,
            children: [
              FocusTraversalOrder(
                order: const NumericFocusOrder(1),
                child: _stepButton(
                  m: m,
                  colors: colors,
                  icon: Icons.remove,
                  label: 'Bajar BPM',
                  hint: 'Quita un beat por minuto',
                  onPressed: () => widget.onChanged(_clamp(widget.value - 1)),
                ),
              ),
              FocusTraversalOrder(
                order: const NumericFocusOrder(2),
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ExcludeSemantics(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: progress, end: progress),
                          duration: context.motionDuration(motion.medium),
                          curve: motion.easeOut,
                          builder: (context, animatedProgress, child) {
                            return CustomPaint(
                              painter: _BpmDialPainter(
                                progress: animatedProgress,
                                trackColor: colors.surfaceContainerHighest,
                                valueColor: colors.primary,
                                tickColor: colors.outlineVariant,
                                stroke: m.sm,
                              ),
                              child: child,
                            );
                          },
                          child: const SizedBox.expand(),
                        ),
                      ),
                      Semantics(
                        slider: true,
                        label: 'Tempo de la pista',
                        value: '${widget.value} BPM',
                        increasedValue: '${_clamp(widget.value + 1)} BPM',
                        decreasedValue: '${_clamp(widget.value - 1)} BPM',
                        hint: 'Arrastra hacia arriba o la derecha para subir el '
                            'BPM; toca el número para escribirlo',
                        onIncrease: () =>
                            widget.onChanged(_clamp(widget.value + 1)),
                        onDecrease: () =>
                            widget.onChanged(_clamp(widget.value - 1)),
                        child: GestureDetector(
                          onTap: () => _editExact(context),
                          onVerticalDragStart: (_) => _resetDrag(),
                          onVerticalDragUpdate: (details) =>
                              _accumulateDrag(-details.delta.dy),
                          onVerticalDragEnd: (_) => _resetDrag(),
                          onHorizontalDragStart: (_) => _resetDrag(),
                          onHorizontalDragUpdate: (details) =>
                              _accumulateDrag(details.delta.dx),
                          onHorizontalDragEnd: (_) => _resetDrag(),
                          behavior: HitTestBehavior.opaque,
                          child: ExcludeSemantics(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${widget.value}',
                                  style: context.type.displaySmall?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'BPM',
                                  style: context.type.labelLarge?.copyWith(
                                    color: colors.onSurfaceVariant,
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
              ),
              FocusTraversalOrder(
                order: const NumericFocusOrder(3),
                child: _stepButton(
                  m: m,
                  colors: colors,
                  icon: Icons.add,
                  label: 'Subir BPM',
                  hint: 'Añade un beat por minuto',
                  onPressed: () => widget.onChanged(_clamp(widget.value + 1)),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: m.xs),
        Text(
          'Arrastra el aro o toca el número para ajustar el BPM',
          style: context.type.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _stepButton({
    required JuicyMetrics m,
    required ColorScheme colors,
    required IconData icon,
    required String label,
    required String hint,
    required VoidCallback onPressed,
  }) {
    return Semantics(
      button: true,
      label: label,
      hint: hint,
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon),
        color: colors.onSecondaryContainer,
        style: IconButton.styleFrom(
          backgroundColor: colors.secondaryContainer,
          minimumSize: Size(m.touchTarget, m.touchTarget),
        ),
      ),
    );
  }
}

class _BpmDialPainter extends CustomPainter {
  const _BpmDialPainter({
    required this.progress,
    required this.trackColor,
    required this.valueColor,
    required this.tickColor,
    required this.stroke,
  });

  final double progress;
  final Color trackColor;
  final Color valueColor;
  final Color tickColor;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - stroke;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const startAngle = -3 * math.pi / 4;
    const sweepAngle = 3 * math.pi / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweepAngle, false, trackPaint);

    final valuePaint = Paint()
      ..color = valueColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweepAngle * progress, false, valuePaint);

    final tickPaint = Paint()
      ..color = tickColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i <= 10; i++) {
      final angle = startAngle + sweepAngle * i / 10;
      final inner = radius - stroke * 1.8;
      final outer = radius - stroke * 1.2;
      canvas.drawLine(
        center + Offset(math.cos(angle) * inner, math.sin(angle) * inner),
        center + Offset(math.cos(angle) * outer, math.sin(angle) * outer),
        tickPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BpmDialPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.valueColor != valueColor ||
      oldDelegate.tickColor != tickColor ||
      oldDelegate.stroke != stroke;
}
