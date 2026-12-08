# F0-v0.1 — escuadra 09 (reproducción / preescucha) — dev3-ui

Fecha de lectura: **2026-12-07**. FR propio: **FR-010**. Invariante contrastado: **NFR-001 / offline-first** (BRIEF §14, líneas 14–38). Docs previos usados **solo como insumo no verdad** (BRIEF líneas 49–51).

## Alcance y método

Archivos leídos íntegramente hoy (ruta:línea de inicio–fin de lo leído):
- `/tmp/juicy_baseline_v0.1.txt:1-689` (FR-010 en `:160-163`; NFR-001 en `:241-243`; invariantes en BRIEF `:14-38`).
- `docs/auditoria-v0.1/BRIEF.md:1-118`.
- `app/lib/local_audio.dart:1-1427` (núcleo del reproductor, resolvedor, preescucha, reanudación).
- `app/lib/audio_handler.dart:1-457` (sesión multimedia nativa).
- `app/lib/local_engine.dart:1-122` (motor local loopback).
- `app/lib/app_state.dart:1-528` (`AppSettings.baseUrl`, `LocalFallbackApi`).
- `app/lib/api.dart:1-120`, `:180-269`, `:400-439` (cliente HTTP, `trackInfo`, `trackMetrics`).
- `app/lib/main.dart:1-287` (`main()`, `AudioService.init`, `HomePage`, mini-player global).
- `app/lib/screens/now_playing_screen.dart:1-1546`, `:1547-1606` (pantalla «Ahora suena»).
- `app/lib/widgets/dj_mini_player.dart:1-185`, `app/lib/widgets/mini_player.dart:1-202`, `app/lib/widgets/juicy_artwork.dart:1-63`.
- `app/lib/local_youtube.dart:476-534` (descarga de audio YouTube).
- `app/test/audio/resume_test.dart:1-66`, `app/test/audio/source_resolution_test.dart:1-183`.
- `app/lib/screens/library_screen.dart:1855-1974` (naturaliza el «Historial» observado).

Comandos ejecutados hoy y salida literal relevante:
- `glob app/lib/**/*.dart` → 60 archivos Dart; `glob .kaizen/RULES.md` → **No files found** (hecho). No se instaló la comunidad: la regla 1 del BRIEF (`:41-42`) prohíbe escribir fuera del informe y ADR-0024 prohíbe escribir `.kaizen/` en el repo destino. Opero bajo el BRIEF como autoridad de la ronda.
- `grep -n "history|historial|played|recent|recently|lastPlayed|playCount" app/lib/**/*.dart` → 45 coincidencias; las únicas con `history` son `api.dart:425`, `app_state.dart:254`, `library_screen.dart:1864,1940,1943,1963`; `search_screen.dart:63` es historial de **búsqueda**, no de reproducción.
- `grep -n "restoreResume|resumeSnapshot|readResume|persistResume|juicyAudioServiceConfig|initJuicyAudioService" **/*.dart` → 19 coincidencias: `restoreResume` **solo** en `local_audio.dart:1203` (definición), sin llamada en `app/lib` ni `app/test`; `juicyAudioServiceConfig` solo en `audio_handler.dart:45,66`; `initJuicyAudioService` solo en `audio_handler.dart:62`.
- `grep -n "preview\.start|restoreResume\(|playHistory|playedAt|play_count|lastPlayed|recentlyPlayed|historial de reproducción" .` → 6 coincidencias, todas en `docs/MODELO_DATOS_PROPUESTO_2026-11-29.md:84`, `docs/f2/wave1-09-repro.md:91,208,276`, `docs/investigacion_youtube_api.md:80` y `app/lib/local_audio.dart:1203`. **NO ENCONTRADO** ninguna llamada a `preview.start` ni `restoreResume(` en código de producto o tests. Alcance: todo el repo, patrón listado arriba.
- `glob app/test/**/*.dart` → 30 archivos; audio: `anchors_test.dart`, `atomic_download_test.dart`, `errors_test.dart`, `source_resolution_test.dart`, `resume_test.dart`, `contract_guard_test.dart`.

