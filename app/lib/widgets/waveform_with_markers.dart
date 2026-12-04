// Única superficie de onda + marcadores A–D (unifica 3 widgets previos).
// Estados: sin análisis («Onda ilustrativa», etiquetada) | analizando
// (progreso determinado) | lista (picos reales) | sin audio | error.
// Semántica: onTap = seek posicional = gesto; ±5 s en onIncrease/onDecrease;
// borrado por teclado (Supr/Retroceso) o menú equivalente al long-press.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/design.dart';

class WaveformWithMarkers extends StatefulWidget {
  const WaveformWithMarkers({
    super.key,
    required this.duration,
    this.source,
    this.peaks,
    this.position = Duration.zero,
    this.cues = const <CueMarker>[],
    this.readOnly = false,
    this.onSeek,
    this.onCueTap,
    this.onCueClear,
    this.errorMessage,
    this.focusNode,
    this.autofocus = false,
  });

  /// Etiqueta del archivo/fuente; no se usa para acceder a red aquí.
  final String? source;
  final WaveformData? peaks;
  final Duration position;
  final Duration duration;
  final List<CueMarker> cues;
  final bool readOnly;
  final ValueChanged<Duration>? onSeek;
  final ValueChanged<int>? onCueTap;
  final ValueChanged<int>? onCueClear;
  final String? errorMessage;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<WaveformWithMarkers> createState() => _WaveformWithMarkersState();
}

