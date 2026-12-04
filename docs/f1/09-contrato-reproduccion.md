# F1 — Contrato de reproducción: «tap = sonar»

Estado: **contrato propuesto, NO implementado**. Sin cambios de código.
Evidencia base: `docs/f0/09-reproduccion.md:10-141` y las líneas de `app/lib/**` que se
citan. Todo lo que sigue describe el **destino**; donde se menciona el comportamiento
actual se marca «hoy». Convención: **H**=hecho verificado en F0/código, **C**=cláusula
contractual, **I**=inferencia de diseño.

## 1. Principio rector (C)

Un único toque en una fila de Biblioteca o Búsqueda **selecciona y arranca audio**.
El toque nunca puede quedar sólo en selección (hoy: `selected_track.dart:10` +
`now_playing_screen.dart:375-390`, F0 §3.1). Regla de oro: **si existe archivo local,
el sonido no espera a la red**. Si no existe, la red se resuelve en segundo plano
mientras la interfaz muestra «Preparando…». Ningún fallo expulsa de la pantalla ni
avanza silenciosamente por la cola (hoy: `local_audio.dart:208-220`, F0 §3.3/§3.5).

## 2. Máquina de estados

Estados (el receptor es el transporte único propiedad de «Ahora suena»,
`now_playing_screen.dart:22-64`, acoplado al handler en `audio_handler.dart:113`):

| Estado | Entrada | Salida / observables |
|---|---|---|
| `idle` | arranque, sin selección | overlay oculto (`main.dart:157-160`) |
| `selected` | **tap** en fila: `selectTrack(track)` + intención `playRequested` | `MediaItem` publicado, actualización ≤100 ms; **no espera red** |
| `resolving` | inmediatamente después del tap | búsqueda local (§3.1); sin red = sin «Preparando» |
| `preparing` | sólo si hace falta red | banner inline «Preparando…» + `AudioProcessingState.buffering` (`audio_handler.dart:253`); cancelable |
| `ready` | archivo local validado | `setFilePath` (`local_audio.dart:224`) ok; sin spinner |
| `playing` | `AudioPlayer.play()` (`local_audio.dart:235`) | `playing=true`, posición/duración reales, onda real |
| `paused` | pausa / pérdida de foco | posición persistida; **no detiene el servicio** (§6) |
| `completed` | fin de pista | avanza a siguiente respetando shuffle/repeat (`local_audio.dart:149-185`) con aviso visible |
| `degradedLocal` | fallo remoto + copia local por título | suena copia local; etiqueta de procedencia «Copia local» |
| `error` | timeout / archivo ausente / corrupto / open fallido | código de error + banner con acción; **sin auto-salto** |
| `previewing` | preescucha del empalme (§7) | subestado ortogonal; no cambia pista ni cola |

Transiciones críticas: `resolving → preparing` **sólo** cuando no hay fuente local;
`preparing → ready|error` en ≤60 s (§5); `error → resolving` (Reintentar) o
`error → ready` (Elegir archivo local); `paused → playing` sin re-resolver la fuente
si `_current` sigue válido. Todo cambio de estado emite un evento con `trackId`,
`code` y `source`, y actualiza la sesión nativa (`publishTrack`,
`now_playing_screen.dart:208-225`).

## 3. Resolución de fuente: local primero, sin descarga obligatoria (C)

Orden estricto; el primer match gana y **no se hace red**:

1. `track.localPath` persistido (nuevo campo en `LocalLibrary`, hoy sin rutas:
   `local_library.dart:25-89`) con `existsSync() && lengthSync() > 0`.
2. Caché por id `docs/juicy-crush/offline/<id>.mp3` (ya existe:
   `local_audio.dart:255-262`).
3. Coincidencia por nombre normalizado en el mismo directorio (el listado ya existe en
   `api.files()` fallback, `api.dart:86-106`) → estado `degradedLocal`.
4. Servidor: `api.trackInfo(id).files` → `downloadAudioFile` (`local_audio.dart:266-277`;
   `api.dart:394-410`), **en segundo plano** con timeout (§5).
5. Motor embebido `LocalYouTube.downloadAudio` (`local_audio.dart:296-305`;
   `local_youtube.dart:84-128`), también en segundo plano.
6. Sin fuente → `error.source.localMissing`: conservar selección, ofrecer «Elegir
   archivo local» (`file_picker`, ya en `pubspec.yaml:39`) y «Siguiente».

La descarga es una **opción de enriquecimiento**, nunca prerrequisito para el primer
toque. La ruta 4/5 se ejecuta dentro de `preparing` y no bloquea la UI.

## 4. Escritura atómica: prohibido `FileMode.append` (C)

