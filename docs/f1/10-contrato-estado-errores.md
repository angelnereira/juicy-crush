# F1 · Contrato 10 — Estado, errores y navegación (Flutter)

Autor: `dev5-glue` · Fecha: 2026-12-01 · Entrada: `docs/f0/10-estado-errores-nav.md` (F0).
Fase F1 = especificación; **sin cambios de código**. Todo lo que se cita `archivo:línea`
fue verificado en F0 contra el código actual (v0.1.1+6, `pubspec.yaml:19`).

**Regla de oro**: el guardado es la verdad; un fallo posterior de red, parseo, SSE o
recarga **nunca** muestra error, nunca cambia de ruta y nunca sustituye el cuerpo por
un estado vacío. `0 mensajes de error y 0 cambios de ruta si el guardado tuvo éxito`
(K3 en `docs/f0/PROYECTO.md:18`).

## 1. Arquitectura de estado — 0 dependencias nuevas

- **Dependencias**: ningún paquete de estado (no Provider/Riverpod/Bloc/get_it). Se usan
  `ChangeNotifier` y `ValueNotifier` de `flutter/foundation.dart` (ya importado en
  `app_state.dart:1`). `drift` se añadirá **sólo como capa de persistencia** con gate del
  revisor/humano; no sustituye al estado efímero. `pubspec.yaml:30-45` se toca únicamente
  en F2, tras aprobación.
- **Capas**:
  1. *Persistencia única*: BD drift (tablas `tracks`, `playlists`, `playlist_tracks`,
     `tags`, `cues`, `sets`, `jobs`, `meta`). Sustituye al blob JSON
     `juicy_local_library_v1` (`local_library.dart:7,9-22`) y a las escrituras sin
     transacción de `patchTrack` (`local_library.dart:57-76`). Las preferencias de
     secure storage (`app_state.dart:34-46,57-62`; `appearance.dart:64-76`) y
     `onboarding_done` (`onboarding.dart:36-43`) permanecen como configuración, no como
     estado de dominio.
  2. *Repositorios*: `TracksRepository`, `PlaylistsRepository`, `SetsRepository`,
     `JobsRepository`; leen/escriben **sólo** drift y exponen `Stream<Query>` (watch).
     Ningún widget llama a `SharedPreferences` ni a `http` directamente.
  3. *Sesión global mínima*: `AppSession extends ChangeNotifier` con
     `navIndex` (0..3), `hiddenTrackId` (`main.dart:136`), parámetros de conexión
     ( hoy `AppSettings`, `app_state.dart:7-30`), tema/idioma/calidad/descarga automática
     (hoy `JuicyAppearance`, `appearance.dart:13-28`) y `JobQueue` (§3). Un solo
     `notifyListeners()` por cambio **entre** pantallas; nada de listas/resultados ahí.
  4. *Notificadores estrechos*: se conservan `selectedTrack`
     (`selected_track.dart:7-8`), `miniPlayerPlaying/Toggle/Next/Progress`
     (`mini_player.dart:7-16`) y `juicyAudioHandler` (`audio_handler.dart:284`), pero
     se entregan por el scope; nunca se escriben desde dos pantallas a la vez.
  5. *Estado efímero por pantalla*: `ValueNotifier`/`setState` locales para texto de
     búsqueda, filtros, pestaña, selección múltiple, borradores de hoja y controllers
     (`library_screen.dart:517-545`, `search_screen.dart:56-76`,
     `track_editor_sheet.dart:65-81`). Al cambiar de destino se conserva porque las
     pantallas siguen montadas (§4).
- **Entrega**: `SessionScope extends InheritedNotifier<AppSession>` en la raíz
  (`main.dart:104-117` sustituye al actual `AnimatedBuilder` de apariencia). Las pantallas
  hacen `SessionScope.of(context)`; se eliminan los `addListener/removeListener`
  manuales de `library_screen.dart:550,556`, `search_screen.dart:81,86` y
  `now_playing_screen.dart:110,154`. `JuicyApi` deja de construirse en cada getter
  (`app_state.dart:30`): un único cliente por sesión, inyectado en repositorios.

## 2. Taxonomía de errores tipada + banners inline

```text
enum FailureKind { offline, timeout, auth, forbidden, missing, server,
                   parse, canceled, conflict, storage }
class AppFailure implements Exception {
  final FailureKind kind;
  final String message;        // lenguaje humano, sin IP/token/endpoint (F0 §2)
  final Object? cause;         // sólo para logs, nunca para UI
  final String? jobId;
  final bool persisted;        // true = la operación ya se guardó en drift
}
typedef Outcome<T> = ({T? value, AppFailure? failure});
```

