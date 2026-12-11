# Vigilancia de interfaz — registro de sesión (2026-12-11)

Vigilantes: `flutter-m3-design-specialist` (código/goldens) y `qa`
(evidencia visual del Pixel 8 Pro, v0.11.2). Solo lectura; ningún vigilante
editó archivos ni tocó el dispositivo. Lo aplicado va en el commit de este
lote; lo pendiente queda para lotes siguientes con test por hallazgo.

## Aplicado en este lote (verificado con tests)

| Hallazgo | Corrección |
|---|---|
| «Preparando audio…» pegado mientras suena/pausa y arrastrado entre pistas (qa: back1/aftersheet/sheetclosed) | Guarda en UI (`!_playing && posición 0`) + emisión honesta `preparing` en buffering; test de contrato actualizado |
| BPM 120 inventado persistible (qa: chevron) | BPM nullable de punta a punta; sin dato se muestra «Sin BPM en el archivo» y solo se guarda si el usuario lo ajusta |
| Tendencias en carga eterna (qa: search/search2; M4 parcial) | Estados loading/vacío/error distinguibles con Reintentar; `_refresh` reinicia el future |
| H1: overlay «Cerrar» tapaba el menú ⋮ del hero en dispositivo | Overlay retirado; el chevron del hero cierra vía `onCollapse` |
| H2: cast visible pero inerte en todas las superficies | Sin `onCast` no se dibuja el icono; test de diseño actualizado |
| H3: expandir el mini-player en rutas pushed hacía `maybePop` | Notificador global `openNowPlaying` registrado por `HomePage`; las pushed hacen `popUntil(primera)` + abrir |
| M10: «34 views» y «Public» inventados en detalle | Sin dato declarado no se pinta segmento |
| Pie «preferencia visual» contradictorio en ajustes de cola | Copy honesta + chevron visible en «Repetición» |

## Pendiente (orden sugerido del vigilante de código)

**ALTA**
- H4 — Detalle de playlist: 7 botones inertes (`?? () {}` en overlay/descargar/editar/comentarios/aleatorio y Refine).
- H5 — Novedades: tarjeta destacada y carrusel sin gesto real.
- H6 — Nav inferior en rutas pushed miente (todo hace pop; índice fijo).
- H7 — Modal «Importar audio» sin picker en ningún call-site.

**MEDIA**
- M1 campana de Inicio no tocable; M2 mic/filtros de Búsqueda solo snackbar (existe `FilterSheet`);
  M3 chevron decorativo de «New music videos» y semántica «vídeo» para audio local;
  M5 «Top global» y «Charts» abren lo mismo; M6 like/dislike/comentarios/Save sin función real;
  M7 `setState` por tick de posición reconstruye todo + seek por evento de arrastre;
  M8 doble ruta de play al tocar pista en Inicio; M9 chip de ánimo pegado y sparkle vacío;
  M11 subtítulos truncados en Biblioteca («· …» sin conteo); M12 pestaña Descargas inerte
  (id vacío); M13 merge invertido en opciones y BPM 120 en `_draftBpm`;
  M14 primer pintado bloqueado por cadenas secuenciales (offline-first); M15 tirador de cola
  y título con gestos ocultos sin affordance.

**BAJA**
- B1 flecha atrás de Búsqueda en reposo sin acción; B2 cabecera de Biblioteca casi invisible;
  B3 mezcla ES/EN en la cáscara; B4 versión «1.0.0 (1)» falsa en Ajustes y selector de calidad
  siempre vacío; B5 primer viewport apretado en pantallas cortas.

## Pendiente de verificar en dispositivo (teléfono en manos del humano)

1. Tap-to-play en línea cronometrado (fila y botón «+» por separado) con el teléfono libre.
2. Charts PA/Global con red y `fetched_at` visibles.
3. Importación por enlace con progreso en notificaciones (hoy referencia, sin descarga de audio).
4. Segundo back desde el mini-player (salida controlada) y primer back con hoja abierta.
5. Que «Preparando audio…» ya no aparece mientras suena (regresión del lote actual).

## Aplicado en lote paralelo (2026-12-11, v0.11.6)

- B4: versión real generada (`appVersion (appBuild)`) en Ajustes.
- M1: campana de Inicio abre Novedades (antes icono inerte).
- M3: «Música nueva en tu biblioteca» honesto, sin chevron decorativo ni semántica de vídeo para audio.
- M13/H7: merge `{..._track, ...info}` corregido; BPM vacío se omite (nunca 120); picker de audio real por defecto en «Importar audio».
- M12: la pestaña Descargas reproduce el archivo (`id = path` + `localPath`).
- Pendientes reordenados: H4 (detalle inertes), H6 (nav en rutas pushed), M2 (filtros/mic), M5-M9, M11, M14, M15, B1-B3, B5.

## Aplicado en lote H4/H6 (2026-12-11, v0.11.7)

