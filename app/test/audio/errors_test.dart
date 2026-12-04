import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/local_audio.dart';

void main() {
  group('catálogo de errores de audio', () {
    test('los ocho códigos contractuales tienen wireCode y mensaje humano', () {
      final expected = <AudioErrorCode, String>{
        AudioErrorCode.sourceLocalMissing: 'source.localMissing',
        AudioErrorCode.sourceTimeout: 'source.timeout',
        AudioErrorCode.sourceNotFound: 'source.notFound',
        AudioErrorCode.sourceCorrupt: 'source.corrupt',
        AudioErrorCode.audioOpenFailed: 'audio.openFailed',
        AudioErrorCode.queueEmpty: 'queue.empty',
        AudioErrorCode.metadataUnavailable: 'metadata.unavailable',
        AudioErrorCode.notificationDenied: 'notification.denied',
      };
      for (final entry in expected.entries) {
        final failure = AudioFailure(entry.key, 'mensaje de prueba', source: 'test');
        expect(failure.wireCode, entry.value);
        expect(failure.message, isNotEmpty);
      }
      expect(expected.length, 8);
    });

    test('los avisos auxiliares están documentados y no inventan valores', () {
      expect(AudioFailure.previewUnavailable().wireCode, 'preview.unavailable');
      expect(AudioFailure.transportMissing().wireCode, 'transport.missing');
      expect(
        AudioFailure.previewUnavailable().message,
        contains('ambos archivos'),
      );
    });

    test('ningún mensaje filtra IP, token ni endpoint', () {
      final all = <AudioFailure>[
        AudioFailure.localMissing(),
        AudioFailure.timeout(),
        AudioFailure.notFound(),
        AudioFailure.corrupt(),
        AudioFailure.openFailed(),
        AudioFailure.queueEmpty(),
        AudioFailure.metadata(),
        AudioFailure.notificationDenied(),
        AudioFailure.previewUnavailable(),
        AudioFailure.transportMissing(),
      ];
      for (final failure in all) {
        expect(failure.message, isNot(matches(r'\d+\.\d+\.\d+\.\d+')));
        expect(failure.message.toLowerCase(), isNot(contains('http')));
        expect(failure.message.toLowerCase(), isNot(contains('token')));
        expect(failure.message, isNot(contains('Bearer')));
      }
    });

    test('withTrackId conserva código, mensaje y procedencia', () {
      final original = AudioFailure.timeout(source: 'server');
      final copy = original.withTrackId('abc-123');
      expect(copy.code, AudioErrorCode.sourceTimeout);
      expect(copy.source, 'server');
      expect(copy.trackId, 'abc-123');
      expect(copy.message, original.message);
    });

    test('los eventos de fallo llevan código, trackId y mensaje', () {
      final event = AudioStateEvent.failure(
        AudioFailure.corrupt(trackId: 't1', source: 'youtube'),
      );
      expect(event.state, AudioPlaybackState.error);
      expect(event.code, AudioErrorCode.sourceCorrupt);
      expect(event.trackId, 't1');
      expect(event.source, AudioSourceKind.youtube);
      expect(event.message, isNotEmpty);
    });
  });
}
