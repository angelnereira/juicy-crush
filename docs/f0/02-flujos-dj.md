# F0 · Agente 2 — Auditoría de flujos del DJ frente a las 5 intenciones y P1–P7

Fecha de lectura: 2026-12-01. Alcance: `app/lib/main.dart`, `app/lib/screens/*.dart`,
`app/lib/widgets/*.dart`, `app/lib/api.dart`, `app/lib/local_*.dart`, `app/lib/track_edits.dart`
y, como contraste puntual, `src/pacing.rs`, `src/music_source.rs`, `src/http.rs`.
Documentos de insumo (no fuente de verdad): `docs/DJ_WORKFLOW.md`,
`docs/REDISENO_UI_PROPUESTO_2026-11-29.md`, `docs/f0/BRIEF.md`.

Convención: **[H]** hecho leído hoy en código · **[I]** inferencia (no medida en dispositivo) ·
**[D]** desconocido / NO ENCONTRADO tras la búsqueda indicada. No se modificó código.

---

## 1. Inventario de pantallas / rutas actuales

No hay rutas `Navigator` nombradas: la navegación es un `IndexedStack` de 4 destinos
**[H]** (`app/lib/main.dart:234-242`, barra en `:243-272`). Las «subpantallas» son
estado interno (`Scaffold` sustituido dentro del mismo widget), sin ruta propia.

| Superficie | Cómo se alcanza | Evidencia | Intención que sirve |
|---|---|---|---|
| Splash / gate de arranque | `done==null` | `main.dart:94-97`; bootstrap local-first `main.dart:71-83` | Ninguna (transición) |
| Onboarding (3 pasos) | primer arranque | `main.dart:99`; `onboarding.dart:218-231`, `:233-299`, `:301-324` | INGESTAR (prepara enlaces/calidad); afirma identidad DJ en `:308-310` |
| Destino 0 · **Biblioteca** | tab `Biblioteca` | `main.dart:251-255`; `library_screen.dart:508-2693` | ORGANIZAR (principal), INGESTAR, ENRIQUECER (parcial) |
| · Buscador dentro de Biblioteca | campo header | `library_screen.dart:2147-2156`; consulta al API `:579-613` | ORGANIZAR / búsqueda (depende de servidor, ver H5) |
| · Segmentos Playlists / Canciones / Etiquetas | `SegmentedButton` | `library_screen.dart:2164-2191` | ORGANIZAR |
| · Detalle de playlist (orden, sync, exportar) | toque en tarjeta | `library_screen.dart:2408-2475`, `:2518-2660` | ORGANIZAR (proxy de PREPARAR) |
| · Lista «Canciones» (archivos del servidor) | segmento Canciones | `library_screen.dart:2330-2360` | Ninguna: `ListTile` sin `onTap` **[H]** |
| · Vista «Etiqueta: …» | toque en chip | `library_screen.dart:2662-2692` | ORGANIZAR |
| Destino 1 · **Buscar** | tab `Buscar` | `main.dart:256-260`; `search_screen.dart:47-811` | INGESTAR (resultado online), búsqueda; ENRIQUECER sólo lectura |
| · Chip «Buscar en: Mi biblioteca / YouTube» | `SearchScopeRow` | `search_screen.dart:615-621`; `filter_sheet.dart:705-761` | Selección manual de fuente (P2) |
| · Hoja playlist / hoja etiqueta | toque en resultado | `search_screen.dart:274-324`, `:326-376` | ORGANIZAR (sólo lectura) |
| · Resultados online + botón «+» | modo YouTube | `search_screen.dart:644-662`, `:664-716` | INGESTAR |
| Destino 2 · **Ahora suena** | tab `Ahora suena` | `main.dart:261-265`; `now_playing_screen.dart:68-1225` | ESCUCHAR **y** ENRIQUECER en la misma pantalla |
| · Onda + transporte + volumen/velocidad/repetición | cuerpo | `now_playing_screen.dart:735-802`, `:923-1114` | ESCUCHAR |
| · Cues A–D | cuerpo | `now_playing_screen.dart:806-869`, lógica `:488-605` | PREPARAR/ENRIQUECER |
| · Cola | tarjeta colapsable | `now_playing_screen.dart:1116-1214` | ESCUCHAR |
| · 4 hojas (detalles, letra, etiquetas, métricas) | botones | `now_playing_screen.dart:607-662`, `:1226-1374` | ENRIQUECER |
| Destino 3 · **Ajustes** | tab `Ajustes` | `main.dart:266-270`; `settings_screen.dart:239-260` | Ninguna de las 5 (soporte); copia de identidad en `:118-124` |
| Capa global de reproducción | sobre la barra, salvo en destino 2 | `main.dart:153-229`, `:246`; `now_playing_overlay.dart:14-17`, `:144-147` | ESCUCHAR (112 dp compacta / 168 dp expandida) |
| Hoja editora compartida de pista | biblioteca y «Ahora suena» | `track_editor_sheet.dart:9-14`, `:149-202`, `:334-492` | ENRIQUECER |
| Panel de filtros compartido | biblioteca y búsqueda | `filter_sheet.dart:764-786`, `:938-1134` | ORGANIZAR |
| `HomeScreen` (flujo «Tu enlace» + calidad) | **inalcanzable** | `home_screen.dart:29-490`; no importado en `main.dart:7-11` | Legado de INGESTAR |
| `MiniPlayer` | **inalcanzable** | `widgets/mini_player.dart:20-202`; sustituido según `main.dart:148-152` | Ninguna |

