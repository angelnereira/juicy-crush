# 09 — Reproducción y preescucha (F0)

Fecha de lectura: 2026-12-01. Sin cambios de código. Alcance: archivos del encargo más
`main.dart`, `app_state.dart`, `local_library.dart`, `widgets/selected_track.dart`,
`widgets/waveform_strip.dart`, `widgets/cue_pad.dart` (necesarios para completar la traza).
Convención: **H**=hecho leído, **I**=inferencia, **D**=desconocido.

## 1. Traza del tap hasta el audio real

1. **H** Biblioteca: fila de canción, `IconButton(tooltip:'Ahora suena')` con
   `onPressed: () => selectTrack(track)` — `app/lib/screens/library_screen.dart:2038-2042`.
   El cuerpo de la fila no tiene `onTap` (revisado `_trackTile`, 1960-2054).
2. **H** Búsqueda: mismo patrón — `app/lib/screens/search_screen.dart:521-525`.
3. **H** `selectTrack` sólo publica `selectedTrack.value = track` —
   `app/lib/widgets/selected_track.dart:7-10`.
4. **H** `NowPlayingScreen` escucha ese notificador en `initState` —
   `app/lib/screens/now_playing_screen.dart:110`; `_onTrackChanged`
   (375-390) actualiza BPM/posición/seed de cola y sesión, **pero no reproduce**.
5. **H** El sonido requiere un **segundo toque**: overlay global `onTogglePlay` —
   `app/lib/main.dart:202-209` → `miniPlayerToggle.value` registrado en
   `app/lib/screens/now_playing_screen.dart:144` → `_togglePlay` (228-248) →
   `LocalAudio.playIndex` — `app/lib/local_audio.dart:133` → `_startAt` (187-239).
6. **H** Handler de sesión: `JuicyAudioHandler` — `app/lib/audio_handler.dart:95`,
   acoplado por `attach` en `app/lib/screens/now_playing_screen.dart:113`; el puente es
   `_ScreenTransport` — `app/lib/screens/now_playing_screen.dart:22-64`. `play()` del
   handler es no-op si no hay transport — `app/lib/audio_handler.dart:121-125`.
7. **H** Fuente de audio, en orden — `app/lib/local_audio.dart:254-308`:
   (a) caché `…/juicy-crush/offline/<id>.mp3` (255-262);
   (b) `api.trackInfo(id)` (266) → `api.downloadAudioFile(serverPath, safeName)` (277)
   → `GET /file?path=…` — `app/lib/api.dart:394-410`;
   (c) motor embebido `LocalYouTube.downloadAudio` (298) → `youtube_explode_dart`+http —
   `app/lib/local_youtube.dart:84-128`;
   (d) `AudioPlayer.setFilePath(file.path)` (224) y `play()` (235). Sin archivo: salta a
   la siguiente pista (208-221).
8. **H** El handler no posee reproductor ni red — `app/lib/audio_handler.dart:18-19,106`;
   `updateQueue` se llama sin `localFilePaths` — `app/lib/screens/now_playing_screen.dart:200-203`,
   así que la fuente concatenada queda `null` — `app/lib/audio_handler.dart:227-229`.

## 2. H3 — CONFIRMADA

- **H** El MP3 se descarga **antes** de sonar: `await _resolve(id)` en 201 precede a
  `setFilePath` 224 y `play` 235 (`app/lib/local_audio.dart`). El motor puede hacer hasta
  24 reintentos con espera de 1,5–15 s — `app/lib/local_youtube.dart:97-120`.
- **H** No hay estado «preparando» visible: la UI sólo lee `playing` y progreso —
  `app/lib/main.dart:182-188`; `app/lib/widgets/now_playing_overlay.dart:40-44,261-270`.
  `_publishSession` publica sólo `ready`/`idle` — `app/lib/screens/now_playing_screen.dart:221-223`.
  **NO ENCONTRADO** `buffering`, spinner ni texto «Preparando» en los archivos leídos de
  `app/lib/screens/**` y `app/lib/widgets/**`.
