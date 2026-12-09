import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/audio_handler.dart';
import 'package:juicy_crush_app/local_audio.dart';

import 'fakes.dart';

void main() {
  tearDown(cleanupTempFiles);

  group('pausa y reanudación sin re-resolver', () {
    test('toggle() y LocalAudioTransport reanudan con el archivo cargado',
        () async {
      final path = tempAudioFile('resume');
      var networkCalls = 0;
      final resolver = CountingResolver(
        probe: FakeProbe({path: 16}),
        info: (id) async {
          networkCalls++;
          return <String, dynamic>{'files': <dynamic>[]};
        },
        download: (serverPath, name) async {
          networkCalls++;
          return path;
        },
      );
      final player = FakeMainPlayer();
      final audio = makeAudio(player: player, resolver: resolver);
      final transport = LocalAudioTransport(audio);
      audio.setQueue([localTrack('t1', path)]);

      await transport.play();
      expect(audio.isPlaying, isTrue);
      expect(audio.hasSource, isTrue);
      expect(audio.currentFilePath, path);
      expect(resolver.resolveCalls, 1);
      expect(player.openCalls, 1);

      await transport.pause();
      expect(audio.isPlaying, isFalse);
      expect(audio.status, AudioPlaybackState.paused);

      await transport.play();
      expect(audio.isPlaying, isTrue);
      expect(audio.status, AudioPlaybackState.playing);
      expect(resolver.resolveCalls, 1,
          reason: 'la reanudación no vuelve a resolver el archivo');
      expect(player.openCalls, 1,
          reason: 'la reanudación no vuelve a abrir el archivo');
      expect(networkCalls, 0, reason: 'la reanudación no depende de red');

      await audio.toggle();
      expect(audio.isPlaying, isFalse);
      await audio.toggle();
      expect(audio.isPlaying, isTrue);
      expect(resolver.resolveCalls, 1);
      expect(player.openCalls, 1);
      expect(networkCalls, 0);

      await audio.dispose();
    });

    test('pause/resume sobre cola vacía no lanza', () async {
      final player = FakeMainPlayer();
      final audio = makeAudio(
        player: player,
        resolver: CountingResolver(probe: FakeProbe(<String, int>{})),
      );
      final transport = LocalAudioTransport(audio);

      await expectLater(transport.pause(), completes);
      await expectLater(transport.play(), completes);
      await expectLater(transport.stop(), completes);
      expect(audio.isPlaying, isFalse);

      await audio.dispose();
    });
  });
}
