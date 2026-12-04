# F0 — Informe del Arquitecto líder (agente 1)

Fecha de lectura: **2026-12-01**. Repo: `/home/angel-nereira/Github-local-angelnereira/juicy-crush`.

Reglas aplicadas: no se modificó ningún archivo de producto (`src/*.rs`, `app/lib/**`,
`pubspec.yaml`, `Cargo.toml`, tests). Única salida escrita: este archivo. Toda cita
es `ruta:línea` leída hoy. **Hecho** = leído en código; **Inferencia** = interpretación;
**Desconocido** = sin alcance de lectura. Los docs de `docs/` se usan sólo como insumo
contrastado con código (`docs/f0/BRIEF.md:88-96`).

Alcance leído: `docs/f0/BRIEF.md`, `src/lib.rs`, `src/main.rs`, `src/http.rs`,
`src/music_source.rs`, `src/config.rs`, `src/downloader.rs`, `src/pacing.rs`,
`src/analysis.rs` (parcial), `app/lib/main.dart`, `app/lib/api.dart`,
`app/lib/local_engine.dart`, `app/lib/local_youtube.dart`, `app/lib/local_library.dart`,
`app/lib/local_audio.dart` (parcial), `app/lib/audio_handler.dart` (parcial),
`app/lib/screens/{library_screen,search_screen}.dart` (parcial),
`app/lib/widgets/{filter_sheet,track_editor_sheet,mini_player,track_details_sheet}.dart`
(parcial), `app/pubspec.yaml`.

---

## 1. Mapa de componentes y rutas HTTP reales

### 1.1 Componentes Rust (hecho)

| Componente | Responsabilidad observada | Evidencia |
|---|---|---|
| Binario CLI | `main` sólo parsea y delega en `cli::run`; **no arranca el servidor** | `src/main.rs:4-6` |
| Biblioteca pública | 12 módulos públicos; **no declara** `analysis`, `recommend` ni `music_source` | `src/lib.rs:4-16` |
| API HTTP | Declaración `#[path]` de `analysis`/`recommend`/`music_source` **dentro de `http`**, con aviso de duplicar tipos si el integrador los declara en `lib.rs` | `src/http.rs:4-12` |
| Estado de app | `yt_dlp`, `ffmpeg`, `out_dir`, `token`, `store`, `jobs`, `charts` | `src/http.rs:55-69` |
| Cola de trabajos | `JobManager`: UUID, eventos broadcast(512), persistencia en `Store`, cancelación por `AtomicBool` | `src/http.rs:107-198`, `src/http.rs:73-85` |
| Caché online | Memoria, TTL 600 s, **nunca se escribe en biblioteca** | `src/http.rs:87-99` |
| Config | `~/.config/juicy-crush/config.toml` o `JUICE_CONFIG`; default `127.0.0.1:8080`, `out_dir=music`, `jobs=4`, `token=None` | `src/config.rs:1-2`, `src/config.rs:8-26`, `src/config.rs:28-45`, `src/config.rs:47-71` |
| Motor de búsqueda | `MusicSource` (puerto) + `YtDlpAdapter` (única implementación); `search` usa `ytsearch12:` y `pacing().wait_sync()` **antes** de lanzar yt-dlp | `src/music_source.rs:55-63`, `src/music_source.rs:65-86`, `src/music_source.rs:87-121`, `src/music_source.rs:99` |
| Ritmo | Pausa 1 500–4 000 ms + jitter 500 ms; UA honesto no navegador | `src/pacing.rs:19-22`, `src/pacing.rs:41-52`, `src/pacing.rs:73-102` |
| Descarga | `Pacing` compartido, `QualityProfile`, `ProgressEvent`, `DownloadOptions` | `src/downloader.rs:16-21`, `src/downloader.rs:23-75`, `src/downloader.rs:77-111` |
| Análisis | BPM/key/energía con `bpm_confidence`, `key_confidence`, `confidence`; sidecars | `src/analysis.rs:45-55`, `src/analysis.rs:123-153` |
| Persistencia (motor) | `Store` con playlists, tracks, tags, jobs, watch; snapshot + save | `src/http.rs:48`, `src/http.rs:457-468`, `src/http.rs:1173`, `src/http.rs:1296-1304` |
| Seguridad HTTP | `Bearer` opcional; CORS **sólo** GET/POST/OPTIONS | `src/http.rs:310-326`, `src/http.rs:251-254` |
| TLS | Feature-gated (`ring`), no incluido por defecto en el arranque mostrado | `src/http.rs:24-25`, `src/http.rs:200-205`, `src/http.rs:220-237` |

### 1.2 Componentes Flutter (hecho)

