# ADR-00W — Music Lake: una sola carpeta para todos los audios

Estado: ACEPTADO 2026-12-09 (decisión de producto del usuario)

## Contexto

El usuario pidió explícitamente una **carpeta común** donde vivan todas las
canciones juntas, y que las playlists las *llamen* o *invoquen* desde ahí,
para evitar tener el mismo archivo de canción repetido en diferentes carpetas.
La línea base v0.1 ya fija que las playlists son colecciones ordenadas de
**referencias** y que el hash del contenido identifica la copia canónica
(`BASELINE_V0.1_TEXT.md` §7, §14.1). La auditoría F0-v0.1 encontró que la
importación escribía en `default_out_dir` con posible subcarpeta por playlist
(`CONSOLIDACION.md`, `src/http.rs` `import_local_core`), lo que permite
duplicados físicos.

## Decisión

1. Existe una única carpeta **`MusicLake`** bajo la raíz de la biblioteca.
   Todos los archivos de audio autorizados viven ahí, una sola vez.
2. El nombre de archivo es **canónico y estable**; la deduplicación se hace
   por **SHA-256 del contenido**: si el hash ya existe, se reutiliza la entrada
   y no se copia nada.
3. Las playlists guardan **referencias por Track ID** (orden, posición y
   metadatos propios), nunca copias del audio. El manifiesto es portable y no
   contiene el audio.
4. La importación es el único camino de entrada y pasa por la autorización
   existente (`src/acquisition.rs`, grants de un solo uso). **La descarga de
   audio desde YouTube sigue retirada** (ADR-00Y): desarrollar Music Lake no
   habilita ninguna descarga.
5. El estado del archivo se expone en toda la interfaz con un **punto de
   color** (`LocalStatusDot`): gris = sin descargar, ámbar = importación
   autorizada en curso, violeta = en el dispositivo. Tres estados derivados de
   señales reales (`LocalTrackStatusFacts`), nunca inventados.
6. La búsqueda sobre el lake se hace por **metadata** (título, artista, tags,
   notas, ruta relativa) con índice FTS5, y es **extensible a letra** cuando
   ésta esté disponible, sin migrar el esquema para lograrlo.

## Consecuencias

- Positivo: cero duplicados físicos, biblioteca portable, estado verificable,
  búsqueda sobre una única fuente de verdad.
- Positivo: las playlists pueden reordenarse, duplicarse y compartirse sin
  tocar ni copiar audio.
- Negativo: cambia la ruta de destino de la importación; los enlaces/sidecars
  antiguos deben resolverse contra el lake o marcarse como ausentes.
- Pendiente: migración de bibliotecas existentes con archivos repartidos en
  subcarpetas; requiere inventario, hash y rollback antes de ejecutarse.

## Alternativas descartadas

- Una carpeta por playlist: reproduce exactamente el problema de duplicados.
- Copiar el audio dentro del manifiesto: contradice la línea base y el ADR-00Z.
- Marcar el estado con texto largo en cada fila: ruido visual; se sustituye
  por el punto de color con tooltip y semántica.

## Rollback

Revertir el cambio de destino de importación y mantener el lake como
directorio de solo lectura; las referencias por Track ID siguen válidas.
