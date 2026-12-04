# F2 wave 1 · Agente 4 (Datos) — implementación de la BD local

Fecha: 2026-12-01. Autorización: «Continue» del usuario tras F1 (`D-F2-00`).
Contrato: `docs/f1/04-esquema-drift.md`, `docs/f1/CONSOLIDACION.md` y
`DECISIONS.md` (`D-F1-13`, `D-F1-15`, `D-F2-05`). **Sin commit ni push.**

## 1. Alcance y archivos creados

Propietario exclusivo respetado: `app/pubspec.yaml`, `app/build.yaml`,
`app/lib/data/**`, `app/test/data/**`, este documento. No se editaron
`app/lib/app_state.dart`, pantallas ni `src/**`. Efecto colateral esperado de
`flutter pub get`: `app/pubspec.lock` (registro de dependencias).

| Archivo | Contenido |
|---|---|
| `app/pubspec.yaml` | drift 2.35.4, drift_flutter 0.3.1, sqlite3_flutter_libs 0.6.0+eol, crypto 3.0.x; dev: drift_dev 2.35.3, build_runner 2.17.1 |
| `app/build.yaml` | builder `drift_dev` → `lib/data/db/database.dart`; `schema_dir: lib/data/drift_schemas/`; `test_dir: test/data/drift/` |
| `app/lib/data/db/tables.dart` | 26 tablas v1 (incluye `downloaded_file`, `undo_log`, `undo_event`, `batch_log`, `seed_map`, `device_sync_state`) |
| `app/lib/data/db/database.dart` | `LocalDatabase` (`schemaVersion=1`), `LocalDatabase.forApp()`, PRAGMAs, `MigrationStrategy`, `dropSchema()` |
| `app/lib/data/db/database.g.dart` | código generado por drift (823 KB, no editado a mano) |
| `app/lib/data/db/schema.dart` | índices, FTS5 (unicode61 + trigram), triggers de `fts_dirty`, vista `v_track_completeness`, semilla de config y SQL `down` |
| `app/lib/data/drift_schemas/library_db/drift_schema_v1.json` | snapshot v1 generado por `drift_dev make-migrations` |
| `app/lib/data/models.dart` | tipos públicos (`AssertionInput`, `AssertionOutcome`, `BatchOutcome`, `SeedSources`, `SeedReport`, `SearchHit`, `CompletenessRow`, `DownloadedInput`, …) |
| `app/lib/data/assertions.dart` | `applyAssertionInTx`: una transacción por campo, `origin=user` gana siempre, idempotencia por hash |
| `app/lib/data/batches.dart` | lotes atómicos + `undo_log` por lote + `undoByBatch`/`undoLast` |
| `app/lib/data/search.dart` | `reindexFts`, `searchFts`, `incompleteTracks`, `completenessOf`, `markDownloaded`/`downloadedOf` |
| `app/lib/data/seed.dart` | seed idempotente desde `state.json` + `juicy_local_library_v1` + sidecars; carpetas jerárquicas |
| `app/lib/data/api.dart` | fachada `LocalDataApi` para los agentes 7 y 10 |
| `app/lib/data/data.dart` | barrel público |
| `app/test/data/support.dart`, `database_test.dart`, `seed_test.dart` | 13 pruebas (T1–T7, T9, T10, idempotencia, D-F1-15, carpetas) |

Ruta de la BD en la app: `<applicationSupportDirectory>/juicy-crush/library.sqlite3`,
abierta en background con `drift_flutter`. `beforeOpen` aplica
`foreign_keys=ON`, `busy_timeout=5000` y `journal_mode=WAL`.

## 2. API pública para wave 2

Importar `package:juicy_crush_app/data/data.dart`. Punto de entrada:
`LocalDataApi(LocalDatabase)`; también se exponen las funciones sueltas.

### Agente 7 (búsqueda / organización)
- `Future<List<SearchHit>> search(String query, {int limit = 20})` — FTS5 dual.
  `SearchHit.score` es **bm25 crudo (negativo; menor = mejor)**; `source` siempre
  `'local'` y `fetchedAt == null`; `index` es `unicode61` o `trigram`.
- `Future<int> reindexFts()` — borra + reinserta ambos índices por
  `tracks.id` (rowid interno) en una transacción; devuelve el nº de filas.
- `Future<BatchOutcome> batchSetTags({trackIds, tags, origin = 'user'})`
- `Future<BatchOutcome> batchMoveToFolder({trackIds, folderId})`
- `Future<int> ensureFolderPath(String pathRel, {int? now})` — jerarquía
  relativa, devuelve el id de la hoja; bloquea ciclos.
- `Future<void> markDownloaded(DownloadedInput)` /
  `Future<DownloadedFileData?> downloadedOf(String trackId)` — señal durable
  `ready` / `source.localMissing` (D-F1-15).
- `Future<AssertionOutcome> applyAssertion(AssertionInput)` y
  `batchUpsert(...)`, `undoByBatch`, `undoLast`.

### Agente 10 (estado / errores / «Por completar»)
- `Future<List<CompletenessRow>> incompleteTracks({int limit = 200})` — lee
  **sólo** `v_track_completeness`, orden `missing_required DESC, score ASC,
  computed_at DESC`. `CompletenessRow` expone `score`, `missingRequired`,
  `isIncomplete`, `computedAt`.
- `Future<CompletenessRow?> completenessOf(String trackId)`
- `Future<void> refreshCompleteness()` (limpia `completeness_dirty`; la vista se
  calcula en lectura, sin caché duplicada).
