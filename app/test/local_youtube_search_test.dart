// Busqueda tokenizada: funciones puras sin red.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/local_youtube.dart';

Map<String, dynamic> hit(String id, String title, String channel, bool song) =>
    <String, dynamic>{
      'id': id,
      'title': title,
      'channel': channel,
      'url': 'https://www.youtube.com/watch?v=$id',
      'is_song': song,
    };

void main() {
  group('tokenizeQuery', () {
    test('minusculas, puntuacion de bordes y dedupe preservando orden', () {
      expect(
        LocalYouTube.tokenizeQuery('  Blinding   Lights!! THE WEEKND lights '),
        ['blinding', 'lights', 'the', 'weeknd'],
      );
    });

    test('pliega diacriticos y respeta el tope de 6', () {
      expect(LocalYouTube.tokenizeQuery('Café'), ['cafe']);
      expect(
        LocalYouTube.tokenizeQuery('a b c d e f g h').length,
        6,
      );
    });
  });

  group('ranking y fusion', () {
    final tokens = LocalYouTube.tokenizeQuery('blinding lights weeknd');
    final video = hit('BBB', 'Blinding Lights (Official Video)', 'The Weeknd', false);
    final song = hit('AAA', 'Blinding Lights', 'The Weeknd - Topic', true);

    test('la cancion Topic completa va antes que el video exacto', () {
      final merged = LocalYouTube.mergeOnlineResults([
        [video, song],
      ], tokens);
      expect(merged.map((h) => h['id']), ['AAA', 'BBB']);
    });

    test('orden de tokens invertido da el mismo orden y la misma clave', () {
      final reversed = LocalYouTube.tokenizeQuery('weeknd lights blinding');
      final merged = LocalYouTube.mergeOnlineResults([
        [video, song],
      ], reversed);
      expect(merged.map((h) => h['id']), ['AAA', 'BBB']);
      expect(
        LocalYouTube.onlineCacheKey(reversed),
        LocalYouTube.onlineCacheKey(tokens),
      );
    });

    test('dedupe por id entre lotes sin perder la primera posicion', () {
      final merged = LocalYouTube.mergeOnlineResults([
        [video, song],
        [song, hit('CCC', 'Otro tema', 'Alguien', false)],
      ], tokens);
      expect(merged.map((h) => h['id']), containsAll(['AAA', 'BBB', 'CCC']));
      expect(merged.map((h) => h['id']).toList().where((id) => id == 'AAA').length, 1);
    });

    test('artista equivocado: el exacto primero y el parcial sigue presente', () {
      final exact = hit('DDD', 'Blinding Lights', 'Drake', false);
      final merged = LocalYouTube.mergeOnlineResults([
        [song, exact],
      ], LocalYouTube.tokenizeQuery('blinding lights drake'));
      expect(merged.first['id'], 'DDD');
      expect(merged.map((h) => h['id']), contains('AAA'));
    });
  });
}
