# F0 · Escuadra 7 — Búsqueda y organización

Fecha de lectura: **2026-12-01**. Método: lectura directa de código; `docs/` usado sólo
como insumo contrastado. Alcance de búsquedas "NO ENCONTRADO": todo `app/lib/**/*.dart`
y todo `src/**/*.rs` salvo indicación contraria. Leyenda: **[H]** hecho verificado
`archivo:línea`; **[I]** inferencia; **[?]** desconocido / no medible en F0.

## Resumen de estado (≤25 líneas)

| Ítem | Estado | Base |
|---|---|---|
| **H1** | **Parcialmente confirmada, con matiz crítico** | El pacing **1,5–4 s + jitter** con `wait_sync()` existe, pero **sólo en la búsqueda online** (`src/music_source.rs:99`); la búsqueda "Mi biblioteca" **no llama a pacing** (`app/lib/api.dart:324-349`, `src/http.rs:2238-2240`). El fallback Dart tampoco (`app/lib/local_youtube.dart:12-13`). Es el **mismo** singleton/config que descargas, sin perfil interactivo. |
| **H5** | **Confirmada** | Buscar en "Mi biblioteca" va primero al servidor (`app/lib/screens/search_screen.dart:143`, `app/lib/api.dart:326`) y luego exige `/tags` sin fallback (`search_screen.dart:145`, `api.dart:351`); sin servidor, el fallback local sí calcula resultados (`api.dart:328-348`) pero se pierden al fallar `tags()`. Índice local: **SharedPreferences JSON**, no BD (`app/lib/local_library.dart:5-27`). |
| **P2** | **Confirmada** | La fuente se elige a mano con `SearchScopeRow` (`app/lib/widgets/filter_sheet.dart:705-762`, `search_screen.dart:615-621`); el estado es un bool `_online` (`search_screen.dart:75`). **No** hay "modo YouTube Music" separado: la etiqueta "YouTube Music" aparece sólo en el texto vacío (`search_screen.dart:672`) y el proveedor real es `ytsearch12:` genérico (`src/music_source.rs:95`). |
| P1 | Confirmada (parcial) | Debounce 250 ms + N llamadas HTTP + timeout 12 s; error amable y reintento manual (`search_screen.dart:99-105,161-201,724-730`; `api.dart:326-327,414-415`). El `degraded`/`message` del servidor se descarta en la UI (`http.rs:2157-2166` vs `search_screen.dart:129-132`). |
| H9 | Parcialmente refutada | Sí hay filtros BPM/key/energía/etiquetas (`filter_sheet.dart:983-1109`), pero **no** filtro de género, **no** orden armónico, **no** playlists inteligentes, **no** edición por lotes ni vista "Por completar" (detalle §4). |

Causas raíz: (1) un único `Pacing` global compartido por interactivo y descargas
(`src/pacing.rs:25-52`, `src/downloader.rs:16-20`, `src/music_source.rs:16`); (2) la
búsqueda local depende de dos endpoints remotos, uno sin degradación
(`api.dart:326,351`); (3) la elección de fuente es un interruptor manual y mutuamente
excluyente (`search_screen.dart:125-142`). Bloqueo humano: adoptar BD local/índice y
cambiar el presupuesto de peticiones afecta a datos y a cumplimiento (brief §37-38;
`docs/investigacion_youtube_api.md:196-202`, decisiones D1–D3).

---

## 1. H1 — Traza exacta de la búsqueda interactiva

### 1a. Ámbito "Mi biblioteca" (por defecto, `_online=false` — `search_screen.dart:75`)

1. **[H]** Teclear llama `_onChanged()`: fija `_parsedQuery`, `setState`, cancela el timer
   y programa `_search()` a **250 ms** (`app/lib/screens/search_screen.dart:99-105`).
2. **[H]** `_search()` consulta `widget.settings.api.search(query)` (**L143**) y, a
   continuación, `api.tags()` (**L145**); si hay filtros que lo requieren,
   `_preloadMeta()` pide hasta **60** `trackInfo()` en paralelo
   (`search_screen.dart:161-201`, tope en L170, `Future.wait` en L173, llamada L176).
3. **[H]** `JuicyApi.search()` hace `GET /search?q=…` con **timeout de 12 s**
   (`app/lib/api.dart:324-327`); `trackInfo()` hace `GET /tracks/{id}/info`, también
   12 s (`api.dart:193-196`).
