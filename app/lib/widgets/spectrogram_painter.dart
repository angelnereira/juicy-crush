import 'dart:io';
import 'dart:math' as math;

import 'package:fftea/fftea.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Datos de un espectrograma real: cada columna es una ventana FFT y cada fila
/// una banda de frecuencias. El color se deriva de la nota dominante de la banda.
class SpectrogramData {
  const SpectrogramData({
    required this.width,
    required this.height,
    required this.pixels,
  });

  final int width;
  final int height;
  final Uint8List pixels; // RGBA

  /// Distingue un espectro calculado de un archivo que no pudo decodificarse.
  /// Así la interfaz nunca presenta una cuadrícula vacía como análisis real.
  bool get hasPixels {
    for (var i = 3; i < pixels.length; i += 4) {
      if (pixels[i] > 0) return true;
    }
    return false;
  }

  Color colorAt(int x, int y) {
    final i = (y * width + x) * 4;
    if (i + 3 >= pixels.length) return Colors.transparent;
    return Color.fromARGB(
      pixels[i + 3],
      pixels[i],
      pixels[i + 1],
      pixels[i + 2],
    );
  }
}

List<double> _readWavMono16(String path) {
  final bytes = File(path).readAsBytesSync();
  if (bytes.length < 44) return const <double>[];
  final data = ByteData.sublistView(bytes);
  var offset = 12;
  var dataOffset = -1;
  var dataLength = 0;
  while (offset + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final size = data.getInt32(offset + 4, Endian.little);
    if (id == 'data') {
      dataOffset = offset + 8;
      dataLength = size;
      break;
    }
    offset += 8 + size + (size.isOdd ? 1 : 0);
  }
  if (dataOffset < 0) return const <double>[];
  final count = math.min(dataLength ~/ 2, (bytes.length - dataOffset) ~/ 2);
  final samples = List<double>.filled(count, 0);
  for (var i = 0; i < count; i++) {
    samples[i] = data.getInt16(dataOffset + i * 2, Endian.little) / 32768.0;
  }
  return samples;
}

SpectrogramData _buildSpectrogram(Map<String, dynamic> args) {
  final samples = _readWavMono16(args['path'] as String);
  final width = args['width'] as int;
  final height = args['height'] as int;
  final pixels = Uint8List(width * height * 4);
  if (samples.isEmpty) {
    return SpectrogramData(width: width, height: height, pixels: pixels);
  }

  const fftSize = 1024;
  final fft = FFT(fftSize);
  final hop = math.max(64, samples.length ~/ width);
  final window = Float64List(fftSize);
  for (var i = 0; i < fftSize; i++) {
    window[i] = 0.5 - 0.5 * math.cos(2 * math.pi * i / (fftSize - 1));
  }
  final usedBins = fftSize ~/ 2;

  for (var col = 0; col < width; col++) {
    final start = col * hop;
    final frame = Float64List(fftSize);
    for (var i = 0; i < fftSize; i++) {
      final idx = start + i;
      frame[i] = idx < samples.length ? samples[idx] * window[i] : 0.0;
    }
    final spectrum = fft.realFft(frame);
    for (var row = 0; row < height; row++) {
      // Escala logarítmica de frecuencia: más detalle en graves/medios.
      final bin = math.min(
        usedBins - 1,
        math.pow(usedBins, (row + 1) / height).round() - 1,
      );
      final re = spectrum[math.max(0, bin)].x;
      final im = spectrum[math.max(0, bin)].y;
      final mag = math.sqrt(re * re + im * im) / (fftSize / 2);
      final db = 20 * math.log(math.max(mag, 1e-6));
      final norm = (db + 90) / 90; // -90..0 dB -> 0..1
      final intensity = norm.clamp(0.0, 1.0);
      // Frecuencia -> nota -> matiz (RGB real según el tono).
      final freq = bin * 44100.0 / fftSize;
      final note = 69 + 12 * math.log(math.max(freq, 1) / 440) / math.log(2);
      final hue = ((note.round() % 12) * 30).toDouble();
      final hsv = HSVColor.fromAHSV(
        intensity > 0.05 ? 255 : 90,
        hue,
        0.85,
        0.25 + 0.75 * intensity,
      ).toColor();
      final i = (row * width + col) * 4;
      pixels[i] = (hsv.r * 255).round().clamp(0, 255);
      pixels[i + 1] = (hsv.g * 255).round().clamp(0, 255);
      pixels[i + 2] = (hsv.b * 255).round().clamp(0, 255);
      pixels[i + 3] = (hsv.a * 255).round().clamp(0, 255);
    }
  }
  return SpectrogramData(width: width, height: height, pixels: pixels);
}

Future<SpectrogramData> computeSpectrogram(
  String path, {
  int width = 160,
  int height = 64,
}) => compute(_buildSpectrogram, {
  'path': path,
  'width': width,
  'height': height,
});

/// Pinta el espectrograma real y el cursor de posición.
class SpectrogramPainter extends CustomPainter {
  const SpectrogramPainter({
    required this.data,
    required this.progress,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.cursorColor,
    required this.textSize,
    this.textScaler = TextScaler.noScaling,
  });

  final SpectrogramData? data;
  final double progress;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color cursorColor;

  /// Tamaño del texto de vacío, desde el tema (nunca un literal aquí).
  final double textSize;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = backgroundColor);
    final value = data;
    if (value == null || !value.hasPixels) {
      final text = TextPainter(
        text: TextSpan(
          text: value == null
              ? 'Sin audio local: no hay espectro real'
              : 'Este formato no tiene espectro disponible',
          style: TextStyle(color: foregroundColor, fontSize: textSize),
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout(maxWidth: size.width - 16);
      text.paint(
        canvas,
        Offset(8, math.max(0, (size.height - text.height) / 2)),
      );
      return;
    }
    final cellW = size.width / value.width;
    final cellH = size.height / value.height;
    for (var x = 0; x < value.width; x++) {
      for (var y = 0; y < value.height; y++) {
        final color = value.colorAt(x, y);
        if (color.a == 0) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            x * cellW,
            (value.height - 1 - y) * cellH,
            cellW + 0.5,
            cellH + 0.5,
          ),
          Paint()..color = color,
        );
      }
    }
    final cursorX = (progress.clamp(0.0, 1.0)) * size.width;
    canvas.drawLine(
      Offset(cursorX, 0),
      Offset(cursorX, size.height),
      Paint()
        ..color = cursorColor.withValues(alpha: 0.9)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(SpectrogramPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.progress != progress ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.foregroundColor != foregroundColor ||
      oldDelegate.cursorColor != cursorColor ||
      oldDelegate.textScaler != textScaler;
}
