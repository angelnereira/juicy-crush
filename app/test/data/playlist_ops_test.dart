// Operaciones locales de playlist: añadir (idempotente) y reordenar.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/local_library.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'juicy_local_library_v1': jsonEncode(<String, dynamic>{
        'playlists': <dynamic>[
          <String, dynamic>{
            'id': 'p1',
            'title': 'Lista',
            'tracks': <dynamic>[
              <String, dynamic>{'id': 'a', 'title': 'A'},
              <String, dynamic>{'id': 'b', 'title': 'B'},
            ],
          },
        ],
      }),
    });
  });

  test('añadir es idempotente y reordenar aplica el nuevo orden', () async {
    final library = LocalLibrary();
    expect(
      await library.addTrackToPlaylist('p1', <String, dynamic>{
        'id': 'c',
        'title': 'C',
      }),
      isTrue,
    );
    expect(
      await library.addTrackToPlaylist('p1', <String, dynamic>{
        'id': 'c',
        'title': 'C repetida',
      }),
      isFalse,
    );
    var playlist = await library.playlist('p1');
    expect(
      (playlist!['tracks'] as List).map((t) => t['id']),
      <dynamic>['a', 'b', 'c'],
    );

    expect(await library.reorderPlaylist('p1', <String>['c', 'a', 'b']), isTrue);
    playlist = await library.playlist('p1');
    expect(
      (playlist!['tracks'] as List).map((t) => t['id']),
      <dynamic>['c', 'a', 'b'],
    );
    expect((playlist['tracks'] as List).first['title'], 'C');
  });

  test('crear playlist vacía y quitar una referencia', () async {
    final library = LocalLibrary();
    final created = await library.createPlaylist('  Mi mix  ');
    expect(created, isNotNull);
    expect(created!['title'], 'Mi mix');
    expect(created['id'].toString(), startsWith('mine:'));
    expect(await library.createPlaylist('   '), isNull);

    final playlistId = created['id'].toString();
    expect(
      await library.addTrackToPlaylist(playlistId, <String, dynamic>{
        'id': 'nueva',
        'title': 'Nueva',
      }),
      isTrue,
    );
    expect(await library.removeTrackFromPlaylist(playlistId, 'nueva'), isTrue);
    expect(
      await library.removeTrackFromPlaylist(playlistId, 'nueva'),
      isFalse,
    );
    final after = await library.playlist(playlistId);
    expect((after!['tracks'] as List), isEmpty);
  });

  test('playlist inexistente no escribe nada', () async {
    final library = LocalLibrary();
    expect(
      await library.addTrackToPlaylist('nope', <String, dynamic>{'id': 'x'}),
      isFalse,
    );
    expect(await library.reorderPlaylist('nope', <String>['x']), isFalse);
  });
}
