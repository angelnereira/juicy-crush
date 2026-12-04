import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ffmpeg_kit_flutter_minimal/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_minimal/return_code.dart';

/// Archivo de un stem separado.
class StemFile {
  const StemFile(this.name, this.path, this.isReal);

  final String name;
  final String path;
  final bool isReal;
}

/// Separación aproximada por bandas frecuenciales (Fase inicial, ADR-00X).
///
/// NO es separación con modelo de aprendizaje. Produce cuatro WAV con
/// etiquetas honestas: voz (300–3000 Hz), batería (transitorios), bajo
/// (<250 Hz) y melodía (resto). Para separación real hace falta un modelo
/// Demucs/Spleeter, inviable en móvil en esta versión.
abstract class StemSeparator {
  bool get isRealSeparation;
  Future<List<StemFile>> separate(
    String sourcePath,
    String id, {
    void Function(String stage, double progress)? onProgress,
  });
}

class ApproxStemSeparator implements StemSeparator {
  const ApproxStemSeparator();

  @override
  bool get isRealSeparation => false;

  @override
  Future<List<StemFile>> separate(
    String sourcePath,
    String id, {
    void Function(String stage, double progress)? onProgress,
  }) async {
    final dir = Directory('${Directory.systemTemp.path}/juicy-crush/stems/$id');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final wav = File('${dir.path}/source.wav');
    final session = await FFmpegKit.execute(
      '-y -i "$sourcePath" -vn -ac 1 -ar 44100 -c:a pcm_s16le "${wav.path}"',
    );
    final code = await session.getReturnCode();
    if (!ReturnCode.isSuccess(code) || !wav.existsSync()) {
      throw StateError('No se pudo preparar el audio para separar.');
    }
    onProgress?.call('Leyendo audio', 0.1);

    final samples = _readWav(wav);
    final sr = 44100.0;
    final bass = <double>[];
    final voice = <double>[];
    final drums = <double>[];
    final melody = <double>[];
    double lowState = 0, highState = 0, prev = 0;
    const bassCut = 250 / 44100.0;
    const voiceCut = 300 / 44100.0;
    const voiceHigh = 3000 / 44100.0;

    for (var i = 0; i < samples.length; i++) {
      final x = samples[i];
      lowState += bassCut * (x - lowState);
      highState += voiceCut * (x - highState);
      final bassPart = lowState;
      final voicePart = highState - lowState * 0.5;
      final transient = (x - prev).abs();
      prev = x;
      bass.add(bassPart.clamp(-1.0, 1.0));
      voice.add(voicePart.clamp(-1.0, 1.0));
      drums.add((transient * 1.8).clamp(0.0, 1.0));
      melody.add((x - bassPart - voicePart * (1 - voiceHigh)).clamp(-1.0, 1.0));
      if (i % 20000 == 0) {
        onProgress?.call('Separando bandas', 0.1 + 0.8 * i / samples.length);
      }
    }

    final names = <String, List<double>>{
      'bass': bass,
      'voice': voice,
      'drums': drums,
      'melody': melody,
    };
    final out = <StemFile>[];
    var index = 0;
    for (final entry in names.entries) {
      final file = File('${dir.path}/${entry.key}.wav');
      _writeWav(file, entry.value, sr.toInt());
      out.add(StemFile(entry.key, file.path, false));
      index++;
      onProgress?.call('Guardando ${entry.key}', 0.9 + 0.1 * index / names.length);
    }
    if (wav.existsSync()) wav.deleteSync();
    return out;
  }

  List<double> _readWav(File file) {
    final bytes = file.readAsBytesSync();
    final data = ByteData.sublistView(bytes);
    var offset = 12;
    var dataOffset = -1;
    var length = 0;
    while (offset + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final size = data.getInt32(offset + 4, Endian.little);
      if (id == 'data') {
        dataOffset = offset + 8;
        length = size;
        break;
      }
      offset += 8 + size + (size.isOdd ? 1 : 0);
    }
    if (dataOffset < 0) return const <double>[];
    final count = math.min(length ~/ 2, (bytes.length - dataOffset) ~/ 2);
    return List<double>.generate(
      count,
      (i) => data.getInt16(dataOffset + i * 2, Endian.little) / 32768.0,
    );
  }

  void _writeWav(File file, List<double> samples, int sampleRate) {
    final bytes = ByteData(44 + samples.length * 2);
    void putString(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    putString(0, 'RIFF');
    bytes.setUint32(4, 36 + samples.length * 2, Endian.little);
    putString(8, 'WAVE');
    putString(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little);
    bytes.setUint16(20, 1, Endian.little);
    bytes.setUint16(22, 1, Endian.little);
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(28, sampleRate * 2, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    putString(36, 'data');
    bytes.setUint32(40, samples.length * 2, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      final value = (samples[i].clamp(-1.0, 1.0) * 32767).round();
      bytes.setInt16(44 + i * 2, value, Endian.little);
    }
    file.writeAsBytesSync(bytes.buffer.asUint8List());
  }
}
