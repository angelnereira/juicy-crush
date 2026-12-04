# F1 · Esquema drift local-first para juicy-crush (diseño, sin código)

Fecha: 2026-12-01. Decisión humana: **drift 2.35.4, licencia MIT** (verificada en
pub.dev el 2026-12-01; dato externo no confiable L-5, sin `source_id` normativo).
Entrada: `docs/f0/04-datos.md` y el código citado allí. **No se modificó código.**
Este documento es un contrato de diseño para la siguiente etapa de implementación.

## 0. Hechos de F0 que condicionan el diseño

| Hecho F0 | Evidencia | Consecuencia en F1 |
|---|---|---|
| La app no tiene BD; `shared_preferences` guarda un blob JSON under `juicy_local_library_v1` | `app/pubspec.yaml:30-45`, `app/lib/local_library.dart:7,20-23,57-77` | El seed debe leer ese blob, no el espejo del motor |
| La fuente operativa del motor es `state.json`, no SQLite | `src/store.rs:604,259-267`, `src/http.rs:2240` | Sin cutover: drift nace como caché/local-first, el motor sigue escribiendo su JSON |
| El espejo SQLite del motor es `shadow` y no se abre en `serve` | `src/migrations/0001_init.up.sql:243-255`, `src/db.rs:59-61`, `src/store.rs:7-25` | No se toca `mirror_state.mode`; se prohíbe escribir en `index.sqlite3` |
| En Android el motor se compila sin SQLite | `.github/workflows/release.yml:74` | drift es la **única** BD en el dispositivo; FTS5 debe resolverse en drift |
| `PATCH /tracks/{id}` graba valores planos, sin procedencia | `app/lib/api.dart:177-181`, `src/store.rs:326-388` | El contrato de escritura nuevo debe llevar `origin/confidence/base_version` |
| FTS5 del motor existe pero no tiene consumidor | `src/migrations/0002_fts.up.sql:8-22`, `src/db.rs:1792-1830`, `src/http.rs:2247-2288` | FTS5 se reimplementa en drift y se cablea a la búsqueda local |
| `track_value` no emite `energy` ni `cue_points` | `src/http.rs:1144-1166`, `app/lib/widgets/filter_sheet.dart:393` | El seed no puede inventar energía: se marca ausente y cuenta 0 en completitud |

---

## 1. Dependencias y arranque (propuesta, a implementar)

- `drift: ^2.35.4` (MIT) + `drift_dev`/`build_runner` (dev) para generación;
  `drift_flutter` o `sqlite3` para el `QueryExecutor` nativo. `path_provider`
  ya existe (`app/pubspec.yaml:40`) y da el directorio de la app.
- **Sin paquete de BD adicional**: se descarta `sqflite` (BSD-2-Clause) porque
  drift ya provee transacciones, DAOs, migraciones y streams.
- Ruta propuesta: `<applicationSupportDirectory>/juicy-crush/library.sqlite3`
  (NUNCA en el repo, coherente con `docs/MODELO_DATOS_PROPUESTO_2026-11-29.md:15`).
- Abrir con `NativeDatabase.createInBackground(...)` para no bloquear la UI,
  `beforeOpen`: `PRAGMA foreign_keys=ON`, `PRAGMA journal_mode=WAL`,
  `PRAGMA busy_timeout=5000`.
- **FTS5**: el paquete `drift_fts5` no existe en pub.dev (verificado 404 hoy).
  Las tablas virtuales se crean con `customStatement` en `onCreate`/`onUpgrade`
  y se consultan con `customQuery`/DAO SQL; quedan **fuera** del esquema
  generado por drift y se validan con tests propios (§10). Condición F1-1:
  verificar que la build de `sqlite3` embebida incluye FTS5 y los tokenizadores
  `unicode61 remove_diacritics 2` y `trigram` en Android ARM64 y escritorio.

---

## 2. Esquema drift completo (v1)

Convenciones: `id` interno `INTEGER AUTO_INCREMENT` (sólo local, nunca exportado);
`*_id TEXT` estable y portable; timestamps `INTEGER` epoch-ms; booleanos `0/1`;
todo valor polimórfico en `TEXT` JSON. `deleted_at` = borrado lógico.
Todas las tablas con FK usan `ON DELETE CASCADE` salvo `conflict_event` y
`undo_log`, que usan `SET NULL` para conservar auditoría.

### 2.1 Identidad y procedencia