Convención: **[H]** hecho leído en código hoy; **[I]** inferencia; **[D]** desconocido.

## Inventario

| Componente | Ruta | Estado | Contrato público | Evidencia |
|---|---|---|---|---|
| `LocalAudio` (reproductor, dueño del `AudioPlayer`) | `app/lib/local_audio.dart:716-1427` | Implementado; no se refactorizó | `setQueue/playIndex/playTrack/next/previous/seek/toggle/setVolume/setSpeed/setRepeat/toggleRepeat/toggleShuffle/resumeSnapshot/restoreResume/dispose` `:863-1360,1411` | [H] `local_audio.dart:744-750,863-1360` |
| `AudioSourceResolver` (local-first con fallback) | `app/lib/local_audio.dart:331-506` | Implementado; 4º y 5º pasos usan red | `resolve`, `resolveLocal`, `AudioSourceResolution` `:318-326,358-451` | [H] `local_audio.dart:328-330,384-451` |
| `AudioPreviewController` (preescucha, 2º player) | `app/lib/local_audio.dart:553-710` | Implementado; **sin consumidor en UI** | `start/stop/dispose`, `state`, `status`, `isPreviewing` `:582-584,592-709` | [H] `local_audio.dart:553-592`; búsqueda `preview.start` → 0 en producto |
| `TransitionAnchors` | `app/lib/local_audio.dart:110-168` | Implementado y testeado | `resolve/clampPosition/fraction/outroStart/introEnd/cueAt` | [H] `local_audio.dart:110-168`; `app/test/audio/anchors_test.dart:9-100` |
| `AudioResumeSnapshot` + persistencia | `app/lib/local_audio.dart:170-231,1172-1263` | Implementado; **nunca invocado desde la app** | `toJson/fromJson`, `AudioPersistence.read/write`, `readResume/restoreResume` | [H] `local_audio.dart:170-231,1185-1254`; grep sin llamadas |
| `JuicyAudioHandler` + `LocalAudioTransport` | `app/lib/audio_handler.dart:77-119,187-457` | Implementado; fábrica canónica no usada en `main()` | `play/pause/stop/skipToNext/seek/updateQueue/publishTrack/attach` | [H] `audio_handler.dart:45-73,187-457`; `main.dart:34-49` |
| `_ScreenTransport` (transporte en pantalla) | `app/lib/screens/now_playing_screen.dart:26-68` | Implementado; duplica `LocalAudioTransport` | Igual contrato `JuicyTransport` | [H] `now_playing_screen.dart:26-68`; `audio_handler.dart:77-119` |
| «Ahora suena» | `app/lib/screens/now_playing_screen.dart:72-1559` | Implementada; carga cola vía API | Estado: `_queue`, `_index`, `_repeat`, `_shuffle`, `_volume`, `_speed`, `_status` `:102-108` | [H] `now_playing_screen.dart:114-165,356-404,1170-1353` |
| Mini-player global | `app/lib/widgets/dj_mini_player.dart:7-185`, `app/lib/main.dart:171-220` | Implementado; play/pausa/siguiente/progreso, sin red | `JuicyMiniPlayer(track,playing,progress,onToggle,onExpand,onNext)` | [H] `dj_mini_player.dart:7-39,60-70,139-173`; `main.dart:192-213` |
| `MiniPlayer` (widget alterno) | `app/lib/widgets/mini_player.dart:20-202` | Implementado; sin uso en producto | `MiniPlayer(...)` | [H] `mini_player.dart:20-31`; grep `MiniPlayer(` → solo `mini_player.dart:21` y `main.dart:171,192,275` (método `_globalMiniPlayer`) |
| `JuicyArtwork` | `app/lib/widgets/juicy_artwork.dart:4-63` | Implementado; **hace `Image.network`** si la URL empieza con `http` | `url,size,borderRadius,fit` | [H] `juicy_artwork.dart:27-31,50` |