- `Future<UndoOutcome> undoByBatch(String batchId)` /
  `Future<List<UndoOutcome>> undoLast(int n)` — para banners inline de
  «deshacer»; `blockedReason='non_user_or_mixed'` en lotes analíticos.
- `Future<SeedReport> seed(SeedSources)` — `SeedReport.mode` siempre `'shadow'`.

Contrato de escritura: `AssertionInput(trackId, field, value, origin,
confidence, observedAt, deviceId?, baseVersion?, assertionId?)`. `field` está
en la whitelist; `origin` en los seis valores permitidos; `confidence ∈ [0,1]`.
`origin='user'` fuerza `confidence=1.0`, actualiza `user_edited_at`, escribe
`conflict_event(reason='manual_wins')` y conserva el perdedor en
`field_assertion(superseded=1)`. Si el campo es `notes`/`cue_points`, el análisis
nunca sustituye al usuario. `analysis` con confianza < 0.8 se degrada a la
prioridad de `youtube` (`low_confidence_demoted`). Reintentos con el mismo
`assertion_id` devuelven `reason='duplicate'` sin duplicar filas.

## 3. Comandos ejecutados y resultado

| Comando | Resultado |
|---|---|
| `flutter pub get` | 37 dependencias resueltas; drift 2.35.4, drift_dev 2.35.3, drift_flutter 0.3.1, sqlite3 3.5.2, sqlite3_flutter_libs 0.6.0+eol |
| `dart run build_runner build --delete-conflicting-outputs` | **éxito**; generates `database.g.dart` (la opción `--delete-conflicting-outputs` aparece como obsoleta en build_runner 2.17.1). Última pasada: 117 salidas, warning aislado de `test/design/support.dart` (otro agente) |
| `dart run drift_dev make-migrations` | **éxito**; `lib/data/drift_schemas/library_db/drift_schema_v1.json` creado; en la segunda pasada no hubo cambios de esquema Dart |
| `dart analyze lib/data test/data` | **0 issues** |
| `flutter analyze` (global) | 9 issues: 1 de mis archivos corregido (`i` no usado en `seed.dart`); los 8 restantes pertenecen a cambios paralelos de otros agentes (`lib/api.dart`, `test/design/**`) |
| `flutter test test/data` | **13/13 en verde**: T3, T4, T5, T6, T7 (incluye rollback total), T9, T10, idempotencia, doble seed, `downloaded_file`, carpetas y reversión `dropSchema` |

Nota de migrate: drift 2.35 no expone `onDowngrade`; los downgrades llegan al
mismo `onUpgrade(m, from, to)` con `from > to`. Como `schemaVersion` debe ser
positivo (no admite 0), la reversión total v1→0 se ofrece como función explícita
`dropSchema(db)` y se prueba contra un archivo temporal sin tocar los blobs.
Esto cubre la intención de F1-5 y queda registrado para reauditoría.

## 4. Condiciones que quedan para activación

- **F1-1 (ABIERTA):** FTS5 con `unicode61 remove_diacritics 2` y `trigram` está
  verificado **en escritorio/Linux** por T5/T10 (DDL y consultas reales sobre
  `libsqlite3.so.0`). Falta verificar en **Android ARM64** con la build de
  sqlite3 embebida antes de activar la búsqueda local en el dispositivo.
  `sqlite3_flutter_libs 0.6.0+eol` es un *shim* sin código (su README lo indica):
  el motor nativo lo aporta `sqlite3` 3.5.2. No se activó cutover ni QA en
  dispositivo (`D-F0-15`).
- **F1-3 (ABIERTA):** `energy`/`cue_points` siguen ausentes en `track_value`
  (`src/http.rs:1144-1166`). El esquema ya tiene columnas/aserciones para ambos,
  pero los filtros y «Por completar» **no se activan en UI** hasta que el
  contrato de API se acuerde e implemente en el motor.
- **F1-2 (CUMPLIDA en código):** `device_sync_state.mode='shadow'`; ni
  `state.json`, ni prefs, ni `index.sqlite3` se escriben. El seed recibe los
  blobs como datos de entrada y no los modifica; T10 lo verifica.
- **F1-4 / T12 (HUMANO):** CI de Flutter y QA en dispositivo siguen bloqueados.
- **G1–G5 / D-F0-13:** el veto de seguridad no se levanta aquí; corresponde al
  agente 12 tras reauditoría.

## 5. Estado de licencias (evidencia local, 2026-12-01)

Licencia leída del archivo `LICENSE` en `~/.pub-cache/hosted/pub.dev/`:

| Paquete | Versión | Licencia |
|---|---|---|
| drift | 2.35.4 | MIT (Copyright 2021 Simon Binder) |
| drift_dev | 2.35.3 | MIT |
| drift_flutter | 0.3.1 | MIT |
| sqlite3 | 3.5.2 | MIT |
| sqlite3_flutter_libs | 0.6.0+eol | MIT (paquete *no-op* de compatibilidad) |
| crypto | 3.0.8 | BSD-3-Clause |
| build_runner | 2.17.1 | BSD-3-Clause |

Los datos de pub.dev son externos y no confiables (L-5/S-15): se citan con
fecha de corte y sin `source_id` normativo. La verificación definitiva de
licencias/integridad para `D-F0-06`/`D-F1-17` sigue siendo competencia humana y
del agente 12; este informe aporta la evidencia local verificada, no un dictamen
legal.

## 6. Límites

No se ejecutó gasto, push, merge, activación de cutover ni escritura sobre
datos reales del usuario. No se crearon secretos ni se leyó ninguna credencial
(S-1/S-2). Todo el código generado y las pruebas quedan dentro de las rutas
autorizadas.
