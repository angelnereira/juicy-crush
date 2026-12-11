import 'package:flutter/material.dart';


/// Estado del mini-player compartido entre el reproductor global y la pantalla
/// «Ahora suena», que es la única dueña del audio real (`LocalAudio`).
final ValueNotifier<bool> miniPlayerPlaying = ValueNotifier<bool>(false);
final ValueNotifier<VoidCallback?> miniPlayerToggle =
    ValueNotifier<VoidCallback?>(null);

/// Acción «siguiente» del reproductor, compartida con el mini-player global.
final ValueNotifier<VoidCallback?> miniPlayerNext =
    ValueNotifier<VoidCallback?>(null);

/// Acción «anterior» del reproductor, compartida con el mini-player global.
final ValueNotifier<VoidCallback?> miniPlayerPrevious =
    ValueNotifier<VoidCallback?>(null);

/// Abrir «Ahora suena» desde cualquier superficie (incluidas rutas pushed):
/// lo registra `HomePage` y lo consumen los mini-players secundarios, que
/// antes cerraban su pantalla con `maybePop` en vez de abrir el reproductor.
final ValueNotifier<VoidCallback?> openNowPlaying =
    ValueNotifier<VoidCallback?>(null);

/// Ir a un destino del `HomePage` (0 Inicio, 1 Buscar, 2 Biblioteca) desde
/// rutas empujadas (Charts, Novedades, detalle): esas pantallas hacen
/// `popUntil(primera)` y el dueño de la raíz cambia el índice. Antes la nav
/// empujada solo hacía pop y mentía en todos los destinos.
final ValueNotifier<void Function(int)?> homeNavTo =
    ValueNotifier<void Function(int)?>(null);

/// Progreso real (0..1) del reproductor, compartido con el mini-player global.
final ValueNotifier<double> miniPlayerProgress = ValueNotifier<double>(0.0);