**`tracks`** — identidad de la canción (no de la fuente).
`id` PK auto, `track_id TEXT NOT NULL UNIQUE`, `title TEXT NOT NULL`,
`title_norm TEXT NOT NULL DEFAULT ''`, `channel TEXT`, `duration_ms INTEGER`,
`published_at TEXT`, `folder_id INTEGER REFERENCES folders(id) ON DELETE SET NULL`,
`created_at INTEGER NOT NULL`, `updated_at INTEGER NOT NULL`,
`user_edited_at INTEGER`, `deleted_at INTEGER`, `fts_dirty INTEGER NOT NULL DEFAULT 1`,
`completeness_dirty INTEGER NOT NULL DEFAULT 1`.
Índices: `UNIQUE(track_id)`, `(title_norm)`, `(updated_at)`, `(deleted_at)`,
`(folder_id)`, `(fts_dirty)`, `(completeness_dirty)`.

**`source_ref`** — una canción puede tener varias fuentes sin colapsarlas
(F0 `src/model.rs:24-35`, `src/migrations/0001_init.up.sql:26-49`).
`source_id TEXT PK`, `track_id → tracks`, `kind TEXT CHECK IN
('youtube','mp3_file','import','import_url')`, `native_id TEXT NOT NULL`,
`url TEXT`, `path_rel TEXT`, `channel TEXT`, `duration_ms INTEGER`,
`published_at TEXT`, `sha256 TEXT CHECK(length=64 OR null)`,
`raw_json TEXT` (saneado, sin secretos), `observed_at INTEGER NOT NULL`,
`priority INTEGER NOT NULL DEFAULT 5`, `is_canonical INTEGER DEFAULT 0`,
`is_current INTEGER DEFAULT 0`.
Índices: `UNIQUE(kind,native_id)`, `(track_id)`, `(native_id)`, `(sha256)`.

**`field_assertion`** — procedencia y confianza **por campo** (append-only).
`assertion_id TEXT PK` (hash determinista de
`track_id|field|origin|observed_at|value_json|device_id` → idempotencia de reintentos),
`track_id → tracks`, `field TEXT NOT NULL` (whitelist:
`title,artist,bpm,musical_key,genre,notes,tags,cue_points,energy,color,cover`),
`value_json TEXT` (`null` = limpiar), `origin TEXT NOT NULL CHECK IN
('user','source_canonical','analysis','id3','youtube','heuristic')`,
`confidence REAL NOT NULL CHECK(0..1)`, `observed_at INTEGER NOT NULL`,
`device_id TEXT` (seudónimo local, nunca dato personal), `base_version INTEGER`,
`superseded INTEGER DEFAULT 0`, `created_at INTEGER NOT NULL`.
Índices: `(track_id,field)`, `(track_id,field,superseded)`,
`(origin,confidence)`, `(assertion_id)`.

**`field_effective`** — valor vigente materializado (transaccional).
`track_id → tracks`, `field TEXT`, `value_json TEXT`, `origin TEXT`,
`confidence REAL`, `assertion_id TEXT REFERENCES field_assertion`,
`updated_at INTEGER`, PK `(track_id,field)`. Es la única tabla que lee la UI;
la precedencia se calcula al escribir (§4). Índice `(track_id)`.

**`conflict_event`** — auditoría de todo descarte/decisión.
`conflict_id TEXT PK`, `track_id → tracks`, `field TEXT`,
`winner_assertion_id TEXT`, `loser_assertion_ids TEXT` (JSON),
`loser_values TEXT` (JSON), `reason TEXT NOT NULL` (`manual_wins`,
`higher_priority`, `low_confidence_demoted`, `version_mismatch`),
`detected_at INTEGER`, `resolved INTEGER DEFAULT 0`,
`resolution TEXT` (`kept_manual`, `accepted_analysis_after_confirm`, `dismissed`),
`resolved_by TEXT` (`user`), `resolved_at INTEGER`.
Índice `(track_id,detected_at DESC)`, `(resolved)`.

**`device_sync_state`** — control shadow, sin cutover.
`id INTEGER PK CHECK(id=1)`, `mode TEXT DEFAULT 'shadow' CHECK IN ('shadow','cutover')`,
`state_json_path TEXT`, `state_json_sha256 TEXT`, `prefs_key TEXT`,
`prefs_sha256 TEXT`, `engine_db_path TEXT`, `last_seed_at INTEGER`,
`last_compare_at INTEGER`, `note TEXT`. `mode='cutover'` **sólo** por humano.

