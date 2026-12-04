# F0 · Agente 4 (Datos local-first) — verificación H7/H8/H9 y esquema objetivo

Fecha de lectura: 2026-12-01. Alcance: `src/db.rs`, `src/store.rs`, `src/model.rs`,
`src/integrity.rs`, `src/export.rs`, `src/http.rs`, `src/migrations/*.sql`,
`app/lib/**`, `app/pubspec.yaml`, `app/pubspec.lock`, `Cargo.toml`,
`.github/workflows/release.yml`, `docs/MODELO_DATOS_PROPUESTO_2026-11-29.md` y
`docs/f0/BRIEF.md`. **No se modificó código.** Los docs se usaron como insumo,
siempre contrastados con el código. Hecho = leído hoy; inferencia = interpretación.

## Veredictos

| Hipótesis | Veredicto | Una línea |
|---|---|---|
| H7 | **CONFIRMADA (matizada)** | La edición va por `PATCH /tracks/{id}`; el único guardado local en la app es un blob JSON en `shared_preferences`, y **sólo** en el `catch` de error. No hay escritura local anticipada ni sidecar automático. |
| H8 | **CONFIRMADA (matizada)** | La app no tiene BD (ni paquete ni import). Existe SQLite en el motor Rust, pero es un espejo durmiente, se compila fuera en Android y la búsqueda HTTP no lo consulta. FTS5 existe, sin consumidor en producción. |
| H9 | **REFUTADA en parte / CONFIRMADA en parte** | Sí hay filtros BPM/key/energía/género/etiquetas (`filter_sheet.dart`); **no** hay edición por lotes ni medida de completitud. El filtro de energía además es inoperante por contrato de API. |

---

## H7 — ¿Dónde se guarda realmente la metadata editada?

**Hecho — call sites de edición (una pista por llamada):**

- `app/lib/widgets/track_editor_sheet.dart:173-186` construye el patch con
  `title`, `bpm`, `musical_key` (vía `buildDetailsPatch`, `track_edits.dart:15-24`),
  `genre`, `notes`, `cue_points` y llama `await widget.api.updateTrack(id, patch)`.
- `app/lib/screens/now_playing_screen.dart:580-583` guarda cues sueltos con
  `api.updateTrack(_id, {'cue_points': ...})`; `:629-632` guarda BPM/key con
  `buildDetailsPatch(bpm: bpm, key: key)`.
- `app/lib/screens/library_screen.dart:1719` guarda etiquetas con
  `api.setTags(id, tags)` (un solo `id`).

**Hecho — destino primario (servidor/motor embebido):**

- `app/lib/api.dart:172-190`: `updateTrack` hace `http.patch(
  _uri('/tracks/${Uri.encodeComponent(id)}'), ...).timeout(12 s)` en `:177-181`.
- `app/lib/api.dart:376-390`: `setTags` hace `http.put('/tracks/{id}/tags')`.
- Servidor: `src/http.rs:274` registra `PATCH /tracks/{id}`; handler
  `src/http.rs:1381-1406` llama `st.store.update_track_meta(&id, patch)`.
- `src/store.rs:326-388` muta el snapshot en memoria (bpm `:354-356`, key
  `:357-359`, genre `:360-362`, notes `:363-365`, tags `:366-373`, cues `:377-379`)
  y `src/store.rs:259-267` lo persiste con `tokio::fs::write(path, json)` en
  `state.json` (ruta `src/store.rs:604` = `~/.local/share/juicy-crush/state.json`).
  **Ese `write` no es atómico** (sin temporal+rename); un corte puede dejar JSON truncado.
- El `PATCH` **no** graba aserciones de procedencia ni sidecar/ID3:
  `update_track_meta` no llama a `record_assertion` (comparar `src/db.rs:565-588`).

**Hecho — destino local de fallback (SharedPreferences, no SQLite):**

- `app/lib/api.dart:186-189`: ante **cualquier** excepción o status ≠ 200,
  `await _local.patchTrack(id, patch)`; equivalente en `:387-389` para tags.
- `app/lib/local_library.dart:7` clave `juicy_local_library_v1`; `:57-77` fusiona
  el patch dentro de `playlists[].tracks[]`; `:20-23` escribe
  `prefs.setString(_key, jsonEncode(data))` y está `await`eado.
