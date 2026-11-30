import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Banda de progreso con apariencia de forma de onda.
///
/// Las alturas son deterministas a partir de [seed] mientras no exista un
/// análisis de audio real; el avance sí viene del reproductor. Tocar la banda
/// mueve el cabezal cuando se proporciona [onSeek].
class WaveformStrip extends StatelessWidget {
  const WaveformStrip({
    super.key,
    required this.position,
    required this.duration,
    this.seed = '',
    this.onSeek,
  });

  final Duration position;
  final Duration duration;
  final String seed;
  final ValueChanged<Duration>? onSeek;

  static const _bars = 64;
  static const _minHeight = 6.0;

  int get _seedValue => seed.codeUnits.fold<int>(
        0,
        (acc, char) => (acc * 31 + char) & 0x7fffffff,
      );

  double _amplitude(int index) =>
      ((_seedValue + index * 2654435761) % 101) / 100.0;

  double get _progress {
    final total = duration.inMilliseconds;
    if (total <= 0) return 0.0;
    return (position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  String _clock(Duration value) {
    final seconds = value.inSeconds;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  /// Posición resultante de avanzar/retroceder 5 s, dentro de la duración.
  Duration _shifted(int deltaMillis) {
    final base = position.inMilliseconds + deltaMillis;
    final total = duration.inMilliseconds;
    final clamped = base < 0 ? 0 : (total > 0 && base > total ? total : base);
    return Duration(milliseconds: clamped);
  }

  @override
  Widget build(BuildContext context) {
    final m = context.metrics;
    final colors = context.colors;
    final maxHeight = m.touchTarget * 1.1;
    final played = (_progress * _bars).round();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        return Semantics(
          slider: true,
          label: 'Progreso de la pista',
          value: '${_clock(position)} de ${_clock(duration)}',
          increasedValue: onSeek == null ? null : _clock(_shifted(5000)),
          decreasedValue: onSeek == null ? null : _clock(_shifted(-5000)),
          hint: onSeek == null
              ? null
              : 'Toca para mover el cabezal; usa los controles de lector '
                  'para avanzar o retroceder 5 segundos',
          onIncrease: onSeek == null ? null : () => onSeek!(_shifted(5000)),
          onDecrease: onSeek == null ? null : () => onSeek!(_shifted(-5000)),
          onTap: onSeek == null ? null : () => onSeek!(_shifted(5000)),
          child: SizedBox(
            height: m.touchTarget * 1.5,
            width: double.infinity,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTapDown: onSeek == null
                    ? null
                    : (details) {
                        if (width <= 0 || duration.inMilliseconds <= 0) return;
                        final ratio =
                            (details.localPosition.dx / width).clamp(0.0, 1.0);
                        onSeek!(Duration(
                          milliseconds: (ratio * duration.inMilliseconds).round(),
                        ));
                      },
                child: Center(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _bars; i++)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: math.max(0.5, m.xxs / 8),
                            ),
                            child: Container(
                              height: _minHeight + _amplitude(i) * maxHeight,
                              decoration: BoxDecoration(
                                color: i < played
                                    ? colors.primary
                                    : colors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(m.xxs / 2),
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
      },
    );
  }
}