## Mapa de estado

| Ítem FR-010 | existente | funciona | incompleto | obsoleto | desconocido | evidencia |
|---|---|---|---|---|---|---|
| Reproducir archivos locales | sí | sí | — | — | — | [H] `local_audio.dart:358-382,972-975,1020-1062` |
| Cola (set/reorden/salto) | sí | sí | — | — | — | [H] `local_audio.dart:750,863-879`; `now_playing_screen.dart:298-329,1408-1415` |
| Anterior / siguiente | sí | sí | — | — | — | [H] `local_audio.dart:902-947`; `now_playing_screen.dart:270-286` |
| Pausa / play | sí | sí | — | — | — | [H] `local_audio.dart:1296-1321`; `now_playing_screen.dart:249-268` |
| Repetición (off/all/one) | sí | sí | — | — | — | [H] `local_audio.dart:31-35,1154-1165,1339-1354` |
| Aleatorio | sí | parcial | **sí**: `math.Random()` por transición, sin barajado ni historial de pistas ya oídas | — | — | [H] `local_audio.dart:939-944`; [I] puede repetir pista antes de agotar la cola |
| Progreso / seek | sí | sí | — | — | — | [H] `local_audio.dart:791-796,1271-1293`; `now_playing_screen.dart:492-506,927-942` |
| Volumen y velocidad | sí | sí | — | — | — | [H] `local_audio.dart:1323-1337`; `now_playing_screen.dart:1281-1353` |
| Historial de reproducción | **NO ENCONTRADO** | — | **sí** | — | — | [H] alcance grep en §Método; `library_screen.dart:1943,1946-1951` es historial de **métricas** (`view_count` por `fetched_at`); `api.dart:425` devuelve `history: []` |
| Restauración estado/cola | sí (snapshot) | parcial | **sí**: `restoreResume()` no se invoca en `app/lib` ni `app/test` | — | — | [H] `local_audio.dart:1172-1263`; `now_playing_screen.dart:114-165`; `main.dart:22-86`; `app/test/audio/resume_test.dart:18-64` prueba solo ida/vuelta JSON |
| Preescucha local | sí | sí (aislada) | **sí**: no hay UI que la active | — | — | [H] `local_audio.dart:553-710`; [H] grep `preview.start` → 0 en producto |
| Sesión nativa / notificación | sí | parcial | **sí**: config duplicada divergente | — | — | [H] `main.dart:34-49` (`androidStopForegroundOnPause: true` en `:43`) vs `audio_handler.dart:45-57` (`false` en `:52`, declarado obligatorio en `:41-44`) |
| Etiqueta de cola «Top2026» | sí | — | **sí**: texto fijo, no derivado del estado | — | — | [H] `now_playing_screen.dart:1372,1391` |

## Componentes sólidos a preservar

- **Núcleo `LocalAudio`** con contrato público estable y máquina de estados (`AudioPlaybackState`, `AudioStateEvent`): `local_audio.dart:30-106,716-855`. Tests: `app/test/audio/errors_test.dart`, `contract_guard_test.dart` (inventario `app/test/**/*.dart`).
- **Resolución local-first de los 3 primeros pasos** (ruta persistida → caché por id → coincidencia por título), sin red y con `onPreparing` solo si hace falta red: `local_audio.dart:358-396`; tests `app/test/audio/source_resolution_test.dart:68-118` (`:25,38-41` hacen fallar la red si se llama). **Preservar tal cual; el problema está en los pasos 4 y 5.**
- **Preescucha aislada**: segundo `AudioPlayer`, verificación `existsSync` + `lengthSync>0` antes de sonar (`local_audio.dart:599-608`), `setFilePath` (`653,662`), bajada/restauración de volumen (`619,682-688`), `_generation` contra carreras (`610,635-636`). Anclas puras y testeadas (`110-168`, `app/test/audio/anchors_test.dart:9-100`).
- **Sesión multimedia sin segundo reproductor**: `JuicyTransport` delega en el único `LocalAudio` (`audio_handler.dart:18-37,200-229`); arte local sin fetch (`audio_handler.dart:128-158`; `main.dart:28-29`).
- **Mini-player accesible**: `Semantics` con etiquetas/valores (`dj_mini_player.dart:48-70,139-173`), `miniPlayerToggle/miniPlayerNext/miniPlayerProgress` (`mini_player.dart:7-16`), callbacks cableados (`main.dart:196-213`).