**[D] NO ENCONTRADO**: pantalla de **Sets** ni destino de preparación de mix. Alcance: búsqueda
`sets?\b` en `app/lib/**/*.dart` y los 4 destinos de `main.dart:250-271`; `src/` no es UI.

**Principio «una pantalla, una intención» — veredicto.** Incumplido en 3 lugares **[H]**:
Biblioteca mezcla ORGANIZAR + INGESTAR + ENRIQUECER (`library_screen.dart:2241-2245`, `:2043-2059`);
Buscar mezcla INGESTAR + ORGANIZAR + búsqueda (`search_screen.dart:644-662`, `:718-810`);
«Ahora suena» mezcla ESCUCHAR + ENRIQUECER (`now_playing_screen.dart:806-912`).
La capa global es un parche de ESCUCHAR sobre las demás, no una pantalla de intención.

---

## 2. Las cinco intenciones: flujo real, ruptura y objetivo verificable

### 2.1 INGESTAR (enlaces, playlists, archivos)

**Flujo actual (hecho).** Biblioteca → botón `Importar` (`library_screen.dart:2241-2245`) →
hoja con 3 fuentes: enlace de YouTube, canción suelta, archivo local (`:1137-1186`;
el usuario elige a mano = P2). Playlist → diálogo con URL y nombre opcional
(`:1245-1286`) → `importPlaylist` con barra determinada (`:1297-1331`) → recarga y
apertura del detalle → `_startAutoDownload` si la preferencia está activa (`:1331`, `:1418-1452`).
Canción suelta: ruta equivalente por `/tracks/import-url` (`:1335-1414`).
Archivos: `FilePicker` + bucle secuencial con `/library/import` (`:1190-1242`).
Vía alternativa: Buscar → modo YouTube → «+» → `importFoundTrack` (`search_screen.dart:644-662`).

**Ruptura.**
- **[I]** 4–5 toques y dos diálogos antes de ver el contenido; no hay vista previa
  «local primero, online después» en la ruta principal (sí existe `api.list` en el
  `HomeScreen` inalcanzable, `home_screen.dart:120-144`).
- **[H]** Éxito seguido de error: si falla la descarga automática se muestra
  «La descarga automática no se pudo iniciar…» aunque la playlist ya fue importada
  (`library_screen.dart:1325` y `:1443-1448`). Es el reverso de P4.
- **[H]** P4 está *parcialmente mitigado*: el `catch` de importación ya no hace
  `pop`/`replace`; pone `_error` y un SnackBar (`:865-872`, `:1326-1330`).
- **[H]** Caída del servidor ⇒ espera de 12 s (`api.dart:287-292`) y luego
  `LocalYouTube.playlist` (`:297-309`), que lee la página y resuelve cada vídeo
  uno por uno (`local_youtube.dart:25-65`) con título «Playlist importada» (`:65`).
- **[H]** `importLocalFile` no tiene respaldo local (`api.dart:248-279`), a pesar de
  existir `LocalLibrary` (`local_library.dart:5-89`).

