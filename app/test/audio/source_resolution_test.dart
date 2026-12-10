import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/api.dart';
import 'package:juicy_crush_app/local_audio.dart';

class FakeProbe implements AudioFileProbe {
  FakeProbe(this.files);

  /// path → longitud. Longitud 0 simula un archivo vacío/corrupto.
  final Map<String, int> files;

  @override
  bool exists(String path) => files.containsKey(path);

  @override
  int length(String path) => files[path] ?? 0;

  @override
  List<String> list(String directory) => files.keys
      .where((path) => path.startsWith('$directory/'))
      .toList(growable: false);
}

Never _networkMustNotBeCalled() => throw StateError('la red no debió llamarse');

AudioSourceResolver resolverFor(
  FakeProbe probe, {
  Future<Map<String, dynamic>> Function(String id)? info,
  Future<String> Function(String path, String name)? download,
  Future<Uri> Function(String urlOrId)? stream,
  Future<String> Function(String urlOrId, String destination)? spool,
  Duration timeout = const Duration(milliseconds: 20),
}) =>
    AudioSourceResolver(
      cacheDirectory: '/offline',
      probe: probe,
      trackInfo: info ?? (id) async => _networkMustNotBeCalled(),
      downloadServer: download ?? (path, name) async => _networkMustNotBeCalled(),
      streamManifest: stream,
      streamSpooler: spool,
      trackInfoTimeout: timeout,
      requestTimeout: timeout,
      totalTimeout: const Duration(seconds: 1),
      preparingTimeout: const Duration(seconds: 1),
      maxAttempts: 1,
    );