| Componente | Responsabilidad observada | Evidencia |
|---|---|---|
| Arranque | Tema, arte local, `AudioService.init`, onboarding | `app/lib/main.dart:18-52` |
| Bootstrap local-first | `LocalEngine.start()` si `settings.localFirst`; guarda `base` y token vacío | `app/lib/main.dart:71-83` |
| Navegación | 4 pestañas: **Biblioteca · Buscar · Ahora suena · Ajustes** | `app/lib/main.dart:233-275`, `app/lib/main.dart:250-271` |
| Reproductor global | Overlay sobre la barra; «Ahora suena» es el único dueño del audio | `app/lib/main.dart:146-229`, `app/lib/main.dart:246` |
| Cliente API | Fachada HTTP con *fallback* a `LocalLibrary`/`LocalYouTube` en casi cada método | `app/lib/api.dart:12-18`, `app/lib/api.dart:20-35` |
| Motor embebido | Extrae binario ARM64/desktop, escribe `local-config.toml` en `127.0.0.1:18080`, sondea `/health` 40×250 ms | `app/lib/local_engine.dart:10-22`, `app/lib/local_engine.dart:33-56`, `app/lib/local_engine.dart:71-82`, `app/lib/local_engine.dart:105-116` |
| Adaptador YouTube local | `youtube_explode_dart` + HTTP directo con UA **Mozilla**; descarga por fragmentos con reintento 1,5–15 s | `app/lib/local_youtube.dart:4-8`, `app/lib/local_youtube.dart:31-37`, `app/lib/local_youtube.dart:84-128`, `app/lib/local_youtube.dart:118-121` |
| «BD» local | Un único blob JSON en `SharedPreferences` (`juicy_local_library_v1`) | `app/lib/local_library.dart:3-23` |
| Audio | `just_audio`: resuelve/descarga archivo **antes** de `setFilePath` + `play`; salta pista si falla | `app/lib/local_audio.dart:187-239`, `app/lib/local_audio.dart:241-308`, `app/lib/local_audio.dart:208-220` |
| Editor de pista | Una hoja compartida biblioteca/«Ahora suena»; toda escritura por `PATCH /tracks/{id}` | `app/lib/widgets/track_editor_sheet.dart:9-13`, `app/lib/widgets/track_editor_sheet.dart:186` |
| Filtros | BPM, key (Camelot), energía, "Sin analizar"; presets **sólo en memoria** | `app/lib/widgets/filter_sheet.dart:15-21`, `app/lib/widgets/filter_sheet.dart:64`, `app/lib/widgets/filter_sheet.dart:1018`, `app/lib/widgets/filter_sheet.dart:1058`, `app/lib/widgets/filter_sheet.dart:543` |
| Selector de ámbito | Chip «Mi biblioteca» / «YouTube» | `app/lib/widgets/filter_sheet.dart:705-762`, `app/lib/widgets/filter_sheet.dart:743` |

### 1.3 Frontera app ↔ motor (hecho + inferencia)

- **Hecho:** contrato es HTTP/JSON sobre loopback. El motor por defecto escucha
  `127.0.0.1:8080` (`src/config.rs:31-32`); la app genera su propia config en
  `127.0.0.1:18080` (`app/lib/local_engine.dart:11`, `app/lib/local_engine.dart:14`,
  `app/lib/local_engine.dart:71-82`). No hay FFI ni canal de método: el binario se lanza
  con `Process.start(..., ['serve'],Environment JUICE_CONFIG/YTDLP_BIN/FFMPEG_BIN)`
  (`app/lib/local_engine.dart:89-103`).
- **Hecho:** auth es `Bearer` opcional (`src/http.rs:310-326`, `src/config.rs:65-71`);
  la app envía el header sólo si el token no está vacío (`app/lib/api.dart:24-27`),
  y el bootstrap lo deja vacío (`app/lib/main.dart:77`).
- **Hecho:** el motor es **ayudante** en la práctica: casi cada método de `JuicyApi`
  tiene un `catch` que degrada a datos del dispositivo (`app/lib/api.dart:50-68`,
  `app/lib/api.dart:90-106`, `app/lib/api.dart:113-121`, `app/lib/api.dart:127-131`,
  `app/lib/api.dart:186-189`, `app/lib/api.dart:197-201`, `app/lib/api.dart:297-309`,
  `app/lib/api.dart:328-348`, `app/lib/api.dart:387-390`, `app/lib/api.dart:416-419`,
  `app/lib/api.dart:435-450`).
- **Inferencia:** hay **dos fuentes de verdad concurrentes** (Store Rust + blob
  SharedPreferences) sin reconciliación bidireccional; el fallback sólo escribe en
  el dispositivo y no reinyunta al motor. Contradice `docs/f0/BRIEF.md:34`.
- **Desconocido:** comportamiento real en dispositivo Android/iOS (sin QA en este F0;
  `docs/f0/BRIEF.md:92-94` lo reporta pendiente, dato de doc no verificado en código).

### 1.4 Rutas HTTP reales (método + path + `archivo:línea`)

Fuente: router `src/http.rs:250-304`. Todas pasan por `auth` (`src/http.rs:301`) y CORS (`src/http.rs:302`).