### 2.2 Organización: carpetas, playlists, etiquetas

**`folders`**: `id INTEGER PK`, `parent_id INTEGER REFERENCES folders(id) ON DELETE RESTRICT`,
`name TEXT NOT NULL`, `path_rel TEXT NOT NULL`, `sort_order INTEGER DEFAULT 0`,
`created_at`, `updated_at`. `UNIQUE(parent_id,name)`, `UNIQUE(path_rel)`, `(parent_id)`.
Ciclos se previenen en el DAO (recorrido de ancestros dentro de la transacción) +
`CHECK(parent_id <> id)`; se prueba en §9 (T1/T2). `path_rel` siempre relativo (F0 `export.rs:3,131`).

**`folder_track`**: `folder_id → folders`, `track_id → tracks`, `position INTEGER`,
PK `(folder_id,track_id)`, índice `(track_id)`.

**`playlists`**: `playlist_id TEXT PK`, `title TEXT NOT NULL`, `description TEXT`,
`kind TEXT CHECK IN ('manual','smart','imported')`, `source_url TEXT`,
`source_ref_id → source_ref SET NULL`, `created_at`, `updated_at`, `deleted_at`.
Índice `(source_url)`, `(kind)`.

**`playlist_track`**: `playlist_id`, `track_id`, `position INTEGER NOT NULL`,
`original_position INTEGER NOT NULL`, `added_at INTEGER`, `added_by TEXT`,
PK `(playlist_id,track_id)`, `UNIQUE(playlist_id,position)`, índice `(track_id)`.

**`tags`**: `tag_id TEXT PK`, `namespace TEXT CHECK IN ('user','auto','source')`,
`label TEXT NOT NULL`, `color TEXT`, `UNIQUE(namespace,label)`.

**`track_tag`**: `track_id`, `tag_id`, `origin TEXT`, `confidence REAL`,
`assertion_id → field_assertion SET NULL`, `created_at`, PK `(track_id,tag_id)`,
índice `(tag_id)`.

**`smart_rules`**: `rule_id TEXT PK`, `playlist_id → playlists ON DELETE CASCADE`,
`field TEXT NOT NULL` (mismo whitelist + `duration_ms`,`completeness`),
`op TEXT CHECK IN ('eq','neq','gt','gte','lt','lte','between','contains','in','is_null')`,
`value_json TEXT NOT NULL`, `join TEXT CHECK IN ('AND','OR') DEFAULT 'AND'`,
`negate INTEGER DEFAULT 0`, `sort_order INTEGER NOT NULL`, `enabled INTEGER DEFAULT 1`.
Índice `(playlist_id,sort_order)`. Las smart playlists se resuelven con Drift
`where` compuesto; `playlists.kind='smart'` y una vista `v_playlist_members` las
une con las manuales. `smart_rules` nunca escribe en `playlist_track`.

### 2.3 Preparación: sets y marcadores

**`sets`**: `set_id TEXT PK`, `name TEXT NOT NULL`, `notes TEXT`,
`target_duration_ms INTEGER`, `created_at`, `updated_at`, `deleted_at`,
`export_path_rel TEXT`.

**`set_track`**: `set_id → sets`, `track_id → tracks`, `position INTEGER NOT NULL`,
`entry_ms INTEGER NOT NULL DEFAULT 0`, `exit_ms INTEGER`, `delta_bpm REAL`,
`camelot_from TEXT`, `camelot_to TEXT`, `compatibility INTEGER CHECK(-1..1)`,
`energy_from REAL CHECK(0..100)`, `energy_to REAL CHECK(0..100)`,
`transition_note TEXT`, `added_at INTEGER`; PK `(set_id,track_id)`,
`UNIQUE(set_id,position)`, índice `(track_id)`.
La curva de energía se deriva de `energy_from/energy_to` ordenados por `position`;
no se guarda un JSON duplicado.

**`markers`** (cues sobre onda): `marker_id TEXT PK`, `track_id → tracks`,
`slot INTEGER CHECK(slot BETWEEN 1 AND 4)`, `position_ms INTEGER NOT NULL`,
`label TEXT`, `hot_cue INTEGER DEFAULT 0`, `color TEXT`, `origin TEXT`,
`confidence REAL`, `assertion_id → field_assertion SET NULL`,
`peaks_ref TEXT` (referencia a caché de onda), `created_at`, `updated_at`.
Índice único parcial `(track_id,slot) WHERE slot IS NOT NULL` (vía `customStatement`);
índice `(track_id,position_ms)`. Marcadores libres (`slot NULL`) permitidos.