4. **[H]** El handler `search` del servidor lee `st.store.snapshot()` y filtra en
   memoria (`src/http.rs:2238-2240,2247-2288`). El parámetro `online` existe en el DTO
   (`http.rs:1025-1034`) y la ruta federada está implementada
   (`http.rs:2293-2342`), **pero el cliente Dart no lo envía** (`api.dart:326`).
5. **[H]** **NO hay ninguna llamada a `pacing().wait_sync()` ni `wait()`** en esta cadena:
   ni en `search_screen.dart`, ni en `api.dart:324-349`, ni en `http.rs:2238-2354`.
   **[H]** Sin servidor, `api.search()` cae a un escaneo local de títulos sobre
   `LocalLibrary` (`api.dart:328-348`). **Conclusión: H1 es falsa para la búsqueda local.**

### 1b. Ámbito "YouTube" (interruptor en `search_screen.dart:615-621`)

1. **[H]** `_search()` toma la rama `_online` y llama `api.onlineSearch(query)`
   (`search_screen.dart:125-141`, llamada en L127).
2. **[H]** `GET /online/search?q=…` con timeout 12 s (`api.dart:412-415`). En el
   servidor: caché TTL **600 s** (`http.rs:87-99,2102-2117`); si hay *miss*,
   `adapter.search(needle).await` (`http.rs:2119-2120`).
3. **[H]** `YtDlpAdapter::search()` construye `ytsearch12:<q>` (`src/music_source.rs:95`),
   obtiene el UA de `pacing()` (**L96**), entra en `spawn_blocking` (**L98**) y llama
   **`pacing().wait_sync()` en `src/music_source.rs:99`**, inmediatamente antes de
   ejecutar `yt-dlp` (**L100-109**).
4. **[H]** `pacing()` aquí es `crate::downloader::pacing` (`music_source.rs:16`;
   `downloader.rs:16-20`), un `OnceLock<Pacing::from_env>`. `wait_sync()` duerme
   `random_delay_ms()` (`src/pacing.rs:100-102`), calculado como base uniforme
   **1.500–4.000 ms** más jitter **0–<500 ms** (`pacing.rs:44-46,81-97`). Rango real:
   **~1,5–4,5 s**. Es el mismo `Pacing` de las descargas, no uno interactivo.
5. **[H]** No hay reintentos ni backoff en esa rama: un fallo de `yt-dlp` degrada a
   resultados locales (`http.rs:2134-2166`). **[H]** Si falla el propio endpoint,
   el cliente cae a `youtube_explode_dart` (`api.dart:416-419` →
   `app/lib/local_youtube.dart:12-23`), **sin ningún `wait`/pacing**.

### 1c. Comparación con descargas masivas

| Vía | Llamada | Retardo | Reintentos/backoff |
|---|---|---|---|
| Búsqueda local | ninguna | 0 de pacing | timeout 12 s, CTA manual (`search_screen.dart:724-730`) |
| Búsqueda online (servidor) | **`wait_sync()`** `music_source.rs:99` | 1,5–4 s + jitter `pacing.rs:44-46` | degradación local (`http.rs:2134-2166`), sin backoff |
| Búsqueda online (fallback Dart) | ninguna | 0 de pacing | ninguno en `search()` (`local_youtube.dart:12-13`) |
| Extracción de listas `/list`, `/download` | **`wait_sync()`** `src/extractor.rs:58` (UA en L54-55) | misma config | — |
| Descarga de pistas | **`wait().await`** `src/downloader.rs:341` | misma config | `backoff()` en L363/L379, base 2 s, tope 30 s (`pacing.rs:17,104-117`), `max_retries` 2 (`pacing.rs:47`) |
| Métricas | **`wait().await`** `src/metrics.rs:43` (UA en L49) | misma config | — |

**[H]** `wait()` (`pacing.rs:76-78`) y `wait_sync()` (`pacing.rs:100-102`) comparten
`random_delay_ms()`: la diferencia es bloqueante vs asíncrona, **no** de duración.
**[H]** Todo se configura con las mismas variables de entorno (`JUICE_MIN_DELAY_MS`,
`JUICE_MAX_DELAY_MS`, `JUICE_JITTER_MS`, `JUICE_USER_AGENT` — `pacing.rs:128-145`), de
modo que acelerar la búsqueda interactiva también acelera las descargas y viceversa.
**[I]** Ésta es la causa raíz de H1: no existe un perfil interactivo ni un presupuesto
compartido que permita distinguir "una consulta" de "cientos de descargas".

---

## 2. H5 — ¿La búsqueda en "Mi biblioteca" usa red?