| Método | Path | Registro | Handler |
|---|---|---|---|
| GET | `/health` | `src/http.rs:257` | `src/http.rs:600-616` |
| GET / POST | `/list` | `src/http.rs:258` | `src/http.rs:618-681` |
| POST | `/download` | `src/http.rs:259` | `src/http.rs:683-806` |
| GET | `/jobs` | `src/http.rs:260` | `src/http.rs:902-904` |
| GET | `/jobs/{id}` | `src/http.rs:261` | `src/http.rs:906-915` |
| GET | `/jobs/{id}/events` (SSE) | `src/http.rs:262` | `src/http.rs:917-943` |
| POST | `/jobs/{id}/retry` | `src/http.rs:263` | `src/http.rs:2508-2524` |
| POST | `/jobs/{id}/cancel` | `src/http.rs:264` | `src/http.rs:2527-2540` |
| GET | `/files` | `src/http.rs:265` | `src/http.rs:965-979` |
| GET | `/file` | `src/http.rs:266` | `src/http.rs:981-1019` |
| GET | `/playlists` | `src/http.rs:267` | `src/http.rs:1168-1200` |
| POST | `/playlists/import` | `src/http.rs:268` | `src/http.rs:1316-1344` |
| GET | `/playlists/{id}` | `src/http.rs:269` | `src/http.rs:1202-1223` |
| POST | `/playlists/{id}/refresh` | `src/http.rs:270` | `src/http.rs:1226-1313` |
| POST | `/playlists/{id}/sync` | `src/http.rs:271` | alias de `refresh_playlist` (`src/http.rs:271`) |
| POST | `/playlists/{id}/reorder` | `src/http.rs:272` | `src/http.rs:1347-1363` |
| POST | `/playlists/{id}/restore` | `src/http.rs:273` | `src/http.rs:1366-1378` |
| PATCH | `/tracks/{id}` | `src/http.rs:274` | `src/http.rs:1381-1406` |
| GET | `/tracks/{id}/info` | `src/http.rs:275` | `src/http.rs:1409-1496` |
| GET | `/tracks/{id}/analysis` | `src/http.rs:276` | `src/http.rs:2717-2729` |
| POST | `/tracks/{id}/analyze` | `src/http.rs:277` | `src/http.rs:2609-2715` |
| GET | `/tracks/{id}/recommendations` | `src/http.rs:278` | `src/http.rs:2731-2762` |
| GET | `/tracks/{id}/metadata` | `src/http.rs:279` | `src/http.rs:2764-2777` |
| POST | `/tracks/{id}/metadata/export` (ID3) | `src/http.rs:280` | `src/http.rs:2779-2795+` |
| GET / POST | `/playlists/{id}/export` | `src/http.rs:281-284` | `src/http.rs:1499-1606` |
| POST | `/library/import` | `src/http.rs:285` | `src/http.rs:1942-2009`, núcleo `src/http.rs:1612-1938` |
| POST | `/metrics/refresh` | `src/http.rs:286` | `src/http.rs:2012-2020` |
| GET | `/tracks/{id}/metrics` | `src/http.rs:287` | `src/http.rs:2022-2042` |
| POST | `/tags/auto` | `src/http.rs:288` | `src/http.rs:2044-2052` |
| GET | `/charts` | `src/http.rs:289` | `src/http.rs:2054-2084` |
| GET | `/online/search` | `src/http.rs:290` | `src/http.rs:2089-2169` |
| POST | `/tracks/import-url` | `src/http.rs:291` | `src/http.rs:2172-2206` |
| GET | `/search` | `src/http.rs:292` | `src/http.rs:2238-2354` |
| GET | `/tags` | `src/http.rs:293` | `src/http.rs:2356-2373` |
| GET | `/tags/{tag}` | `src/http.rs:294` | `src/http.rs:2417-2433` |
| GET | `/tags/{tag}/tracks` | `src/http.rs:295` | alias de `tracks_by_tag` (`src/http.rs:295`) |
| PUT | `/tracks/{id}/tags` | `src/http.rs:296` | `src/http.rs:2375-2396` |
| DELETE | `/tracks/{id}/tags/{tag}` | `src/http.rs:297` | `src/http.rs:2398-2415` |
| GET / POST | `/watch` | `src/http.rs:298` | `src/http.rs:2435-2492` |
| POST | `/watch/check` | `src/http.rs:299` | `src/http.rs:2503-2506` |
| DELETE | `/watch/{id}` | `src/http.rs:300` | `src/http.rs:2494-2501` |

**Hecho relevante:** CORS permite sólo `GET, POST, OPTIONS` (`src/http.rs:253`) mientras
el router expone `PATCH`, `PUT` y `DELETE` (`src/http.rs:274`, `src/http.rs:296-297`,
`src/http.rs:300`). En Flutter nativo CORS no aplica; en Flutter Web sí.

---

## 2. Trazas de las 5 intenciones del producto

### 2.1 INGESTAR (enlaces, playlists, archivos)