- Por tanto: **supervivencia al cierre = SÍ** en el fallback (await de
  SharedPreferences) y en el camino normal (state.json del motor).
  **Persistencia local instantánea = NO**: la app nunca escribe local antes de
  intentar red; en éxito, la copia en memoria del editor (`track_editor_sheet.dart:188-194`)
  se pasa a `onSaved` pero no vuelve a SharedPreferences. Si el usuario cierra la
  app durante el timeout de 12 s, la edición puede perderse.

**Hecho — sidecar: sólo exportación explícita, nunca en la edición:**

- `src/http.rs:280` expone `POST /tracks/{id}/metadata/export`; handler
  `src/http.rs:2780-2847` construye `Id3WriteTags` y llama
  `export::write_id3` en `spawn_blocking`.
- `src/export.rs:282-346`: `write_id3` escribe en temporal
  `.{stem}.juicy-write.mp3` (`:332`) y hace `fs::rename` atómico (`:346`).
- `src/export.rs:350-489`: `write_playlist_files` escribe `*.info.json`,
  `playlist.json` y `playlist.m3u8` con `tokio::fs::write` directo (`:428`,`:465`,`:489`).
- `src/integrity.rs:30-83` calcula SHA-256 y escribe `integrity.json` sin temporal.

**Conclusión H7:** PATCH al servidor/motor = fuente de guardado real. SQLite local
en la app = NO. shared_preferences = SÍ, pero como red de seguridad ante error,
no como primera escritura. Sidecar/ID3 = NO en el flujo de edición.

---

## H8 — ¿BD local en la app, paquete, quién consulta FTS5?

**Hecho — app Flutter:**

- `app/pubspec.yaml:30-45` declara `http`, `flutter_secure_storage`, `file_picker`,
  `path_provider`, `share_plus`, `just_audio`, `audio_service`,
  `youtube_explode_dart`, `shared_preferences: ^2.5.6` (`:45`). **Ningún paquete de BD.**
- Búsqueda en `app/lib/**` de `import ... sqlite|drift|sqflite|hive|isar`: **0 resultados**.
- `app/pubspec.lock:704-711` contiene `sqflite 2.4.6` como `dependency: transitive`,
  pero no hay `import` en Dart: es huella del lockfile, no una BD en uso.
- Único persistente en la app: `LocalLibrary` (SharedPreferences JSON,
  `local_library.dart:3,7,10-22`) y archivos MP3 en
  `.../juicy-crush/offline` (`api.dart:394-410`, `local_audio.dart:254-262`).
- Búsqueda offline de la app = escaneo lineal sobre ese JSON: `api.dart:324-348`.

**Hecho — BD del backend (Rust, distinta):**

- `Cargo.toml:36` `sqlx` opcional; feature `sqlite` en `Cargo.toml:15`, activa por
  defecto en `:11`; `src/store.rs:7-25` la declara tras `#[cfg(feature = "sqlite")]`.
- `.github/workflows/release.yml:74` compila Android con
  `cargo build --target aarch64-linux-android --no-default-features` →
  **el motor embebido en Android no contiene SQLite** (coherente con
  `docs/ESTADO_QA_DISPOSITIVO.md:19`).
- Ruta `src/db.rs:59-61`: `<library_root>/.juicy-crush/index.sqlite3`. Modo
  `shadow` en `src/migrations/0001_init.up.sql:243-255`; cabecera
  `src/db.rs:1-4` lo declara índice, no fuente de verdad.
- **No está cableada al serve**: no hay `init_db(`/`open_db(` en `src/http.rs`
  ni en el cuerpo de `src/store.rs` (sólo el `pub use` de `:9-25`); todos los
  endpoints leen `st.store.snapshot()`, p. ej. `src/http.rs:2240`. En práctica
  la BD sólo se abre en los tests de `src/db.rs` (`db.rs:2038-2058`).

**Hecho — FTS5:**

- `src/migrations/0002_fts.up.sql:8-22` crea `fts_track` (`unicode61
  remove_diacritics 2`) y `fts_track_trigram` (`trigram`); ambas derivadas.
- `src/db.rs:1718-1760` reindexa; `src/db.rs:1792-1830` consulta con
  `bm25(fts_track, 8.0, 4.0, 2.0, 1.0)` + `MATCH`. Re-exportada en
  `src/store.rs:11`. **Sin llamador en producción**: el único consumo está en
  tests (`src/db.rs:2272-2287`, `:2318-2322`).
- El endpoint `GET /search` (`src/http.rs:2238-2317`) hace `contains()` lineal
  sobre el snapshot (`:2247-2288`), **no FTS5**. En fallo, la app también hace
  `contains()` lineal (`api.dart:328-347`).