Hoy `local_youtube.dart:113` usa `writeAsBytes(response.bodyBytes, mode: FileMode.append)`
y, tras un fallo, reintenta desde el mismo `start` (117-121): duplica bytes y corrompe el
MP3 (F0 §3.4). Contrato de sustitución:

- Descargar a `<destino>.part` con `FileMode.write` **una sola vez al iniciar**; nunca
  abrir el destino final en modo append.
- Acumular fragmentos indexados por `start`; aceptar un chunk sólo si
  `start == bytesYaEscritos`; si el servidor responde `200` a una petición `Range`,
  reiniciar el búfer (la respuesta empieza en 0). Descartar el `.part` en cada reintento
  o reanudar **sólo** con verificación de offset.
- Validar `bytesEscritos == sizeEsperado` antes de `rename(.part → destino)`; publicar
  el archivo al reproductor **únicamente** tras el rename.
- `LocalAudio._resolve` reutiliza el archivo publicado; un `.part` nunca es fuente de
  audio. Cualquier fallo de validación → `error.source.corrupt`, no `setFilePath`.
- Regresión obligatoria: test con fallo en el 2.º chunk que compruebe longitud exacta
  y reproducción válida del MP3 resultante.

## 5. Errores, timeouts y mensajes (C)

| Código | Condición | Acción del usuario | Límite |
|---|---|---|---|
| `source.localMissing` | sin archivo local ni red | Elegir archivo local / Siguiente | inmediato |
| `source.timeout` | servidor o YouTube agotan plazo | Reintentar / Cancelar | ver plazos abajo |
| `source.notFound` | 404 en información o archivo | Elegir archivo local | 12 s |
| `source.corrupt` | longitud/offset inválidos | Reintentar descarga | inmediato |
| `audio.openFailed` | `setFilePath`/`play` falla (`local_audio.dart:225-238`) | Reintentar / Siguiente | 5 s |
| `queue.empty` | cola vacía | Ir a Biblioteca | inmediato |
| `metadata.unavailable` | BPM/key/letra no cargan | Analizar / continuar | **no bloquea audio** |
| `notification.denied` | permiso de notificación denegado | Ajustes / continuar | **no bloquea audio** |

Plazos: toque→cambio de estado ≤100 ms; resolución local ≤1 s (objetivo <300 ms);
`trackInfo` 12 s (ya en `api.dart:195-196`); `downloadAudioFile` **10 s por petición y
20 s totales** (hoy sin timeout, `api.dart:401-404`, F0 §3.2); manifiesto de YouTube
8 s y cada chunk 15 s (hoy 40 s, `local_youtube.dart:109`), budget total 60 s y
**≤6 intentos** (hoy 24 con backoff de hasta 15 s, F0 §2); `preparing` → `error` a los
60 s. Todo error lleva mensaje humano (sin IP/token/endpoint, patrón
`library_screen.dart:147-159`) y `source` para la telemetría local; **se prohíben los
`catch (_) {}` mudos** (`local_audio.dart:284-306`, `api.dart:328,416`): o transicionan
a `error` con código o son recuperación documentada y registrada.

## 6. Cola, segundo plano y reanudación (C)

- **Cola:** el tap siembra la cola desde el contexto (lista visible) y reproduce ese
  índice; `setQueue` conserva la pista en curso (`local_audio.dart:115-130`) y el
  evento de índice no debe sobrescribir la selección (`now_playing_screen.dart:292-311`).
  Publicar siempre `updateQueue` en la sesión (`audio_handler.dart:211-232`); pasar
  `localFilePaths` **sólo** cuando todas las rutas están resueltas (hoy no se pasan,
  `now_playing_screen.dart:200-203`, y la fuente concatenada queda `null`,
  `audio_handler.dart:227-229`). Gapless es opcional; la cola en la notificación no.
- **Segundo plano:** `AudioService.init` (`main.dart:29-49`) debe dejar de ser
  best-effort silencioso: si falla, publicar `notification.denied`, pero el audio en
  primer plano continúa. Fijar `androidStopForegroundOnPause: false` (hoy `true`,
  `main.dart:40`). El transporte se acopla en el arranque de la app, no sólo desde la
  pantalla «Ahora suena» (hoy `now_playing_screen.dart:113`; `play()` del handler es
  no-op sin transporte, `audio_handler.dart:122-125`). Controles y `MediaItem` con arte
  local: `audio_handler.dart:44-87,257-278`. Solicitar permiso de notificación en
  Android 13+ (**NO ENCONTRADO** hoy en `pubspec.yaml:30-45`/`main.dart:18-51`).
- **Reanudación:** persistir `trackId`, `positionMs`, `queueIds`, `repeat`, `shuffle`,
  `speed`, `volume` en `LocalLibrary`/`SharedPreferences` en cada cambio discreto
  (no en cada tick, `audio_handler.dart:247-248`). Al reiniciar: restaurar `MediaItem`
  y posición **sin autoplay**; `playFromMediaId` (`audio_handler.dart:162-165`) resuelve
  primero local y hace `seek` a la posición guardada (<500 ms desde caché). Si el
  archivo desapareció → `source.localMissing`, nunca reproducción muda.