**Objetivo verificable (una pantalla, una intención).** Un destino «Añadir» con **un**
campo; al pegar, resultados locales en caché primero y online de forma progresiva;
una cola visible con estados `preparando | descargando | listo | fallido | reintentar`;
«Ver» abre la pista/playlist importada sin salir de la pantalla. Criterio: pegar enlace
→ ver primera pista en ≤2 toques y ≤2 s con caché; 0 mensajes de error en importaciones
que terminaron guardadas; ningún fallback cambia el título que el DJ escribió.

### 2.2 ENRIQUECER (metadata manual y automática)

**Flujo actual (hecho).** Fila → menú «Acciones de la pista» con 4 entradas
(`library_screen.dart:20-35`, `:2043-2059`) → «Editar detalles» fusiona `trackInfo`
y abre `TrackEditorSheet` (`:1469-1488`) → dial BPM, key, género, notas y 4 cues
con posición en texto (`track_editor_sheet.dart:362-402`) → `Guardar` envía un PATCH
(`:149-202`; payload en `track_edits.dart:15-24`). Other metadata viven en hojas
separadas: letra (`:1491-1553`), etiquetas manuales/automáticas (`:1555-1725`),
métricas (`:1727-1852`). En «Ahora suena» hay un editor **distinto** (sólo BPM/key,
`now_playing_screen.dart:607-642`, `:1226-1374`) y cues se fijan sobre la posición
real (`:488-518`).

**Ruptura.**
- **[H]** Dos editores de BPM/key con widgets y hojas diferentes (`track_editor_sheet.dart`
  vs `now_playing_screen.dart:615-624`); incumple el criterio del rediseño de widget compartido
  (`docs/REDISENO_UI_PROPUESTO_2026-11-29.md:23`).
- **[H] [D]** Sin botón «Analizar» y sin confianza/procedencia por campo: búsqueda
  `confian|confidence|procedencia|source_type` en `app/lib/**/*.dart` → sólo comentarios
  en `filter_sheet.dart:8,416`. Lo manual se distingue de lo automático **sólo en etiquetas**
  (`library_screen.dart:1555-1621`).
- **[H]** `energy` se lee en el filtro (`filter_sheet.dart:393-396`) pero nunca se
  escribe ni se muestra en una fila o editor (búsqueda `'energy'` en `app/lib`: sólo esa línea).
- **[H]** Edición individual: NO ENCONTRADO selección múltiple ni barra de lotes en
  `app/lib/screens/*.dart`.
- **[H]** `updateTrack` convierte **cualquier** error (incluido 401/403) en guardado local
  silencioso (`api.dart:176-189`) y la hoja informa «guardado» (`track_editor_sheet.dart:186-194`):
  procedencia y sincronía quedan indiscernibles.

**Objetivo verificable.** Un editor de pista propio, colapsable por secciones
(Identidad, DJ, Marcadores sobre onda, Etiquetas, Notas, Archivo), reutilizado por
Biblioteca y Reproductor; «Analizar» propone valores con confianza y procedencia
(`manual | archivo | analizado | online`); lo manual nunca se sobrescribe; guardar
también en archivo/sidecar; deshacer; anterior/siguiente. Criterio: 100 % de los campos
BPM/key/energía/cues del fixture muestran origen y confianza; cambiar BPM y fijar 4 cues
en ≤2 toques desde la fila; 0 cambios de un valor manual tras analizar.

### 2.3 ORGANIZAR (carpetas, playlists, etiquetas, filtros)

**Flujo actual (hecho).** Biblioteca con tres segmentos (`library_screen.dart:2164-2191`);
tarjetas de playlist con estado de descarga y rango BPM derivado (`:2408-2475`,
`:652-726`); detalle con arrastre y flechas y autoguardado (`:2518-2660`, `:2632-2654`,
`:909-931`); filtros compartidos (`:826-858`; panel `filter_sheet.dart:938-1134`);
presets guardados en el dispositivo (`filter_sheet.dart:507-605`).

**Ruptura.**
- **[H]** No hay árbol de carpetas: los archivos se listan por ruta plana del
  servidor (`library_screen.dart:2340-2360`) o de la carpeta offline (`api.dart:86-106`).
- **[D] NO ENCONTRADO** vista «Por completar»: búsqueda `complet` en `app/lib/**/*.dart`
  → sólo palabras como «completa(s)» en textos (`bpm_dial.dart:29`, `now_playing_overlay.dart:207`).