void main() {
  const track = <String, dynamic>{
    'id': 'abc-123',
    'title': 'Mi Canción',
    'url': 'https://www.youtube.com/watch?v=abcdefghijk',
  };
  const cache = '/offline/abc-123.mp3';

  Future<AudioFailure> failureOf(
    Future<AudioSourceResolution> Function() body,
  ) async {
    try {
      await body();
      fail('debió lanzar AudioFailure');
    } on AudioFailure catch (error) {
      return error;
    }
  }

  group('resolución local-first', () {
    test('localPath persistido gana y no toca la red ni muestra Preparando',
        () async {
      final probe = FakeProbe({'DISK:/cancion.mp3': 100});
      final preparing = <bool>[];
      final result = await resolverFor(probe).resolve(
        {...track, 'localPath': 'DISK:/cancion.mp3'},
        onPreparing: () => preparing.add(true),
      );
      expect(result.path, 'DISK:/cancion.mp3');
      expect(result.kind, AudioSourceKind.localPath);
      expect(preparing, isEmpty);
    });

    test('caché por id gana sin red', () async {
      final probe = FakeProbe({cache: 200});
      final preparing = <bool>[];
      final result = await resolverFor(probe).resolve(
        track,
        onPreparing: () => preparing.add(true),
      );
      expect(result.path, cache);
      expect(result.kind, AudioSourceKind.cache);
      expect(preparing, isEmpty);
    });

    test('coincidencia por título normalizado degrada sin red', () async {
      final probe = FakeProbe({'/offline/mi_cancion.mp3': 300});
      final result = await resolverFor(probe).resolve(track);
      expect(result.kind, AudioSourceKind.title);
      expect(result.isDegraded, isTrue);
      expect(normalizeAudioTitle('Mi Canción'), 'mi cancion');
    });

    test('un archivo vacío nunca es fuente', () async {
      final probe = FakeProbe({cache: 0});
      final resolved = await resolverFor(probe).resolveLocal(track);
      expect(resolved, isNull);
    });

    test('sin fuente local y sin url termina en source.localMissing', () async {
      final probe = FakeProbe({});
      final error = await failureOf(
        () => resolverFor(
          probe,
          info: (id) async => {'files': <dynamic>[]},
        ).resolve({'id': 'x', 'title': 'Nada'}),
      );
      expect(error.code, AudioErrorCode.sourceLocalMissing);
    });
  });

  group('resolución con red', () {
    test('sólo se entra en preparing cuando hace falta red', () async {
      final probe = FakeProbe({'/offline/servidor.mp3': 120});
      final preparing = <bool>[];
      final result = await resolverFor(
        probe,
        info: (id) async => {
          'files': [
            {'kind': 'optimized', 'path': '/srv/audio.mp3'},
          ],
        },
        download: (path, name) async => '/offline/servidor.mp3',
      ).resolve(track, onPreparing: () => preparing.add(true));
      expect(result.kind, AudioSourceKind.server);
      expect(preparing, [true]);
    });

    test('timeout de trackInfo se reporta como source.timeout', () async {
      final error = await failureOf(
        () => resolverFor(
          FakeProbe({}),
          info: (id) => Completer<Map<String, dynamic>>().future,
        ).resolve(track),
      );
      expect(error.code, AudioErrorCode.sourceTimeout);
      expect(error.source, 'server');
    });

    test('404 se reporta como source.notFound', () async {
      final error = await failureOf(
        () => resolverFor(
          FakeProbe({}),
          info: (id) async => throw ApiException(404, 'no encontrado'),
        ).resolve(track),
      );
      expect(error.code, AudioErrorCode.sourceNotFound);
    });

    test('timeout de descarga se reporta como source.timeout', () async {
      final error = await failureOf(
        () => resolverFor(
          FakeProbe({}),
          info: (id) async => {
            'files': [
              {'path': '/srv/audio.mp3'},
            ],
          },
          download: (path, name) => Completer<String>().future,
        ).resolve(track),
      );
      expect(error.code, AudioErrorCode.sourceTimeout);
    });

    test('sin archivo local ni en el servidor falla como localMissing y no descarga',
        () async {
      final downloads = <String>[];
      final error = await failureOf(
        () => resolverFor(
          FakeProbe({}),
          info: (id) async => {'files': <dynamic>[]},
          download: (path, name) async {
            downloads.add('servidor:$path');
            return '/offline/servidor.mp3';
          },
        ).resolve(track),
      );
      expect(error.code, AudioErrorCode.sourceLocalMissing);
      expect(error.message, contains('offline'));
      expect(downloads, isEmpty);
    });

    test('sin archivo ni servidor, el buffer resuelve la URI sin descargar', () async {
      final downloads = <String>[];
      var streamCalls = 0;
      final resolution = await resolverFor(
        FakeProbe({}),
        info: (id) async => {'files': <dynamic>[]},
        download: (path, name) async {
          downloads.add('servidor:$path');
          return '/offline/servidor.mp3';
        },
        stream: (urlOrId) async {
          streamCalls++;
          expect(urlOrId, contains('youtube.com/watch?v='));
          return Uri.parse('https://example.invalid/audio.m3u8');
        },
      ).resolve(track);
      expect(resolution.kind, AudioSourceKind.streaming);
      expect(resolution.isStream, isTrue);
      expect(resolution.streamUri.toString(), contains('example.invalid'));
      expect(resolution.path, isEmpty);
      expect(downloads, isEmpty);
      expect(streamCalls, 1);
    });

    test('con archivo local el buffer no se pide', () async {
      final resolution = await resolverFor(
        FakeProbe({cache: 42}),
        stream: (_) async => _networkMustNotBeCalled(),
      ).resolve(track);
      expect(resolution.kind, AudioSourceKind.cache);
      expect(resolution.isStream, isFalse);
    });

    test('si el manifiesto falla, el spool temporal resuelve sin descargar', () async {
      final spooled = '/offline/stream-buffer/abc-123.audio';
      var spoolCalls = 0;
      final resolution = await resolverFor(
        FakeProbe({spooled: 1234}),
        info: (id) async => {'files': <dynamic>[]},
        stream: (_) async => throw StateError('manifiesto caído'),
        spool: (urlOrId, destination) async {
          spoolCalls++;
          expect(destination, contains('stream-buffer'));
          return spooled;
        },
      ).resolve(track);
      expect(resolution.kind, AudioSourceKind.streaming);
      expect(resolution.path, spooled);
      expect(resolution.streamUri, isNull);
      expect(spoolCalls, 1);
    });

    test('servidor caído y buffer caído: error honesto en línea', () async {
      final error = await failureOf(
        () => resolverFor(
          FakeProbe({}),
          info: (id) async => throw StateError('sin servidor'),
          stream: (_) async => throw StateError('sin manifiesto'),
          spool: (_, _) async => throw StateError('sin spool'),
        ).resolve(track),
      );
      expect(error.code, AudioErrorCode.sourceTimeout);
      expect(error.source, 'stream');
      expect(error.message, contains('en línea'));
    });

    test('si el buffer falla se conserva el error honesto sin filtrar la URI', () async {
      final error = await failureOf(
        () => resolverFor(
          FakeProbe({}),
          info: (id) async => {'files': <dynamic>[]},
          stream: (_) async => throw StateError('fallo simulado https://x.invalid/s'),
        ).resolve(track),
      );
      expect(error.code, AudioErrorCode.sourceLocalMissing);
      expect(error.message, contains('offline'));
      expect(error.message, isNot(contains('example.invalid')));
      expect(error.message, isNot(contains('x.invalid')));
    });
  });
}