**[H] Sí, usa red primero y de forma obligatoria para el resultado visible:**

- `search_screen.dart:143` → `api.dart:326` (`GET /search`, timeout 12 s) y
  `search_screen.dart:145` → `api.dart:351` (`GET /tags`, **sin `try/catch`**).
- **Sin servidor:** `api.search()` captura y escanea `LocalLibrary` por título
  (`api.dart:328-348`), pero `api.tags()` lanza y el `catch` de `_search()` fija
  `_error` (`search_screen.dart:153-155`). La UI entra en estado de error con
  "Reintentar" (`search_screen.dart:724-730`) y **no muestra** los resultados locales
  ya calculados. En la biblioteca ocurre lo mismo: `_load()` encadena `api.search()`
  y `api.tags()` y vuelca todo error a `_error` (`app/lib/screens/library_screen.dart:587-613,644-649`).
- Otros datos de biblioteca tienen degradaciones parciales: `playlists()`
  (`api.dart:109-121`), `playlist()` (`api.dart:124-132`) y `files()`
  (`api.dart:86-107`); `tags()` no (`api.dart:351`).

**[H] Índice local existente:** `LocalLibrary` persiste un único blob JSON en
`SharedPreferences` bajo `juicy_local_library_v1` (`app/lib/local_library.dart:5-27`),
inyectado en `JuicyApi` (`api.dart:8,15`). Lo consultan los `catch` de `api.dart`
(L330, L128, L198, L187, L388, L438). **[H]** No es una BD ni un índice FTS:
`app/pubspec.yaml` declara `http` (L37), `youtube_explode_dart` (L44) y
`shared_preferences` (L45); **NO ENCONTRADO** `sqflite`/`drift`/`sqlite` en
`app/pubspec.yaml`. El escaneo es O(playlists×tracks) en Dart (`api.dart:334-341`).
**[H]** El store del servidor (`src/store.rs`) sí mantiene el estado en memoria
(`http.rs:2240`), pero es inalcanzable offline desde la app. **[I]** La local-first
actual es un *shadow copy* de rescate, no una fuente de verdad indexada.

---

## 3. P2 / H2 — Dónde se elige la fuente

- **[H]** Un único interruptor: `SearchScopeRow` (`filter_sheet.dart:705-762`),
  etiquetas **"Mi biblioteca" / "YouTube"** (`filter_sheet.dart:743`), con icono y
  `selected` (`filter_sheet.dart:738-754`). Se monta en `search_screen.dart:615-621`
  y escribe el bool `_online` (`search_screen.dart:75,618`). Ese bool decide entre
  `onlineSearch` y `search` (`search_screen.dart:125` vs `:142`).

- **[H]** **No** es un modo "YouTube Music" dentro de Buscar: el texto aparece
  sólamente como *empty state* (`search_screen.dart:672`) y en textos de importación
  (`app/lib/screens/home_screen.dart:42,107,331`), mientras el proveedor real es
  `ytsearch12:` de YouTube general (`src/music_source.rs:95`). El repo registra que
  no existe API oficial de YouTube Music
  (`docs/investigacion_youtube_api.md:88-98`). **H2: refutada tal como está planteada.**

- **[H]** Las fuentes **nunca se mezclan** en la UI: ramas exclusivas
  (`search_screen.dart:125-141` vs `:142-158`) y comentario explícito
  (`filter_sheet.dart:703-704`). El backend sí ofrece fusión federada vía `online=1`
  (`http.rs:2293-2342`), pero el cliente no la usa (`api.dart:326`).
- **[H]** `FilterOrigin` (`filter_sheet.dart:9,1111-1135`) filtra por procedencia de
  una pista; **no** selecciona la fuente de búsqueda. No confundir ambos controles.

---

## 4. Organización: qué existe y qué no

