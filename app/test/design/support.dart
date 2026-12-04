// Utilidades comunes de los tests de widget del sistema de diseño.
import 'package:flutter/material.dart';
import 'package:juicy_crush_app/design/design.dart';

Widget designTestApp(
  Widget child, {
  bool disableAnimations = false,
  double textScaleFactor = 1,
}) {
  return MaterialApp(
    theme: JuicyTheme.apply(),
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScaleFactor),
      ),
      child: Scaffold(body: child),
    ),
  );
}

TrackView sampleTrack() => const TrackView(
      id: 't1',
      title: 'Pista de prueba',
      artist: 'Artista',
      duration: Duration(minutes: 3, seconds: 20),
      bpm: 124,
      camelotKey: CamelotKey('8A', 'Am'),
      energy0to100: 62,
    );