## Matriz de brechas (solo FR-010 y NFR-001)

| ID | Estado | Evidencia (`ruta:línea`, clase) | Impacto | Propuesta (no ejecutar) |
|---|---|---|---|---|
| FR-010 / historial | NO ENCONTRADO | [H] §Método (grep todo el repo); [H] `library_screen.dart:1943,1946-1951` = métricas; [H] `api.dart:425` = `[]` | El reproductor no registra qué se escuchó; imposible «Escuchado recientemente» con datos reales ni auditar reproducción | Lote 4:añadir `AudioPlaybackState.played` event con `trackId`/`at` ya emitido en `local_audio.dart:1378-1384`; persistir lista acotada con `AudioPersistence` (`218-231`); vista只有这样 tras decidir privacidad |
| FR-010 / restauración | Parcial | [H] `local_audio.dart:1203-1254` existe; [H] `now_playing_screen.dart:114-165` y `main.dart:22-86` no la llaman; [H] `app/test/audio/resume_test.dart:18-64` no cubre `restoreResume()` | La posición/cola/repeat/shuffle/volumen se escriben (`local_audio.dart:1171-1183,1256-1263`) pero nunca se leen al arrancar:「restauración razonable」no efectiva | Lote 1: invocar `unawaited(_audio.restoreResume())` después de `_loadLibraryQueue()` en `now_playing_screen.dart:163`, con `queueIds` del snapshot (`local_audio.dart:184,1204-1215`); test de integración con `AudioPersistence` falsa |
| FR-010 / aleatorio | Parcial | [H] `local_audio.dart:939-944` elige `random.nextInt` en cada avance | Puede repetir pistas antes de cubrir la cola; [I] experiencia peor que un barajado | Lote 3: reemplazar por orden barajado persistente derivado de `queueIds` (`local_audio.dart:184`) respetando `repeat.all` (`:946`); test determinista con semilla |
| FR-010 / sesión nativa | Parcial | [H] `main.dart:43` `true` vs `audio_handler.dart:52` `false`; [H] `audio_handler.dart:62-73` y `:45-57` sin uso | [I] al pausar, el servicio foreground puede caer y los controles de notificación dejar de responder; contradice la decisión documentada en `audio_handler.dart:41-44` | Lote 2: usar `initJuicyAudioService()` en `main.dart:34-49` y eliminar la config inline divergente; prueba en dispositivo Android de pause→reanudar desde notificación |
| FR-010 / preescucha no conectada | Parcial | [H] `local_audio.dart:553-710`; [H] grep `preview.start` → 0 en producto | Capacidad implementada e inaccesible al usuario;el empalme no se puede preescuchar | Lote 3: botón en `_transportControls` (`now_playing_screen.dart:1170-1278`) que llame `preview.start` con la pista actual y la siguiente (`local_audio.dart:592-597`); `stop()` en `dispose` (`now_playing_screen.dart:167-185`) |
| NFR-001 / resolvedor con red | **Violación parcial** | [H] `local_audio.dart:384-451`: sin archivo local → `trackInfo(id)` `:400` → `_downloadFromServer` `:424,453-488` → `downloadYouTube` `:435`; [H] `app_state.dart:303` default loopback, `:317,339` `JUICY_BASE` permite remoto | [I] si no hay archivo local, el tap de reproducir espera red (hasta `preparingTimeout` 60 s, `:738,991`) y falla sin conexión; con archivo local sí es offline (`:358-382,972`) | Lote 5 (decisión humana): separar «reproducir solo local» (fallo `source.localMissing` sin red) de «adquirir» (flujo explícito de importación); nunca descargar dentro de `playIndex` |
| NFR-001 / YouTube offline | **Violación** | [H] `local_audio.dart:1116-1128` inyecta `LocalYouTube().downloadAudio` como último recurso; [H] `local_audio.dart:1109` destino `${docs.path}/juicy-crush/offline`; [H] `local_youtube.dart:476-520` obtiene el stream con `youtube_explode_dart` (`:487-489`), `http.get` (`:492-496`) y convierte a MP3 (`:506-509`); [H] `app/test/audio/source_resolution_test.dart:173-181` **valida** este fallback | Descarga y almacena audio de YouTube para reproducción offline; contradice BRIEF `:23-27` e `FR-002` (`/tmp/juicy_baseline_v0.1.txt:128-131`) | **BLOQUEADO_HUMANO**: retirar el adaptador de la ruta de reproducción o obtener autorización escrita; no lo decido yo |
| NFR-001 / cola inicial remota | Parcial | [H] `now_playing_screen.dart:356-404` carga `api.playlists()` (`:358`), `api.playlist(id)` (`:367`), `api.search('')` (`:377`); [H] `api.dart:193-195` construye la URI desde `baseUrl`; [H] `now_playing_screen.dart:401-403` degrada a cola local si falla | [I] la cola depende del motor loopback (o de un `baseUrl` remoto configurable) al abrir la pantalla; el audio ya cargado sigue sonando | Lote 1: construir la cola desde la biblioteca local inyectada (`AppSettings.data`, `app_state.dart:298`) y tratar la API como opcional; ya existe el patrón de fallback en `LocalFallbackApi` (`app_state.dart:230-257`) |
| NFR-001 / carátulas remotas | Parcial (no bloqueante) | [H] `now_playing_screen.dart:439-444,902-906` pasa `thumbnail/artwork/cover` a `JuicyArtwork`; [H] `juicy_artwork.dart:29-31` usa `Image.network`; [H] `local_youtube.dart:393` genera URLs `https://img.youtube.com/...` | [I] la pantalla y el mini-player hacen peticiones de imagen durante la reproducción; [H] `juicy_artwork.dart:50` cae al logo si falla, luego no detiene el audio | Lote 3: desactivar `Image.network` cuando `settings.localFirst && !conectado` o usar solo carátulas locales cacheadas; decisión de UX con escuadra 03 |
| NFR-001 / análisis en segundo plano | Informativo | [H] `local_audio.dart:1077-1100`, `settings.api.updateTrack` en `:1094`; [H] `app_state.dart:309` `autoAnalyzeOnDownload = true` por defecto; [H] `local_audio.dart:1082` omite tracks con `bpm`/`musical_key` | [I] tras abrir un archivo local se hace una escritura HTTP al motor; no bloquea la reproducción (`unawaited` en `:1049`); protección parcial de metadata manual en `:1082` | Coordinar con escuadra 11/12: confirmar que `updateTrack` nunca sobrescribe campos editados a mano (NFR-005, `/tmp/juicy_baseline_v0.1.txt:254-256`) |

