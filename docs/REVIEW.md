# Revisión del proyecto — estado del código y oportunidades

Fecha: 2026-12-05

## Estado verificado

- Rust: 82 tests OK.
- Flutter: `flutter analyze` limpio; 158 tests OK.
- Releases publicadas: v0.2.x, v0.3.0, v0.3.1.
- Motor local: `youtube_explode_dart` + fallback HTTP, biblioteca en SharedPreferences,
  reproducción `just_audio`, carátulas reales, espectrograma `fftea`, stems aproximados.

## Corazón del producto (confirmado)

1. **Local-first / offline-first**: la app funciona sin servidor. Si el servidor no
   responde, cada llamada de la API cae a motor local + biblioteca persistida.
2. **Sincronizar carpeta local con playlist de YouTube Music**: importación local
   completa (29/29 verificadas), orden preservado, `original_ids` inmutable,
   "Restaurar orden original" y vigilancia/sincronización incremental.
3. **Máxima metadata**: título, canal, duración, BPM/key + confianza, cues A-D con hot cue,
   etiquetas manuales y auto (`auto:`), letra, **vistas**, likes, chart, tendencia y
   **fecha de publicación** (inmutable, `YYYY-MM-DD`). Enlace de compartir incluido.
4. **Audio máxima calidad**: MP3 VBR 0 (~320 kbps) y versión ligera 192 kbps, carátula
   incrustada, tags ID3, conversión local a MP3 (descarte de WebM).
5. **Sin duplicados**: IDs por vídeo (`youtube:<id>`), dedupe en `upsertPlaylist`, nombres
   canónicos `id - título.mp3` (no por posición), sidecars por canción.
6. **Mixxx Linux**: `playlist.m3u8`/`playlist.json` por playlist y `mixxxPlaylist()` con
   rutas absolutas + `#EXTINF`. Para usar en PC sin descargar: servidor local
   `LocalShareServer` con `/mixxx.m3u`, `/audio/<archivo>` y Range, más compartir por
   Bluetooth con `share_plus`.

## Mejoras implementadas en esta revisión

- Deduplicación y preservación de orden/metadata al actualizar playlists.
- `published_at` y `view_count` añadidos a las pistas de playlists.
- Nombre de archivo canónico por ID (ya no depende del orden del DJ).
- `LocalShareServer`: mixxx por Wi-Fi con rutas absolutas y rangos.
- Sección Ajustes → "Compartir y Mixxx" con enlace M3U y compartir MP3 por Bluetooth.

## Oportunidades pendientes (ordenadas)

Actualizado 2026-12-10 (`v0.7.0`). Lo que ya se hizo no se repite como pendiente:

| # | Oportunidad original | Estado actual |
|---|----------------------|---------------|
| 1 | Formato WAV opcional además de MP3 | **Hecho como preferencia**: `QualityProfile::Wav` y opción WAV en Ajustes; ya no es perfil de un downloader (retirado, ADR-00Y) |
| 2 | Watcher en segundo plano de cambios en YouTube | **Hecho**: endpoints `/watch` y `/watch/check` en el motor Rust con detección de altas/bajas/reordenamientos; la actualización de métricas está congelada (H-2) |
| 3 | Rediseño visual estilo referencias | **Hecho**: UI completa según las 8 capturas reales, con 9 capturas regeneradas y guardas (`docs/auditoria-v0.1/UI_GAPS.md`) |
| 4 | Stems reales con modelos (Demucs/Spleeter) | **Pendiente** (D-09): la aproximación DSP sigue etiquetada como aproximada en móvil; falta motor, licencia y presupuesto de cómputo |
| 5 | Persistencia única SharedPreferences → Drift | **Parcial**: índice Drift v2 con procedencia, Music Lake y búsqueda FTS5; el blob JSON de biblioteca sigue siendo fuente en Flutter |
| 6 | Autenticación simplificada | **Hecho en lo esencial**: sesión embebida por loopback/FD, token redactado y diagnóstico sin valor visible |
| 7 | Indexación semántica (`tracksById`, compatibilidad armónica, siguiente track, exportar set M3U) | **Parcial**: `searchMetadata` (título/artista/tags/notas/letra), recomendador por BPM/key/tags y exportación M3U existen; falta sincronización real entre dispositivos (FR-017) y prueba a 100.000 pistas |

## Notas honestas

- YouTube limita descargas por rangos (403 tras 2 fragmentos en algunas redes). El motor
  local tiene reintentos con backoff, pero no es infalible; el servidor Rust sigue siendo
  el extractor más robusto cuando está disponible.
- Mixxx reproduce M3U con rutas locales y HTTP con Range. Para Wi-Fi, se puede abrir el
  enlace en el PC y dejar que Mixxx use esas URLs sin copiar los MP3 al PC.
