import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:juicy_crush_app/local_audio.dart';

import 'fakes.dart';

void main() {
  tearDown(cleanupTempFiles);

  group('playing sólo con confirmación del stream real', () {
    test('play() falla ⇒ no se emite playing y se publica audio.openFailed',
        () async {
      final path = tempAudioFile('falla');
      final player = FakeMainPlayer()..failPlay = true;
      final resolver = CountingResolver(probe: FakeProbe({path: 16}));
      final audio = makeAudio(player: player, resolver: resolver);
      final states = <AudioPlaybackState>[];
      final failures = <AudioFailure>[];
      final sub = audio.statusStream.listen(states.add);
      final failureSub = audio.failures.listen(failures.add);
      audio.setQueue([localTrack('t1', path)]);

      await audio.playIndex(0).timeout(const Duration(seconds: 2));
      // Los controllers broadcast no son sync: se deja vaciar la microtarea.
      await Future<void>.delayed(Duration.zero);

      expect(states, contains(AudioPlaybackState.selected));
      expect(states, contains(AudioPlaybackState.resolving));
      expect(states, contains(AudioPlaybackState.ready));
      expect(states, isNot(contains(AudioPlaybackState.playing)));
      expect(states, contains(AudioPlaybackState.error));
      expect(audio.isPlaying, isFalse);
      expect(failures.map((f) => f.code), contains(AudioErrorCode.audioOpenFailed));

      await sub.cancel();
      await failureSub.cancel();
      await audio.dispose();
    });

    test('ready no parece reproduciendo en el stream público', () async {
      final path = tempAudioFile('ready');
      final player = FakeMainPlayer()..emitOnPlay = false;
      final audio = makeAudio(
        player: player,
        resolver: CountingResolver(probe: FakeProbe({path: 16})),
      );
      final public = <PlayerState>[];
      final states = <AudioPlaybackState>[];
      final sub = audio.state.listen(public.add);
      final statusSub = audio.statusStream.listen(states.add);
      audio.setQueue([localTrack('t1', path)]);

      await audio.playIndex(0);
      // Un evento optimista del reproductor (playing=true, aún en buffering)
      // no debe convertirse en «reproduciendo» para la interfaz.
      player.emit(PlayerState(true, ProcessingState.buffering));
      await Future<void>.delayed(Duration.zero);

      expect(public.last.playing, isFalse);
      expect(public.last.processingState, ProcessingState.buffering);
      expect(states, isNot(contains(AudioPlaybackState.playing)));
      expect(audio.isPlaying, isFalse);
      // Honesto: en buffering+play el estado visible es `preparing`.
      expect(audio.status, AudioPlaybackState.preparing);

      await sub.cancel();
      await statusSub.cancel();
      await audio.dispose();
    });

    test('el stream real en ready es la única fuente de playing', () async {
      final path = tempAudioFile('real');
      final player = FakeMainPlayer();
      final audio = makeAudio(
        player: player,
        resolver: CountingResolver(probe: FakeProbe({path: 16})),
      );
      final states = <AudioPlaybackState>[];
      final sub = audio.statusStream.listen(states.add);
      audio.setQueue([localTrack('t1', path)]);

      await audio.playIndex(0);
      expect(states.where((s) => s == AudioPlaybackState.playing), hasLength(1));
      expect(audio.isPlaying, isTrue);

      player.emit(PlayerState(false, ProcessingState.ready));
      await Future<void>.delayed(Duration.zero);
      expect(audio.isPlaying, isFalse);
      expect(states.last, AudioPlaybackState.paused);

      await sub.cancel();
      await audio.dispose();
    });
  });
}
