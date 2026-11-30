import 'package:flutter/material.dart';

import '../theme.dart';

enum _CueShape { circle, diamond, triangle, square }

class _CueDef {
  const _CueDef(this.letter, this.color, this.shape);

  final String letter;
  final Color color;
  final _CueShape shape;
}

/// Cuatro marcadores de cue con letra, forma y color propios.
/// Cada zona táctil supera las 48 dp recomendadas; mantener pulsado limpia
/// el cue (si se proporciona [onClear]).
class CuePad extends StatelessWidget {
  const CuePad({
    super.key,
    required this.onTap,
    this.labels = const ['', '', '', ''],
    this.onClear,
    this.tapHint,
  });

  final ValueChanged<int> onTap;
  final List<String> labels;
  final ValueChanged<int>? onClear;

  /// Texto que sustituye la ayuda por defecto del toque (por ejemplo, cuando
  /// al tocar el cue se salta a su posición en lugar de fijarlo).
  final String? tapHint;

  static const List<_CueDef> _cues = [
    _CueDef('A', AppColors.cueA, _CueShape.circle),
    _CueDef('B', AppColors.cueB, _CueShape.diamond),
    _CueDef('C', AppColors.cueC, _CueShape.triangle),
    _CueDef('D', AppColors.cueD, _CueShape.square),
  ];

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var i = 0; i < _cues.length; i++)
            FocusTraversalOrder(
              order: NumericFocusOrder(i.toDouble()),
              child: _CueTile(
                index: i,
                def: _cues[i],
                label: i < labels.length ? labels[i] : '',
                onTap: onTap,
                onClear: onClear,
                tapHint: tapHint,
              ),
            ),
        ],
      ),
    );
  }
}

class _CueTile extends StatefulWidget {
  const _CueTile({
    required this.index,
    required this.def,
    required this.label,
    required this.onTap,
    this.onClear,
    this.tapHint,
  });

  final int index;
  final _CueDef def;
  final String label;
  final ValueChanged<int> onTap;
  final ValueChanged<int>? onClear;
  final String? tapHint;

  @override
  State<_CueTile> createState() => _CueTileState();
}

class _CueTileState extends State<_CueTile> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    if (!mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final motion = context.motion;
    final side = m.touchTarget * 1.6;
    final hasClear = widget.onClear != null;
    final tapAction = widget.tapHint ?? 'Marcar cue ${widget.def.letter}';
    final tapHelp = widget.tapHint ?? 'Toca para marcar el cue';

    return Tooltip(
      message: hasClear
          ? '$tapAction; mantén pulsado para limpiar'
          : tapAction,
      child: Semantics(
        button: true,
        label: 'Cue ${widget.def.letter}',
        value: widget.label.isEmpty ? 'Sin etiqueta' : widget.label,
        hint: hasClear ? '$tapHelp; mantén pulsado para limpiar' : tapHelp,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 1.0, end: _pressed ? 0.92 : 1.0),
          duration: context.motionDuration(motion.fast),
          curve: motion.easeOut,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: InkWell(
            onTap: () => widget.onTap(widget.index),
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            onLongPress: hasClear
                ? () {
                    _setPressed(false);
                    widget.onClear!(widget.index);
                  }
                : null,
            borderRadius: BorderRadius.circular(m.cardRadius),
            child: Container(
              width: side,
              height: side,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(m.cardRadius),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ExcludeSemantics(
                    child: CustomPaint(
                      painter: _CueShapePainter(
                        color: widget.def.color,
                        shape: widget.def.shape,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Text(
                    widget.def.letter,
                    style: context.type.labelLarge?.copyWith(
                      color: widget.def.color,
                      fontWeight: FontWeight.bold,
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
}

class _CueShapePainter extends CustomPainter {
  const _CueShapePainter({required this.color, required this.shape});

  final Color color;
  final _CueShape shape;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 * 0.82;
    final fill = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    switch (shape) {
      case _CueShape.circle:
        canvas.drawCircle(center, radius, fill);
        canvas.drawCircle(center, radius, outline);
      case _CueShape.diamond:
        final path = Path()
          ..moveTo(center.dx, center.dy - radius)
          ..lineTo(center.dx + radius, center.dy)
          ..lineTo(center.dx, center.dy + radius)
          ..lineTo(center.dx - radius, center.dy)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, outline);
      case _CueShape.triangle:
        final path = Path()
          ..moveTo(center.dx, center.dy - radius)
          ..lineTo(center.dx + radius * 0.9, center.dy + radius * 0.7)
          ..lineTo(center.dx - radius * 0.9, center.dy + radius * 0.7)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, outline);
      case _CueShape.square:
        final rect = Rect.fromCircle(center: center, radius: radius);
        final rounded = RRect.fromRectAndRadius(rect, const Radius.circular(4));
        canvas.drawRRect(rounded, fill);
        canvas.drawRRect(rounded, outline);
    }
  }

  @override
  bool shouldRepaint(covariant _CueShapePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.shape != shape;
}