**Opciones (licencias verificadas en pub.dev el 2026-12-01, dato externo no
confiable L-5; sin `source_id` normativo):**

| Opción | Licencia | Coste / riesgo | Encaje |
|---|---|---|---|
| `sqflite 2.4.6` | BSD-2-Clause | Nativo Android/iOS/macOS; Windows/Linux exige `sqflite_common_ffi`, web experimental. Ya en lockfile como transitiva, habría que declararla. SQL crudo, migraciones manuales `onUpgrade`. | Mínimo si se quiere sólo FTS5 rápido. |
| `drift 2.35.4` | MIT | Generación de código, más dependencias (`sqlite3`, `build_runner`); da tipos, DAOs, transacciones, migraciones y streams reactivos. | **Recomendado** para provenencia por campo + lotes; menos errores de esquema. |
| `sqlite3` + `sqflite_common_ffi` | BSD-3-Clause / BSD-2-Clause (inferencia: no verificado hoy) | SQLite embebido igual en todas las plataformas; abre la puerta a FTS5 `trigram` uniforme. Más trabajo de arranque. | Alternativa si se quiere paridad Android/iOS/desktop. |

Nota: soporte iOS del motor embebido ya está descartado (`local_engine.dart:16-18`);
eso reduce el coste de `sqflite_common_ffi` a desktop.

---

## H9 — Lotes, filtros y completitud

**Filtros — SÍ existen (refuta el sub-claim):**

- `app/lib/widgets/filter_sheet.dart:13-24` enumera criterios `bpm`, `key`,
  `energy`, `tags`, `duration`, `downloaded`, `unanalyzed`, `withCues`,
  `minCues`, `origin`; estado en `:38-67`; chips activos en `:150-187`.
- Aplicación real en `:348-410`: BPM `:373-378`, key `:379-383` (Camelot),
  energía `:393-398`, tags `:399-405`. Consulta estructurada `bpm:124-128
  key:8A tag:house descargada cues:>=2` en `:413-500`.
- Usado por biblioteca (`library_screen.dart:675-713`, `:798-806`) y búsqueda
  (`search_screen.dart:145-239`).

**Defecto crítico del filtro de energía:** `track['energy']` se lee en
`filter_sheet.dart:393`, pero `track_value` (`src/http.rs:1144-1166`) **no emite
`energy`** y `StoredTrack` (`src/store.rs:143-179`) **no tiene campo `energy`**.
La energía se calcula en `src/analysis.rs:129,148` y se guarda en sidecar
(`analysis_result` en SQL, `src/migrations/0001_init.up.sql:124-140`), pero
`src/http.rs` no contiene la cadena `energy` en ninguna línea. Con
`minEnergy > 0`, `filter_sheet.dart:394-397` descarta **el 100 %** de las pistas.

**Lotes — NO existen (confirma):**

- No hay `batch`, `bulk`, `lote` ni selección múltiple en `app/lib/**` (búsqueda
  exhaustiva; los únicos hits son textos de error «No se pudo completar…»).
- `api.updateTrack` toma un solo `id` (`api.dart:172-175`); `setTags`, uno
  (`api.dart:376`); el editor actúa sobre `widget.track`
  (`track_editor_sheet.dart:150-186`). El único método con lista es
  `refreshMetrics({List<String>? ids})` (`api.dart:204-217`) y no edita metadata.
- Cuantificación: editar N pistas = N peticiones HTTP secuenciales de hasta
  12 s cada una (`api.dart:181`); 0 endpoints de bulk; 0 barra de acciones
  múltiples; 0 operación atómica.

**Completitud — NO existe como medida (confirma):**

- No hay campo ni porcentaje de completitud en `StoredTrack`
  (`src/store.rs:143-179`), en `track_value` (`src/http.rs:1144-1166`) ni en la
  app (0 hits de `complet` aparte de mensajes de error).
- Sustitutos débiles: filtro booleano `unanalyzed` (`filter_sheet.dart:41,367-370`)
  y chips informativos BPM/key/cues en `library_screen.dart:1894-1904`. No hay
  pantalla «Por completar», ni KPI, ni ponderación por campo.

---

## Esquema actual y brecha frente al modelo objetivo

