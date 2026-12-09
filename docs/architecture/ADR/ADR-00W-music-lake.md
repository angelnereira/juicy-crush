# ADR-00W — Music Lake: una sola carpeta para todos los audios

Estado: ACEPTADO 2026-12-09 (decisión de producto del usuario).
Migración de bibliotecas existentes: **AUTORIZADA_HUMANO 2026-12-09** (`D-LAKE-05`).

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

## Migración (autorizada 2026-12-09)

La migración de bibliotecas existentes con archivos repartidos en subcarpetas
dejó de estar pendiente: el **humano autorizó ejecutarla el 2026-12-09**
(`D-LAKE-05`, `APROBADO_HUMANO`), con la indicación explícita de que se puede
ejecutar sin miedo porque **no hay producción, usuarios ni servidor central;
sólo la app compilada**. Ningún agente emite esa autorización ni la amplía; la
ejecución la realiza el coordinador y las escuadras implementan el código.

Procedimiento autorizado, coherente con `src/music_lake.rs`:

1. **Inventario recursivo de audio** desde la raíz de la biblioteca, incluidas
   las subcarpetas, antes de mover o reescribir nada.
2. **SHA-256 en streaming** de cada archivo inventariado (`sha256_file`), sin
   cargar el audio completo en memoria, y verificación del contenido copiado.
3. **Deduplicación por hash**: se reutiliza `MusicLake::place()`, idempotente;
   si el contenido ya vive en `MusicLake/<sha256>.<ext>` no se copia ningún
   byte y los duplicados convergen en la misma entrada canónica.
4. **Reescritura atómica** de `.juicy-crush/links.json`, los sidecars y
   `state.json` (temporal + rename) para que sus referencias apunten a **rutas
   canónicas relativas** a la raíz de la biblioteca
   (`MusicLake/<sha256>.<ext>`), nunca a rutas absolutas. Los nombres y tags
   originales se conservan; las playlists siguen siendo referencias por
   Track ID.
5. **Journal de rollback** en `.juicy-crush/lake-migration-rollback.json`: registro
   de cada operación y su estado previo, para revertir o reanudar la migración.
6. **Copia de seguridad** de los manifiestos y metadatos previos en
   `.juicy-crush/migration-backup/`, verificada antes de cualquier escritura.
7. **Idempotencia y rollback**: repetir la migración no duplica audio ni
   reescribe referencias ya canónicas; el journal permite reanudar y revertir.
   **No se elimina nada sin rollback**: ningún archivo original se borra hasta
   que existan el journal y la copia de seguridad verificados y la reversión
   sea posible.

**Límites que siguen vigentes:** ADR-00Y (y `D-LAKE-04`) — la descarga de
audio desde YouTube sigue retirada; la migración sólo mueve y reenlaza archivos
del usuario ya autorizados, sin credenciales de YouTube ni nuevas fuentes.
Tampoco habilita publicación, distribución ni acciones destructivas sin
confirmación. Los **resultados numéricos de la ejecución** los consignará el
coordinador cuando se ejecute; esta sección documenta el procedimiento
autorizado, no su resultado.

## Alternativas descartadas

- Una carpeta por playlist: reproduce exactamente el problema de duplicados.
- Copiar el audio dentro del manifiesto: contradice la línea base y el ADR-00Z.
- Marcar el estado con texto largo en cada fila: ruido visual; se sustituye
  por el punto de color con tooltip y semántica.

## Rollback

Revertir el cambio de destino de importación y mantener el lake como
directorio de solo lectura; las referencias por Track ID siguen válidas.

### Ejecución real (2026-12-09)

Sin producción ni usuarios, se ejecutó sobre la biblioteca local `/mixes`:

| Métrica | Valor |
|---|---|
| MP3 escaneados | 97 |
| Contenidos únicos | 92 |
| Copias duplicadas evitadas | 5 |
| Referencias por Track ID | 92 |
| Manifiestos/sidecars reescritos | 34 |
| Originales respaldados | 97 |
| Errores | 0 |

Verificación: 92 archivos en `/mixes/MusicLake` con nombre `<sha256>.mp3` y
hash coincidente; **0 audios** en las carpetas de playlist; `links.json`,
`lake-references.json`, `.info.json`, `playlist.m3u8`, `integrity.json` y
`state.json` apuntan a rutas canónicas relativas; el journal y el backup
existen. Segunda ejecución: `applied: 0` (idempotente). Se ejecutó
`migrate-lake --rollback` completo (lago vacío, 97 MP3 restaurados,
`state.json` original, journal borrado) y se volvió a aplicar, dejando el
estado migrado como final.