- **H/I** Offline: funciona **sólo** si el MP3 ya está en `juicy-crush/offline/<id>.mp3`
  (`app/lib/local_audio.dart:258-262`). Una pista importada desde archivo se copia en el
  servidor (`app/lib/screens/library_screen.dart:1219`); `LocalLibrary` no guarda rutas de
  archivo (`app/lib/local_library.dart:25-89`) y `trackInfo` en fallback devuelve
  `files: []` (`app/lib/api.dart:197-200`) → se exige `track['url']` de YouTube
  (`app/lib/local_audio.dart:289-294`). Sin URL → `null` → se salta la pista (208-220).
  **I**: un archivo local recién importado **no suena sin red**.

## 3. P3 — causas priorizadas

1. **P0, H — el tap no reproduce.** `selectTrack` sólo notifica
   (`app/lib/widgets/selected_track.dart:10`); `_onTrackChanged` no llama a play
   (`app/lib/screens/now_playing_screen.dart:375-390`). Requiere segundo toque
   (`app/lib/main.dart:202-209`). Causa raíz directa de «tocar no reproduce».
2. **P1, H — `await` de descarga sin timeout.** `downloadAudioFile` usa `http.get` sin
   `.timeout` (`app/lib/api.dart:401-404`), a diferencia de `trackInfo` con 12 s
   (`app/lib/api.dart:195-196`); ese await bloquea `_startAt` antes de cualquier sonido
   (`app/lib/local_audio.dart:201`). Servidor colgado = espera indefinida sin feedback.
3. **P1, H — error silenciado/genérico.** `catch (_) {}` en
   `app/lib/local_audio.dart:284-286,306`; mensaje genérico en 203 y 225-238;
   `catch (_)` amplio en `app/lib/api.dart:328,416` y
   `app/lib/screens/now_playing_screen.dart:244-246`. El usuario nunca ve la causa.
4. **P2, H — corrupción por reintento.** `LocalYouTube.downloadAudio` escribe siempre con
   `FileMode.append` (`app/lib/local_youtube.dart:113`) sin truncar ni reanudar desde el
   bytes correcto tras un fallo (117-121) → MP3 inválido →error de apertura en
   `app/lib/local_audio.dart:225-227`.
5. **P2, H/I — sin respaldo local real.** Ver §2: sin `url` y sin caché por id no hay
   fuente; se recorre toda la cola hasta agotarla (`app/lib/local_audio.dart:208-220`).
6. **P2, H/D — servicio de fondo frágil.** `AudioService.init` dentro de `try/catch`
   (`app/lib/main.dart:29-49`), `androidStopForegroundOnPause: true` (40), `play()` del
   handler no-op sin transport (`app/lib/audio_handler.dart:122-125`). **D**: sin prueba en
   dispositivo de que falle la reproducción en background.
7. **D — permisos.** **NO ENCONTRADO** `permission_handler` en
   `app/pubspec.yaml:30-45` ni solicitud en `app/lib/main.dart:18-51`. Las escrituras van
   al directorio de la app (`path_provider`, `app/lib/api.dart:395-398`): no hay evidencia
   de que permisos causen P3.

## 4. P5 — dónde se rompe buscar → ver metadata → reproducir

- **H** Buscar: `api.search` sí tiene fallback local (`app/lib/api.dart:324-348`), pero
  `api.tags()` no tiene fallback (351) y está en el mismo `try`
  (`app/lib/screens/search_screen.dart:143-155`; igual en
  `app/lib/screens/library_screen.dart:593-595`). Sin servidor, la búsqueda local se
  descarta y se muestra «Reintentar» (`app/lib/screens/search_screen.dart:724-731`).
