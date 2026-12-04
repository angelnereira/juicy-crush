import 'dart:io';

import 'package:ffmpeg_kit_flutter_minimal/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_minimal/return_code.dart';
import 'package:flutter/foundation.dart';
import 'package:music_analysis/music_analysis.dart';

/// Resultado del análisis automático posterior a la descarga.
class TrackAnalysis {
  const TrackAnalysis({
    this.analyzed = false,
    this.bpm,
    this.key,
    this.confidence = 0,
    this.energy,
    this.reason,
  });

  final bool analyzed;
  final double? bpm;
  final String? key;
  final double confidence;
  final double? energy;
  final String? reason;

  Map<String, dynamic> toPatch() => <String, dynamic>{
        'bpm': bpm?.round(),
        'musical_key': key,
        'analysis_confidence': confidence,
        'energy': energy,
      };
}

Future<TrackAnalysis> _analyzeWav(String path) async {
  final result = await Music.analyzeFile(path);
  final predictions = result.musicData.key.predictions;
  final best = predictions.isEmpty ? null : result.musicData.key.bestPrediction;
  return TrackAnalysis(
    analyzed: true,
    bpm: result.musicData.bpm,
    key: best?.key.toString(),
    confidence: result.confidence,
    energy: result.musicData.energy,
  );
}

/// Analiza BPM/key de un audio local. Sólo audios cortos (por defecto <6 min).
class AudioAnalyzer {
  const AudioAnalyzer({
    this.maxDurationSec = 360,
    this.minConfidence = 0.35,
  });

  final int maxDurationSec;
  final double minConfidence;

  Future<TrackAnalysis> analyze(
    File source, {
    int? durationSecs,
  }) async {
    final seconds = durationSecs;
    if (seconds != null && seconds >= maxDurationSec) {
      return TrackAnalysis(
        reason: 'Audio de ${seconds}s: el análisis automático aplica a menos de '
            '${maxDurationSec ~/ 60} min.',
      );
    }

    final temp = File(
      '${source.parent.path}/${source.path.split(Platform.pathSeparator).last}'
          '.analysis.wav',
    );
    try {
      final session = await FFmpegKit.execute(
        '-y -i "${source.path}" -vn -ac 1 -ar 44100 -c:a pcm_s16le "${temp.path}"',
      );
      final code = await session.getReturnCode();
      if (!ReturnCode.isSuccess(code) || !temp.existsSync()) {
        return TrackAnalysis(reason: 'No se pudo preparar el audio para analizar.');
      }
      final result = await compute(_analyzeWav, temp.path);
      if (result.confidence < minConfidence) {
        return TrackAnalysis(
          analyzed: true,
          bpm: result.bpm,
          key: result.key,
          confidence: result.confidence,
          energy: result.energy,
          reason: 'Confianza baja (${(result.confidence * 100).toStringAsFixed(0)}%).',
        );
      }
      return result;
    } catch (e) {
      return TrackAnalysis(reason: 'Análisis no disponible: ${e.toString()}');
    } finally {
      if (temp.existsSync()) temp.deleteSync();
    }
  }
}
