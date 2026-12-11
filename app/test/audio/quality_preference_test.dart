// Calidad: la copia `max` gana sobre `optimized`; nunca se degrada en silencio.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/local_audio.dart';

void main() {
  group('preferredServerFile', () {
    test('prefiere max aunque optimized aparezca primero', () {
      final files = <Map<String, dynamic>>[
        {'kind': 'optimized', 'path': '/tmp/ligero.mp3'},
        {'kind': 'max', 'path': '/tmp/maximo.mp3'},
      ];
      expect(preferredServerFile(files), '/tmp/maximo.mp3');
    });

    test('sin max usa la primera copia disponible', () {
      final files = <Map<String, dynamic>>[
        {'kind': 'optimized', 'path': '/tmp/ligero.mp3'},
      ];
      expect(preferredServerFile(files), '/tmp/ligero.mp3');
    });

    test('sin copias devuelve null', () {
      expect(preferredServerFile(const <Map<String, dynamic>>[]), isNull);
    });
  });
}