## 7. Preescucha del empalme y onda real (C)

- **Preescucha:** segundo `AudioPlayer` independiente del único actual
  (`local_audio.dart:30`). Ventana: desde `outro − 8 s` hasta `intro siguiente + 4 s`,
  en bucle; bajar el principal a 0,3 de volumen y restaurarlo al soltar. No modifica la
  pista seleccionada ni la cola; no aparece en la notificación. Requiere ambos archivos
  locales; si no → `preview.unavailable` no bloqueante.
- **Anclas sobre onda real:** intro (0 o primer cue), outro (último cue o
  `duración − 8 s`), cues A-D (`now_playing_screen.dart:454-467,488-605`) y saltos
  rápidos al **30 %** y **60 %** de la duración **decodificada**, con clamping a
  `[0, duración]`. Hoy la onda es determinista/ilustrativa
  (`waveform_strip.dart:7-35`; `now_playing_overlay.dart:382`, F0 §5): mientras no haya
  picos reales debe seguir etiquetada «Ilustrativa»; nunca presentarse como análisis.
  Los picos se calculan del archivo local y se guardan como sidecar con procedencia
  `analizado`, confianza y versión; la duración mostrada sale del archivo, no del
  metadata estimado.
- **BPM y tonalidad:** visibles siempre en pantalla y overlay, con procedencia
  (manual/archivo/analizado/en línea) y confianza cuando sea analizado. Hoy se inventa
  `120` por defecto (`now_playing_screen.dart:392-395`) y `—` sin key (426-430): en el
  contrato, desconocido se muestra como «BPM — / Key —» con CTA «Analizar», nunca un
  valor falso. Etiqueta Camelot textual además del color; refresco vía `selectTrack`
  tras editar (`now_playing_screen.dart:633-638`).

## 8. Criterios de prueba (C — Given/When/Then)

1. **Offline con caché:** dado un MP3 en `<offline>/<id>.mp3`, cuando se toca una fila
   de Biblioteca, entonces `playing==true` en <1 s y **cero** peticiones HTTP (mock que
   lanza si se llama), sin segundo toque.
2. **Búsqueda:** igual desde `search_screen.dart:524`; ambas listas 2/2.
3. **Con red sin archivo:** al tocar, en <100 ms aparece «Preparando…» y se publica
   `AudioProcessingState.buffering`; el audio suena en ≤20 s y el spinner desaparece.
4. **Servidor caído:** `downloadAudioFile` lanza timeout a los 10 s → `source.timeout`,
   banner con Reintentar/Cancelar, sin auto-salto y sin salir de la pantalla.
5. **Degradación:** sin red pero con archivo por título normalizado → `degradedLocal`,
   se oye y se etiqueta «Copia local».
6. **Regresión append:** fallo en el 2.º chunk → `.part` reiniciado, MP3 final con
   longitud exacta y reproducible; **0 usos de `FileMode.append`** en la ruta de descarga.
7. **Cola:** tocar la pista #3 fija índice 3; siguiente/anterior/shuffle/repeat
   funcionan; la cola de la MediaSession coincide con la interna.
8. **Segundo plano:** con la app en background, play/pausa/siguiente/seek desde la
   notificación cambian el reproductor; sin transporte se publica error, no un no-op.
9. **Reanudación:** tras matar y relanzar, la posición se restaura sin autoplay; al
   pulsar play suena desde ahí en <500 ms; si el archivo se borró → `source.localMissing`.
10. **Preempalme:** outro−8 s → intro+4 s en el segundo reproductor; el principal sigue
    en su pista; sin ambos archivos → `preview.unavailable` sin bloquear.
11. **Onda/anclas:** con sidecar de picos, los saltos a intro/outro/A-D/30 %/60 %
    caen en la posición correcta; sin sidecar la onda dice «Ilustrativa» y las saltos
    tienen etiqueta accesible.
12. **BPM/key:** se muestran con procedencia; valores desconocidos salen como «—», nunca
    `120` inventado.
13. **Errores:** cada código de la tabla produce mensaje humano, `source` y acción;
    revisión estática confirma que no quedan `catch (_) {}` mudos en las rutas citadas.

**KPI objetivo:** 2/2 listas con primer toque→audio; 0 descargas obligatorias antes de
sonar con archivo local; p95 de primer audio local <1 s; 100 % de llamadas de red con
timeout; 0 errores sin código ni mensaje; 0 corrupciones por reintento. Medición: tests
de widget/integración de los 13 escenarios + inspección de las líneas citadas.