**Tablas/campos reales en el espejo SQLite** (`src/migrations/0001_init.up.sql`):
`track(6-24)`, `source_ref(26-49)`, `playlist(51-59)`, `playlist_track(61-69)`,
`sync_state(71-78)`, `downloaded_file(80-93)`, `metrics_snapshot(95-122)`,
`analysis_result(124-141)`, `cover_art(145-154)`, `cue_point(156-166)`,
`tag`/`track_tag(168-182)`, `play_event(184-193)`, `recommendation(195-206)`,
`field_assertion(210-226)`, `conflict_event(228-241)`, `mirror_state(246-255)`;
FTS en `0002_fts.up.sql:8-22`. Coincide casi 1:1 con el modelo propuesto
(`docs/MODELO_DATOS_PROPUESTO_2026-11-29.md:18-34`).

**Pero la fuente operativa es el snapshot JSON** (`StoredTrack`,
`src/store.rs:143-179`): `id,title,url,channel,duration_secs,bpm,musical_key,
genre,notes,tags,cue_points,lyrics,published_at,auto_tags,metrics,metrics_history`.
`src/model.rs:24-35` (`Track`) ni siquiera tiene BPM/key/cues.

**Lo que falta frente al objetivo:**

1. **Procedencia y confianza POR CAMPO en el flujo de edición**: el esquema SQL
   la tiene (`field_assertion`, `conflict_event`; precedencia en
   `src/db.rs:427-431`, `ANALYSIS_CONFIDENCE_THRESHOLD=0.8` en `:26`), pero el
   `PATCH` actual no la escribe (`store.rs:326-388`). En la app, cero rastro de
   `origin`/`confidence`: `updateTrack` envía valores planos (`api.dart:177-180`).
2. **Marcadores sobre onda**: `cue_point` tiene `position_ms,label,hot_cue,color,origin`
   (`0001_init.up.sql:156-166`) y la app calcula 4 slots
   (`track_edits.dart:43-61`), pero `track_value` no devuelve `cue_points`, no hay
   picos/waveform en el payload y el color se envía `null` (`track_edits.dart:57`).
3. **Energía**: existe en `analysis_result.energy` y en `analysis.rs`, pero no
   llega a la app (ver H9). Falta nivel 0..100 derivado y con `confidence`.
4. **Color**: `cover_art` es carátula, no color de mezcla; `cue_point.color` es
   libre; no hay color por pista ni paleta Camelot calculada.
5. **Compatibilidad**: `keysCompatible` existe en el cliente
   (`filter_sheet.dart:379-382`, tabla Camelot `:340-343`) y en recomendaciones
   (`src/recommend.rs:343`), pero no hay campo persistido ni regla compartida.
6. **Sets**: no hay entidad `set`/`set_track` ni transiciones, curva de energía,
   puntos entrada/salida ni exportación de sets. Sólo `playlist`/`playlist_track`
   (`0001_init.up.sql:51-69`), que es una lista, no una línea de tiempo.
7. **Búsqueda indexada efectiva**: FTS5 está creado pero sin uso; hace falta
   cablearlo al endpoint y a la app (H8).

**Migraciones reversibles propuestas (incremental sobre v2; `CURRENT_SCHEMA_VERSION=2`
en `src/db.rs:29`, `migrate_up/down` en `:112-181`):**

- v3 `field_provenance`: extender `field_assertion` con `app_device_id`
  (seudónimo local) y `sync_status ('local'|'pushed')`; **no** tocar values
  existentes; `down` = `DROP COLUMN` (SQLite ≥3.35) o recrear tabla desde COPY.
- v4 `dj_extras`: `track_energy(track_id, energy_0_100, source_assertion_id,
  confidence)`, `track_color(...)`, `set(set_id, name, created_at)`,
  `set_track(set_id,track_id,position,entry_ms,exit_ms,delta_bpm,compat,
  energy_from,energy_to)`, índices `(set_id,position)`. `down` = `DROP TABLE`
  de tablas nuevas (sin pérdida de datos canónicos).
- v5 `completeness`: **vista derivada**, no columna:
  `CREATE VIEW v_track_completeness AS SELECT ...` con pesos
  (identidad 1, BPM 1, key 1, energía 1, ≥1 cue 1, tags 1, carátula 1).
  `down` = `DROP VIEW`. Regenerable en cualquier momento.
- Regla: toda migración `up/down` ya existe (`src/db.rs:150-181`) y
  `0001_init.down.sql:1-22` no borra archivos de biblioteca; mantener esa
  invariante. Tablas FTS son derivadas (`0002_fts.up.sql:5-6`).

**Backup/exportación sin bloqueo:**