## Riesgos y puertas humanas

- **BLOQUEADO_HUMANO (legal / FR-002 / BRIEF `:23-27`)**: `local_audio.dart:1116-1128` + `local_youtube.dart:476-520` descargan y guardan audio de YouTube en la carpeta offline (`local_audio.dart:1109`). Requiere autorización escrita aplicable o eliminación de esa ruta. Ningún agente aprueba esto (BRIEF `:60-61`).
- **BLOQUEADO_HUMANO (privacidad / NFR-009)**: si se añade el historial de reproducción de FR-010, decidir si se persiste solo en dispositivo y si se excluye de IA/sync; la colección es privada por defecto (`/tmp/juicy_baseline_v0.1.txt:265-267`).
- **BLOQUEADO_HUMANO (alcance / NFR-001)**: decidir si `JUICY_BASE` (`app_state.dart:317,339`) debe quedar restringido a `127.0.0.1` para garantizar offline-first; hoy `baseUrl` es configurable y `hasServer` es cualquier cadena no vacía (`app_state.dart:323`).
- **Riesgo técnico (no humano)**: duplicación de transportes (`audio_handler.dart:77-119` vs `now_playing_screen.dart:26-68`) y de config de sesión (`main.dart:36-48` vs `audio_handler.dart:45-57`) → deriva silenciosa.
- **D**: no se ejecutaron pruebas (`flutter test`) ni se verificó el comportamiento en dispositivo; este informe es de lectura de código, como exige la ronda (BRIEF `:41-42`).