**Dónde está (hecho):**
- Motor: extracción (`/list`, `src/http.rs:618-681`), descarga asíncrona con job y SSE
  (`/download`, `src/http.rs:726-806`), importación de playlist (`src/http.rs:1316-1344`),
  importación de URL suelta (`src/http.rs:2172-2206`) y de MP3 local con SHA-256 + ID3
  (`src/http.rs:1612-1938`, verificación `src/http.rs:1724-1750`).
- App: `app/lib/api.dart:39-69` (`list`), `72-82` (`startDownload`),
  `247-279` (`importLocalFile`), `281-310` (`importPlaylist`),
  `422-451` (`importFoundTrack`); UI en `app/lib/screens/library_screen.dart:1190-1242`
  (archivos) y `1245-1332` (enlace).
- Progreso cancelable visible en biblioteca: `app/lib/screens/library_screen.dart:1199-1241`.

**Dónde falta (hecho / inferencia):**
- No existe destino «Añadir» (`app/lib/main.dart:250-271`); la importación vive escondida
  en Biblioteca (`app/lib/screens/library_screen.dart:1180-1184`).
- `Añadir` con «un campo + resultados locales primero + online progresivos + cola visible
  + Ver» (`docs/f0/BRIEF.md:82-83`) **NO ENCONTRADO** en `app/lib/main.dart` ni en
  `app/lib/screens/library_screen.dart` (alcance: esos dos archivos).
- Fallback silencioso: si `POST /list` da timeout/parseo, `app/lib/api.dart:50-68` usa
  `LocalYouTube` y **no informa degradación**; mismo patrón en `importPlaylist`
  (`app/lib/api.dart:297-309`).

### 2.2 ENRIQUECER (metadata manual y automática)

**Dónde está (hecho):**
- `PATCH /tracks/{id}` → `Store::update_track_meta` (`src/http.rs:274`, `src/http.rs:1381-1406`).
- `GET /tracks/{id}/info` expone BPM, key, género, notas, tags, cues, letra, análisis,
  `source_refs` y aserciones (`src/http.rs:1409-1496`).
- Escritura en archivo ID3 implementada en el motor (`POST /tracks/{id}/metadata/export`,
  `src/http.rs:280`, `src/http.rs:2779-2795+`).
- Aserciones con procedencia y precedencia «el DJ gana»: `src/http.rs:452-511` y
  `src/http.rs:1849-1882` (sólo rellena campos vacíos, cues nunca sobrescritos).
- App: `app/lib/api.dart:172-190` (`updateTrack`), `193-202` (`trackInfo`),
  `376-391` (`setTags`), hoja única `app/lib/widgets/track_editor_sheet.dart:9-13`.

**Dónde falta (hecho):**
- **El análisis y la escritura automática no están cableados en Flutter:** búsqueda de
  `analyze|analysis|metadata/export|exportTrackMetadata|recommendations` en
  `app/lib/**` sólo devuelve `unanalyzed` en filtros (`app/lib/widgets/filter_sheet.dart:15`,
  `app/lib/screens/library_screen.dart:798`); **NO ENCONTRADO** ninguna llamada a
  `/tracks/{id}/analyze` ni a `/tracks/{id}/metadata/export`. El motor calcula
  `confidence` (`src/analysis.rs:45-55`, `src/analysis.rs:132-153`) pero la UI no la muestra.
- El editor es **por canción** (`app/lib/widgets/track_editor_sheet.dart:9-13`), sin lotes.
- Fallback escribe en `SharedPreferences` (`app/lib/local_library.dart:57-77`) sin
  reinyuntar al motor: divergencia posible entre la BD local y el Store Rust (inferencia).

### 2.3 ORGANIZAR (carpetas, playlists, etiquetas, filtros)

**Dónde está (hecho):**
- Reordenar/restaurar (`src/http.rs:272-273`, `1347-1378`), tags
  (`src/http.rs:293-297`, `2356-2432`), watch (`src/http.rs:298-300`).
- App: `app/lib/api.dart:145-168`, `351-374`, `453-473`; hoja de etiquetas en
  `app/lib/screens/library_screen.dart:1555-1723`; filtros BPM/key/energía/completitud
  en `app/lib/widgets/filter_sheet.dart:15-21`, `64`, `1018`, `1058`.

**Dónde falta (hecho):**
- Árbol de carpetas **NO ENCONTRADO** en `app/lib/screens/library_screen.dart`
  (búsqueda de `Carpeta|carpeta|folder` sin coincidencias; la acción «files» en
  `app/lib/screens/library_screen.dart:1170` es de importación, no de árbol).
- Segmentos Carpetas/Canciones/Etiquetas y barra de lotes **NO ENCONTRADOS** en
  `app/lib/main.dart` ni `app/lib/screens/library_screen.dart`.
- Presets de filtros no persisten (`app/lib/widgets/filter_sheet.dart:543`).
- H9 matizada: **sí hay** filtros BPM/key/energía y «Sin analizar»
  (`app/lib/widgets/filter_sheet.dart:64`, `1018`, `1058`, `155-156`).