### 2.4 Trabajos, carátulas y completitud

**`jobs`**: `job_id TEXT PK`, `kind TEXT CHECK IN
('import','analyze','id3_write','sidecar_write','fts_reindex','smart_refresh','set_export','seed')`,
`status TEXT CHECK IN ('queued','running','done','failed','canceled')`,
`payload_json TEXT`, `progress REAL DEFAULT 0`, `attempt INTEGER DEFAULT 0`,
`max_attempts INTEGER DEFAULT 3`, `idempotency_key TEXT UNIQUE`,
`error TEXT`, `created_at`, `updated_at`, `finished_at`.
Índices `(status,created_at)`, `(kind)`, `(idempotency_key)`.

**`job_event`**: `event_id TEXT PK`, `job_id → jobs`, `level TEXT`, `message TEXT`,
`created_at`. Índice `(job_id,created_at)`.

**`cover_cache`**: `track_id PK → tracks`, `path_rel TEXT NOT NULL`,
`sha256 TEXT CHECK(length=64)`, `source TEXT CHECK IN
('mp3_embedded','file','generated','placeholder')`, `mime TEXT`, `width`, `height`,
`dominant_color INTEGER` (RGB empaquetado), `bytes BLOB`, `observed_at INTEGER`.
Sólo carátula local derivada del archivo (F0 `src/migrations/0001_init.up.sql:143-154`).

**`completeness_config`**: `field TEXT PK`, `weight INTEGER NOT NULL`,
`required INTEGER DEFAULT 0`. Pesos iniciales (suma 100):
`title/identity 10`, `source_ref 10`, `bpm 15`, `musical_key 15`, `energy 10`,
`marker 15`, `manual_tag 10`, `cover 10`, `duration_ms 5`.

**`v_track_completeness`** (vista derivada, no columna):
para cada track no borrado calcula
`score = Σ(weight × factor)` donde `factor = 1.0` si `origin='user'` o
`'source_canonical'`; `= confidence` si `origin='analysis'|'id3'|'youtube'`;
`= confidence × 0.5` si `origin='heuristic'`. Un campo ausente aporta 0.
`is_incomplete = score < configurable_threshold (70) OR
(required=1 AND (origin != 'user' AND confidence < 0.8))`.
Columnas: `track_id, score, missing_required, is_incomplete, computed_at`.
Índice materializado opcional `completeness_cache(track_id PK, score, is_incomplete,
computed_at)` refrescado por el job `fts_reindex`/`smart_refresh` y por
`completeness_dirty=1`. **«Por completar» = `is_incomplete=1`, ordenado por
`score ASC, updated_at DESC`**, priorizando `missing_required`.

### 2.5 FTS5 (tablas virtuales, creadas con `customStatement`)

```
CREATE VIRTUAL TABLE fts_track USING fts5(
  title, channel, tags, notes, path_rel,
  tokenize = 'unicode61 remove_diacritics 2');
CREATE VIRTUAL TABLE fts_track_trigram USING fts5(
  title, channel, tags, notes, path_rel,
  tokenize = 'trigram');
```

- `rowid` de FTS = `tracks.id` (interno). Sincronización: triggers
  `AFTER INSERT/UPDATE/DELETE ON tracks`, `track_tag`, `tags`, `field_assertion`
  ponen `tracks.fts_dirty=1`; el job `fts_reindex` borra+inserta por rowid en una
  sola transacción (`FTS5` no admite upsert) ambos índices.
- Consulta: `bm25(fts_track, 8.0, 4.0, 2.0, 1.0, 1.0)` (pesos de F0
  `src/db.rs:1798` con `path_rel` añadido); `trigram` como respaldo para substrings.
- Resultado siempre `source='local'` con `track_id` y `fetched_at=NULL`;
  los resultados online nunca escriben en FTS (F0
  `docs/MODELO_DATOS_PROPUESTO_2026-11-29.md:77-79`).

---

## 3. Migraciones `up/down` reversibles

- Usar `build.yaml` con `drift_dev.options.databases: {library_db: lib/db/database.dart}`,
  `schema_dir: drift_schemas/`, `test_dir: test/drift/`; `dart run drift_dev
  make-migrations` genera `database.steps.dart` y tests por versión
  (verificado en la doc oficial de drift, `https://drift.simonbinder.eu/migrations/`).
