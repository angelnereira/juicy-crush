// Tests de widget del modal de opciones por pista.
// Fake de JuicyApi: ninguna llamada sale a la red ni escribe en disco.
import 'dart:async' show unawaited;
import 'dart:io' show SocketException;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/api.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/local_status_chip.dart';
import 'package:juicy_crush_app/widgets/track_options_sheet.dart';

class _FakeApi extends JuicyApi {
  _FakeApi() : super('', '', useSecureToken: false);

  final patches = <Map<String, dynamic>>[];
  final imports = <Map<String, dynamic>>[];
  final exportedPlaylists = <String>[];
  List<String>? savedTags;
  Object? failure;
  int infoReads = 0;
  List<Map<String, dynamic>> availableFiles = const [];

  @override
  Future<Map<String, dynamic>> updateTrack(
    String id,
    Map<String, dynamic> patch,
  ) async {
    if (failure != null) throw failure!;
    patches.add(patch);
    return <String, dynamic>{'id': id};
  }

  @override
  Future<Map<String, dynamic>> trackInfo(String id) async {
    infoReads++;
    return <String, dynamic>{
      'id': id,
      'tags': savedTags ?? const ['house'],
      'files': availableFiles,
    };
  }

  @override
  Future<Map<String, dynamic>> tags() async => <String, dynamic>{
        'tags': <Map<String, dynamic>>[
          {'tag': 'house', 'count': 1},
          {'tag': 'funk', 'count': 1},
        ],
      };

  @override
  Future<Map<String, dynamic>> setTags(String trackId, List<String> tags) async {
    if (failure != null) throw failure!;
    savedTags = List<String>.of(tags);
    return <String, dynamic>{'id': trackId, 'tags': savedTags};
  }

  @override
  Future<Map<String, dynamic>> importLocalFile({
    required String path,
    String? title,
    num? bpm,
    String? musicalKey,
    String? genre,
    String? notes,
    List<String>? tags,
    String? trackId,
  }) async {
    if (failure != null) throw failure!;
    imports.add(<String, dynamic>{'path': path, 'track_id': trackId});
    return <String, dynamic>{'ok': true};
  }

  @override
  Future<Map<String, dynamic>> playlists({String query = ''}) async =>
      <String, dynamic>{
        'count': 1,
        'playlists': <Map<String, dynamic>>[
          {'id': 'p1', 'title': 'Mi playlist'},
        ],
      };

  @override
  Future<Map<String, dynamic>> playlist(String id) async =>
      <String, dynamic>{
        'id': id,
        'tracks': <Map<String, dynamic>>[_track()],
      };

  @override
  Future<Map<String, dynamic>> exportPlaylistFiles(String id) async {
    if (failure != null) throw failure!;
    exportedPlaylists.add(id);
    return <String, dynamic>{'ok': true};
  }
}

Map<String, dynamic> _track() => <String, dynamic>{
      'id': 't1',
      'title': 'Pista de prueba',
      'artist': 'Artista',
      'genre': 'House',
      'bpm': 124,
      'musical_key': '8A',
      'notes': 'En vivo',
      'tags': const ['house'],
    };

Widget _app() => MaterialApp(
      theme: JuicyTheme.apply(),
      home: const Scaffold(body: SizedBox.shrink()),
    );

Future<void> _open(
  WidgetTester tester, {
  required _FakeApi api,
  VoidCallback? onChanged,
  TrackOptionsAudioPicker? pickAudioFile,
  TrackOptionsRemoveFromLibrary? onRemoveFromLibrary,
}) async {
  await tester.pumpWidget(_app());
  final context = tester.element(find.byType(Scaffold));
  unawaited(TrackOptionsSheet.show(
    context,
    api: api,
    track: _track(),
    onChanged: onChanged,
    pickAudioFile: pickAudioFile,
    onRemoveFromLibrary: onRemoveFromLibrary,
  ));
  await tester.pumpAndSettle();
}

