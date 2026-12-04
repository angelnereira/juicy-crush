// F2 wave 2 · K4 (D-F1-14): p95 ≤200 ms @5.000, 50 muestras / 5 descartadas.
// El estrés de 20.000 es control de regresión (≤300 ms), no un KPI nuevo.
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  test('P1/K4: p95 ≤200 ms sobre 5.000 pistas sin red', () async {
    final api = await seedSynthetic(5000);
    addTearDown(api.close);

    final samples = await measureSearch(api, 'Boi Listen 02048');
    final p50 = percentileMs(samples, 0.50);
    final p95 = percentileMs(samples, 0.95);
    writeLatencyEvidence(<String, Object?>{
      'kpi': 'K4',
      'decision': 'D-F1-14',
      'tracks': 5000,
      'samples': samples.length,
      'discarded': 5,
      'p50_ms': p50,
      'p95_ms': p95,
      'max_ms': samples.map((d) => d.inMilliseconds).reduce((a, b) => a > b ? a : b),
      'threshold_ms': 200,
      'network': false,
    });

    expect(samples, hasLength(50));
    expect(p95, lessThanOrEqualTo(200),
        reason: 'K4: p95=$p95 ms, límite 200 ms @5.000 pistas');
  });

  test('P1 (estrés): p95 ≤300 ms sobre 20.000 pistas', () async {
    final api = await seedSynthetic(20000);
    addTearDown(api.close);

    final samples = await measureSearch(api, 'Boi Listen 19999');
    final p95 = percentileMs(samples, 0.95);
    writeLatencyEvidence(<String, Object?>{
      'kpi': 'K4-stress',
      'tracks': 20000,
      'samples': samples.length,
      'discarded': 5,
      'p95_ms': p95,
      'threshold_ms': 300,
      'network': false,
    });
    expect(p95, lessThanOrEqualTo(300),
        reason: 'estrés 20.000: p95=$p95 ms, límite 300 ms');
  });
}