- **[H]** El filtro «Origen» se ofrece en el panel (`filter_sheet.dart:1111-1134`) pero
  `trackMatchesFilters` sólo lo aplica si se pasa `originOf` (`filter_sheet.dart:406-407`);
  ni Biblioteca (`library_screen.dart:774-785`) ni Buscar (`search_screen.dart:206-217`)
  lo pasan ⇒ **filtro inerte**.
- **[H]** La pestaña «Canciones» no permite tocar una canción (`library_screen.dart:2350-2357`):
  ORGANIZAR y ESCUCHAR no se conectan ahí.
- **[I]** Búsqueda duplicada: dos campos con dos flujos (`library_screen.dart:2147`,
  `search_screen.dart:597`) aunque compartan `TrackFilters`.

**Objetivo verificable.** Biblioteca con segmentos Carpetas/Canciones/Etiquetas,
árbol de carpetas derivado de rutas, vista «Por completar» (BPM/key/energía/cues
faltantes), **un solo** buscador offline, filtros BPM/key/energía/género/etiqueta
que todos filtran de verdad, y barra de lotes con selección múltiple. Criterio:
0 filtros inertes; 1 buscador; 100 % de las filas tocadas suenan (1 toque) o abren
el editor con un CTA explícito, nunca son texto muerto.

### 2.4 PREPARAR (sets, mixes, BPM, tonalidad, energía, marcadores)

**Flujo actual (hecho).** No hay destino propio **[D]**. El DJ usa el detalle de una
playlist como sustituto: reordena (`:2632-2654`), sincroniza (`:1065-1084`),
restaura orden original (`:982-1022`), exporta JSON/M3U (`:1098-1121`). Existe
lógica de compatibilidad Camelot en `filter_sheet.dart:232-291` pero no se muestra
en ninguna transición; energía no tiene valor persistente (ver 2.2).

**Ruptura.** **[H]** Cero superficie para delta BPM, compatibilidad, flecha de energía,
curva, puntos entrada/salida ni sugerencias (búsqueda en `app/lib/**/*.dart`).
**[I]** La playlist está forzada a hacer de set, con lo que ORGANIZAR y PREPARAR
colisionan en la misma pantalla y el orden local puede sustituirse por el remoto
(`docs/DJ_WORKFLOW.md:328-333`).

**Objetivo verificable.** Destino «Sets» con línea de tiempo vertical, transiciones
(delta BPM, compatibilidad Camelot con etiqueta textual y color, flecha de energía),
curva de energía, cues A–D reutilizados, sugerencias y exportación. Criterio con datos
sintéticos: al añadir una pista 124 BPM/8A junto a otra 124 BPM/8A se muestra
«compatible · Δ0 BPM»; con 96 BPM/5A se muestra incompatibilidad; 100 % de los
valores mostrados trazables al fixture.

### 2.5 ESCUCHAR (reproductor y preescucha)

**Flujo actual (hecho).** En Biblioteca o Buscar, el botón de la fila (`library_screen.dart:2038-2042`,
`search_screen.dart:521-525`) llama a `selectTrack` (`widgets/selected_track.dart:10`),
que **sólo escribe un notificador**. `NowPlayingScreen` escucha ese notificador
(`now_playing_screen.dart:110`, `:375-390`) y **no reproduce**: sólo reinicia posición,
siembra la cola y publica la sesión. Para oír hay que tocar además la pestaña
«Ahora suena» (`main.dart:261-265`) y el botón play (`:923-972`), o el play de la capa
global (`main.dart:202-209`). Entonces `_togglePlay` → `_audio.playIndex`
(`now_playing_screen.dart:228-247`) → `_startAt` → `_resolve`/`_download`
(`local_audio.dart:187-239`, `:241-308`), con `setFilePath` y `play()` en `:223-238`.

**Ruptura.**
- **[H] P3 confirmado**: tocar la canción no la reproduce; hacen falta 2–3 toques.
- **[H] H3 confirmado**: la descarga ocurre **antes** de sonar (`local_audio.dart:201`,
  `:241-308`); no hay estado «preparando» visible en `_togglePlay`
  (`now_playing_screen.dart:228-247`). Si no hay archivo, se salta a la siguiente
  en silencio para el DJ (`local_audio.dart:208-220`): éxito aparente, sin sonido.
- **[H]** La cola inicial se carga desde el servidor con hasta 8 peticiones
  (`now_playing_screen.dart:325-373`): sin servidor, queda la pista seleccionada.
