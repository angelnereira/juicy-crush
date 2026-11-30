# Paquete de decisiones — integración local-first (2026-11-29)

Consolidación de 4 informes independientes:

- `docs/ADR_PROPUESTAS_2026-11-29.md` (architect)
- `docs/MODELO_DATOS_PROPUESTO_2026-11-29.md` (data-expert)
- `docs/REDISENO_UI_PROPUESTO_2026-11-29.md` (flutter-m3-design-specialist)
- `docs/investigacion_youtube_api.md` (deep-researcher)
- Auditoría de evidencias (`verificador-evidencias`): **CHANGES_REQUESTED**,
  adopción como insumo **SÍ, con condiciones** (ver §0).

Estado: **propuestas coordinadas, no autorización de implementación**. Las
decisiones con `[HUMANO]` requieren aprobación explícita antes de tocar código.

## 0. Condiciones de la auditoría de evidencias

1. Citar S01–S12 con URL y `retrieved=2026-11-29`; no reutilizar cifras de
   GitHub de S14/S17/S19 como datos estables (sólo "a fecha de corte").
2. "`youtubei/v1` es interna/no documentada" es **`inference`** (ausencia en
   catálogo + autodeclaración de ytmusicapi + política III.D.7), **no** hecho
   verificado por declaración oficial directa.
3. La existencia de una API pública de Charts fuera del catálogo oficial es
   **`unknown`**: prohibido afirmar sí o no. `websearch` 402 y URL de soporte
   404 confirmados de nuevo.
4. La recomendación "oficial con híbrido limitado" es `inference` y queda
   **condicionada a D1–D3**; no se cita como hecho verificado.
5. Al migrar: conservar la etiqueta «posición en lista configurada» (no
   «YouTube Charts»), eliminar rotación de User-Agent/impersonación y
   monitorizar cuota (10.000 unidades + 100 `search.list`/día, reset PT).
6. Ninguna afirmación fue **contradicha** por las fuentes oficiales consultadas.

## 1. Principios compartidos (sin discrepancia entre agentes)

1. **Local-first**: el archivo MP3 es la unidad de verdad; la DB es el índice.
2. **Identidad ≠ procedencia**: un track puede tener varias fuentes sin colapsar.
3. **Edición del usuario gana siempre**; análisis e importación nunca la
   sobrescriben. Conflicto = conservar todas las aserciones + explicación en UI.
4. **Sin credenciales de usuario en código/logs/DB/chat**; sin scraping
   abusivo ni evasión de rate limits.
5. **IA explicable y local**: `reason_codes` + `evidence_refs`; sin modelos
   remotos sin consentimiento `[HUMANO]`.
6. **UI sin internos técnicos**: ni IPs, puertos, tokens ni estados de servidor.

## 2. Decisiones consolidadas por área

| Área | Decisión consolidada | Origen |
|---|---|---|
| **Almacenamiento** | Un único **SQLite canónico** propiedad del backend Rust (sqlx, WAL, FTS5 `unicode61` + `trigram`), ubicado en el **root de biblioteca configurable de la app**, no en el repo. Flutter sólo outbox/estado efímero (`drift`). | ADR-001 + data-expert (conciliado: "propiedad del backend" + "directorio de datos de la app" → mismo archivo, ruta configurable) |
| **Migración** | Snapshot JSON + SHA-256 → **shadow mirror** 7 días → cutover con JSON en sólo lectura → podar tras aprobación `[HUMANO]`. Rollback conmutando flag. | data-expert + ADR-001 |
| **Sincronización** | Por lista de cambios con marca de agua; precedencia **por campo** (detalle en §3); idempotente por `(source_id, revision)`; conflictos en `sync_conflicts`, nunca overwrite silencioso. **Bidireccional bloqueado** `[HUMANO]`. | ADR-002 + data-expert |
| **Descarga/exportación** | `yt-dlp`/`ffmpeg` como adaptadores inyectados; ruta `<root>/<playlist>/{max,optimized}/<stem>.mp3`; mover = transacción con rollback; importar = copiar + SHA-256; exportar M3U8 relativo + sidecars. | ADR-003 + data-expert |
| **Reproductor** | **`audio_service` + MediaSession nativa** para background/auriculares/Bluetooth **y** capa `JuicyNowPlayingOverlay` elaborada dentro de la app. No son alternativas: ambas. Permisos de notificación `[HUMANO]`. | ADR-004 + diseño UI (conciliado) |
| **Análisis** | Job Rust con `ffmpeg` → peaks + `aubio` (BPM/onset), cromagrama+Krumhansl (key), `ebur128`/RMS (energía); `analyzer_version` + `confidence`; cambio BPM ×2/÷2 con baja confianza `[HUMANO]`. La onda sintética actual se sustituye por peaks reales. | ADR-005 + data-expert |
| **IA** | Scoring determinista local con señales con fuente; `reason_codes` + `evidence_refs`; charts con `fetched_at`/caducidad; inferencias prohibidas listadas en §4. | ADR-006 + data-expert |
| **Búsqueda** | Un campo con tokens (`bpm:`, `key:`, `tag:`, `descargada`, `cues:`); FTS5 local responde primero, panel de filtros colapsado; resultados online en `search_cache` con TTL y badge de procedencia, **sin escribir en la biblioteca hasta importar**. | ADR-007 + data-expert + diseño UI |
| **Integración YouTube** | Puerto `MusicSource`; núcleo **oficial** (Data API para playlists propias/públicas, `playlistItems.list`, `videos.list`/`batchGetStats`, `search.list`) + Analytics API para histórico propio; `yt-dlp` **sólo** para descarga iniciada por usuario. Descartar `youtubei/v1`, ytmusicapi, Invidious/Piped como dependencia de producto `[HUMANO]` (D3). **Condicionado a D1–D3** (§0). | research + ADR-008 + auditoría |
| **UI** | Embudo N0–N4: contenido → buscador estructurado → fila de activos → panel de filtros → presets. Vista canción = `Reproductor · Detalles · Edición` con un solo editor compartido. Ajustes con 6 secciones y lógica cableada. | diseño UI |

