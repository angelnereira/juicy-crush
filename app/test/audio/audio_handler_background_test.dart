import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/audio_handler.dart';

/// Transporte falso con stream de snapshots: simula la app minimizada, donde
/// nadie llama a `publishTrack` desde un widget.
class FakeJuicyTransport extends JuicyTransport {
  FakeJuicyTransport(this.name);

  final String name;
  final List<String> calls = <String>[];
  final StreamController<JuicyTransportSnapshot> snapshotsController =
      StreamController<JuicyTransportSnapshot>.broadcast(sync: true);

  @override
  Stream<JuicyTransportSnapshot>? get snapshots => snapshotsController.stream;

  void emit(JuicyTransportSnapshot snapshot) =>
      snapshotsController.add(snapshot);

  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> stop() async => calls.add('stop');
  @override
  Future<void> skipNext() async => calls.add('skipNext');
  @override
  Future<void> skipPrevious() async => calls.add('skipPrevious');
  @override
  Future<void> seek(Duration position) async => calls.add('seek');
  @override
  Future<void> playQueueIndex(int index) async => calls.add('index:$index');
  @override
  Future<void> setRating(Rating rating) async => calls.add('rating');
}

List<MediaItem> threeItems() => <MediaItem>[
      const MediaItem(id: 'a', title: 'A'),
      const MediaItem(id: 'b', title: 'B'),
      const MediaItem(id: 'c', title: 'C'),
    ];

void main() {
  group('sesión nativa con la app minimizada', () {
    test('la config canónica conserva el servicio en primer plano al pausar',
        () {
      expect(juicyAudioServiceConfig().androidStopForegroundOnPause, isFalse);
    });

    test('initJuicyAudioService acopla el transporte de sesión y no lanza',
        () async {
      // Sin plataforma nativa se simulan los tres canales que usa
      // audio_service; así se prueba el arranque real de la sesión.
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      final directory = Directory.systemTemp.createTempSync('juicy_session_');
      addTearDown(() => directory.deleteSync(recursive: true));
      for (final name in <String>[
        'plugins.flutter.io/path_provider',
        'com.ryanheise.audio_service.client.methods',
        'com.ryanheise.audio_service.handler.methods',
      ]) {
        binding.defaultBinaryMessenger.setMockMethodCallHandler(
          MethodChannel(name),
          (call) async => name.contains('path_provider') ? directory.path : null,
        );
      }

      final session = FakeJuicyTransport('session');
      final failures = <String>[];
      final sub = juicyAudioHandler.failures
          .map((failure) => failure.wireCode)
          .listen(failures.add);

      final ok = await initJuicyAudioService(
        sessionTransport: session,
      ).timeout(const Duration(seconds: 5));

      expect(juicyAudioHandler.hasTransport, isTrue);
      if (!ok) {
        await Future<void>.delayed(Duration.zero);
        expect(failures, contains('notification.denied'));
      }
      await juicyAudioHandler.play();
      expect(session.calls, contains('play'));

      juicyAudioHandler.detach(session);
      await sub.cancel();
    });

    test('play/pause/skip publican PlaybackState y MediaItem sin widgets',
        () async {
      final handler = JuicyAudioHandler();
      final transport = FakeJuicyTransport('screen');
      await handler.updateQueue(threeItems(), initialIndex: 0);
      handler.attach(transport);

      await handler.play();
      expect(transport.calls, contains('play'));
      // Nunca se anuncia reproducción antes de que el stream real confirme.
      expect(handler.playbackState.value.playing, isFalse);
      expect(
        handler.playbackState.value.processingState,
        AudioProcessingState.buffering,
      );

      transport.emit(const JuicyTransportSnapshot(
        playing: true,
        queueIndex: 0,
        position: Duration(seconds: 2),
      ));
      expect(handler.playbackState.value.playing, isTrue);
      expect(handler.playbackState.value.controls, contains(MediaControl.pause));
      expect(handler.mediaItem.value?.id, 'a');
      expect(handler.playbackState.value.updatePosition, const Duration(seconds: 2));

      await handler.pause();
      expect(transport.calls, contains('pause'));
      expect(handler.playbackState.value.playing, isFalse);
      expect(handler.playbackState.value.controls, contains(MediaControl.play));

      await handler.skipToNext();
      expect(transport.calls, contains('skipNext'));
      expect(handler.mediaItem.value?.id, 'b');
      expect(handler.playbackState.value.queueIndex, 1);

      await handler.skipToPrevious();
      expect(transport.calls, contains('skipPrevious'));
      expect(handler.mediaItem.value?.id, 'a');
      expect(handler.playbackState.value.queueIndex, 0);

      await handler.skipToQueueItem(2);
      expect(transport.calls, contains('index:2'));
      expect(handler.mediaItem.value?.id, 'c');

      await handler.stop();
      expect(
        handler.playbackState.value.processingState,
        AudioProcessingState.idle,
      );
      expect(handler.playbackState.value.controls, isEmpty);

      handler.detachAll();
    });

    test('attach/detach no deja el handler en estado inconsistente', () async {
      final handler = JuicyAudioHandler();
      final screen = FakeJuicyTransport('screen');
      final other = FakeJuicyTransport('other');
      final session = FakeJuicyTransport('session');

      handler.attach(screen);
      handler.detach(other);
      expect(handler.hasTransport, isTrue, reason: 'otro transporte no retira');

      handler.detach(screen);
      expect(handler.hasTransport, isFalse);
      expect(handler.playbackState.value.processingState,
          AudioProcessingState.idle);

      handler.attachSessionTransport(session);
      handler.attach(other);
      handler.detach();
      expect(handler.hasTransport, isTrue,
          reason: 'el transporte de sesión sobrevive a la pantalla');
      session.emit(const JuicyTransportSnapshot(playing: true, queueIndex: 0));
      expect(handler.playbackState.value.playing, isTrue);
      await handler.play();
      expect(session.calls, contains('play'));
      expect(other.calls, isEmpty);

      handler.detach(session);
      expect(handler.hasTransport, isFalse);
      expect(handler.playbackState.value.playing, isFalse);
      handler.detachAll();
    });

    test('un transporte que falla publica aviso y no propaga la excepción',
        () async {
      final handler = JuicyAudioHandler();
      final transport = _ThrowingTransport();
      handler.attach(transport);
      final failures = <String>[];
      final sub = handler.failures
          .map((failure) => failure.wireCode)
          .listen(failures.add);

      await expectLater(handler.play(), completes);
      await Future<void>.delayed(Duration.zero);
      expect(failures, contains('audio.openFailed'));
      expect(handler.playbackState.value.playing, isFalse);

      await sub.cancel();
      handler.detachAll();
    });
  });
}

class _ThrowingTransport extends JuicyTransport {
  @override
  Future<void> play() async => throw StateError('plataforma simulada');
  @override
  Future<void> pause() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> skipNext() async {}
  @override
  Future<void> skipPrevious() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> playQueueIndex(int index) async {}
  @override
  Future<void> setRating(Rating rating) async {}
}
