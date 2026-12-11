// Contratos Dart↔Rust: normalización de PATCH y fallback de chartsSync.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/api.dart';
import 'package:juicy_crush_app/app_state.dart';

void main() {
  group('normalizeTrackPatch', () {
    test('artist se traduce a channel y no viaja como campo fantasma', () {
      final out = JuicyApi.normalizeTrackPatch({
        'title': 'Tema',
        'artist': 'Artista',
      });
      expect(out['channel'], 'Artista');
      expect(out.containsKey('artist'), isFalse);
      expect(out['title'], 'Tema');
    });

    test('channel explicito gana sobre artist', () {
      final out = JuicyApi.normalizeTrackPatch({
        'artist': 'Viejo',
        'channel': 'Nuevo',
      });
      expect(out['channel'], 'Nuevo');
    });

    test('tags se normalizan como en el servidor (trim/lower/sin vacios)', () {
      final out = JuicyApi.normalizeTrackPatch({
        'tags': [' House ', '', 'DJ', '  '],
      });
      expect(out['tags'], ['house', 'dj']);
    });
  });

  test('chartsSync sin servidor devuelve vacio honesto con cursor intacto', () async {
    final api = LocalFallbackApi('http://127.0.0.1:1', '', null);
    final result = await api.chartsSync(region: 'PA', since: 42);
    expect(result['cursor'], 42);
    expect(result['snapshots'], isEmpty);
  });
}