| Función | Estado | Evidencia / alcance |
|---|---|---|
| Filtro BPM (rango) | **Sí** | `filter_sheet.dart:993-1009`; aplicación `filter_sheet.dart:373-378`; token `bpm:` `:463-468` |
| Filtro key + rueda Camelot | **Sí** | `keyPitchClass`/`keysCompatible` `filter_sheet.dart:235-291`; opciones `:294-343`; selector `:1018-1037`; aplicación `:379-383` |
| Filtro energía | **Sí** (panel) | `TrackFilters.minEnergy` `filter_sheet.dart:49,65`; slider `:1058-1067`; aplicación `:393-398`. **No** hay token `energy:` en `SearchQuery.parse` (`:455-504`) |
| Filtro etiquetas | **Sí** | `filter_sheet.dart:1070-1109`; aplicación `:399-405`; token `tag:` `:472-476` |
| Filtro género | **NO ENCONTRADO** | 0 coincidencias de `genre|género` en `app/lib/widgets/filter_sheet.dart` ni en `SearchQuery.parse` (`:455-504`). `genre` sí existe como dato (`src/http.rs:1160`, `app/lib/api.dart:253,267`) pero no como criterio |
| Duración, descargada, sin analizar, cues, origen | **Sí** | `filter_sheet.dart:938-982,1039-1056,1111-1135`; `SearchQuery.parse` `:477-483` |
| Presets de filtros | **Sí** (Estadísticos) | `FilterPresetStore` `filter_sheet.dart:507-603`, JSON local sin red; **no** se autoejecutan ni forman playlists |
| Orden armónico | **NO ENCONTRADO** | `keysCompatible` es un predicado booleano usado sólo en `:381`; grep `sort|keysCompatible|camelot|order|orden` sobre `app/lib/**/*.dart` sólo halla orden por slot (`track_edits.dart:59`) y por índice original (`library_screen.dart:1010`) |
| Playlists inteligentes | **NO ENCONTRADO** | grep `inteligente|smart|dynamic playlist|criteria` sobre `app/lib/**/*.dart` y `src/**/*.rs`: sin resultado. Sólo auto-tags (`api.dart:354-368`, `library_screen.dart:1049-1059`) y reordenación (`api.dart:145-168`) |
| Edición por lotes / selección múltiple | **NO ENCONTRADO** | grep `selectedIds|Set<String> _selected|Checkbox|multi-select|selección` sobre `app/lib/**/*.dart`: sin selección múltiple. Operaciones "de playlist" (no de lotes elegidos): reordenar `library_screen.dart:909-964`, restaurar `:981-1022`, refrescar métricas `:1024-1047`, auto-tags `:1049-1059`. La edición es por pista: `api.dart:172-190,376-391`; `library_screen.dart:1547,1719` |
| Vista "Por completar" / completitud | **NO ENCONTRADO** | grep `complet|Por completar` sobre `app/lib/**/*.dart`: sin criterio de completitud. Aproximación más cercana: filtro "Sin analizar" (`filter_sheet.dart:15,955-960`, aplicación `:367-370`) |

**[H]** Los filtros ya están **unificados** entre biblioteca y búsqueda
(`search_screen.dart:69-70`, `library_screen.dart:540-542`, `filter_sheet.dart:34-37`).
**[H]** En modo online los criterios musicales se desactivan con aviso
(`filter_sheet.dart:893-896,928-936,941,986,1073`). **[I]** Esa es una decisiones de UI
razonable, pero contradice el objetivo de "resultados locales primero y online
progresivos": hoy son compartimentos estancos.

---

## 5. Propuesta (diseño; NO implementada en F0)

**A. Dos perfiles de pacing con un presupuesto único (sin evasión).**
Extraer de `Pacing` (`src/pacing.rs:25-52`) dos instancias: `interactive` (p. ej.
200–600 ms + jitter pequeño, una sola petición por tecla tras caché) y `bulk`
(actual 1,5–4 s + jitter, `backoff` 2 s → tope 30 s, `max_retries=2`). Llamar al
perfil interactivo desde `music_source.rs:99` y mantener `bulk` en
`downloader.rs:341`, `extractor.rs:58` y `metrics.rs:43`. Ambas comparten un
último-instanto/token-bucket para que el modo interactivo **no aumente la tasa
agregada**; respetar `429`/`Retry-After` — **NO ENCONTRADO** hoy en `src/**/*.rs`.
Conservar UA honesto y constante (`pacing.rs:19-22,148-157`, test `:178-181`) y
sustituir el UA Chrome embebido en el fallback Dart (`app/lib/local_youtube.dart:34-35`).
Prohibido `--impersonate`/`--xff`/cookies de navegador
(`docs/investigacion_youtube_api.md:140-149`).

