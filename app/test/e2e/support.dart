// F2 wave 2 · QA: fixtures 100 % sintéticos e instrumentación K4 (D-F1-14).
// Sin secretos, sin red, sin archivos del usuario.
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/data/data.dart';

LocalDatabase e2eDb() => LocalDatabase(NativeDatabase.memory());

/// `state.json` sintético con [count] pistas. Títulos buscables por FTS.
String syntheticState(
  int count, {
  String prefix = 'Boi Listen',
  bool withBadIds = false,
}) {
  final tracks = <Map<String, Object?>>[];
  for (var i = 0; i < count; i++) {
    // Los dos últimos registros son "importaciones fallidas": id vacío.
    final bad = withBadIds && i >= count - 2;
    tracks.add(<String, Object?>{
      'id': bad ? '' : 'syn-${i.toString().padLeft(5, '0')}',
      'title': '$prefix ${i.toString().padLeft(5, '0')}',
      'channel': 'DJ Sintético ${i % 7}',
      'url': 'https://example.invalid/watch?v=syn$i',
      'duration_secs': 120 + (i % 60),
      'bpm': 120.0 + (i % 20),
      'musical_key': i.isEven ? 'Am' : '8A',
    });
  }
  return jsonEncode(<String, Object?>{
    'playlists': <Object?>[
      <String, Object?>{
        'id': 'syn-pl',
        'title': 'Biblioteca sintética',
        'tracks': tracks,
      },
    ],
  });
}

Future<LocalDataApi> seedSynthetic(
  int count, {
  String prefix = 'Boi Listen',
  bool withBadIds = false,
}) async {
  final api = LocalDataApi(e2eDb());
  final report = await api.seed(SeedSources(
    stateJson: syntheticState(count, prefix: prefix, withBadIds: withBadIds),
  ));
  expect(report.duplicates, 0, reason: 'seed sintético sin duplicados');
  return api;
}

/// Percentil con interpolación lineal sobre muestra ordenada.
double percentileMs(List<Duration> samples, double p) {
  if (samples.isEmpty) throw StateError('muestra vacía');
  final sorted = samples.map((d) => d.inMicroseconds).toList()..sort();
  final pos = (sorted.length - 1) * p;
  final lo = pos.floor();
  final hi = pos.ceil();
  final value = lo == hi
      ? sorted[lo]
      : sorted[lo] + (sorted[hi] - sorted[lo]) * (pos - lo);
  return value / 1000.0;
}

/// 50 muestras, 5 descartadas: contrato único D-F1-14.
Future<List<Duration>> measureSearch(
  LocalDataApi api,
  String query, {
  int samples = 50,
  int warmup = 5,
}) async {
  for (var i = 0; i < warmup; i++) {
    await api.search(query);
  }
  final measured = <Duration>[];
  for (var i = 0; i < samples; i++) {
    final sw = Stopwatch()..start();
    final hits = await api.search(query);
    sw.stop();
    if (hits.isEmpty) {
      throw StateError('sin resultados para "$query": la medición no es válida');
    }
    measured.add(sw.elapsed);
  }
  return measured;
}

/// Evidencia durable de K4, acumulativa por KPI. Si el FS está restringido,
/// no rompe el test.
void writeLatencyEvidence(Map<String, Object?> payload) {
  try {
    final dir = Directory('build/qa')..createSync(recursive: true);
    final file = File('${dir.path}/search_latency.json');
    final all = <String, Object?>{};
    if (file.existsSync()) {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is Map) {
        decoded.forEach((key, value) => all[key.toString()] = value);
      }
    }
    all[payload['kpi'] as String] = payload;
    file.writeAsStringSync('${jsonEncode(all)}\n');
  } catch (_) {
    // Entorno de test sin FS de salida: se reporta en la consola del test.
  }
}

/// Impedimento explícito de red: cualquier HttpClient creado lanza.
class NoNetworkHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw StateError('red no permitida en este E2E');
}
