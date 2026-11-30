# Requisito añadido: importación/vinculación de MP3 y metadatos (2026-11-29)

Pedido del usuario, añadido a la iniciativa en curso:

1. **Importar desde enlace de YouTube** a la biblioteca.
2. **Importar desde archivo local** a la biblioteca.
3. **Añadir un MP3 a una canción preexistente** y ligarlo de forma
   **permanente**: el archivo queda asociado a esa pista y sus datos se
   enriquecen con lo que aporta el MP3.
4. **Importar metadatos desde el MP3** (ID3: título, artista, álbum, año,
   género, carátula, BPM/key si están presentes) hacia la canción.
5. **Exportar metadatos de la canción hacia el MP3** (escribir ID3) para que
   otro programa vea los mismos datos.

## Criterios de aceptación

- Un mismo `track` puede tener varias `source_ref` (`youtube`, `mp3_file`,
  `import`) sin duplicar la pista; la vinculación es persistente tras cerrar y
  reabrir la app y tras reimportar.
- La precedencia de la decisión §3 se mantiene: **la edición del usuario gana
  siempre**; los datos del MP3-entran como aserción con `origin` y `confidence`,
  nunca sobrescriben BPM/key/cues editados.
- El archivo importado se **copia** a la ruta de biblioteca de la app (nunca se
  referencia una ruta externa), con SHA-256 verificado.
- Importar/exportar ID3 es **local**, sin red, sin credenciales y sin escribir
  en YouTube.
- Si el MP3 no tiene carátula, se usa placeholder del tema; si tiene, se guarda
  como portada local derivada (sin fetch remoto).
- Errores en lenguaje humano: problema + acción; sin códigos ni rutas técnicas
  en la UI principal.
- Progreso determinado y cancelable para importaciones >500 ms.

## Responsables (escuadras ya desplegadas)

- `dev3-ui` (posee `library_screen.dart`, `search_screen.dart`,
  `settings_screen.dart` y widgets nuevos): puntos de entrada en UI —
  «Importar enlace», «Importar archivo» y «Vincular MP3 a esta canción» desde
  la vista de pista; reutilizar endpoints existentes.
- `dev2-api` (posee `src/http.rs`, `src/main.rs`, `src/export.rs` y nuevos
  `analysis.rs`/`recommend.rs`/`music_source.rs`): soporte backend para
  vincular un `track_id` existente al importar MP3 y para importar/exportar
  ID3. Sin nuevas dependencias (Cargo.toml es propiedad de otra escuadra):
  usar `ffmpeg`/herramientas ya disponibles o razonar la limitación.
- `dev4-data` (posee `Cargo.toml`, `src/store.rs`, `src/db.rs`, migraciones):
  asegurar que `source_ref`, `downloaded_file` y la precedencia de aserciones
  cubren el vínculo permanente y el SHA-256.
- `platform-engineer` (reproductor): no toca este requisito salvo para
  conservar `miniPlayerProgress` y la capa de reproducción al importar.

## Nota

La importación/exportación de metadatos hacia el MP3 **no es un cambio
regulatorio ni de seguridad**; no se ejecuta ninguna acción de pago. La
política de retención/borrado (D5) sigue pendiente de humano.
