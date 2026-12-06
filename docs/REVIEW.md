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

1. **Formato WAV opcional** además de MP3 (perfil de salida sin pérdida) en downloader.
2. **Watcher en segundo plano** real para detectar cambios hechos en la app de YouTube
   (nuevas canciones, orden y borrados) y notificarlas sin ruido.
3. **Rediseño visual completo** estilo referencias: Home tipo YouTube Music, Library con
   pestañas/grids, Search con categorías y búsquedas recientes.
4. **Stems reales con modelos**: Demucs/Spleeter bajo demanda en escritorio; en móvil
   mantener la aproximación etiquetada. ADR ya escrito.
5. **Persistencia única**: migrar `SharedPreferences` a Drift para unificar modelos y
   permitir consultas complejas (bpm/key/rango/compatibilidad armónica).
6. **Autenticación simplificada**: modo local sin token visible para el DJ; diagnóstico
   escondido como ya está.
7. **Indexación semántica**: index global `tracksById` para compatibilidad armónica,
   recomendación del siguiente track del set y exportar set como M3U ordenado.

## Notas honestas

- YouTube limita descargas por rangos (403 tras 2 fragmentos en algunas redes). El motor
  local tiene reintentos con backoff, pero no es infalible; el servidor Rust sigue siendo
  el extractor más robusto cuando está disponible.
- Mixxx reproduce M3U con rutas locales y HTTP con Range. Para Wi-Fi, se puede abrir el
  enlace en el PC y dejar que Mixxx use esas URLs sin copiar los MP3 al PC.