/// Toca un control del modal aunque el formulario lo haya dejado bajo el
/// pliegue: la hoja real se desplaza con SingleChildScrollView.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('cabecera, estado local, 3 botones cuadrados y 4 acciones reales',
      (tester) async {
    await _open(tester, api: _FakeApi());

    expect(find.byKey(const Key('track-options-header')), findsOneWidget);
    expect(find.text('Pista de prueba'), findsOneWidget);
    expect(find.text('Artista'), findsOneWidget);
    expect(find.byType(LocalStatusChip), findsOneWidget);
    expect(find.byKey(const Key('track-options-like')), findsOneWidget);
    expect(find.byKey(const Key('track-options-close')), findsOneWidget);
    for (final key in const [
      'track-options-action-metadata',
      'track-options-action-tags',
      'track-options-action-import',
      'track-options-action-export',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget);
    }
    expect(find.text('Editar metadata'), findsOneWidget);
    expect(find.text('Editar etiquetas'), findsOneWidget);
    expect(find.text('Importar audio'), findsOneWidget);
    expect(find.text('Exportar audio'), findsOneWidget);
    // Sin reproductor ni destino real: no hay filas decorativas.
    for (final label in const [
      'Play next',
      'Save to playlist',
      'Go to album',
      'Go to artist',
      'Not interested',
      'Quitar de la biblioteca',
    ]) {
      expect(find.text(label), findsNothing);
    }
  });

  testWidgets('editar metadata invoca updateTrack y releva el estado',
      (tester) async {
    final api = _FakeApi();
    var changes = 0;
    await _open(tester, api: api, onChanged: () => changes++);

    await _tap(tester, find.byKey(const Key('track-options-action-metadata')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('track-options-field-title')),
      'Nuevo título',
    );
    await tester.enterText(
      find.byKey(const Key('track-options-field-artist')),
      'Nuevo artista',
    );
    await tester.enterText(
      find.byKey(const Key('track-options-field-bpm')),
      '128',
    );
    await tester.enterText(
      find.byKey(const Key('track-options-field-key')),
      '9A',
    );
    await _tap(tester,
      find.widgetWithText(FilledButton, 'Guardar cambios'),
    );
    await tester.pumpAndSettle();

    expect(api.patches, hasLength(1));
    final patch = api.patches.single;
    expect(patch['title'], 'Nuevo título');
    expect(patch['artist'], 'Nuevo artista');
    expect(patch['genre'], 'House');
    expect(patch['bpm'], 128.0); // buildDetailsPatch: doble para Option<f64>
    expect(patch['musical_key'], '9A');
    expect(patch['notes'], 'En vivo');
    expect(find.text('Cambios guardados en tu biblioteca.'), findsOneWidget);
    expect(changes, 1);
    expect(api.infoReads, greaterThanOrEqualTo(2)); // estado releído
  });

  testWidgets('los errores se muestran como texto humano', (tester) async {
    final api = _FakeApi()
      ..failure = SocketException(
        'address = 127.0.0.1, port = 18080, '
        'uri = http://127.0.0.1:18080/tracks/t1, token=secreto',
      );
    await _open(tester, api: api);

    await _tap(tester, find.byKey(const Key('track-options-action-metadata')));
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(FilledButton, 'Guardar cambios'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'El motor local no responde. Tu biblioteca sigue guardada en el dispositivo.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('127.0.0.1'), findsNothing);
    expect(find.textContaining('secreto'), findsNothing);
    expect(find.textContaining('http'), findsNothing);
  });

  testWidgets('error HTTP también se traduce sin exponer el cuerpo',
      (tester) async {
    final api = _FakeApi()
      ..failure = ApiException(403, 'grant denegado en /srv/audio/privado');
    await _open(tester, api: api);

    await _tap(tester, find.byKey(const Key('track-options-action-tags')));
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(FilledButton, 'Guardar etiquetas'));
    await tester.pumpAndSettle();

    expect(
      find.text('No pudimos acceder a ese archivo desde tu biblioteca.'),
      findsOneWidget,
    );
    expect(find.textContaining('/srv/'), findsNothing);
  });

  testWidgets('editar etiquetas añade, quita y guarda con setTags',
      (tester) async {
    final api = _FakeApi();
    var changes = 0;
    await _open(tester, api: api, onChanged: () => changes++);

    await _tap(tester, find.byKey(const Key('track-options-action-tags')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('track-options-tag-house')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('track-options-tag-input')),
      'Funk',
    );
    await _tap(tester, find.byKey(const Key('track-options-add-tag')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('track-options-tag-funk')), findsOneWidget);
    // Quitar = icono de borrado del InputChip, no el cuerpo de la etiqueta.
    await _tap(
      tester,
      find.descendant(
        of: find.byKey(const Key('track-options-tag-house')),
        matching: find.byType(Icon),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(FilledButton, 'Guardar etiquetas'));
    await tester.pumpAndSettle();

    expect(api.savedTags, ['funk']);
    expect(find.text('Etiquetas guardadas.'), findsOneWidget);
    expect(changes, 1);
  });

  testWidgets('importar audio usa el hook y el flujo de grants local',
      (tester) async {
    final api = _FakeApi();
    String? pickedPath;
    await _open(
      tester,
      api: api,
      pickAudioFile: () async {
        pickedPath = '/elegido/por/usuario.mp3';
        return pickedPath;
      },
    );

    await _tap(tester, find.byKey(const Key('track-options-action-import')));
    await tester.pumpAndSettle();
    expect(find.textContaining('no se descarga nada de YouTube'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('track-options-import-button')));
    await tester.pumpAndSettle();

    expect(pickedPath, '/elegido/por/usuario.mp3');
    expect(api.imports, hasLength(1));
    expect(api.imports.single['track_id'], 't1');
    expect(find.text('Archivo añadido a esta pista.'), findsOneWidget);
    expect(find.textContaining('/elegido/'), findsNothing);
  });

  testWidgets('exportar audio copia sólo archivos disponibles y autorizados',
      (tester) async {
    final api = _FakeApi()
      ..availableFiles = [
        {'path': '/interno/audio/t1.mp3', 'kind': 'optimized'},
        {'path': '/interno/audio/t1-alt.mp3', 'kind': 'max'},
      ];
    await _open(tester, api: api);

    await _tap(tester, find.byKey(const Key('track-options-action-export')));
    await tester.pumpAndSettle();
    expect(find.textContaining('disponibles y autorizados'), findsWidgets);
    await _tap(tester, find.byKey(const Key('track-options-export-button')));
    await tester.pumpAndSettle();

    expect(api.exportedPlaylists, ['p1']);
    expect(
      find.text('Se copiaron 2 archivos disponibles y autorizados.'),
      findsOneWidget,
    );
    expect(find.textContaining('/interno/'), findsNothing);
  });

  testWidgets('sin archivos disponibles la exportación lo explica',
      (tester) async {
    final api = _FakeApi();
    await _open(tester, api: api);

    await _tap(tester, find.byKey(const Key('track-options-action-export')));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('track-options-export-button')));
    await tester.pumpAndSettle();

    expect(api.exportedPlaylists, isEmpty);
    expect(
      find.text('No hay archivos disponibles y autorizados para esta pista.'),
      findsOneWidget,
    );
  });

  testWidgets('el pulgar arriba guarda una etiqueta persistente real',
      (tester) async {
    final api = _FakeApi();
    var changes = 0;
    await _open(tester, api: api, onChanged: () => changes++);

    await _tap(tester, find.byKey(const Key('track-options-like')));
    await tester.pumpAndSettle();

    expect(api.savedTags, ['house', 'me gusta']);
    expect(find.text('Añadida a «Me gusta».'), findsOneWidget);
    expect(changes, 1);
  });

  testWidgets('quitar de la biblioteca exige confirmación reforzada',
      (tester) async {
    final api = _FakeApi();
    final removed = <String>[];
    await _open(
      tester,
      api: api,
      onRemoveFromLibrary: (id) async => removed.add(id),
    );

    expect(find.text('Quitar de la biblioteca'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('track-options-action-remove')));
    await tester.pumpAndSettle();
    expect(find.text('Sí, quitar'), findsOneWidget);
    // El botón final está deshabilitado hasta marcar la casilla explícita.
    final confirm = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Sí, quitar'),
    );
    expect(confirm.onPressed, isNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sí, quitar'));
    await tester.pumpAndSettle();

    expect(removed, ['t1']);
    expect(api.exportedPlaylists, isEmpty);
    expect(
      find.text('Pista quitada de la biblioteca. El archivo se conserva.'),
      findsOneWidget,
    );
  });
}