- `MigrationStrategy(onCreate: m.createAll() + customStatement(FTS/triggers),
  onUpgrade: stepByStep(...), beforeOpen: PRAGMAs)`.
- Drift **no ofrece downgrade automático**: se implementa `onDowngrade` explícito
  que aplica SQL de reversión guardado en `drift_schemas/<v>.down.sql`, con copia
  previa del archivo (`.bak.<version>`) y verificación de hash. Mismo nivel de
  disciplina que el motor (`src/db.rs:150-181`, `0001_init.down.sql:1-22`).

| Versión | `up` | `down` (sin pérdida de datos canónicos) |
|---|---|---|
| 1 | Tablas §2.1–2.5 + FTS5 + triggers + índices | `DROP` de vistas, triggers y tablas; FTS es derivado |
| 2 | `+ smart_rules, v_playlist_members` | `DROP VIEW`, `DROP TABLE smart_rules` |
| 3 | `+ sets, set_track, markers` | `DROP TABLE markers, set_track, sets` (datos exportados antes) |
| 4 | `+ completeness_config, v_track_completeness, completeness_cache` | `DROP VIEW`, `DROP TABLE` de cache/config |
| 5 | `+ cover_cache.dominant_color, idempotency_key` | `DROP COLUMN`/recrear tabla desde copia (SQLite ≥3.35; verificar) |

Regla: ninguna `down` toca `state.json`, el blob de prefs ni `index.sqlite3`;
el rollback operativo es borrar la BD de drift y dejar los blobs intactos.

---

## 4. Contrato de escritura (manual gana siempre)

`applyAssertion(input)` — **una transacción drift por campo**:

1. Validar `field ∈ whitelist`, `0 ≤ confidence ≤ 1`, `track_id` exists.
2. `origin='user'` → `confidence=1.0`; insertar aserción; marcar la anterior
   vigente `superseded=1`; actualizar `field_effective`; escribir
   `conflict_event(reason='manual_wins')` con el perdedor **conservado**;
   `user_edited_at=now`; `fts_dirty=1`; `completeness_dirty=1`.
3. `origin != 'user'` → insertar aserción (auditoría) **siempre**; si existe
   aserción `user` vigente para el campo, **no tocar `field_effective`**, emitir
   `conflict_event(reason='manual_wins', resolved='kept_manual')` y devolver
   `suggestion` con `confidence` para que la UI ofrezca «Aplicar» (acción humana).
4. Sin manual vigente: precedencia
   `user(0) < source_canonical(1) < analysis(2, con confidence ≥ 0.8) <
   id3(3) < youtube(4) < heuristic(5)`; `analysis` con `confidence < 0.8` se
   degrada a prioridad 4 (`reason='low_confidence_demoted'`); desempate
   `observed_at DESC`. Perdedor → `superseded=1` + `conflict_event`.
5. Idempotencia por `assertion_id` determinista: reintentos de `jobs` no duplican.
6. Cues/notes son dominio usuario: el análisis nunca las reemplaza
   (F0 `0001_init.up.sql:163-164`, `db.rs:2571-2604`).
7. Cero escrituras en `field_effective` fuera de esta función (DAO `@transaction`).

---

## 5. Seed desde el blob actual, sin cutover

Fuentes de sólo lectura: `state.json` (`src/store.rs:604,259-267`),
`juicy_local_library_v1` (`local_library.dart:7`) y sidecars `*.info.json` /
`*.analysis.json` del `out_dir`. El espejo `index.sqlite3` del motor **no se
escribe ni se conmuta** (`mirror_state.mode='shadow'` se deja igual).

1. **Snapshot**: copiar ambos blobs + sidecars a
   `<support>/juicy-crush/backups/<timestamp>/`, calcular SHA-256 y manifest.
   Abortar si el hash no coincide al recalcular.
2. **Crear BD drift vacía** (v1) en ruta distinta a la del motor; `device_sync_state`
   queda en `mode='shadow'` con las rutas y hashes de origen.