- **[H]** Capa global de 112 dp mínima (`now_playing_overlay.dart:14-17`, `:144-147`)
  frente al objetivo ≤72 dp, y pestaña «Ahora suena» en la barra (`main.dart:261-265`).

**Objetivo verificable.** «Tocar = sonar»: un toque en cualquier fila pone el
archivo a sonar; durante la resolución se muestra inline `Preparando…` con estado;
si falla, permanece en la pantalla con «Reintentar»; reproducción desde caché
`Documents/juicy-crush/offline/<id>.mp3` (`local_audio.dart:255-262`) sin red;
capa ≤72 dp; preescucha con onda y cues sin cambiar de intención.

---

## 3. Vocabulario DJ: qué existe hoy y qué falta

| Término | Estado hoy (hecho) | Evidencia | Veredicto UX |
|---|---|---|---|
| BPM | Visible en filas y reproductor; editable con dial | `library_screen.dart:1893-1899`; `now_playing_screen.dart:729`; `track_editor_sheet.dart:362-365` | Presente |
| Cues | Fila muestra `$cueCount cues`; pads A–D con saltar/fijar/limpiar y deshacer | `library_screen.dart:1904-1909`; `now_playing_screen.dart:488-605`, `:848-855` | Presente, jerga aceptable para DJ |
| Camelot | Sólo en la rueda de compatibilidad y en el selector de claves; **no se muestra** como etiqueta en filas ni en transiciones | `filter_sheet.dart:232-248`, `:293-343` | Falta en superficie; cuando aparezca debe ir con etiqueta textual |
| Energía | Sólo filtro «Energía mínima» 0–100; no se muestra ni se edita | `filter_sheet.dart:64-65`, `:393-396`, `:1058-1067` | **Jerga hueca**: el DJ no ve de dónde sale ni puede corregirla |
| Completitud | **NO ENCONTRADO**; se usa «Sin analizar» como proxy | `filter_sheet.dart:954-960`; búsqueda `complet` en `app/lib/**/*.dart` | Falta «Por completar» y % por pista |
| Procedencia / confianza | Sólo dicotomía etiquetas Manuales/Automáticas y filtro Origen (inerte) | `library_screen.dart:1555-1621`; `filter_sheet.dart:8`, `:406-407`, `:1111-1134` | Falta por campo; lenguaje «archivo/analizado/online» no visible |
| Sets / mix / transición | **NO ENCONTRADO** en UI; «MIX» es una insignia de tarjeta | `library_screen.dart:2413-2443` | Falta todo el vocabulario de preparación |

**Jerga técnica que el DJ ve hoy** **[H]**: `bpm: key: tag: descargada cues:` como
placeholder del buscador (`search_screen.dart:600`), `Key musical` con hint `8A, Am, F#m`
(`track_editor_sheet.dart:368-376`), `Origen: playlist` (valor de enum en inglés,
`filter_sheet.dart:184`), `HTTP …` en errores del API (`api.dart:506-521`) aunque las
pantallas lo suavizan (`search_screen.dart:33-45`; `library_screen.dart:865-872`).
También hay texto de ayuda inconsistente: «Elige una canción en Buscar o Biblioteca»
aparece cuando **ya hay** selección vacía de título (`main.dart:162`, `now_playing_screen.dart:412`).

---

## 4. Criterios medibles y KPI (línea base estimada → objetivo)

Todos los valores de línea base están marcados **[I]** salvo los que son constantes de
código **[H]**. **Método común de medición (propuesto, no ejecutado en F0):** *test de
integración* que siembra `SharedPreferences['juicy_local_library_v1']`
(`local_library.dart:7`) con un fixture sintético, crea MP3 con `ffmpeg -f lavfi -i sine`
en `Documents/juicy-crush/offline/<id>.mp3` (`local_audio.dart:255-262`) y sustituye
`http.Client` por un stub determinista (200/500/timeout) mediante `HttpOverrides`.
Se cronometra con `Stopwatch`, se cuentan los `tester.tap()` y se capturan los textos
visibles. Sin red real: YouTube queda fuera de la medición.