### 2.4 PREPARAR (sets/mixes con BPM, tonalidad, energía, marcadores)

**Dónde está (hecho):** sólo en el motor: análisis real con confianza
(`src/http.rs:277`, `2609-2715`; `src/analysis.rs:45-55`), recomendaciones
(`src/http.rs:278`, `2731-2762`), cues en `StoredTrack` (`src/http.rs:1483`),
exportación M3U/JSON (`src/http.rs:281-284`, `1499-1558`).

**Dónde falta (hecho):**
- No hay pantalla «Sets»: imports de `app/lib/main.dart:7-16` y destinos en
  `app/lib/main.dart:250-271` no contienen Sets.
- Línea de tiempo vertical, transiciones, delta BPM, compatibilidad Camelot,
  curva de energía, puntos entrada/salida y sugerencias **NO ENCONTRADOS** en
  `app/lib/**` (alcance: `app/lib/screens`, `app/lib/widgets` leídos parcialmente).
- El único indicador DJ en UI son chips (`app/lib/screens/library_screen.dart:1900-1901`).

### 2.5 ESCUCHAR (reproductor y preescucha)

**Dónde está (hecho):** `app/lib/local_audio.dart:187-239` (`_startAt`), `310-325`
(fin de pista), `342-355` (toggle), `audio_handler.dart:122-124`, servicio nativo
`app/lib/main.dart:27-49`, descarga de archivo `GET /file` (`src/http.rs:266`,
`981-1019`), overlay global (`app/lib/main.dart:153-229`).

**Dónde falta / contradice (hecho):**
- **Tocar no suena de inmediato:** `_startAt` espera `_resolve(id)` antes de
  `setFilePath`/`play` (`app/lib/local_audio.dart:196-205`, `241-308`). Si no hay
  archivo, emite error y salta (`app/lib/local_audio.dart:198`, `203`, `208-220`).
- Durante esa descarga no hay estado visible: el canal es `_errorController`
  (`app/lib/local_audio.dart:198`, `203`), no un indicador de progreso.
- Existe pestaña fija «Ahora suena» (`app/lib/main.dart:261-265`), contrario a
  «sin pestaña Ahora suena» (`docs/f0/BRIEF.md:73`).
- Tamaño ≤72 dp del mini-player: **desconocido** por código; requiere medida en dispositivo.
- Preescucha con onda/cues: **NO ENCONTRADA** como superficie propia; el overlay
  recibe `cues` (`app/lib/main.dart:177-181`, `201`) pero no hay forma de onda.

---

## 3. Contradicciones entre dirección objetivo y código actual

Severidad: **Alta** = bloquea identidad del producto o KPI central; **Media** = degrada
experiencia/arquitectura; **Baja** = deuda técnica localizada.

