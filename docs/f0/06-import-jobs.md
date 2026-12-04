# F0 · 06 — Importación, descargas y jobs (verificado 2026-12-01)

Regla aplicada: **hecho** = leído en código hoy; **inferencia** marcada como tal.
Alcance de búsqueda de negativos: `app/lib/**`, `src/{http,downloader,extractor,output,export}.rs`, historial de `home_screen.dart`.

## 1. Flujo «importar enlace / playlist / archivos» (tap → persistencia → navegación)

- Tap: botón «Importar» `home_screen.dart:404-413` → `_import()` `home_screen.dart:103-167`; las URLs se separan por whitespace `home_screen.dart:89-93`. En Buscar, el botón «+» de un resultado online llama `_importOnline` `search_screen.dart:644-662`; en Biblioteca, el menú elige playlist/enlace/archivos `library_screen.dart:1177-1185`.
- Vista previa: `api.list` `home_screen.dart:123` → `api.dart:39-69` (`POST /list`, timeout 12 s en `api.dart:45`). Servidor: `do_list` `http.rs:652-681`, **persiste la playlist en la BD antes de descargar** `http.rs:678`. Si falla, fallback local `api.dart:50-68` → `LocalLibrary.upsertPlaylist` `local_library.dart:30-45` (SharedPreferences `local_library.dart:7,20-23`). Detalle opcional `home_screen.dart:126-135` → `api.dart:124-132` → `http.rs:1202-1223`.
- Arranque: `startDownload` `home_screen.dart:146-152` → `api.dart:72-82` (`POST /download`, **sin `.timeout`**) → `http.rs:726-805`: crea job `http.rs:119-135`, lanza tarea, vuelve a persistir la playlist `http.rs:833`, descarga `http.rs:770` y escribe sidecars `http.rs:772`. SSE: `home_screen.dart:169-189` → `api.dart:476-503` → `http.rs:917-943`.
- Playlist/enlace desde Biblioteca: `library_screen.dart:1308-1331` y `1396-1413` → `api.importPlaylist` `api.dart:282-310` / `importFoundTrack` `api.dart:422-451`; archivos: `library_screen.dart:1190-1242` → `api.importLocalFile` `api.dart:248-279` → `http.rs:1942-2009` → `import_local_core` `http.rs:1612-1938` (copia con SHA-256 `http.rs:1737-1750`, vínculo persistente `http.rs:1770-1832`, precedencia del DJ `http.rs:1849-1882`). La copia/hash está en `export.rs:102,118,180,282`; **`src/output.rs` sólo imprime listas** (`output.rs:1-16`): NO ENCONTRADO allí.
- Dónde se guarda: BD/estado del motor `http.rs:678,833`; espejo local del dispositivo `local_library.dart:20-23,30-45`; MP3 en `out_dir` `downloader.rs:137-142,263` y caché offline de la app `api.dart:394-410`, `local_audio.dart:255-262`.
- Error y navegación: `_fail()` fija `_error` y aviso inline `home_screen.dart:203-212,250-253`; catch de importación `home_screen.dart:162-166` **no navega**. `library_screen.dart:1326-1331,1408-1412` → `_fail` `library_screen.dart:865-872` (snackbar), sin navegar; `search_screen.dart:656-661` snackbar. Éxito: mensaje `home_screen.dart:200` y apertura de detalle `library_screen.dart:1318-1325`. **NO ENCONTRADO** `Navigator.pop`/`pushReplacement` en ningún catch de importación (búsqueda en `app/lib/**` y en todo el historial de `home_screen.dart`).

## 2. H4 — timeout/parseo/SSE como fallo tras guardar

- **Confirmado (parcialmente)**: catch exacto `home_screen.dart:162-166`: `} catch (_) { // Los errores de red pueden contener direcciones o puertos: jamás se muestran tal cual. _fail(); }`. Como `/list` ya persistió `http.rs:678`, un fallo posterior (p. ej. `startDownload` sin timeout `api.dart:72-82`) muestra error aunque la metadata esté guardada.
- SSE: `onError: (_) => _fail()` `home_screen.dart:185`; timeout de 60 min `home_screen.dart:172`; `jsonDecode` sin protección dentro del stream `api.dart:494` puede lanzar `FormatException` → mismo `_fail()`, con el job vivo en servidor (`http.rs:734-798`).
- **Inverso también confirmado**: eventos `failed` cuentan como terminados `home_screen.dart:179-183` y `onDone` siempre llama `_finish(ok: true)` `home_screen.dart:186` → «Importación completada» `home_screen.dart:200`, aunque `summary.failed` no esté vacío (`downloader.rs:113-119,227-243`).
- **Refutado**: «hay pop/replace en el catch» — ver §1 (ninguno). La «expulsión de pantalla» reportada en `docs/f0/BRIEF.md:47` no se reproduce en el código actual; requiere reproducir en dispositivo (bloqueo humano).

## 3. H3/H6 — descarga antes de reproducir y vías de YouTube