## Propuesta incremental (NO ejecutar)

| Lote | Alcance | Archivos | Riesgo | Prueba | Rollback |
|---|---|---|---|---|---|
| 1 | Restaurar snapshot y cola desde biblioteca local | `now_playing_screen.dart:163-164,356-404`; `app/test/audio/resume_test.dart` | Bajo; ya hay snapshot y fallback | Test con `AudioPersistence` falsa + prueba offline sin motor | Revertir el `restoreResume()` y conservar `_loadLibraryQueue` original |
| 2 | Usar la fábrica canónica de sesión | `main.dart:34-49` | Medio; plataforma nativa | Android: pausar y reanudar desde notificación | Restaurar el bloque `AudioService.init` inline |
| 3 | Conectar preescucha y aleatorio barajado | `now_playing_screen.dart:1170-1278`; `local_audio.dart:936-947` | Medio; segundo player | Test determinista de orden + verificar volumen restaurado | Volver a `math.Random()` y ocultar el botón |
| 4 | Historial local de reproducción (tras decisión de privacidad) | `local_audio.dart:1366-1385`; `AudioPersistence` | Medio; nuevo dato persistido | Test de ida/vuelta y límite de entradas | No publicar el evento; degradar a `[]` |
| 5 | Separar reproducción de adquisición y retirar descarga YouTube de `resolve()` | `local_audio.dart:384-451,1102-1137` | Alto — **requiere gate humano** | Test `source_resolution_test.dart:120-181` reescrito: sin archivo ⇒ `source.localMissing`, sin red | Revertir el resolvedor y restaurar tests; nunca fusionar sin ADR |

## KPI del estado actual y del objetivo

| Métrica | Estado actual (evidencia) | Objetivo |
|---|---|---|
| Subrequisitos FR-010 verificados en código | 8/11 (cola, next/prev, pausa, repeat, seek, volumen, velocidad, archivos locales) — `local_audio.dart:863-1337` | 11/11 |
| Historial de reproducción | 0 entradas; `NO ENCONTRADO` (§Método) | 1 registro por pista iniciada, con `trackId`+`at`, local |
| Restauración efectiva al arrancar | 0 llamadas a `restoreResume()` (`local_audio.dart:1203` sin consumidor) | 1 llamada en `initState` (`now_playing_screen.dart:114-165`) |
| Pasos del resolvedor que tocan red | 2 de 5 (`local_audio.dart:400,424,435`) | 0 en la ruta de reproducción; 2 en un flujo de adquisición explícito |
| Descargas YouTube a caché offline | 1 ruta activa (`local_audio.dart:1116-1128`) + 1 test que la valida (`source_resolution_test.dart:173-181`) | 0 sin autorización escrita |
| Configuración divergente de sesión | 2 (`main.dart:43` vs `audio_handler.dart:52`) | 1 (`main.dart` usa `juicyAudioServiceConfig`) |
| Afirmaciones sin `ruta:línea` en este informe | 0 (convención §Alcance) | 0 |