class _WaveformWithMarkersState extends State<WaveformWithMarkers> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  int? _selectedCue;

  @override
  void dispose() {
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  void _seekToFraction(double fraction) {
    final clamped = fraction.clamp(0.0, 1.0);
    widget.onSeek?.call(
      Duration(milliseconds: (clamped * widget.duration.inMilliseconds).round()),
    );
  }

  void _seekBySeconds(int seconds) {
    final next = widget.position + Duration(seconds: seconds);
    widget.onSeek?.call(
      next < Duration.zero ? Duration.zero : next,
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      _seekBySeconds(
        key == LogicalKeyboardKey.arrowLeft ? -5 : 5,
      );
      return KeyEventResult.handled;
    }
    if ((key == LogicalKeyboardKey.delete ||
            key == LogicalKeyboardKey.backspace) &&
        !widget.readOnly &&
        _selectedCue != null) {
      widget.onCueClear?.call(_selectedCue!);
      _selectedCue = null;
      setState(() {});
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.juicy;
    final data = widget.peaks;
    final statusLabel = widget.errorMessage != null
        ? 'Error de onda: ${widget.errorMessage}'
        : data?.analyzing ?? false
            ? 'Analizando onda · ${(data!.progress * 100).round()} %'
            : data == null || data.peaks.isEmpty
                ? 'Onda ilustrativa'
                : 'Onda analizada';
    final bars = data?.peaks.isNotEmpty == true
        ? data!.peaks
        : _illustrativePeaks();

    return Focus(
      focusNode: _focus,
      autofocus: widget.autofocus,
      onKeyEvent: _onKey,
      child: Semantics(
        label: 'Forma de onda. $statusLabel. '
            'Posición ${_clock(widget.position)} de '
            '${_clock(widget.duration)}',
        onTap: () => _seekToFraction(
          widget.duration.inMilliseconds == 0
              ? 0
              : widget.position.inMilliseconds /
                  widget.duration.inMilliseconds,
        ),
        value: _clock(widget.position),
        increasedValue: _clock(widget.position + const Duration(seconds: 5)),
        decreasedValue: _clock(
          Duration(
            milliseconds: math.max(
              0,
              widget.position.inMilliseconds - 5000,
            ),
          ),
        ),
        onIncrease: () => _seekBySeconds(5),
        onDecrease: () => _seekBySeconds(-5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final width = constraints.maxWidth;
                final fraction = widget.duration.inMilliseconds == 0
                    ? 0.0
                    : (widget.position.inMilliseconds /
                        widget.duration.inMilliseconds).clamp(0.0, 1.0);
                return SizedBox(
                  height: t.metrics.waveH,
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: GestureDetector(
                          key: const ValueKey('waveform-gesture'),
                          onTapDown: (details) {
                            _focus.requestFocus();
                            if (width > 0) {
                              _seekToFraction(details.localPosition.dx / width);
                            }
                          },
                          onHorizontalDragUpdate: (details) {
                            if (width > 0) {
                              _seekToFraction(
                                  details.localPosition.dx / width);
                            }
                          },
                          child: CustomPaint(
                            painter: _WavePainter(
                              peaks: bars,
                              barColor: t.colors.onSurfaceVariant,
                              progressColor: t.colors.accentPlay,
                              positionFraction: fraction,
                              barWidth: t.metrics.cueDot,
                            ),
                          ),
                        ),
                      ),
                      for (final cue in widget.cues)
                        Positioned(
                          left: (width * _cueFraction(cue.position) -
                                  t.metrics.touchMin / 2)
                              .clamp(0.0, width - t.metrics.touchMin),
                          top: t.metrics.s0,
                          child: _cueMarker(t, cue),
                        ),
                    ],
                  ),
                );
              },
            ),
            if (data?.analyzing ?? false)
              LinearProgressIndicator(
                value: data!.progress,
                color: t.colors.accentProgress,
                backgroundColor: t.colors.surfaceContainerHigh,
              ),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    statusLabel,
                    style: t.type.label.copyWith(
                      color: widget.errorMessage != null
                          ? t.colors.accentAlert
                          : t.colors.onSurfaceVariant,
                    ),
                  ),
                ),
                if (!widget.readOnly && widget.cues.isNotEmpty)
                  PopupMenuButton<int>(
                    key: const ValueKey('wave-cue-menu'),
                    tooltip: 'Quitar cue',
                    onSelected: (index) => widget.onCueClear?.call(index),
                    itemBuilder: (BuildContext context) => <PopupMenuEntry<int>>[
                      for (final cue in widget.cues)
                        PopupMenuItem<int>(
                          value: cue.index - 1,
                          child: Text('Quitar ${cue.letter} · ${cue.label}'),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  double _cueFraction(Duration cue) => widget.duration.inMilliseconds == 0
      ? 0
      : (cue.inMilliseconds / widget.duration.inMilliseconds).clamp(0.0, 1.0);

  Widget _cueMarker(JuicyTokens t, CueMarker cue) {
    final selected = _selectedCue == cue.index - 1;
    return Semantics(
      button: true,
      selected: selected,
      label: cue.semanticLabel,
      child: GestureDetector(
        onTap: () {
          _focus.requestFocus();
          setState(() => _selectedCue = cue.index - 1);
          widget.onCueTap?.call(cue.index - 1);
        },
        onLongPress: () {
          if (!widget.readOnly) widget.onCueClear?.call(cue.index - 1);
        },
        child: Container(
          width: t.metrics.touchMin,
          height: t.metrics.touchMin,
          decoration: BoxDecoration(
            color: selected
                ? t.colors.surfaceContainerHigh
                : t.colors.surfaceContainer,
            borderRadius: t.metrics.chipRadius,
            border: selected ? Border.all(color: t.colors.primary) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: t.metrics.cueDot * 2,
                height: t.metrics.cueDot * 2,
                decoration: BoxDecoration(
                  color: t.colors.camelotTone('${cue.index}A'),
                  shape: BoxShape.circle,
                ),
              ),
              Text(
                cue.letter,
                style: t.type.numeric(t.type.label).copyWith(
                      color: t.colors.onSurface,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Barra determinista: nunca se presenta como análisis real.
  List<double> _illustrativePeaks() => List<double>.generate(
        32,
        (i) => (((i * 7) % 11) / 11) - 0.5,
      );
}

String _clock(Duration d) {
  final minutes = d.inMinutes.toString();
  final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

class _WavePainter extends CustomPainter {
  const _WavePainter({
    required this.peaks,
    required this.barColor,
    required this.progressColor,
    required this.positionFraction,
    required this.barWidth,
  });

  final List<double> peaks;
  final Color barColor;
  final Color progressColor;
  final double positionFraction;
  final double barWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = barColor
      ..strokeWidth = barWidth
      ..strokeCap = StrokeCap.round;
    final middle = size.height / 2;
    final count = peaks.length;
    for (var i = 0; i < count; i++) {
      final x = count == 1 ? middle : i * size.width / (count - 1);
      final amplitude = peaks[i].abs() * size.height;
      canvas.drawLine(
        Offset(x, middle - amplitude / 2),
        Offset(x, middle + amplitude / 2),
        paint,
      );
    }
    final head = Paint()
      ..color = progressColor
      ..strokeWidth = barWidth
      ..strokeCap = StrokeCap.round;
    final x = math.min(size.width, positionFraction * size.width);
    canvas.drawLine(Offset(x, 0), Offset(x, size.height), head);
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) =>
      oldDelegate.peaks != peaks ||
      oldDelegate.barColor != barColor ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.positionFraction != positionFraction ||
      oldDelegate.barWidth != barWidth;
}
