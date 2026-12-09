import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/local_audio.dart';

import 'fakes.dart';

void main() {
  tearDown(cleanupTempFiles);

  group('navegación de cola sin excepciones', () {
    test('cola vacía: next/previous/playIndex no lanzan y avisan', () async {
      final player = FakeMainPlayer();
      final audio = makeAudio(
        player: player,
        resolver: CountingResolver(probe: FakeProbe(<String, int>{})),
      );
      final failures = <AudioFailure>[];
      final sub = audio.failures.listen(failures.add);

      await expectLater(audio.next(), completes);
      await expectLater(audio.previous(), completes);
      await expectLater(audio.playIndex(0), completes);
      await expectLater(audio.playIndex(-7), completes);

      expect(failures.where((f) => f.code == AudioErrorCode.queueEmpty).length,
          greaterThanOrEqualTo(4));
      expect(audio.index, -1);
      expect(audio.isPlaying, isFalse);

      await sub.cancel();
      await audio.dispose();
    });

    test('cola de 1: next acaba y previous reinicia sin re-resolver', () async {
      final path = tempAudioFile('sola');
      final player = FakeMainPlayer();
      final resolver = CountingResolver(probe: FakeProbe({path: 16}));
      final audio = makeAudio(player: player, resolver: resolver);
      audio.setQueue([localTrack('t1', path)]);

      await audio.playIndex(0);
      expect(audio.index, 0);
      expect(resolver.resolveCalls, 1);
      expect(player.openCalls, 1);

      await audio.next();
      expect(audio.index, 0);
      expect(audio.status, AudioPlaybackState.completed);
      expect(resolver.resolveCalls, 1,
          reason: 'el archivo sigue válido, no se resuelve de nuevo');

      await audio.previous();
      expect(audio.index, 0);
      expect(resolver.resolveCalls, 1);
      expect(player.openCalls, 2, reason: 'sólo se reabre el archivo válido');

      await audio.dispose();
    });

    test('cola de 3: next/previous respetan índices y límites', () async {
      final paths = <String>[
        tempAudioFile('uno'),
        tempAudioFile('dos'),
        tempAudioFile('tres'),
      ];
      final probe = FakeProbe({for (final path in paths) path: 16});
      final player = FakeMainPlayer();
      final audio = makeAudio(
        player: player,
        resolver: CountingResolver(probe: probe),
      );
      audio.setQueue([
        for (var i = 0; i < paths.length; i++) localTrack('t${i + 1}', paths[i]),
      ]);

      await audio.playIndex(0);
      await audio.next();
      expect(audio.index, 1);
      await audio.next();
      expect(audio.index, 2);
      await audio.next();
      expect(audio.index, 2, reason: 'fin de cola sin repeat no salta');
      expect(audio.status, AudioPlaybackState.completed);

      await audio.previous();
      expect(audio.index, 1);
      await audio.previous();
      expect(audio.index, 0);

      await audio.playIndex(99);
      expect(audio.index, 2, reason: 'índice alto se sujeta al último');
      await audio.playIndex(-5);
      expect(audio.index, 0, reason: 'índice negativo se sujeta al primero');

      await audio.dispose();
    });

    test('generación obsoleta: el tap viejo no gana al nuevo', () async {
      final paths = <String>[
        tempAudioFile('viejo'),
        tempAudioFile('nuevo'),
      ];
      final staleCompleter = Completer<AudioSourceResolution>();
      final resolver =
          CountingResolver(probe: FakeProbe({for (final p in paths) p: 16}))
            ..pending = staleCompleter;
      final player = FakeMainPlayer();
      final audio = makeAudio(player: player, resolver: resolver);
      audio.setQueue([
        localTrack('t1', paths[0]),
        localTrack('t2', paths[1]),
      ]);

      final stale = audio.playIndex(0);
      resolver.pending = null;
      await audio.playIndex(1);
      staleCompleter.complete(
        AudioSourceResolution(paths[0], AudioSourceKind.localPath),
      );
      await expectLater(stale, completes);

      expect(audio.index, 1);
      expect(audio.isPlaying, isTrue);
      expect(audio.currentTrack?['id'], 't2');

      await audio.dispose();
    });

    test('setFilePath falla durante next(): aviso y sin excepción', () async {
      final paths = <String>[
        tempAudioFile('a'),
        tempAudioFile('b'),
      ];
      final player = FakeMainPlayer()..failSetFilePath = true;
      final audio = makeAudio(
        player: player,
        resolver: CountingResolver(probe: FakeProbe({for (final p in paths) p: 16})),
      );
      final failures = <AudioFailure>[];
      final sub = audio.failures.listen(failures.add);
      audio.setQueue([
        localTrack('t1', paths[0]),
        localTrack('t2', paths[1]),
      ]);

      await expectLater(audio.next(), completes);
      await expectLater(audio.previous(), completes);
      expect(failures.map((f) => f.code),
          contains(AudioErrorCode.audioOpenFailed));
      expect(audio.isPlaying, isFalse);

      await sub.cancel();
      await audio.dispose();
    });
  });
}
