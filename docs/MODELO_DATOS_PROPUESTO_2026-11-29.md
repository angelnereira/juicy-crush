# Modelo de datos centralizado + IA — propuesta (2026-11-29)

Consolidación del informe del agente `data-expert`. **Propuesta, no
autorización de implementación.** Evidencia local citada por el agente:
`[S1] src/store.rs:112-169`, `[S2] src/model.rs:26-46`,
`[S3] src/metrics.rs:131-147` (historial tope 20), `[S4] src/export.rs:33-70`,
`[S5] app/lib/track_edits.dart`, `[S6] docs/DJ_WORKFLOW.md:335-346`,
`[S7] config.example.toml`. Sin fuente normativa externa verificada: esto es
criterio técnico, **no dictamen legal**.

## Principio rector

**Identidad ≠ procedencia.** Un `track` puede tener varias `source_ref`
(YouTube + MP3 + import) sin colapsarlas. Base de datos en el directorio de
datos de la app, **nunca en el repo**. El archivo descargado es la unidad de
verdad; la DB es el índice (coherente con ADR-001/003).

## Esquema canónico (SQLite)

| Entidad | PK | Unicidad / índices | Notas |
|---|---|---|---|
| `track` | `track_id` UUIDv7 | `(updated_at)`, `(title_norm)` | `title`, `duration_ms`, `created_at`, `updated_at`, `user_edited_at`, `deleted_at` |
| `source_ref` | `source_id` | `UNIQUE(kind,native_id)`, `(track_id)` | `kind` ∈ `youtube|mp3_file|import`; `path_rel`, `observed_at`, `raw_json`, `priority` |
| `playlist` | `playlist_id` | `(source_url)` | `title`, `kind`, `updated_at` |
| `playlist_track` | `(playlist_id,track_id)` | `UNIQUE(playlist_id,position)` | `position` editable; `original_position` inmutable |
| `sync_state` | `playlist_id` | — | `last_sync_at`, `watch_enabled`, `known_ids`, `last_error`, `version_token` |
| `downloaded_file` | `file_id` | `UNIQUE(track_id,kind)`, `(sha256)` | `path_rel` relativo al root de la app; `kind` ∈ `max|optimized|user_import`; `sha256`, `present` |
| `metrics_snapshot` | `snapshot_id` | `UNIQUE(track_id,source_ref_id,fetched_at)`, `(track_id,fetched_at DESC)` | append-only; view/like/chart/trend `[S1][S3]` |
| `analysis_result` | `analysis_id` | `UNIQUE(track_id,analyzer,version)` | `bpm`, `bpm_raw`, `bpm_multiplier`, `key_camelot`, `key_open`, `energy`, `confidence` |
| `cue_point` | `(track_id,slot)` | CHECK slot 1..4 | `position_ms`, `label`, `hot_cue`, `color`, `origin` |
| `tag` / `track_tag` | `tag_id` / `(track_id,tag_id)` | `UNIQUE(namespace,label)` | namespace `user|auto|source`; `confidence` |
| `play_event` | `event_id` | `(track_id,played_at)` | local-only; `completion_ratio`, `session_id` seudónimo |
| `recommendation` | `rec_id` | `(track_id,generated_at)` | `score`, `model_version`, `reason_codes`, `evidence_refs`, `feedback` |
| `fts_track` | `rowid = track_id` | FTS5 | `title`, `channel`, `tags`, `lyrics` |

## Proveniencia y precedencia

Cada campo mutable se guarda como aserción `(value, origin, observed_at,
confidence)`; la lectura calcula el **valor efectivo**. Precedencia:

1. **Edición del usuario** — gana siempre; jamás sobrescrita por sync ni análisis.
2. **Fuente de importación declarada** como canónica.
3. **Análisis local del MP3** con `confidence ≥ 0.8`.
4. **Tags ID3 embebidos**.
5. **Datos derivados de YouTube** (auto_tags, charts).
6. **Heurística** (título de playlist, nombre de archivo).

Desempate: `observed_at DESC`, luego `priority ASC`. Conflicto → conservar
**todas** las aserciones, emitir `conflict_event` y mostrar la razón en UI;
nunca descartar el valor perdedor. Inmutables: `native_id`, `url`,
`published_at` (pertenecen a `source_ref`); `metrics_snapshot` lo escribe sólo
el fetch online; cues/notes son dominio usuario (el análisis sugiere, no
reemplaza).