| ID | Contradicción (hecho) | Evidencia | Objetivo (BRIEF) | Sev. |
|---|---|---|---|---|
| C1 | Búsqueda online padece pausa 1,5–4 s + jitter **antes** de consultar | `src/pacing.rs:44-46`, `src/music_source.rs:99`, `src/http.rs:2119-2120`, `src/http.rs:2298-2299` | Búsqueda inmediata offline | Alta |
| C2 | Play descarga el MP3 antes de sonar; sin estado visible y salta si falla | `app/lib/local_audio.dart:196-205`, `241-308`, `208-220` | «Tocar = sonar», fallo no expulsa (`docs/f0/BRIEF.md:39-40`) | Alta |
| C3 | Búsqueda en app depende del servidor (12 s de timeout) y el fallback es lineal sobre un blob | `app/lib/api.dart:324-349`, `app/lib/local_library.dart:9-23`, `src/http.rs:2238-2289` | Un buscador offline indexado (`docs/f0/BRIEF.md:75`) | Alta |
| C4 | No hay paquete de BD en la app; fuente de verdad partida en dos estructuras | `app/pubspec.yaml:37,44,45`, `app/lib/local_library.dart:3-23`, `src/http.rs:457-468` | BD local como fuente de verdad (`docs/f0/BRIEF.md:34`, H8 `docs/f0/BRIEF.md:65`) | Alta |
| C5 | Análisis con confianza y escritura en archivo existen en el motor pero **no se llaman desde Flutter** | `src/http.rs:277-280`, `src/analysis.rs:45-55`; búsqueda en `app/lib/**` sin llamadas | «Analizar con confianza, guardar también en archivo» (`docs/f0/BRIEF.md:78-79`) | Alta |
| C6 | Tres vías a YouTube sin ruta principal: `youtube_explode_dart`, HTTP directo con UA falso, y `YtDlpAdapter` embebido | `app/lib/local_youtube.dart:4-8`, `31-37`, `app/lib/api.dart:50-68`, `src/music_source.rs:86-121` | Ruta principal + respaldos (H6 `docs/f0/BRIEF.md:61-62`) | Alta |
| C7 | UA honesto en Rust vs UA `Mozilla/5.0 ... Chrome/124` en Dart | `src/pacing.rs:19-22`, `app/lib/local_youtube.dart:34-35` | Coherencia de identidad de cliente (`src/pacing.rs:3-7`) | Media |
| C8 | En Android el motor no recibe binarios `yt-dlp`/`ffmpeg`; en iOS no hay motor | `app/lib/local_engine.dart:84-87`, `app/lib/local_engine.dart:18`, `34` | Motor ayudante opcional y local-first real | Alta |
| C9 | Navegación con pestaña «Ahora suena» en vez de `Biblioteca · Sets · Añadir · Ajustes` | `app/lib/main.dart:250-271` | `docs/f0/BRIEF.md:72-73` | Media |
| C10 | Importar usa snackbar + `_error`, no expulsa de pantalla en el `catch` leído; los timeouts degradan **sin avisar** | `app/lib/screens/library_screen.dart:865-872`, `1326-1330`, `app/lib/api.dart:50-68`, `297-309` | «Éxito nunca muestra error; fallo nunca expulsa» (`docs/f0/BRIEF.md:39-40`, H4 `58-59`) | Media |
| C11 | CORS sólo GET/POST/OPTIONS vs rutas PATCH/PUT/DELETE | `src/http.rs:253` vs `274`, `296-297`, `300` | Contrato HTTP coherente | Media |
| C12 | Módulos API/IA declarados con `#[path]` dentro de `http`, con riesgo de duplicación | `src/http.rs:4-12`, `src/lib.rs:4-16` | Límites y contratos sin deuda (`docs/f0/BRIEF.md` misión del rol) | Baja |
| C13 | Gusto por «reproductor» en lugar de biblioteca DJ: onboarding y título genérico | `app/lib/main.dart:108`, `app/lib/screens/onboarding.dart:226` | P7 (`docs/f0/BRIEF.md:51`) | Media |
| C14 | Filtros útiles pero no persistentes; edición individual sin lotes | `app/lib/widgets/filter_sheet.dart:543`, `app/lib/widgets/track_editor_sheet.dart:9-13` | Barra de lotes y filtros inteligentes (`docs/f0/BRIEF.md:75-77`) | Media |

**Precisión sobre H4:** en el alcance leído **NO ENCONTRÉ** `pop`/`pushReplacement` en el
`catch` de importación (`app/lib/screens/library_screen.dart:1326-1330`); los `pop` en ese
archivo son cierres de diálogo (`1277`, `1281`, `1367`, `1371`). H4 queda **matizada**:
hay degradación silenciosa en timeout/parseo, pero no expulsión por `catch`.

---

## 4. Esqueleto de `DECISIONS.md` (propuesta — NO escrito)

> **No apruebo nada en nombre del humano.** Estado `bloqueada-humano` significa que
> mi rol sólo puede recomendar; el cierre lo firma una persona.

| ID | Decisión | Dueño (agente) | Estado | Criterio de cierre |
|---|---|---|---|---|
| D-01 | ¿SQLite local (drift/sqflite) como única fuente de verdad, con Store Rust como índice derivado? | arquitecto + dev4-data | **bloqueada-humano** (nueva dependencia, privacidad) | ADR con esquema, migración reversible y aprobación humana; `pubspec.yaml` con paquete de BD y test de búsqueda <100 ms |
| D-02 | Separar `wait_sync()` del ritmo de descarga vs búsqueda interactiva (H1) | dev2-api + dev1-core | abierta | `/search` local sin `pacing.wait_sync()`; mediana P95 <100 ms local, sin regresión en backoff de `yt-dlp` |
| D-03 | Contrato de reproducción: ¿streaming local estricto o descarga con estado visible? | dev3-ui + systems | abierta | Tocar → `ProcessingState.ready` con archivo local; sin archivo, inline progress + cancel, sin salto silencioso (`app/lib/local_audio.dart:208-220`) |
| D-04 | Ruta principal a YouTube y eliminación del UA falso | arquitecto + security | abierta (con revisión de seguridad; impacto legal/ToS lo firma humano) | Un `MusicSource` canónico, respaldos documentados; UA idéntico en Dart y Rust |
| D-05 | Empaquetar `yt-dlp`/`ffmpeg` en Android ARM64 | platform-engineer | **bloqueada-humano** (licencias/tamaño) | Binarios presentes en asset o decisión written de limitar Android a fallback; ver `app/lib/local_engine.dart:84-87` |
| D-06 | Alcance iOS | gerente + humano | **bloqueada-humano** | Decisión escrita: soporte o exclusión explícita (`app/lib/local_engine.dart:18`) |
| D-07 | Cablear `/analyze` + `/metadata/export` en la UI con confianza visible | dev3-ui + dev2-api | abierta | Llamadas presentes en `app/lib/api.dart`; sidecar con `confidence` mostrado y editable; test de precedencia manual |
| D-08 | Modelo de reconciliación Store Rust ↔ blob local | dev1-core + dev4-data | abierta (depende de D-01) | Regla «manual nunca se sobrescribe» con test; un solo dueño por campo |
| D-09 | Navegación final (4 destinos, sin «Ahora suena») | product-owner + dev3-ui | abierta (requiere validación de producto) | `main.dart` con `Biblioteca · Sets · Añadir · Ajustes`; overlay ≤72 dp medido |
| D-10 | CORS y superación de `#[path]` en `http.rs` | dev2-api | abierta | CORS incluye PATCH/PUT/DELETE o se documenta que el cliente es nativo; módulos declarados en `lib.rs` sin duplicados |
| D-11 | CI/GitHub Actions desbloqueado por facturación | humano | **bloqueada-humano** | Cuenta con billing activo y pipeline verde (insumo `docs/f0/BRIEF.md:92-94`, no verificado en código) |
| D-12 | Definición de «procedencia» y límites de corrección de lo analizado | analista-negocios + humano | **bloqueada-humano** | Taxonomía manual/archivo/analizado/online firmada; regla de no sobrescritura en tests |