- **Adapters**: `JuicyApi` traduce `ApiException` (`api.dart:506-522`), timeouts
  (`api.dart:45,181,292...`), `SocketException`, `FormatException` y
  `StateError`/`ArgumentError`/`HttpException` (`local_youtube.dart:27,70,111`) a
  `AppFailure`. Los *fallbacks* que hoy callan (`api.dart:50-68,186-189,297-309,
  435-450`) pasan a devolver `Outcome` con `persisted: true` y procedencia `offline`.
- **Regla de presentación**: si `failure.persisted == true` → **no se muestra error**;
  se muestra el resultado guardado o un no-op silencioso. Si es falso → `InlineBanner`
  junto al control que falló, con reintento local al alcance del mismo control.
- **Un único traductor** `FailureMessages.es(kind)` sustituye los dos `_friendlyError`
  duplicados (`library_screen.dart:147-159`, `search_screen.dart:33-45`). Se elimina el
  `_error` global (`library_screen.dart:523,865-872`): `_fail` deja de existir como
  reemplazo de cuerpo. `SnackBar` queda reservado a confirmaciones/deshacer
  (`library_screen.dart:860-863`, `search_screen.dart:652-660`).
- **Estado vacío honesto**: `_empty(... Icons.cloud_off ...)` (`library_screen.dart:2253-
  2260`, `search_screen.dart:666-667`) se usa **sólo** cuando la BD devuelve 0 filas y
  no hay `AppFailure`, con texto «Sin resultados»; nunca como pantalla de error ni como
  consecuencia de una excepción.
- **Prohibición estática**: ningún `catch` puede contener `Navigator.pop`/`push` ni
  asignar un estado que oculte el cuerpo (gate en CI, ver §6).

## 3. Cola de trabajos con progreso y cancelación

- `JobQueue extends ChangeNotifier` (dentro de `AppSession`):
  `Job { id, kind: import|download|analyze|export, label, status: queued|running|done|
  failed|canceled, done, total, cancelable, persisted, AppFailure? failure,
  CancelToken token }`. API: `enqueue/start/progress/finish/fail/cancel/clear/reconcile`.
- **Sustituye** al único `_ProgressState` (`library_screen.dart:84-91,524`) por una
  lista de trabajos: importación de archivos (1211-1242), playlist (1297-1331),
  enlace (1386-1413), métricas (1033-1046), sincronía (1070-1083) y descarga
  automática (1422-1451) pasan a `queue.enqueue(...)`; el banner muestra **todos** los
  trabajos activos, cada uno con su propia barra y su Cancelar.
- **Cancelación real**: token cooperativo comprobado entre archivos
  (`library_screen.dart:1212`), `StreamSubscription.cancel()` para SSE
  (`home_screen.dart:204`) y `_linkCancelled` (`track_editor_sheet.dart:78,232,424`)
  deja de ser un mero flag visual: pasa a `job.cancel()` y aborta la petición cuando
  exista endpoint. Cancelar marca `canceled`, **nunca** `done`.
- **Progreso honesto**: `jobEvents` (`api.dart:475-503`) alimenta la cola. Los eventos
  `failed` no cuentan como éxito (corrige `home_screen.dart:179-183`) y `onDone`
  (`home_screen.dart:186`) no implica completitud: se reconcilia con `api.job(id)`
  (`api.dart:84`). Cada job se guarda en la tabla drift `jobs`; al reiniciar,
  `reconcile()` recupera los `running` y los marca según su estado real.

## 4. Navegación de 4 destinos + mini-player

- `IndexedStack` actual (`main.dart:234-242`) pasa a
  `[LibraryScreen, SetsScreen, AddScreen, SettingsScreen]` con índices **0..3** y labels
  «Biblioteca · Sets · Añadir · Ajustes» (`main.dart:250-271`). «Buscar» se integra
  como campo offline único dentro de Biblioteca/Añadir; «Ahora suena» deja de ser
  destino (F0 §4, brief F0:72-73). El cambio de índice sigue siendo
  `setState(() => navIndex = i)` (`main.dart:249`) elevado a `AppSession`.