| KPI | Línea base (cómo medirla) | Objetivo verificable |
|---|---|---|
| Tiempo hasta que suena (TTA) | **[I]** ≥2–3 toques + resolución; medir desde el toque en la fila hasta primer `positionStream>0` (`local_audio.dart:63`) | 1 toque; p95 ≤1,5 s con caché, ≤8 s con descarga y estado visible desde el toque 1 |
| Toques hasta sonar | **[I]** 3 (fila → pestaña → play) o 2 (fila → play de capa); contar taps en el harness | ≤1 en las 5 repeticiones |
| Latencia de búsqueda | **[H/I]** debounce 250 ms (`library_screen.dart:576`, `search_screen.dart:104`) + timeout 12 s (`api.dart:326-327`) + espera 1,5–4 s + jitter ≤500 ms en búsqueda online (`src/pacing.rs:44-46`; `src/music_source.rs:96-99`) + hasta 60 `trackInfo` (`library_screen.dart:738`, `search_screen.dart:170`). Medir p95 con stub | ≤300 ms p95 local; ≤2 s online con resultados progresivos; 0 reintentos manuales |
| Importaciones «éxito con error» | **[I]** 100 % de los casos con `/download` en 500 muestran «Playlist importada» (`library_screen.dart:1325`) y después error (`:1444-1448`); medir contando ambos textos | 0 %; fallo = 1 mensaje inline con reintentar; sin `pop`/`replace` en el catch |
| Tasa de error en importación | **[I]** medir sobre 20 fixtures (10 con servidor caído, 5 con URL inválida, 5 con archivo corrupto); resultado actual: mezcla de fallback silencioso y mensajes ambiguos | 100 % de los fallos clasificados y visibles; 0 pérdidas de título manual |
| % de campos con procedencia conocida | **[H]** 0 % por campo (NO ENCONTRADO `source`/`confidence`); contar BPM/key/energía/cues con origen visible en el editor | ≥95 % en el fixture; 100 % de los valores manuales intactos tras «Analizar» |
| % de biblioteca navegable offline | **[I]** 2/3 pestañas (Playlists y archivos tienen fallback: `api.dart:109-132`, `:86-106`) pero Etiquetas no (`api.dart:351`, `:373-374`); búsqueda parcial (`:324-349`). Medir apagando el stub | 4/4 destinos y 100 % de búsquedas sobre caché local |
| Toques para editar BPM+key+4 cues | **[I]** ≥3 en biblioteca (menú → hoja → guardar) y editor distinto en reproductor (`now_playing_screen.dart:607-642`); contar taps y comparar widgets | ≤2; un solo widget de edición compartido |
| Fidelidad de PREPARAR | **[H]** 0 destinos Sets, 0 transiciones; inspeccionar árbol de widgets con el fixture | 100 % de las parejas del fixture muestran ΔBPM + compatibilidad + flecha de energía |
| Altura de la capa de reproducción | **[H]** `minHeight: 112` (`now_playing_overlay.dart:146`) medido con test de tamaño | ≤72 dp compacta sin recortar texto ni bajar objetivos táctiles |
| Cero jerga sin explicar | **[H]** 4 literales técnicos citados en §3; revisar con 5 participantes sin instrucciones | 0 peticiones de ayuda para «cues», «Energía» y «Sin analizar» |

**H1 verificado**: `src/pacing.rs:44-46` fija 1 500–4 000 ms + 500 ms de jitter, y
`src/music_source.rs:96-99` lo aplica a la búsqueda online (`wait_sync()`); el endpoint
local `/search` (`src/http.rs:2238`) no usa ese módulo.
**H2 verificado**: YouTube es un chip dentro de Buscar (`filter_sheet.dart:705-761`).

---

## 5. Riesgos de fidelidad local-first y verificación con datos sintéticos