---

## 5. Propuesta de arbitraje (decisiones técnicas que NO requieren humano)

1. **A1 — Límites del puerto `MusicSource` (D-04 parcial).** Mantener el puerto en Rust
   (`src/music_source.rs:58-63`) como contrato único de proveedor; la app no debe crear un
   tercer adaptador: `LocalYouTube` pasa a *fallback* cuando `LocalEngine.start()` devuelve
   `null` (`app/lib/local_engine.dart:33-35`, `100-115`). Justificación: reduce tres vías a
   una principal + un respaldo sin tocar vistas. **No cierro** la parte legal/ToS (D-04).
2. **A2 — Ritmo (D-02).** `pacing.rs` conserva sus valores para descarga/backoff
   (`src/pacing.rs:41-52`, `104-117`), pero `YtDlpAdapter::search` no debe invocar
   `wait_sync()` en búsquedas interactivas (`src/music_source.rs:99`): el ritmo pertenece
   al extractor de descarga, no a la latencia de UI. Esto es decisión técnica dentro de mi
   contrato; el KPI lo mide QA.
3. **A3 — Precedencia de datos (D-08 compatible).** El valor manual gana siempre:
   `rehydrate_local_metadata` ya sólo rellena vacíos (`src/http.rs:452-511`) y la
   importación ID3 respeta cues (`src/http.rs:1849-1882`). Propongo extender la misma regla
   al fallback de Flutter (`app/lib/local_library.dart:57-77`) para que un `patch` local no
   pise un valor manual del Store. Sin cambio de dueño de fuente de verdad hasta D-01.
4. **A4 — Superficie de reproducción (D-03 parcial).** El overlay global ya centraliza el
   audio y evita «reproductor dentro del reproductor» (`app/lib/main.dart:146-152`); por eso
   **veto arquitectónico** reintroducir `MiniPlayer` como dueño. La pestaña «Ahora suena»
   (`app/lib/main.dart:261-265`) debe pasar a ser hoja/overlay, no destino; lo ejecuta D-09
   tras validación de producto.
5. **A5 — Contrato HTTP (D-10).** Alinear CORS con el router (`src/http.rs:253` vs
   `274`, `296-297`, `300`) y mover las declaraciones `#[path]` a `src/lib.rs` eliminando
   el aviso de duplicación (`src/http.rs:4-12`). Cambio acotado, reversible y sin tocar
   pantallas.
6. **A6 — Observabilidad del fallo (C10).** Los `catch` que hoy degradan en silencio
   (`app/lib/api.dart:50-68`, `297-309`, `328-348`) deben devolver una marca
   `degraded: true` equivalente a la que ya produce el motor (`src/http.rs:2157-2166`,
   `2306-2315`). Es el mismo patrón ya implementado en el servidor; no inventa política.

**Veto arquitectónico (evidencia):** se bloquea cualquier diseño que haga del blob en
`SharedPreferences` (`app/lib/local_library.dart:3-23`) la fuente de verdad de la
biblioteca, o que reintroduzca un segundo dueño del audio además de `LocalAudio`
(`app/lib/main.dart:150-152`). Obliga a ajustar o escalar a humano.

---

## 6. KPI verificables (estado actual → objetivo, con medición)