**B. Local instantáneo primero, online progresivo después.**
Conectar `GET /search` (rápido, `http.rs:2238`) y después `/online/search`
(`http.rs:2089`) o la ruta federada ya existente `online=1`
(`http.rs:2293-2342`); pintar resultados locales al instante y añadir una sección
separada "Resultados de YouTube" con badge de `source`/`fetched_at`, sin mezclar
procedencia (`docs/investigacion_youtube_api.md:132,148,177`). Quitar la dependencia
dura de `api.tags()` en la búsqueda (`search_screen.dart:145`, `api.dart:351`) para
que el fallback local (`api.dart:328-348`) sea visible sin red. Exponer en la UI
`cache`, `fetched_at` y `degraded` que hoy se descartan
(`http.rs:2108-2116,2157-2166` vs `search_screen.dart:129-132`). Sustituir el blob
`SharedPreferences` (`local_library.dart:5-27`) por un índice derivado reversible
(reconstruible desde el blob; sin *cutover* destructivo) — requiere decisión humana
por tratarse de datos del usuario. Errores: banner inline con reintento, sin
pop/replace (ya existen CTA en `search_screen.dart:667,728-730`).

**C. Filtros y lotes.**
Añadir género a `TrackFilters`/`FilterCriterion` (`filter_sheet.dart:13-67`) y token
`energy:` a `SearchQuery.parse` (`:455-504`); orden armónico explícito reutilizando
`keysCompatible` con etiqueta Camelot textual; convertir presets
(`filter_sheet.dart:507-603`) en playlists inteligentes con pertenencia recalculada;
barra de selección múltiple que aplique `updateTrack`/`setTags`
(`api.dart:172-190,376-391`) encolados, con deshacer; vista "Por completar" desde
"Sin analizar" más campos ausentes. Ninguna de estas tres cosas existe hoy (§4).

**KPI (medir, no asumir):**

| KPI | Estado actual (estimación a verificar) | Objetivo | Cómo medir |
|---|---|---|---|
| Latencia local "tecla → resultados visibles" P50/P95 | 250 ms de debounce + 1–3 RTT HTTP + hasta 60 `trackInfo` (`search_screen.dart:104,143-176`); **[?]** sin medición | P95 ≤ 150 ms sin red | Cronómetro en `_onChanged` → `setState` visible; contar llamadas por tecla |
| Latencia online "tecla → primer resultado" | ~1,5–4,5 s de pacing + proceso `yt-dlp`; caché 600 s lo evita (`pacing.rs:44-46`, `http.rs:2102`) | ≤ 300 ms al primer resultado local + progreso online visible | Marcar `cache hit/miss`, medir hasta primer *setState* y hasta resultado YouTube |
| Tasa de error de búsqueda visible | **[?]**; se contabiliza al entrar `_error` (`search_screen.dart:153-155`) y en respuestas `degraded` (`http.rs:2162`) que la UI ignora | < 1 % local, < 5 % online, 0 respuestas degradadas silenciadas | Contador de `_error` + `degraded:true` + timeouts; etiquetar por ámbito |
| Reintentos manuales por búsqueda | CTA "Reintentar" y pull-to-refresh (`search_screen.dart:631-632,667,728-730`) | ≤ 1 y con causa legible | Contar pulsiones del CTA frente a búsquedas |
| Migraciones reversibles | **NO ENCONTRADO**: no hay BD en `app/pubspec.yaml` | 100 % de migraciones del índice con rollback probado | Script de reconstrucción desde blob + prueba de revert |

---

## 6. Hecho / inferencia / desconocido y bloqueos

- **[H]** Todas las líneas citadas se leyeron hoy; ninguna afirmación de código
  depende del documento de investigación, que es de fecha de corte 2026-11-29
  (`docs/investigacion_youtube_api.md:3`) y describe un estado ya parcialmente
  corregido: la rotación de UA que denuncia en `:136-138` **ya no está** en Rust
  (`pacing.rs:19-22,178-181`), pero **sí persiste** en el fallback Dart
  (`local_youtube.dart:34-35`).
- **[I]** H1 se originó probablemente al observar el retardo de la búsqueda online;
  el retardo es real pero está mal atribuido al ámbito local.
- **[?]** No se ejecutó la app: no hay medidas de latencia reales ni de tasa de
  error; los KPI actuales son estimaciones a instrumentar. Tampoco se verificó el
  comportamiento de `youtube_explode_dart` a nivel de red (su UA por defecto).
- **Bloqueos que requieren humano:** (i) decisión D1/D3 del documento
  (`docs/investigacion_youtube_api.md:196-202`) antes de migrar a Data API o cambiar
  presupuesto; (ii) autorización para introducir BD local con migraciones
  reversibles, por ser dato del usuario (brief §37-38); (iii) QA en dispositivo para
  medir los KPI (el brief reporta GitHub Actions bloqueado por facturación, §92-96).
- **No se modificó código**; única salida este informe, conforme a las reglas F0 §1-2.
