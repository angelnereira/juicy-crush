# ADR-00Y — Separación entre servicio de adquisición y adaptador YouTube

Estado: APROBADO_HUMANO 2026-12-07

> Registro de la puerta H-4 (`docs/auditoria-v0.1/CONSOLIDACION.md:163`). La
> aprobación **es humana**: este ADR la documenta, no la emite ningún agente. La
> Los lotes 2 y 3 se ejecutaron el 2026-12-07 (`DECISIONS.md`). H-1, H-2, H-3 y
> H-4 fueron aprobadas por el usuario; H-5, H-6 y H-7 siguen `BLOQUEADO_HUMANO`.

## Contexto

La línea base fija una biblioteca musical local, portable y offline-first como
núcleo, con adquisición de audio independiente de YouTube
(`docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md:55-57`, `:63-64`, `:86-88`) y exige
un servicio propio de adquisición separado del adaptador de YouTube
(`BASELINE_V0.1_TEXT.md:359-367`; `docs/auditoria-v0.1/BRIEF.md:19-23`).

La auditoría cerrada constata lo contrario en el código: la adquisición no
existe como servicio y hay dos descargadores cableados a YouTube — Rust
(`yt-dlp -f … -x`, `src/downloader.rs:542-558`, ejecución `:594`) y Dart
(`youtube_explode_dart`, `app/lib/local_youtube.dart:476-520`), con extracción de
playlists y métricas en `src/extractor.rs:48-59` y `src/metrics.rs:40-51`
(`CONSOLIDACION.md:20`, `:43-47`). No hay trait de adaptador ni validación de
autorización; lo único parecido a un permiso es el grant de un solo uso para
importar archivos locales (`src/http.rs:464-465`, `:2298-2318`;
`CONSOLIDACION.md:47-48`). Además, `AudioSourceResolver.resolve()` intenta
archivo local → servidor → `downloadYouTube` y escribe en `juicy-crush/offline`
cuando no hay archivo (`app/lib/local_audio.dart:384-451`, `:432-449`, `:1109`,
`:1116-1128`; `CONSOLIDACION.md:53-56`), con un test que fija ese comportamiento
como esperado (`app/test/audio/source_resolution_test.dart:173-181`,
`CONSOLIDACION.md:55`). El resultado es el veredicto de la auditoría: hoy es un
descargador de YouTube con biblioteca, no una biblioteca con integración de
YouTube (`CONSOLIDACION.md:16`, `:18-22`).

Las políticas de YouTube API prohíben descargar, importar, respaldar o cachear
contenido audiovisual y habilitar reproducción offline sin aprobación escrita;
un adaptador de YouTube **no habilita** por sí mismo la descarga
(`BRIEF.md:24-28`; `BASELINE_V0.1_TEXT.md:366-367`, `:386-387`). La línea base
también prohíbe evadir DRM, autenticación, controles técnicos o endpoints no
documentados (`BASELINE_V0.1_TEXT.md:365`) y exige que la adquisición no
dependa de credenciales YouTube para importar archivos locales
(`BASELINE_V0.1_TEXT.md:364`).

## Decisión

1. **Separar dos responsabilidades.** Crear un servicio de adquisición propio
   (Rust preferente, `BASELINE_V0.1_TEXT.md:362`, `:322`) con adaptadores de
   fuentes y validación de autorización previa: cola, reanudación, checksum,
   idempotencia, metadata inicial y registro de procedencia
   (`BASELINE_V0.1_TEXT.md:363`; `CONSOLIDACION.md:175`). El primer adaptador es
   **archivos del usuario**, reutilizando los grants de un solo uso existentes
   (`CONSOLIDACION.md:48`, `:84`). El servicio no contiene descubrimiento ni
   tendencias de YouTube y no necesita credenciales YouTube para importar
   archivos locales (`BASELINE_V0.1_TEXT.md:364`; `BRIEF.md:21-23`).

2. **Reducir el adaptador de YouTube a descubrimiento.** Sólo playlists públicas,
   vídeos, metadata/thumbnails/canal, tendencias permitidas y estadísticas
   públicas mostradas **con fecha/hora de consulta**, sin presentarlas como
   métricas en directo y sin series históricas ni métricas derivadas hasta
   revisar las reglas aplicables (H-2, `CONSOLIDACION.md:77`, `:161`;
   `BASELINE_V0.1_TEXT.md:369-387`). Sus salidas son referencias ordenadas, no
   archivos de audio (`BASELINE_V0.1_TEXT.md:159`, `:387`).

3. **Retirar la descarga del reproductor.** La decisión cubre la rama
   `downloadYouTube` del resolvedor (su ejecución es el lote 3) (`app/lib/local_audio.dart:384-451`,
   `CONSOLIDACION.md:53-54`), la escritura en `juicy-crush/offline`
   (`CONSOLIDACION.md:54`), el transcode en el dispositivo
   (`app/lib/local_youtube.dart:507-510`, `CONSOLIDACION.md:56`) y el test que
   los fija como comportamiento esperado (`CONSOLIDACION.md:55`). Sin archivo
   local ⇒ «no disponible» y una acción de importación **explícita y separada**
   (lote 3, `CONSOLIDACION.md:176`). Reproducir nunca dispara una descarga.

4. **Retirar los descargadores YouTube del servicio de adquisición.** Los
   descargadores Rust y Dart actuales (`CONSOLIDACION.md:43`, `:45`) quedan
   fuera del módulo nuevo; no se eliminan silenciosamente del repositorio: su
   retirada definitiva requiere inventario, tests y evidencia de que no sirven
   al objetivo (`BASELINE_V0.1_TEXT.md:562`).