| KPI | Estado actual (evidencia) | Objetivo | Cómo medirlo |
|---|---|---|---|
| Latencia añadida por búsqueda online | 1 500–4 500 ms extra (`src/pacing.rs:44-46`, `src/music_source.rs:99`) | 0 ms en ruta local; <100 ms local | Cronómetro alrededor de `GET /search?q=...` sin `online`, y con `online=1` |
| Paquetes de BD en app | 0 (`app/pubspec.yaml:37,44,45`) | ≥1 con índice | `grep -E 'drift\|sqflite\|sqlite' app/pubspec.yaml` + query EXPLAIN |
| Llamadas desde Flutter a `/analyze` y `/metadata/export` | 0 (búsqueda en `app/lib/**` sin coincidencias) | ≥1 cada una | `grep -R 'analyze\|metadata/export' app/lib` |
| Vías a YouTube | 3 (`app/lib/local_youtube.dart:4-8`, `31-37`; `src/music_source.rs:86-121`) | 1 canónica + 2 respaldos documentados | Conteo de adaptadores + ADR |
| Destinos de nav | 4, uno es «Ahora suena» (`app/lib/main.dart:250-271`) | 4 exactos: Biblioteca/Sets/Añadir/Ajustes | Inspección de `NavigationDestination` |
| Tap → sonido (con archivo local) | Desconocido; hay descarga previa (`app/lib/local_audio.dart:196-205`) | P95 <1,5 s | Instrumentar `_startAt` hasta `PlayerState.playing` en dispositivo |
| Sobrescritura de metadata manual | Protegida en motor (`src/http.rs:452-511`, `1849-1882`); sin garantía en fallback (`app/lib/local_library.dart:57-77`) | 0 incidentes | Test de precedencia en ambos paths |
| Rutas con CORS coherente | GET/POST vs PATCH/PUT/DELETE (`src/http.rs:253`, `274`, `296-297`) | 100 % coherente | Test de preflight OPTIONS |

---

## 7. Resumen ejecutivo (≤25 líneas)

1. H1 **CONFIRMADA**: pausa 1.500–4.000 ms + jitter 500 en `src/pacing.rs:44-46`, aplicada a la búsqueda en `src/music_source.rs:99`.
2. H2 **MATIZADA**: el ámbito online es un chip dentro de Buscar (`app/lib/screens/search_screen.dart:615-621`), pero se llama «YouTube», no «YouTube Music» (`app/lib/widgets/filter_sheet.dart:743`); el usuario sí elige a mano.
3. H3 **CONFIRMADA**: `app/lib/local_audio.dart:196-205` resuelve/descarga antes de `play` (`241-308`); fallo = error + salto (`208-220`), sin estado visible.
4. H4 **NO CONFIRMADA / matizada**: no hay `pop` en el catch de importación (`app/lib/screens/library_screen.dart:1326-1330`); sí hay degradación silenciosa en timeouts (`app/lib/api.dart:50-68`, `297-309`).
5. H5 **CONFIRMADA**: `app/lib/api.dart:324-349` intenta `/search` en servidor con 12 s antes de fallback local; además el server hace escaneo lineal (`src/http.rs:2238-2289`).
6. H6 **CONFIRMADA**: tres vías — `youtube_explode_dart` (`app/lib/local_youtube.dart:4-8`), HTTP directo (`31-37`) y `YtDlpAdapter` (`src/music_source.rs:86-121`).
7. H7 **CONFIRMADA**: edición vía `PATCH /tracks/{id}` (`src/http.rs:274`, `1381-1406`; `app/lib/api.dart:172-190`); la precedencia manual ya se respeta en `src/http.rs:452-511`, `1849-1882`.
8. H8 **CONFIRMADA**: sin paquete de BD (`app/pubspec.yaml:37,44,45`); blob JSON en `SharedPreferences` (`app/lib/local_library.dart:3-23`).
9. H9 **PARCIALMENTE REFUTADA**: sí hay filtros BPM/key/energía/completitud (`app/lib/widgets/filter_sheet.dart:64,1018,1058`), pero edición sólo por canción (`track_editor_sheet.dart:9-13`) y sin lotes ni sets (`main.dart:250-271`).
10. Causa raíz A — latencia: `src/pacing.rs:44-46` + `src/music_source.rs:99`.
11. Causa raíz B — «tocar no suena»: `app/lib/local_audio.dart:196-205`, `241-308`.
12. Causa raíz C — dos fuentes de verdad: `app/lib/local_library.dart:3-23` vs `src/http.rs:457-468`.
13. Causa raíz D — capacidades muertas: motor tiene `/analyze` e ID3 (`src/http.rs:277,280`), app no los invoca.
14. Causa raíz E — fragmentación YouTube: `app/lib/local_youtube.dart:31-37` vs `src/pacing.rs:19-22`.
15. Bloqueo humano 1: empaquetar `yt-dlp`/`ffmpeg` en Android (`app/lib/local_engine.dart:84-87`).
16. Bloqueo humano 2: alcance iOS sin motor (`app/lib/local_engine.dart:18,34`).
17. Bloqueo humano 3: elegir dependencia de BD y aprobar ADR (D-01).
18. Bloqueo humano 4: billing de GitHub Actions (`docs/f0/BRIEF.md:92-94`, insumo no verificado en código).
19. Bloqueo humano 5: firma de taxonomía de procedencia y límites de corrección (D-12).
20. Veto arquitectónico: no convertir el blob en fuente de verdad ni crear un segundo dueño del audio.
21. Arbitraje propuesto: A1–A6 (sección 5); ninguna aprobación humana emitida por este agente.