3. **Seed idempotente** en una sola transacción, con `batch()` de drift:
   - `state.json.playlists[].tracks[]` → `tracks` + `source_ref` + `playlist_track`
     (`track_id` estable = `StoredTrack.id`, F0 `src/store.rs:143-179`).
   - Campos DJ (`bpm,musical_key,genre,notes,tags,cue_points`) → `field_assertion`
     con `origin='user', confidence=1.0` **sólo si el valor no es nulo**;
     `auto_tags` → `origin='youtube'|'heuristic'` con `confidence=0.4`.
   - Sidecars de análisis → `origin='analysis'` con su `confidence`
     (`src/analysis.rs:129,148`). ID3 → `origin='id3', confidence=0.5`
     (F0 `src/export.rs:1527-1541`). Si el campo ya es `user`, aplicar la regla
     del paso 3 de §4.
   - `local_library` playlists → `playlists(kind='imported')` + tracks;
     dedupe por `source_ref(kind,native_id)`.
   - Carpetas: derivar del `path_rel` de los MP3; crear Jerarquía en `folders`.
   - `seed_map(old_id,new_id,source)` persistida para repetir sin duplicar.
4. **Reconstruir FTS** (`fts_reindex`) y `completeness_cache` en el mismo job.
5. **Verificar**: conteos por tabla vs manifest, `SUM` de assertions por campo,
   checksum de los blobs antes/después, 0 secretos en `raw_json`.
6. **Shadow ≥7 días** (F0 `docs/MODELO_DATOS_PROPUESTO_2026-11-29.md:109-113`):
   la app lee de drift, el motor sigue dueño de `state.json`. Escrituras del
   usuario → drift (write-ahead) + PATCH encolado al motor. Comparar respuestas
   drift vs motor; cualquier divergencia => `conflict_event` + reporte.
7. **Rollback**: borrar `library.sqlite3` (+ `-wal`/`-shm`) y dejar blobs y
   espejo intactos; el `PATCH` encolado se cancela por `idempotency_key`.

---

## 6. Tags en archivo y sidecars: backup atómico y verificación

- **Leer**: `ffprobe`/ID3 de `path_rel` como en F0 `src/export.rs:160-224`;
  importar como aserción `origin='id3', confidence≤0.5` (nunca sobreescribe manual).
- **Escribir**: job `id3_write` con `idempotency_key`; copia de seguridad del MP3
  a `<name>.juicy-bak.mp3` + SHA-256; escribir en temporal
  `.{stem}.juicy-write.mp3` y `fs::rename` atómico (patrón F0 `src/export.rs:332-346`).
  Sidecar `*.info.json` con el mismo patrón temporal+rename (F0 `export.rs:428`
  hacía `write` directo: corregir).
- **Verificar**: re-leer tags del archivo y comparar campo por campo; recalcular
  SHA-256 y actualizar `source_ref.sha256`/`cover_cache.sha256` (el hash del MP3
  cambia al escribir tags); regenerar `integrity.json`
  (F0 `src/integrity.rs:30-83`). Si la verificación falla → restaurar desde
  `.juicy-bak.mp3`, marcar job `failed` con error en lenguaje humano; **nunca**
  borrar el original.
- Exportación portable: `playlist.json`/`.m3u8` con rutas relativas, sin secretos
  en `raw_json` (F0 `export.rs:3,90-97,350-489`).

---

## 7. API de lotes y deshacer atómico

- `db.batch.upsert(ids, patch, origin='user') → batchId`: **una transacción**;
  por cada id se llama internamente a `applyAssertion`; `undo_log` guarda la
  inversa: `(batch_id, seq, track_id, field, previous_assertion_id,
  previous_value_json, new_assertion_id)`.
- `db.batch.setTags(ids, tags)`, `db.batch.applyAnalysis(items)` (confidence por
  campo), `db.batch.moveToFolder(ids, folderId)`, `db.batch.addToSet(ids, setId)`
  — todos con el mismo `batch_id` y la misma semántica.
- `db.undo.byBatch(batchId)` y `db.undo.last(n)`: transacción que marca
  `superseded=1` las aserciones nuevas, restaura `field_effective` desde
  `previous_value_json`, recalcula `fts_dirty`/`completeness_dirty` y escribe un
  `undo_event`. **Sólo operaciones `origin='user'`** son deshacibles; un lote que
  mezcle orígenes se rechaza (`BLOCK`) o se escala.
- `undo_log` y `undo_event` son append-only y sobreviven a `down` de vistas.
- Criterio: si falla cualquier fila del lote, `rollback` completo y la UI
  muestra un banner inline; nunca guardado parcial.

---