## Calidad de datos

- Obligatorios: `track_id`, `title` (fallback `native_id`), `updated_at`, ≥1
  `source_ref`; `sha256` si `present=1`.
- **BPM**: canonizar 70–180, conservar `bpm_raw` y `bpm_multiplier` (0.5/1/2).
  Un cambio ×2 o ÷2 con `confidence < 0.8` **requiere confirmación humana**.
- **Key**: Camelot (`8A`) + Open Key + texto original; `null` si indeterminada,
  nunca inventar.
- **Duración**: ms enteros; YouTube vs MP3 decodificado con tolerancia ±2 s;
  gana el MP3.
- **Deduplicación**: `kind+native_id`; fingerprint de audio (fusionar
  `source_ref`, nunca borrar archivos); título+canal+duración sólo como
  *candidato* a revisión. `max/` y `optimized/` no son duplicados lógicos `[S6]`.
- **Retención** (requiere aprobación humana): snapshots diarios 20 calientes +
  rollups 90 d / 24 m; `play_event` 180 d + agregado permanente; evidencia de
  recomendaciones 90 d; borrado lógico 30 d.

## Búsqueda local y federación

FTS5 con `unicode61 remove_diacritics=2` + `trigram` para substrings;
pesos `title > channel > tags > lyrics`. Escaneo de roots configurados + root de
descargas, reindexado por `(mtime,size)`, sólo rutas relativas, rechazar
symlinks fuera de roots. `/online/search` usa `search_cache` con TTL y
`provenance='online'`: **nunca** escribe en `track`/FTS hasta import explícito.
Respuesta separa `local[]` de `online[]` con `source_id` + `fetched_at`.

## IA explicable y privada

Señales: `chart_rank` y su delta, `trend_score`, velocidad de
`view_count`/`like_count`, `play_count`/`completion_ratio`/recencia locales,
`energy`, compatibilidad Camelot (±1), cercanía BPM ≤3 %, contexto de playlist
y feedback negativo. **No inferir sin evidencia**: género por título, letra sin
transcripción, preferencia por una sola escucha, estado emocional,
legalidad/copyright, ni «calidad = visualizaciones». `auto_tags` con peso bajo
y marcado como derivado.

`score = Σ w_i·signal_i`, con `reason_codes` + `evidence_refs` reales y texto
ejemplo: *«#3 en Top Panamá (snap 2026-11-28), +12 % views, compatible 8A con
<track>, la escuchaste 4 veces»*, contraevidencia y `confidence`. Ranking
reproducible por `model_version`. Hard-filter: rechazos y pistas ya en playlist.

**Privacidad:** inferencia en dispositivo o servidor propio. Enviar biblioteca,
títulos, letras o rutas a la nube **requiere consentimiento explícito y
aprobación humana**; si se autoriza, minimizar a IDs/features agregados y
auditar qué salió del equipo. Sin telemetría externa.

## KPI y migración reversible

KPI SQL: 100 % de `track` con ≥1 `source_ref` y valor efectivo con `origin`;
duplicados por fingerprint <1 %; ≥99 % de `downloaded_file.present` con SHA-256;
`metrics_history ≤ 20` por pista; recall top-5 ≥95 % sobre fixture etiquetado;
100 % de recomendaciones con ≥1 `evidence_ref`; 0 secretos en `raw_json`;
checksum JSON antes/después de cada fase.

Migración: (0) snapshot JSON + SHA-256 + backup; (1) **shadow mirror** (JSON
sigue siendo fuente, SQLite espejo, comparar 7 días); (2) cutover con JSON en
sólo lectura; (3) podar sólo tras aprobación. `schema_version` con migraciones
`up/down`; tablas derivadas reconstruibles desde JSON; rollback = conmutar flag
a JSON y borrar SQLite. **Aprobación humana**: cutover y retención.

## Puertas humanas

Política de retención/borrado; cutover JSON→SQLite; envío de datos a IA externa;
cualquier inferencia sensible. No se emitió dictamen legal.