- **H** Ver metadata: las hojas de playlist/etiqueta usan `api.playlist` y
  `api.tracksByTag`, **sin fallback** (`app/lib/screens/search_screen.dart:293,345`;
  `app/lib/api.dart:124,373`) → estado `cloud_off` (298-303, 350-355). Búsqueda no ofrece
  «Ver/Editar metadata» de pista: sólo el botón de play (521-525); el editor sí existe en
  Biblioteca (`app/lib/screens/library_screen.dart:1469-1488`).
- **H** Reproducir: misma causa P3#1; además los resultados online sólo tienen «Añadir a
  mi biblioteca» (`app/lib/screens/search_screen.dart:707-711`), que importa y vuelve a
  buscar (644-662) sin reproducir ni garantizar `url` posterior.
- **I** Puntos de ruptura, en orden: tags sin fallback → metadata read-only y online →
  play en segundo toque con descarga previa.

## 5. Preescucha / cues / onda

**Existe (H):** onda determinista a partir de `seed`, no análisis real
(`app/lib/widgets/waveform_strip.dart:7-11,29-35`; `app/lib/widgets/now_playing_overlay.dart:367-402,451-506`,
etiquetada «ilustrativa» en 382), con seek real (`app/lib/widgets/waveform_strip.dart:86-90`);
cues A-D con forma/color propios (`app/lib/widgets/cue_pad.dart:35-39,123-127`), fijar/
limpiar/guardar vía PATCH (`app/lib/screens/now_playing_screen.dart:488-605`) y fila de cues
en el overlay (`app/lib/widgets/now_playing_overlay.dart:404-448`, que usa `onSeek` porque
`main.dart:188-222` no pasa `onCueTap`); sesión nativa con controles
(`app/lib/audio_handler.dart:257-278`).

**Falta (H/I):** un segundo `AudioPlayer` para preescucha — sólo existe uno
(`app/lib/local_audio.dart:30`); peaks reales decodificados (**NO ENCONTRADO** en
`app/lib/local_audio.dart:1-415`); estado «preparando» (§2); salto a cue exige fuente
cargada (`app/lib/screens/now_playing_screen.dart:498-501`) y `seek` no-op sin archivo
(`app/lib/local_audio.dart:333-340`); persistencia de cues depende del servidor
(`app/lib/screens/now_playing_screen.dart:580-583`), aunque `patchTrack` existe
(`app/lib/local_library.dart:57-77`).

**Propuesta mínima (I, sin ejecutar):**
1. En los dos `onPressed` (`library_screen.dart:2041`, `search_screen.dart:524`), tras
   sembrar la cola, disparar reproducción inmediata reutilizando `miniPlayerToggle`
   (`now_playing_screen.dart:144`) o un notificador `playRequested`: **tap = sonar**.
2. Exponer `loading` desde `LocalAudio` y publicar `AudioProcessingState.buffering`
   (`audio_handler.dart:253`); mostrar «Preparando…» inline en el overlay
   (`now_playing_overlay.dart:153-167`) y limpiarlo al sonar/fallar.
3. Resolución local-first: comprobar caché/ruta local antes de red, poner `.timeout` a
   `downloadAudioFile` (`api.dart:401`) y truncar el destino antes de reintentar
   (`local_youtube.dart:90-113`); propagar la causa del error en vez de `catch (_) {}`.
4. Dar a `api.tags()` y a los endpoints de metadata el mismo fallback que `api.search`
   (`api.dart:324-348`) y añadir «Ver metadata» en Búsqueda.

**KPI (I, medibles):** actual 0/2 listas reproducen al primer toque, 0 estados
«preparando», 1/4 lecturas de metadata con fallback offline. Objetivo: 2/2 listas con
audio <1 s desde archivo cacheado; 100 % de llamadas de red con timeout ≤12 s; 0 fallos
sin mensaje concreto. Medición: test de widget que simule el tap y verifique
`player.playing`, más conteo de `catch (_) {}` y de rutas sin `.timeout` en los archivos
citados.