- **Punto crítico**: `NowPlayingScreen` **permanece montada** fuera del `IndexedStack`
  (p. ej. `Offstage(offstage: true, child: NowPlayingScreen(...))` bajo la raíz). Su
  `dispose()` desmonta el transport, detiene audio y limpia notificadores
  (`now_playing_screen.dart:153-167`: `detach`, `stop`, `miniPlayerToggle.value = null`,
  `miniPlayerProgress.value = 0.0`). Desmontarla al cambiar de pestaña **rompería la
  reproducción y el overlay**. El audio sigue siendo propiedad de esa pantalla.
- **Mini-player ≤72 dp**: `JuicyNowPlayingOverlay` (`main.dart:188-222`) se coloca en un
  `SizedBox(height: ≤72)` fijo sobre `NavigationBar` (`main.dart:243-272`), sin la
  condición `_index != 2` (`main.dart:246`). Visible si hay `selectedTrack` y no es
  `_hiddenTrackId` (`main.dart:158-159,221`). Tocar abre la superficie de reproducción
  (hoja/set), no un quinto destino.
- La conmutación onboarding/app (`main.dart:94-100`) y su persistencia
  (`onboarding.dart:36-43`) quedan intactas: ningún fallo de importación cambia esta
  rama. `HomeScreen` (`home_screen.dart:29`) se retira en F2 (huérfano, F0 §4) previo
  gate humano.

## 5. Migración incremental desde el blob (sin pérdida)

1. **Congelar y respaldar**: copia inmutable de `juicy_local_library_v1`
   (`local_library.dart:7`) y de las claves secure storage antes de escribir en drift;
   sha256 del blob en `meta`.
2. **Esquema e importador**: drift crea tablas con `legacy_payload TEXT` por fila y
   `source` (manual/archivo/analizado/online) + `confidence`. Importador idempotente
   por `id`; playlists→tracks→cues (`track_edits.dart:27-61`); nunca sobreescribe
   `source == manual` (K10, `PROYECTO.md:25`).
3. **Dual-read / dual-write**: `LocalLibrary` pasa a delegar en repositorios; lectura
   drift-first con fallback al blob si falta la fila; escritura en drift y, durante la
   fase de verificación, réplica al blob. Marcador `legacy_migrated_v1` evita
   reimportar. Si drift falla, se sigue leyendo el blob: **0 pérdida**.
4. **Verificación antes del cutover**: comparación fila a fila blob↔drift (número de
   playlists, tracks, cues, tags y valores manuales) + tests K10. Sólo entonces se
   deja de escribir el blob, que queda como snapshot de rollback.
5. **Cutover y purga**: con aprobación humana (puerta D5 en `PROYECTO.md:39`) se
   elimina `shared_preferences` de la ruta de biblioteca; el snapshot se conserva
   hasta el cierre de F4. Rollback = bandera `useLegacyLibrary`.

## 6. Criterios de prueba (verificables)

| ID | Prueba | Criterio |
|---|---|---|
| T1 | Blob→drift round-trip (5.000 canciones sintéticas + datos reales) | 100% filas/cues preserved; `legacy_payload` presente; 0 sobreescrituras manuales |
| T2 | Inyección de timeout/parseo/SSE tras persistir (sitios F0 §3: `library_screen.dart:913-917,1308-1325,1397-1407,1444-1448`) | 0 banners de error, 0 cambios de ruta, mensaje de éxito único |
| T3 | Widget test por pantalla con `AppFailure(persisted:false)` | `InlineBanner` junto al control; cuerpo original sigue visible; sin `_empty` cloud_off; sin `Navigator.pop/push` |
| T4 | Gate estático en CI sobre `app/lib/**/*.dart` | `catch … Navigator` = 0; `_fail(` = 0; `_ProgressState` = 0 |
| T5 | 3 trabajos concurrentes + SSE roto + reinicio | progreso monótono; `failed≠done`; Cancelar → `canceled`; `reconcile()` restaura estado desde drift |
| T6 | 20 cambios de destino con audio activo | `NowPlayingScreen` nunca se desmonta; handler sigue adjunto; overlay alto ≤72 dp |
| T7 | `IndexedStack` de 4 destinos | índices 0..3; estado de filtros/borradores intacto al volver; onboarding no se repite |
| T8 | E2E modo avión + p95 búsqueda + `flutter test`/`analyze` | K1 5/5, K4 ≤200 ms, K9 en verde, 0 issues |

## 7. Puertas humanas

Revisor: autorizar el paquete `drift` (F2) y la retirada de `HomeScreen`. Humano: D5
(cutover/retención del blob) y cualquier cambio de `pubspec.yaml`. Ningún agente fusiona
sin gates (ADR-0023).
