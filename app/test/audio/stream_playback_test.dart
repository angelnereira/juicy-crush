library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/local_audio.dart';

import 'fakes.dart';

void main() {
  tearDown(cleanupTempFiles);

  Map<String, dynamic> onlineTrack() => <String, dynamic>{
        'id': 'online-1',
        'title': 'Asi soy yo',
        'channel': 'El Boys C',
        'url': 'https://www.youtube.com/watch?v=abcdefghijk',
        'duration_secs': 209,
      };

  CountingResolver streamingResolver(FakeMainPlayer player) =>
      CountingResolver(
        probe: FakeProbe({}),
        info: (id) async => {'files': <dynamic>[]},
        download: (path, name) async => networkMustNotBeCalled(),
        stream: (urlOrId) async => Uri.parse('https://example.invalid/audio.m3u8'),
      );

  test('tap sin archivo descargado suena en buffer y no persiste archivo', () async {
    final player = FakeMainPlayer();
    final audio = makeAudio(player: player, resolver: streamingResolver(player));
    final states = <AudioPlaybackState>[];
    final sub = audio.statusStream.listen(states.add);
    audio.setQueue([onlineTrack()]);

    await audio.playIndex(0).timeout(const Duration(seconds: 2));
    await Future<void>.delayed(Duration.zero);

    expect(player.streamCalls, 1);
    expect(player.lastStreamUri.toString(), contains('example.invalid'));
    expect(player.openCalls, 0);
    expect(audio.currentSource, AudioSourceKind.streaming);
    expect(audio.currentFilePath, isNull);
    expect(audio.hasSource, isTrue);
    expect(audio.isPlaying, isTrue);
    expect(states, contains(AudioPlaybackState.playing));

    // Pausa y reanudación sin pedir otro manifiesto.
    await audio.toggle();
    await Future<void>.delayed(Duration.zero);
    expect(audio.isPlaying, isFalse);
    await audio.toggle();
    await Future<void>.delayed(Duration.zero);
    expect(player.streamCalls, 1);
    expect(audio.isPlaying, isTrue);

    await sub.cancel();
    await audio.dispose();
  });

  test('seek en streaming llega al reproductor (regresion _current null)', () async {
    final player = FakeMainPlayer();
    final audio = makeAudio(player: player, resolver: streamingResolver(player));
    audio.setQueue([onlineTrack()]);
    await audio.playIndex(0).timeout(const Duration(seconds: 2));
    await Future<void>.delayed(Duration.zero);
    expect(audio.hasSource, isTrue);
    expect(audio.currentFilePath, isNull);

    await audio.seek(const Duration(seconds: 10));
    expect(player.seekCalls, 1);
    expect(player.positionValue, const Duration(seconds: 10));

    await audio.dispose();
  });

  test('la causa del fallo del spool se lee sin detalles internos', () {
    expect(
      spoolFailureReason(TimeoutException('x')),
      contains('tardó demasiado'),
    );
    expect(
      spoolFailureReason(ArgumentError('No host specified in URI https://x')),
      contains('no entregó el audio'),
    );
    expect(
      spoolFailureReason(StateError('boom')),
      contains('No pudimos preparar'),
    );
    expect(
      spoolFailureReason(ArgumentError('No host specified in URI https://x')),
      isNot(contains('example')),
    );
  });

  test('si la URI directa no abre, el spool temporal reproduce', () async {
    final player = FakeMainPlayer()..failSetUri = true;
    var spoolCalls = 0;
    final audio = makeAudio(
      player: player,
      resolver: streamingResolver(player),
      streamSpooler: (urlOrId, destination) async {
        spoolCalls++;
        expect(urlOrId, contains('youtube.com/watch?v='));
        return tempAudioFile('spool');
      },
    );
    audio.setQueue([onlineTrack()]);

    await audio.playIndex(0).timeout(const Duration(seconds: 2));
    await Future<void>.delayed(Duration.zero);

    expect(player.streamCalls, 1);
    expect(spoolCalls, 1);
    expect(audio.currentSource, AudioSourceKind.streaming);
    expect(audio.currentFilePath, contains('spool'));
    expect(audio.isPlaying, isTrue);

    await audio.dispose();
  });

  test('si play() falla en buffer no se publica playing', () async {
    final player = FakeMainPlayer()..failPlay = true;
    final audio = makeAudio(
      player: player,
      resolver: streamingResolver(player),
      streamSpooler: (_, _) async => throw StateError('spool simulado'),
    );
    final states = <AudioPlaybackState>[];
    final failures = <AudioFailure>[];
    final sub = audio.statusStream.listen(states.add);
    final failureSub = audio.failures.listen(failures.add);
    audio.setQueue([onlineTrack()]);

    await audio.playIndex(0).timeout(const Duration(seconds: 2));
    await Future<void>.delayed(Duration.zero);

    expect(player.streamCalls, 1);
    expect(states, isNot(contains(AudioPlaybackState.playing)));
    expect(audio.isPlaying, isFalse);
    expect(failures.map((f) => f.code), contains(AudioErrorCode.audioOpenFailed));

    await sub.cancel();
    await failureSub.cancel();
    await audio.dispose();
  });
}