5. **Alcance de la aprobación.** H-3 quedó resuelta con alcance «sólo archivos
   del usuario» y H-2 con «congelar series y tendencia» (`DECISIONS.md`). Siguen
   `BLOQUEADO_HUMANO` H-5, H-6 y H-7. El único adaptador habilitado es el de
   archivos del usuario; este ADR **no autoriza ninguna
   fuente nueva**.

## Consecuencias

- **Desarrollar el servicio propio NO elimina las restricciones de YouTube.**
  Que la descarga la ejecute código propio no la hace compatible con las
  políticas: no se descarga, importa, respalda ni cachea audio de YouTube ni se
  habilita su reproducción offline sin aprobación escrita aplicable
  (`BRIEF.md:24-28`; `BASELINE_V0.1_TEXT.md:365-367`, `:387`). Tampoco habilita
  evadir DRM, autenticación, controles técnicos ni endpoints no documentados
  (`BASELINE_V0.1_TEXT.md:365`).

- La biblioteca deja de depender de YouTube para reproducir: se refuerza
  NFR-001 y el invariante offline-first (`CONSOLIDACION.md:135`;
  `BASELINE_V0.1_TEXT.md:63-64`, `:245-247`). Importar un archivo propio deja de
  requerir credenciales YouTube (`CONSOLIDACION.md:48`).

- Se pierde la comodidad de «pulsar play y descargar»; la adquisición pasa a ser
  una acción del usuario con procedencia registrable, base del lote 4
  (`CONSOLIDACION.md:60-62`, `:177`).

- Coste de implementación: contrato nuevo `SourceAdapter`, cambio del resolvedor
  y de su test, y tratamiento de los descargadores actuales como código a
  inventariar, no a borrar (`CONSOLIDACION.md:175-176`;
  `BASELINE_V0.1_TEXT.md:562`).

- Pruebas exigidas por la decisión: fuente sin autorización ⇒ rechazo **antes**
  de descargar; importar archivo local sin credenciales YouTube (lote 2,
  `CONSOLIDACION.md:175`); sin archivo y sin red ⇒ error local y cero peticiones
  (lote 3, `CONSOLIDACION.md:176`).

- Rollback previsto por la hoja de ruta: mantener el módulo nuevo sin conectar
  hasta validar (lote 2) y revertir resolvedor y test (lote 3,
  `CONSOLIDACION.md:175-176`). La aprobación de este ADR no sustituye esas
  pruebas.

## Alternativas descartadas

1. **Mantener la descarga de YouTube dentro del servicio propio** con cookies o
   `yt-dlp`, argumentando que el código es propio. Descartado: no elimina las
   restricciones de YouTube (`BRIEF.md:24-28`; `BASELINE_V0.1_TEXT.md:365-367`),
   mantiene la procedencia ausente (`CONSOLIDACION.md:47`, `:60-62`) y conserva
   el fallback en el camino de reproducción (`CONSOLIDACION.md:53-56`).

2. **Identificar el adaptador de YouTube con el servicio de adquisición.**
   Descartado: rompe el invariante «adquisición ≠ YouTube» (`BRIEF.md:19-23`;
   `BASELINE_V0.1_TEXT.md:364`) y hace depender la importación local de
   credenciales YouTube.

3. **Conservar la descarga bajo demanda al pulsar play, pero pidiendo
   confirmación al usuario.** Descartado: aunque la acción sea explícita, sigue
   poniendo a YouTube en el camino de reproducción y contradice la puerta H-1 y
   el lote 3 (`CONSOLIDACION.md:160`, `:176`; `BRIEF.md:25-28`).

4. **Implementar la adquisición en Dart/Flutter, sin servicio Rust.**
   Descartado: la línea base recomienda Rust como primera opción por integración
   con el core, control de recursos y manejo de archivos
   (`BASELINE_V0.1_TEXT.md:362`, `:322`), y ya existen allí cola, jobs e
   integridad que deben reutilizarse (`CONSOLIDACION.md:83`, `:86`).

5. **Aplazar la separación hasta definir la lista de fuentes autorizadas.**
   Descartado: H-3 quedó resuelta en favor de archivos del usuario y el primer
   adaptador —archivos del usuario— ya tiene un cimiento real con grants
   (`CONSOLIDACION.md:48`, `:84`) y no requiere esa lista.

## Retirada efectiva del descargador (2026-12-07)

Tras la aprobación de H-1 se retiró la ruta de descarga de audio con `yt-dlp`:

- `src/downloader.rs`: `download_all` falla con un mensaje explícito; se
  eliminó `download_one` y los argumentos `-x`, `--audio-format`,
  `--audio-quality` y `bestaudio`. `yt-dlp` sigue usándose en `extractor.rs`
  y `metrics.rs` **sólo** para descubrimiento, playlists y métricas.
- `src/http.rs`: `POST /download`, `/retry` y `/resume` responden `410 Gone`.
- `src/cli.rs`: el subcomando `download` no consulta YouTube ni escribe audio.
- Flutter: se retiraron `startDownload`, el interruptor «Descarga automática»
  y la rama que descargaba desde el reproductor. `LocalYouTube` queda como
  capa de descubrimiento.

Pruebas: `download_all_esta_retirado_y_no_toca_binarios`,
`download_route_is_retired`, `retry_and_resume_are_retired` y la guarda
estática `contract_guard_test.dart`. No se eliminó la clase
`ChunkedDownloader`: es infraestructura atómica genérica con tests propios y
no depende de YouTube.
