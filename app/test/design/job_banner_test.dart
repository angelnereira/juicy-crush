// AC-16: 100 % de progreso «n de m» + cancelación >500 ms;
// 0 falso error tras guardar con éxito.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/design/design.dart';
import 'package:juicy_crush_app/widgets/dj_widgets.dart';

import 'support.dart';

void main() {
  testWidgets('ejecutando muestra 3 de 12 y permite cancelar tras 500 ms', (tester) async {
    final started = DateTime.now().subtract(const Duration(seconds: 1));
    await tester.pumpWidget(designTestApp(
      JobQueueBanner(
        jobs: <JobView>[
          JobView(
            id: 'j1',
            status: JobStatus.running,
            completed: 3,
            total: 12,
            startedAt: started,
          ),
        ],
      ),
    ));
    expect(find.textContaining('Importando · 3 de 12'), findsOneWidget);
    expect(find.byKey(const ValueKey('job-cancel-j1')), findsOneWidget);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(progress.value, closeTo(3 / 12, 0.001));
    expect(progress.color, GeneratedTokens.accentOrange);
  });

  testWidgets('recién iniciado no ofrece cancelar', (tester) async {
    await tester.pumpWidget(designTestApp(
      JobQueueBanner(
        jobs: <JobView>[
          JobView(
            id: 'j1',
            status: JobStatus.running,
            completed: 0,
            total: 12,
            startedAt: DateTime.now(),
          ),
        ],
      ),
    ));
    expect(find.byKey(const ValueKey('job-cancel-j1')), findsNothing);
  });

  testWidgets('hecho nunca muestra error ni reintento', (tester) async {
    await tester.pumpWidget(designTestApp(
      JobQueueBanner(
        jobs: <JobView>[
          const JobView(
            id: 'j1',
            status: JobStatus.done,
            completed: 12,
            total: 12,
          ),
        ],
      ),
    ));
    expect(find.text('Importación terminada'), findsOneWidget);
    expect(find.textContaining('error'), findsNothing);
    expect(find.byKey(const ValueKey('job-retry')), findsNothing);
  });

  testWidgets('fallido muestra razón humana y reintentar', (tester) async {
    await tester.pumpWidget(designTestApp(
      JobQueueBanner(
        jobs: <JobView>[
          const JobView(
            id: 'j1',
            status: JobStatus.failed,
            completed: 4,
            total: 12,
            reason: 'El archivo no está disponible',
          ),
        ],
      ),
    ));
    expect(find.textContaining('El archivo no está disponible'), findsOneWidget);
    expect(find.byKey(const ValueKey('job-retry')), findsOneWidget);
  });

  testWidgets('conflicto explica que gana lo manual', (tester) async {
    await tester.pumpWidget(designTestApp(
      JobQueueBanner(
        jobs: <JobView>[
          JobView(
            id: 'j1',
            status: JobStatus.done,
            completed: 1,
            total: 1,
            title: 'BPM',
            conflict: true,
          ),
        ],
      ),
    ));
    expect(find.textContaining('se conserva el valor manual de BPM'), findsOneWidget);
  });
}