- H4: Descargar→exportar real (JSON/M3U/archivos con compartir), Aleatorio→pista al azar real; Comentarios/Editar/Refine retirados (sin función ni endpoint); overlay cast/sparkle/más solo si hay callback; «Añadir canción» en español. Renombrar playlist queda pendiente de endpoint PATCH.
- H6+B1: `homeNavTo` global — nav en rutas empujadas vuelve a raíz y cambia el destino real; flecha de Búsqueda en reposo va a Inicio.
- M2: micrófono retirado (sin reconocimiento real); filtros de Búsqueda abren el `FilterSheet` compartido y filtran «Mi biblioteca».
- M9: el chip de ánimo se limpia al cerrar la hoja; sparkle de Inicio titulado honestamente «Tu biblioteca».
- M15: el tirador de cola pliega/despliega la tarjeta de cola.
- B2: icono de filtros `tune` (no sparkle de IA) y color explícito en iconos de cabecera de Biblioteca.
- Pendientes: M5 (Top global = Charts), M6 (like/dislike/save del reproductor), M7 (setState por tick), M11 (subtítulos truncados), M14 (primer pintado SWR), B3 (nav ES/EN), B5 (viewport compacto), renombrar playlist (endpoint).

## Barrido de literales + librerias (2026-12-11, v0.11.8)

- Barrido completo: 0 colores/`fontSize` literales fuera de `tokens.g.dart` (fuente generada); radios restantes tokenizados. Sin nombres/fechas/conteos de demo en `app/lib`.
- Investigacion pub.dev: `animations`, `flutter_animate`, `rive`, `lottie`, `easy_refresh`, `shimmer`, `skeletonizer` no superan el sistema actual (tokens + transiciones propias) o son incompatibles. Unica adopcion: `cached_network_image ^4.1.1` solo en `JuicyArtwork` (fades a cero, memCache por DPR, degradado intacto debajo); goldens y tests en host Linux verdes.

## Parches de la auditoria de sync/charts (2026-12-11, v0.11.9)

- Charts: fuentes en paralelo y metadatos por pista en paralelo acotado (6) con timeout por video; nunca se cachea un resultado vacio. Pendiente: leer Drift (latestEntries) en ChartsScreen y dar charts al motor embebido (hoy config sin charts -> /charts vacio).
- Sync/import: timeouts Dart dedicados (90 s import/sync, 120 s metricas) alineados con extract/pacing del servidor; import-url en Rust ahora append+dedupe en 'Hallados online' (antes sustituia). Re-import sigue append-only (sync es el que aplica orden/remociones).
- Metadatos: lectores de view_count leen tambien metrics.view_count anidado; refresco de metricas en NowPlaying acotado una vez por pista y sesión (sin bucle si falla).
- Servidor: el fallback de stream usa la descarga con reintentos del resolver (downloadServerFile), no una llamada directa.

## Consolidacion anti-fantasma (2026-12-11, v0.11.9)

- Estado de pista: un solo slot (`LocalStatusDotSlot` con etiqueta y fallback) y una sola derivacion (`derivedLocalTrackStatus`); borrados los lectores privados de Novedades y Detalle; `labelOf` y color de `importing` unificados (tertiary) entre punto y chip.
- API: borrado el cluster sin callers (`health`, `list`, `job`, `cancelJob`, `jobEvents`+`_pollJob` y constantes SSE). `resumeJob` ya estaba retirado (410 en Rust).
- Subsistema fantasma: borrados `AppSession`, `JobQueue` y `JobQueueBanner` (nunca instanciados; la cancelacion real de imports locales sigue siendo el flag de la propia pantalla).
- Widgets/pantalla fantasma borrados con sus tests: `MiniPlayer` (clase), `JuicyNowPlayingOverlay`, `WaveformStrip`, `TrackRow`/`MetricChip`, `CollapsibleTrackEditor`/`InlineBanner`/`WaveformWithMarkers`, `BatchActionBar`, `SearchScopeRow`, `HomeSpeedDialGrid/Card`, barrel `dj_widgets`, `SetsScreen`+`SetTimeline` (dominio de sets puro se conserva).
- `PlaylistDetailScreen`: eliminados los 10 callbacks que nadie pasaba; la pantalla es autonoma con defaults reales.
- Sigue pendiente (documentado, no fantasma): `LocalDataApi` como contenedor de acceso a Drift (sus metodos batch/undo sin caller se revisan en lote propio), endpoints Rust sin uso Dart (analyze/recommendations/metadata) como superficie futura del motor, y renombrar playlist (endpoint).

## Seek y Charts (2026-12-11, v0.11.10)

- Seek roto en streaming: `LocalAudio.seek` exigía `_current` (archivo) y descartaba todo en streaming (`_currentStream`), aunque la UI habilitaba la barra. Ahora la guarda espeja `hasSource`; si el player aún carga (`loading`), el seek queda pendiente y se aplica al pasar a `ready`. La barra usa valor local durante el arrastre y un solo seek al soltar; el espectrograma también acepta arrastre horizontal. Test de regresión en streaming.
- Charts vacío: el scrape HTML ya no encuentra videoIds (página cascarón con ytInitialData sin items) y `getVideos` devolvió lista vacía en host; `playlist()` ahora intenta primero la API de la librería (con fallback al scrape), las fuentes corren en paralelo con timeout de 30 s, y solo se cachea si llegan todas las fuentes. Reproducción del fallo en host: scrape sin IDs en ~1 s; verificación definitiva en dispositivo al reconectar.
