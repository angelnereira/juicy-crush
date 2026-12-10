import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guardas estáticas de las reglas que no se pueden romper sin que el test
/// falle. No necesitan ejecutar plataforma ni archivos de audio reales.
void main() {
  final audio = File('lib/local_audio.dart').readAsStringSync();
  final youtube = File('lib/local_youtube.dart').readAsStringSync();
  final handler = File('lib/audio_handler.dart').readAsStringSync();

  group('reglas de la capa de audio', () {
    test('sin descarga persistente; spool temporal sólo como búfer (D-STREAM-01)', () {
      expect(youtube, isNot(contains('FileMode.append')));
      expect(audio, isNot(contains('FileMode.append')));
      // Nunca la descarga persistente retirada; el spool a temporal sí está
      // permitido como respaldo del buffer en memoria.
      expect(youtube, isNot(contains('downloadAudio(')));
      expect(youtube, contains('spoolToBuffer'));
      expect(audio, isNot(contains('downloadYouTube')));
    });

    test('sin catch (_) {} mudos en los archivos de audio', () {
      expect(audio, isNot(contains('catch (_) {}')));
      expect(youtube, isNot(contains('catch (_) {}')));
      expect(handler, isNot(contains('catch (_) {}')));
    });

    test('plazos explícitos presentes', () {
      expect(audio, contains('Duration(milliseconds: 100)'));
      expect(audio, contains('Duration(seconds: 12)'));
      expect(audio, contains('Duration(seconds: 10)'));
      expect(audio, contains('Duration(seconds: 20)'));
      expect(audio, contains('Duration(seconds: 60)'));
      expect(youtube, contains('Duration(seconds: 8)'));
      expect(youtube, contains('Duration(seconds: 15)'));
      expect(youtube, contains('maxAttempts = 6'));
    });

    test('cola publicada siempre y primer plano preservado', () {
      expect(handler, contains('await super.updateQueue(trimmed)'));
      expect(handler, contains('androidStopForegroundOnPause: false'));
      expect(handler, contains('AudioProcessingState.buffering'));
      expect(handler, contains('AudioFailure.transportMissing()'));
    });

    test('estados y segunda fuente de preescucha presentes', () {
      for (final state in [
        'selected',
        'resolving',
        'preparing',
        'ready',
        'playing',
        'paused',
        'completed',
        'degradedLocal',
        'error',
      ]) {
        expect(audio, contains(state), reason: 'falta el estado $state');
      }
      expect(audio, contains('AudioPlayer()'));
      expect(audio, contains('AudioPreviewController'));
    });
  });
}