## 8. Definición operativa de «Por completar»

```
score(t) = Σ_field weight_field × factor(origin, confidence)
factor = 1.0 si origin ∈ {user, source_canonical}
       = confidence si origin ∈ {analysis, id3, youtube}
       = confidence × 0.5 si origin = heuristic
       = 0 si no hay aserción vigente
is_incomplete = score < 70
             OR ∃ campo required (bpm, musical_key, marker) con
                origin ≠ user y confidence < 0.8
```

- Vista `v_track_completeness` (§2.4) es la **única** fuente de la segmentación;
  la UI ordena `missing_required DESC, score ASC, updated_at DESC`.
- Cada chip muestra `origin` + `confidence` (ej. «BPM 126 · análisis 0.72»).
- Los valores analíticos cuentan fraccionalmente: una pista con BPM/key
  analizados a 0.7 **sí** aparece en «Por completar» hasta confirmación manual.

---

## 9. Criterios de prueba (gates F1)

| # | Prueba | Criterio de aceptación |
|---|---|---|
| T1 | Migraciones drift generadas (`make-migrations`) up 1→5 y down 5→1 con datos semilla | 0 pérdida de tablas canónicas; hash del manifest igual; tests auto-generados en verde |
| T2 | Seed doble (idempotencia) desde fixture `state.json`+prefs | mismos conteos, 0 duplicados por `(kind,native_id)`, `seed_map` estable |
| T3 | Manual nunca sobrescrito: analysis/id3/sync sobre campo `user` | `field_effective` inmutable; perdedor en `field_assertion(superseded=1)` y `conflict_event` |
| T4 | Confianza baja: analysis 0.7 vs id3 0.5 sin manual | gana id3 por degradación; `reason='low_confidence_demoted'` |
| T5 | FTS5: `cafe`≈`café`, `vert`⊂`vertigo`, pesos title>channel>tags>notes | recall top-5 ≥95 % sobre fixture etiquetado; 0 resultados online en FTS |
| T6 | Reindex por `fts_dirty` tras cambiar tags/notes | índice coherente en <1 s para 10 k pistas |
| T7 | Lote 100 tracks + undo | atómico; `undo.byBatch` restaura byte-a-byte el estado previo; fallo de 1 fila => rollback total |
| T8 | ID3/sidecar con backup atómico | `.juicy-bak.mp3` + hash; verificación fallida restaura original; 0 segmentos truncados |
| T9 | Completitud con fixture conocido | scores esperados exactos; «Por completar» respeta umbral 70 y required |
| T10 | Sin secretos / sin cutover | 0 credenciales en `raw_json`; `device_sync_state.mode='shadow'`; `index.sqlite3` sin escribir |
| T11 | Búsqueda p95 sobre 10 k pistas | <200 ms (meta de F0), sin regresiones en reproducción |
| T12 | QA en dispositivo | pendiente: GitHub Actions bloqueado por facturación (F0 `docs/f0/BRIEF.md:92-94`) → requiere humano |

KPI: 100 % de campos efectivos con `origin`/`confidence`; 0 sobrescrituras de
manual; 0 ediciones perdidas al cerrar; 100 % de operaciones de lote deshacibles;
checksums antes/después de seed y export iguales.

---

## 10. Veredicto F1

**APROBAR_CONDICIONADO.** El esquema, el contrato de escritura, el seed sin
cutover, el backup atómico y las pruebas están especificados y son verificables;
se aprueba el diseño para implementación **sujeto a**:

1. **F1-1**: confirmar en dispositivo que la build de `sqlite3` incluye FTS5 con
   `unicode61 remove_diacritics 2` y `trigram` (Android ARM64 y escritorio).
2. **F1-2**: no activar `mode='cutover'` ni escribir `state.json`/`index.sqlite3`
   sin aprobación humana; shadow ≥7 días con comparación de lecturas.
3. **F1-3**: definir y acordar el contrato de API (`energy`, `cue_points` en
   `track_value`, hoy ausentes en `src/http.rs:1144-1166`) antes de activar
   filtros y completitud en la UI.
4. **F1-4**: QA en dispositivo / CI desbloqueado por humano (T12).
5. **F1-5**: verificar en implementación que `onDowngrade` + `drift_schemas/*.down.sql`
   pasan T1; drift no provee downgrade automático.

Sin estas condiciones el riesgo es construir una BD impecable que, como en F0,
no reciba los campos que la UI necesita.