| Riesgo | Evidencia | Verificación propuesta |
|---|---|---|
| R1 Servidor-first en lecturas: cada búsqueda espera hasta 12 s antes de usar la caché | `api.dart:29-35`, `:109-132`, `:324-349`; `library_screen.dart:593-596` | Stub caído + cronómetro: primer resultado local <300 ms, sin spinner de 12 s |
| R2 Respaldo local incompleto: `tags`, `tracksByTag`, `importLocalFile`, `reorder`, `sync`, `watch` no tienen fallback | `api.dart:351`, `:373-374`, `:248-279`, `:146-156`, `:313-322`, `:455-465`; `local_library.dart:25-89` sólo guarda playlists | Servidor apagado: recorrer Etiquetas, importar MP3, reordenar; esperar degradación explícita, no error crudo |
| R3 Edición remota convertida en local sin aviso (pierde procedencia) | `api.dart:186-189`; `track_editor_sheet.dart:186-194` | Stub devuelve 401: comprobar que la UI no diga «guardado» y que el valor manual siga marcado como manual |
| R4 Tres vías a YouTube sin ruta principal declarada (H6) | `local_engine.dart:33-116`; `local_youtube.dart:12-128`; `app_state.dart:19-25`, `settings_screen.dart:56-83` | Stub que registra quéadapter se usa; asertar orden «motor local → LAN → youtube_explode» y un único mensaje al DJ |
| R5 Las carátulas son siempre el asset del logo, nunca el archivo del usuario | `library_screen.dart:2431-2436`, `search_screen.dart:774-776`, `now_playing_screen.dart:701-706`, `now_playing_overlay.dart:219-223` | Fixture con MP3 sintético con arte incrustado: comprobar que se muestra la carátula del archivo |
| R6 Estado de descarga inferido por nombre de archivo | `library_screen.dart:656-708` | Crear 3 archivos con nombres ambiguos: medir falsos «Descargada» |
| R7 Zona de diagnóstico muestra el token en claro (fuera de alcance de UX, se remite a seguridad) | `settings_screen.dart:193-199` | Revisión de otro escuadrón; aquí sólo se reporta, sin reproducir el valor |

**Fixture sintético mínimo (reutilizable para todos los KPI):** 24 pistas con BPM
`{96,124,128}`, keys `{8A,5A,Am}`, energía `{0,42,80}`, 0–4 cues, etiquetas manuales
y `auto:`; 2 playlists (una con `is_mix=true`); 4 MP3 de 2 s generados con `sine`;
fechas `published_at` fijas. Se siembra en `juicy_local_library_v1` y en la carpeta
offline; se desactiva toda red real. Ningún dato personal ni contenido de terceros.

---

## Resumen final (≤25 líneas)
- **Confirmadas**: P3 (`selected_track.dart:10` vs `now_playing_screen.dart:375-390`), P7
  (barra con «Ahora suena», `main.dart:261-265`), P6 (doble editor `track_editor_sheet.dart`
  vs `now_playing_screen.dart:615-624`; filtro Origen inerte `filter_sheet.dart:406-407`;
  capa 112 dp `now_playing_overlay.dart:146`), H1 (`src/pacing.rs:44-46`,
  `src/music_source.rs:99`), H2 (`filter_sheet.dart:705-761`), H3 (`local_audio.dart:201`,
  `:241-308`), H5 (`library_screen.dart:593-596`, pese al fallback de `api.dart:324-349`),
  H7 (`api.dart:172-190`), H9 (sin lotes ni completitud en `app/lib/screens/*.dart`).
- **Parcialmente mitigadas**: P4 ya no expulsa (`library_screen.dart:1326-1330`) pero
  muestra error tras éxito (`:1444-1448`); P2 el usuario sigue eligiendo fuente
  (`library_screen.dart:1151-1171`, `filter_sheet.dart:743`), aunque YouTube ya es un
  modo dentro de Buscar.
- **Refutada como estado actual**: la descripción de `docs/DJ_WORKFLOW.md:33`
  («tres pestañas Descargar/Mi música/Ajustes») — las 4 pestañas reales están en
  `main.dart:250-271`; `home_screen.dart` es inalcanzable (`main.dart:7-11`).
- **Desconocido / NO ENCONTRADO**: pantalla de Sets; vista «Por completar»; confianza y
  procedencia por campo; árbol de carpetas; métricas de TTA/toques medidas en dispositivo.
- **Causas raíz**: (1) la selección de pista no arranca audio; (2) resolución de archivo
  en serie antes de `play()`; (3) BD local ausente en el cliente — `LocalLibrary` es un
  blob de SharedPreferences (`local_library.dart:5-23`); (4) dos editores y dos buscadores
  por deuda de rediseño; (5) Preparar sin destino propio.
- **Bloqueos que requieren humano**: decidir si Sets sustituye al uso actual de playlists
  como sets; autorizar la instrumentación de pruebas y la adición de BD local/indexada;
  decidir la ruta principal a YouTube (H6); revisar el token visible en
  `settings_screen.dart:193-199` con el escuadrón de seguridad.
