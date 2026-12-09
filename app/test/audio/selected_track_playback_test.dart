import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/widgets/selected_track.dart';

void main() {
  setUp(() {
    clearPlaybackRequest();
    clearSelectedTrack();
  });

  const track = <String, dynamic>{'id': 't1', 'title': 'Pista 1'};

  group('contrato de un solo toque', () {
    test('requestPlayback publica selección y petición inmediata', () async {
      final requests = <PlaybackRequest>[];
      final sub = playbackRequests.listen(requests.add);

      final first = requestPlayback(track);

      expect(playbackRequest.value?.sequence, first.sequence);
      expect(playbackRequest.value?.trackId, 't1');
      expect(selectedTrack.value?['id'], 't1');
      expect(requests, hasLength(1));
      expect(first.at, isA<DateTime>());

      await sub.cancel();
    });

    test('dos toques sobre la misma pista son dos peticiones distintas',
        () async {
      final requests = <PlaybackRequest>[];
      final sub = playbackRequests.listen(requests.add);

      final first = requestPlayback(track);
      final second = requestPlayback(track);

      expect(second.sequence, first.sequence + 1);
      expect(requests.map((r) => r.sequence), [first.sequence, second.sequence]);
      expect(playbackRequest.value?.sequence, second.sequence);

      await sub.cancel();
    });

    test('la petición es inmutable y clearPlaybackRequest no borra la selección',
        () {
      final request = requestPlayback(track);
      expect(
        () => request.track['id'] = 'otro',
        throwsUnsupportedError,
      );
      clearPlaybackRequest();
      expect(playbackRequest.value, isNull);
      expect(selectedTrack.value?['id'], 't1');
    });
  });
}