## 3. Precedencia de datos (de mayor a menor)

1. Edición del usuario (`user_edited_at`).
2. Fuente de importación declarada canónica.
3. Análisis local del MP3 con `confidence ≥ 0.8`.
4. Tags ID3 embebidos.
5. Datos derivados de YouTube (auto_tags, charts).
6. Heurística (nombre de archivo/título de playlist).

Desempate `observed_at DESC`, luego `priority ASC`. Inmutables: `native_id`,
`url`, `published_at`; `metrics_snapshot` append-only; cues/notes son dominio
usuario. El valor perdedor **se conserva** y se emite `conflict_event`.

## 4. No inferir sin evidencia

Género por título, letra sin transcripción con fuente, preferencia por una sola
escucha, estado emocional, legalidad/copyright, «calidad = visualizaciones»,
métricas fabricadas, ranking de Charts inventado (el research no pudo verificar
si existe API de Charts fuera del catálogo oficial → **unknown**).

## 5. Decisiones del humano (registradas 2026-11-29)

| Gate | Respuesta | Consecuencia operativa |
|---|---|---|
| **D1** | **Decidir después** | No se crea proyecto Google Cloud ni se usa API key todavía. El `OfficialApiAdapter` queda bloqueado; `MusicSource` se prepara sin cambiar el adaptador actual. |
| **D2** | **No, sólo contenido público** | Sin OAuth de usuario, sin Analytics API y sin playlists privadas. Quedan fuera el histórico propio y la sincronía privada. |
| **D3** | Delegado al coordinador con criterio «lo que funcione y sea correcto gana» | Interpretación aplicada: **retirar rotación de User-Agent/impersonación**, no usar `youtubei/v1`/ytmusicapi/Invidious/Piped, y mantener `yt-dlp` sólo para acciones iniciadas por el usuario (descarga y búsqueda disponible hoy). Si la búsqueda sin UA rotado falla, degrada a resultados locales con mensaje humano, sin ocultación. |
| **D4** | **Sólo remoto→local + ajustes locales** | La playlist pública remota manda membership/orden; BPM/key/cues/tags del DJ ganan siempre. Cero escrituras hacia YouTube. |
| **Primer corte** | **Todas las áreas mencionadas** | Se ejecutan en paralelo por escuadras con archivos disjuntos: UI, reproductor/background, datos/DB, y API/IA/exportación. |

**Nota sobre D3:** el usuario delegó la elección; se aplicó la opción
recomendada por la auditoría (sin ocultación). Si se considera que esto rompe
la búsqueda actual, se reevaluará con evidencia, no con suposición.

## 6. Puertas que aún requieren humano