- **Sí, descarga primero**: `playIndex` → `_startAt` `local_audio.dart:133,187-205` hace `await _resolve(id)` **antes** de `setFilePath`/`play` `local_audio.dart:223-235`. Sin archivo, omite la pista y sigue `local_audio.dart:208-220`.
- Vías: (a) API HTTP local/LAN, `baseUrl` `app_state.dart:19,27-28,42` (motor embebido en `127.0.0.1:18080`, `local_engine.dart:11-14,71-99`); `trackInfo` + `downloadAudioFile` `local_audio.dart:264-283`, `api.dart:394-410`. El motor Rust usa yt-dlp/ffmpeg `downloader.rs:342-346,408-431`. (b) `youtube_explode_dart` embebido `local_youtube.dart:4,8,84-128`, usado como respaldo si falla la API `local_audio.dart:285-306`. (c) El «binario embebido» es el propio motor Rust que sirve la API (`local_engine.dart:20-22,49-55`), no un tercer descargador; en Android `yt-dlp`/`ffmpeg` se dejan vacíos `local_engine.dart:86-87`, por lo que la vía (a) no puede producir MP3 y cae a (b).
- **Estado «preparando» visible: NO ENCONTRADO en reproducción**. Durante `_resolve` no hay indicador; `now_playing_screen.dart:114-135` sólo escucha estado/posición/índice, y `hasSource ? ready : idle` `now_playing_screen.dart:221-224`. El único texto «Preparando…» del app es el banner de importación `home_screen.dart:469`.
- Contexto P3: tocar en Buscar sólo selecciona `search_screen.dart:521-525`; la reproducción la dispara `_togglePlay` `now_playing_screen.dart:228-248`.

## 4. Cola de trabajos

- Progreso: **sí**. `ProgressEvent` `downloader.rs:77-86`, eventos `downloading/ok/skipped/failed/retrying` `downloader.rs:166-220`; `JobManager.apply` cuenta `completed/failed` y guarda hasta 200 eventos `http.rs:145-162`; UI `home_screen.dart:176-183,441-489` y `library_screen.dart:1199-1232,2080-2112`.
- Cancelación: **parcial**. Endpoint `POST /jobs/{id}/cancel` `http.rs:264,2527-2540` + bandera `http.rs:179-189`; pero `download_all` no consulta la bandera (`downloader.rs:122-244`): no detiene descargas en curso. El botón de Home sólo cancela la suscripción local `home_screen.dart:215-226` (no llama al endpoint; `api.dart` no expone cancel/retry: NO ENCONTRADO); Biblioteca sólo pospone entre archivos `library_screen.dart:1211-1215,2097-2108`.
- Reanudación: **no**. `POST /jobs/{id}/retry` `http.rs:263,2508-2524` recrea el job desde cero (re-extract + re-download); reanudación por rangos existe sólo en `youtube_explode_dart` `local_youtube.dart:93-122`. `skipped` evita redescargar MP3 existente `downloader.rs:268-272`.
- Fallos parciales: `Summary.failed` `downloader.rs:113-119,227-243`; Home los cuenta como éxito (§2), Biblioteca sí informa «Importados X de Y. Algunos archivos…» `library_screen.dart:1237-1241`.
- Deduplicación: **sí**, por ID en `dedupe`/`merge` `extractor.rs:221-231,240-249`; por ID en el fallback local `api.dart:438-448`; por hash en destino `http.rs:1724-1728`; de `source_refs` por kind/file/url `http.rs:1776-1783`.

## 5. Causa raíz priorizada de P4 y corrección acotada

1. **Contrato de resultado confundido (principal)**: `/list` persiste antes de `/download` (`http.rs:678` vs `http.rs:726-805`) y la UI trata cualquier excepción posterior como fracaso total y genérico (`home_screen.dart:162-166`). Hecho.
2. **SSE frágil y clasificación invertida**: `jsonDecode` sin guard `api.dart:494`, timeout `home_screen.dart:172`, `onError→_fail` `home_screen.dart:185`, pero `onDone→ok` `home_screen.dart:186`. Hecho.
3. **«Expulsa»**: NO ENCONTRADO en el código actual; hipótesis refutada hasta reproducir en dispositivo (bloqueo humano, ver `docs/ESTADO_QA_DISPOSITIVO.md`).

**Propuesta acotada (F0 no implementa)**: en `_fail` consultar `api.job(jobId)` (`api.dart:84`, ya existe) y clasificar con `job.result.ok`/`job.failed` (`http.rs:164-177,145-162`): `failed==0` → completada; `failed>0` → banner «N de M importadas, revisa los que faltaron» sin error genérico; job ausente → error. Envolver `jsonDecode` de `api.dart:494` y no dar `ok` automático en `onDone`. Sin tocar rutas protegidas ni secretos.

**Criterio de prueba**: servidor falso con `/list` 200 (guarda), job con 20 pistas, SSE que emite 2 `failed` y cierra ⇒ la UI debe mostrar «18 de 20… 2 fallaron», permanecer en la pantalla y conservar refs tras reinicio (`docs/REQUISITO_IMPORTACION_2026-11-29.md:17-19`). Con SSE cortado a mitad ⇒ debe consultar `/jobs/{id}` y mostrar el estado real. KPI objetivo: 0 `pop/replace` en catches de importación; 100 % de jobs con `failed>0` clasificados como parcial (test de widget + grep).

**Bloqueos que requieren humano**: reproducir en dispositivo la expulsión reportada (no aparece en código); QA en dispositivo/GitHub Actions sigue bloqueado por facturación (`docs/ESTADO_QA_DISPOSITIVO.md`, `docs/f0/BRIEF.md:92-96`).
