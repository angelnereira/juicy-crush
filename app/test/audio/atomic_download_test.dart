import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/local_audio.dart';

/// Sumidero en memoria: comprueba offsets sin crear archivos reales.
class MemoryByteSink implements AtomicByteSink {
  final List<int> buffer = <int>[];
  final List<Map<String, dynamic>> history = <Map<String, dynamic>>[];
  int resets = 0;
  int commits = 0;
  int discards = 0;

  @override
  Future<void> reset() async {
    resets++;
    buffer.clear();
    history.add({'op': 'reset'});
  }

  @override
  Future<void> writeAt(int offset, List<int> bytes) async {
    if (offset > buffer.length) {
      throw StateError('offset $offset > longitud ${buffer.length}');
    }
    for (var i = 0; i < bytes.length; i++) {
      final position = offset + i;
      if (position == buffer.length) {
        buffer.add(bytes[i]);
      } else {
        buffer[position] = bytes[i];
      }
    }
    history.add({'op': 'write', 'offset': offset, 'length': bytes.length});
  }

  @override
  Future<int> get length async => buffer.length;

  @override
  Future<String> commit(String destination, {required int expectedLength}) async {
    if (buffer.length != expectedLength) {
      throw AudioFailure.corrupt(source: 'test');
    }
    commits++;
    history.add({'op': 'commit', 'destination': destination});
    return destination;
  }

  @override
  Future<void> discard() async {
    discards++;
    buffer.clear();
    history.add({'op': 'discard'});
  }
}

List<int> _bytes(int length, int seed) =>
    List<int>.generate(length, (index) => (index + seed) % 256);

void main() {
  final manifest = DownloadManifest(
    Uri.parse('https://example.invalid/audio'),
    10,
  );
  final downloader = ChunkedDownloader(
    chunkSize: 4,
    maxAttempts: 6,
    requestTimeout: const Duration(milliseconds: 50),
    manifestTimeout: const Duration(milliseconds: 50),
    totalTimeout: const Duration(seconds: 5),
  );

  test('escribe por offset y hace commit con longitud exacta', () async {
    final sink = MemoryByteSink();
    final seen = <int>[];
    final path = await downloader.download(
      manifest: () async => manifest,
      fetch: (uri, start, end) async {
        seen.add(start);
        return ChunkResponse(206, _bytes(end - start + 1, 0));
      },
      sink: sink,
      destination: 'dest.mp3',
    );

    expect(path, 'dest.mp3');
    expect(seen, [0, 4, 8]);
    expect(sink.buffer.length, 10);
    expect(sink.commits, 1);
    expect(
      sink.history.where((event) => event['op'] == 'write').map((e) => e['offset']).toList(),
      [0, 4, 8],
    );
  });

  test('fallo en el 2.º chunk reinicia el .part y no deja bytes duplicados', () async {
    final sink = MemoryByteSink();
    var calls = 0;
    final path = await downloader.download(
      manifest: () async => manifest,
      fetch: (uri, start, end) async {
        calls++;
        if (calls == 2) {
          throw StateError('conexión cortada en el segundo chunk');
        }
        return ChunkResponse(206, _bytes(end - start + 1, 7));
      },
      sink: sink,
      destination: 'dest.mp3',
    );

    expect(path, 'dest.mp3');
    expect(sink.buffer.length, 10, reason: 'longitud exacta tras el reintento');
    expect(sink.discards, greaterThanOrEqualTo(1));
    expect(sink.resets, greaterThanOrEqualTo(2));
    final resets = sink.history.indexWhere((event) => event['op'] == 'reset');
    final secondReset = sink.history.indexWhere(
      (event) => event['op'] == 'reset',
      resets + 1,
    );
    expect(secondReset, greaterThan(0));
    // La segunda ronda vuelve a empezar en 0: nunca se usa FileMode.append.
    final afterSecondReset = sink.history[secondReset + 1];
    expect(afterSecondReset['op'], 'write');
    expect(afterSecondReset['offset'], 0);
    expect(sink.commits, 1);
  });

  test('una respuesta 200 reinicia el búfer porque empieza en cero', () async {
    final sink = MemoryByteSink();
    var calls = 0;
    await downloader.download(
      manifest: () async => manifest,
      fetch: (uri, start, end) async {
        calls++;
        if (calls == 1) return ChunkResponse(206, _bytes(4, 1));
        return ChunkResponse(200, _bytes(10, 2));
      },
      sink: sink,
      destination: 'dest.mp3',
    );

    final writes = sink.history.where((event) => event['op'] == 'write').toList();
    expect(writes[1]['offset'], 0);
    expect(writes[1]['length'], 10);
    expect(sink.buffer.length, 10);
    expect(sink.commits, 1);
  });

  test('un 404 termina en source.notFound sin agotar reintentos', () async {
    final sink = MemoryByteSink();
    var attempts = 0;
    await expectLater(
      downloader.download(
        manifest: () async {
          attempts++;
          return manifest;
        },
        fetch: (uri, start, end) async {
          return const ChunkResponse(404, <int>[]);
        },
        sink: sink,
        destination: 'dest.mp3',
      ),
      throwsA(
        isA<AudioFailure>()
            .having((f) => f.code, 'code', AudioErrorCode.sourceNotFound),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    // Contrato: un intento (el manifiesto se pide una vez por intento,
    // aunque el lote paralelo dispare varios fetches dentro de él).
    expect(attempts, 1);
    expect(sink.commits, 0);
  });

  test('timeout de petición se reclasifica como source.timeout', () async {
    final sink = MemoryByteSink();
    await expectLater(
      downloader.download(
        manifest: () async => manifest,
        fetch: (uri, start, end) => Completer<ChunkResponse>().future,
        sink: sink,
        destination: 'dest.mp3',
      ),
      throwsA(
        isA<AudioFailure>()
            .having((f) => f.code, 'code', AudioErrorCode.sourceTimeout)
            .having((f) => f.source, 'source', 'youtube'),
      ),
    );
  });

  test('nunca más de 6 intentos', () async {
    final sink = MemoryByteSink();
    var attempts = 0;
    try {
      await downloader.download(
        manifest: () async {
          attempts++;
          return manifest;
        },
        fetch: (uri, start, end) async {
          throw StateError('fallo persistente');
        },
        sink: sink,
        destination: 'dest.mp3',
      );
      fail('debió lanzar AudioFailure');
    } on AudioFailure catch (error) {
      expect(error.code, AudioErrorCode.sourceCorrupt);
    }
    expect(attempts, 6);
    expect(sink.commits, 0);
  });
}