| # | Decisión | Por qué |
|---|---|---|
| D1 (revisión) | Crear proyecto Google Cloud + API key y aceptar ToS/privacidad | El usuario dijo «decidir después»; bloquea el adapter oficial |
| D5 | Política de retención/borrado y cutover JSON→SQLite | Dato sensible |
| D6 | Envío de biblioteca/features a IA externa | Privacidad; por defecto **NO** |
| D7 | Cómo pedir permisos de notificación en onboarding (Android 13+/iOS) | UX y permisos de plataforma |
| D8 | Aceptar/rechazar cambios BPM ×2/÷2 con baja confianza | Evita autosustituir metadata |
| D9 | Si la búsqueda falla al quitar la rotación de UA, ¿aceptar degradación a resultados locales? | Evidencia pendiente; no suponer |

## 7. Cortes de implementación (el usuario pidió todas las áreas)

1. **UI**: un solo editor de pista compartido; filtros unificados con panel
   colapsado y presets; ajustes cableados; objetivos ≥48 dp.
2. **Reproductor**: `audio_service` + MediaSession/native notification +
   `JuicyNowPlayingOverlay`; cues y onda reales; cola gapless.
3. **Datos**: SQLite *shadow mirror* con procedencia/precedencia, sin cutover;
   migración reversible con verificación de conteo.
4. **API/IA**: análisis real (peaks/BPM/key), recomendaciones explicables con
   `reason_codes`, búsqueda federada con `source` y exportación portable;
   `MusicSource` preparado sin credenciales.

Criterio de salida compartido: `flutter analyze` sin issues, `flutter test` en
verde, 0 hojas duplicadas de edición, 0 `Size(*,40)`, migración shadow sin
pérdida, 0 credenciales en logs/diffs, 0 escrituras hacia YouTube.

## 8. Orden y propiedad de archivos

Las escuadras trabajan en paralelo con archivos **disjuntos** para evitar
colisiones: UI → `library_screen.dart`, `search_screen.dart`,
`settings_screen.dart` y widgets nuevos; reproductor → `main.dart`,
`now_playing_screen.dart`, `pubspec.yaml`, AndroidManifest y widgets nuevos;
datos → `Cargo.toml`, `src/store.rs`, `src/db.rs` y migraciones; API/IA →
`src/http.rs`, `src/main.rs`, `src/analysis.rs`, `src/export.rs` y XMLs de
exportación. Un único integrador (kaizen-equipo) consolida y verifica.

## 9. Estado de implementación (2026-11-29, integración cerrada)

| Escuadra | Resultado |
|---|---|
| `dev3-ui` | Editor de pista único, filtros unificados, importación (enlace/archivo), buscador estructurado, ajustes cableados. `flutter analyze` limpio, 10/10. |
| `platform-engineer` | `audio_service` + MediaSession + notificación nativa + overlay; mini-player interno eliminado. 10/10. Integrador añadió `AudioServiceActivity` en `MainActivity.kt`. |
| `dev4-data` | SQLite shadow mirror + procedencia + FTS5 + vinculación MP3/ID3; 23/23 en sandbox. Sin cutover (D5). |
| `dev2-api` | UA único honesto (sin rotación), `MusicSource`, análisis real (ffmpeg), recomendaciones explicables, búsqueda federada, exportación portable, ID3 read/write, vínculo por `track_id`. 51/51 lib + 4/4 integración. |

**Verificación conjunta del integrador:** `cargo check` limpio, `cargo test`
51/51 + 4/4, `flutter analyze` sin issues, `flutter test` 10/10.
Acople final: `JuicyAppearance` aplica tema/idioma globales en `main.dart` y
«Vincular MP3» envía `track_id` al backend (antes mostraba aviso de pendiente).

**Pendientes:** D1 (API oficial), D5 (cutover/retención), D6 (IA externa),
D7 (permiso de notificación en runtime), D8 (BPM ×2/÷2) y D9 (si la búsqueda
sin UA rotado degrada). No se conectó el pool SQLite a `AppState`: el índice
sidecar `.juicy-crush/links.json` garantiza persistencia sin cutover.

## 10. Repositorio remoto (decisión del usuario, 2026-11-29)

El proyecto vive de ahora en adelante en
**https://github.com/angelnereira/juicy-crush**, rama **`main`**. El remoto
estaba vacío; se inicializó desde el working directory local y se hizo el
primer push con el commit `b850bdb` (112 archivos, 29.537 líneas), excluyendo
`target/`, `app/build/`, `.dart_tool/`, `.gradle/` y `local.properties` mediante
`.gitignore`. Todo trabajo posterior se commitea y se empuja a `origin/main`.

*Nota: la auditoría cerró `CHANGES_REQUESTED`; sus condiciones están en §0.
D1 sigue bloqueando el adapter oficial; D2/D3/D4 ya están resueltas arriba.*