## Resumen (≤25 líneas)

1. **[H]** FR-010 está **implementado en gran parte** en `local_audio.dart:716-1427`: cola `:750,863-879`, anterior/siguiente `:902-933`, pausa `:1296-1321`, repeat `:1339-1354`, aleatorio `:936-947`, progreso `:791-796,1271-1293`, volumen `:1323-1329`, velocidad `:1331-1337`.
2. **[H]** La reproducción de un archivo local ya existente **no toca red**: `resolveLocal` `:358-382` y la reutilización del archivo válido `:972-975` preceden a cualquier `await` de red.
3. **[H]** «Ahora suena» expone todos los controles y etiquetas semánticas: `now_playing_screen.dart:1170-1353`, y el mini-player global `dj_mini_player.dart:48-173` con callbacks en `main.dart:192-213`.
4. **[H]** Hipótesis CONFIRMADA — el resolvedor **sí lee fuentes remotas durante el tap de reproducir** cuando no hay archivo local: `trackInfo(id)` `local_audio.dart:400` → HTTP `api.dart:400-407`, descarga al servidor `local_audio.dart:424,453-488`, y YouTube `local_audio.dart:435`.
5. **[H]** Hipótesis CONFIRMADA y **más grave**: `local_audio.dart:1116-1128` descarga audio de YouTube a `${docs.path}/juicy-crush/offline` (`:1109`) mediante `local_youtube.dart:476-520`; está cubierto como comportamiento esperado en `source_resolution_test.dart:173-181`.
6. **[H]** Hipótesis CONFIRMADA — NFR-001 no se cumple de forma estricta: la preescucha sí es local (`local_audio.dart:599-608,653,662`), pero la cola inicial consulta la API (`now_playing_screen.dart:356-404`) y las carátulas usan `Image.network` (`juicy_artwork.dart:29-31`).
7. **[H]** Hipótesis REFUTADA — no hay historial de reproducción: `NO ENCONTRADO` (alcance en §Método); el «Historial» de `library_screen.dart:1943` son métricas `view_count` por `fetched_at` (`:1946-1951`) y `api.dart:425` devuelve `[]`.
8. **[H]** Hipótesis REFUTADA — la restauración **está escrita pero nunca se invoca**: `restoreResume` `local_audio.dart:1203` sin llamadas en `app/lib`/`app/test`; `initState` `now_playing_screen.dart:114-165` y `main.dart:22-86` no la usan; `resume_test.dart:18-64` prueba solo JSON.
9. **[H]** Hipótesis CONFIRMADA — la preescucha implementada (`local_audio.dart:553-710`) **no tiene consumidor en la UI**: grep `preview.start` → 0 en producto.
10. **[H]** Hipótesis CONFIRMADA — config duplicada de sesión: `main.dart:43` `androidStopForegroundOnPause: true` contradice `audio_handler.dart:52` `false` (obligatorio según `:41-44`); la fábrica `:45-57` no se usa.
11. **[I]** El aleatorio puede repetir pistas antes de agotar la cola (`local_audio.dart:939-944`).
12. **[H]** Causas raíz: `local_audio.dart:384-451` (fallback remoto en `resolve`), `local_audio.dart:1116-1128` (YouTube offline), `now_playing_screen.dart:114-165` (sin `restoreResume`), `main.dart:36-48` (config inline), `local_audio.dart:939-944` (shuffle sin estado).
13. **BLOQUEADO_HUMANO**: autorización escrita o retirada de la descarga YouTube (`local_audio.dart:1116-1128`); decisión de privacidad del historial; decidir si `JUICY_BASE` (`app_state.dart:317`) puede ser remoto.
14. **[D]** Sin ejecución de tests ni prueba en dispositivo: alcance de lectura estática, según regla de la ronda (`BRIEF.md:41-42`).