- Copiar `state.json` + `index.sqlite3` (con `sqlite3 .backup` o `VACUUM INTO`)
  a un temporal y `fs::rename` atómico, patrón ya usado en
  `src/export.rs:90-97` y `:332-346`. El `tokio::fs::write` directo de
  `src/store.rs:265` debe pasar a temporal+rename; lo mismo para
  `write_playlist_files` (`export.rs:428,465,489`).
- Exportar además sidecars portables (`*.info.json`, `playlist.json/m3u8`,
  `integrity.json`) con rutas relativas (`export.rs:3`, `:131`) y verificar
  SHA-256 (`src/integrity.rs:30-83`). Ninguna operación de exportación debe
  bloquear la cola de reproducción (`local_audio.dart:115-130`).

---

## Cómo resolver conflictos app ↔ motor sin sobrescribir lo manual

1. **Regla de oro**: `origin=user` gana siempre (`docs/MODELO_DATOS_PROPUESTO_2026-11-29.md:41`,
   implementado en `src/db.rs:427-431` y probado en `db.rs:2212-2234`,
   `:2571-2604`). El motor nunca debe aceptar un valor analítico para un campo
   que ya tenga aserción `user` vigente.
2. **La app escribe local primero (write-ahead)** en su BD con
   `origin='user', confidence=1.0, sync_status='local'`, y luego encola el PATCH;
   hoy no es así (`api.dart:177-189`). La UI muestra guardado inmediato y el
   envío al motor es un job con reintento, no un bloqueo.
3. **El PATCH debe ser por campo con versión**: enviar `{field, value,
   origin:'user', observed_at, base_version}`; el motor compara con la aserción
   efectiva vigente. Si el motor tiene un valor `user` más reciente, gana el de
   mayor `observed_at` entre manuales; el perdedor se conserva en
   `field_assertion` con `superseded=1` y se abre `conflict_event`
   (`0001_init.up.sql:210-241`), nunca se descarta.
4. **Análisis/ID3/sync**: se insertan como aserciones con su `origin` y
   `confidence`; por debajo de 0.8 se degradan (`db.rs:431`). Los cues son
   dominio del usuario (`0001_init.up.sql:163-164`); el análisis sólo sugiere.
5. **Reconciliación al reconectar**: comparar por `base_version`; si el campo manual
   local es posterior, se reenvía; si el motor ganó, se baja el valor efectivo
   y se muestra la razón del conflicto en la UI. Nunca un `replace` ciego del
   snapshot JSON (`store.rs:265`).
6. **Sin sincronización a la nube** sin consentimiento humano
   (`docs/MODELO_DATOS_PROPUESTO_2026-11-29.md:96-99`).

## KPI verificables

| KPI | Hoy (medible) | Objetivo | Cómo medir |
|---|---|---|---|
| Ediciones con `origin` por campo | 0 % (`api.dart:177-180`, `store.rs:326-388`) | 100 % | `COUNT(field_assertion WHERE origin='user') / COUNT(campos editados)` |
| Pérdida de edición al cerrar | Hasta 1 timeout de 12 s sin copia (`api.dart:181`) | 0 | Test de kill durante `PATCH` + restart |
| Guardado local | 1 RTT HTTP (12 s máx.) | < 50 ms | Instrumentar `updateTrack` |
| Búsqueda p95 (10 k pistas) | Escaneo lineal (`http.rs:2247-2288`, `api.dart:328-347`) | < 200 ms | Benchmark con fixture etiquetado + FTS5 |
| Filtro energía | 100 % de pistas descartadas con `minEnergy>0` | 0 % falsos negativos | Comprobar que `track_value` emite energía |
| Sobrescrituras de manual | Riesgo abierto en flujo PATCH | 0 | Test `db.rs:2571` extendido al endpoint |
| Sets con curva/compatibilidad | 0 entidades | ≥1 set exportable | Conteo de `set_track` |

## Bloqueos que requieren humano

- Elegir paquete de BD (drift vs sqflite) y aceptar nueva dependencia nativa.
- Autorizar cutover `shadow → source of truth` (hoy `mirror_state.mode='shadow'`,
  `0001_init.up.sql:250-251`; ver `docs/...:109-113`).
- Definir política de retención/borrado y envío de biblioteca a IA externa.
- Arreglar el contrato de API (energy/cues en `track_value`) antes de activar
  los filtros; es cambio de contrato, no decisión técnica local.

**Lección registrable (borrador)**: «Un esquema impecable en el motor no sirve
si el endpoint sirve el snapshot sin esos campos» — verificable en
`src/db.rs:1792` vs `src/http.rs:1144-1166`.
