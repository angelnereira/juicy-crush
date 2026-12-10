// Capacidades R adaptadas: normalizador, mapper y contrato de calidad.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/quality_option.dart';
import 'package:juicy_crush_app/data/metadata_mapper.dart';
import 'package:juicy_crush_app/url_normalizer.dart';
import 'package:juicy_crush_app/widgets/quality_selector.dart';

void main() {
  group('UrlNormalizer', () {
    const normalizer = UrlNormalizer();

    test('reconoce las 3 formas y youtu.be sin red', () {
      final watch = normalizer.normalize(
        'https://www.youtube.com/watch?v=abc123',
      );
      expect(watch.isAccepted, isTrue);
      expect(watch.id, 'abc123');
      expect(watch.kind, NormalizedKind.video);

      final playlist = normalizer.normalize(
        'https://music.youtube.com/playlist?list=PLabc',
      );
      expect(playlist.kind, NormalizedKind.playlist);
      expect(playlist.id, 'PLabc');

      final short = normalizer.normalize(
        'https://www.youtube.com/shorts/abc123',
      );
      expect(short.kind, NormalizedKind.short);

      final youtu = normalizer.normalize('https://youtu.be/abc123');
      expect(youtu.id, 'abc123');
    });

    test('rechaza entradas malformadas con razón', () {
      for (final raw in <String>[
        '',
        'ftp://youtube.com/watch?v=abc',
        'https://example.invalid/watch?v=abc',
        'https://www.youtube.com/watch?v=',
        'https://www.youtube.com/watch?v=abc/../../x',
      ]) {
        final result = normalizer.normalize(raw);
        expect(result.isRejected, isTrue, reason: raw);
        expect(result.reason, isNotNull);
      }
    });

    test('es determinista ante el orden de query params', () {
      final a = normalizer.normalize(
        'https://www.youtube.com/watch?v=abc&list=PLx',
      );
      final b = normalizer.normalize(
        'https://www.youtube.com/watch?list=PLx&v=abc',
      );
      expect(a.id, b.id);
      expect(a.kind, b.kind);
    });
  });

  group('MetadataMapper', () {
    const mapper = MetadataMapper();

    test('mapea campos declarados y no inventa ausentes', () {
      final result = mapper.map(<String, dynamic>{
        'title': 'Destiny',
        'channel': 'Buju Banton',
        'view_count': 41000000,
      });
      final model = result as MetadataModel;
      expect(model.title, 'Destiny');
      expect(model.channel, 'Buju Banton');
      expect(model.viewCount, 41000000);
      expect(model.durationMs, isNull);
      expect(MetadataModel.viewCountProducer, 'unknown(producer)');
    });

    test('devuelve Unmapped por campo ausente', () {
      expect(mapper.map(<String, dynamic>{}), isA<Unmapped>());
      expect(
        mapper.map(<String, dynamic>{'title': 'x'}),
        isA<Unmapped>().having((e) => e.field, 'field', 'channel'),
      );
      expect(
        mapper.map(<String, dynamic>{'title': 'x', 'channel': 'y'}),
        isA<Unmapped>().having((e) => e.field, 'field', 'viewCount'),
      );
    });
  });

  group('QualityOption / QualitySelector', () {
    test('catálogo unknown devuelve lista vacía y sin valores inventados', () {
      const policy = QualityPolicy();
      expect(
        policy.list(<QualityOption>[
          QualityOption(id: 'a'),
        ], authorizationRef: 'grant-1'),
        isEmpty,
      );
      expect(QualityOption.unknown.isUnknown, isTrue);
    });

    test('Fuente autorizada y catálogo local lista opciones deterministas', () {
      const policy = QualityPolicy(catalog: QualityCatalog.local);
      final options = <QualityOption>[
        const QualityOption(
          id: 'a',
          bitrate: 128000,
          catalog: QualityCatalog.local,
        ),
        const QualityOption(
          id: 'b',
          bitrate: 320000,
          catalog: QualityCatalog.local,
        ),
        const QualityOption(id: 'c', catalog: QualityCatalog.local),
      ];
      final listed = policy.list(options, authorizationRef: 'grant-1');
      expect(listed.map((o) => o.id), <String>['b', 'a', 'c']);
      expect(policy.list(options, authorizationRef: null), isEmpty);
    });

    testWidgets('El selector muestra texto honesto sin procedencia', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: QualitySelector(
              candidates: <QualityOption>[],
              authorizationRef: null,
            ),
          ),
        ),
      );
      expect(find.text('Sin fuente autorizada'), findsOneWidget);
    });
  });
}
