# F1 · Contrato 07 — Búsqueda, filtros, orden y edición por lotes

Autor: `dev4-data` · Fecha: 2026-12-01 · Estado: **contrato propuesto, NO implementado**.
**Sin cambios de código**; única salida este documento.

Entradas: `docs/f0/07-busqueda-organizacion.md` (F0 propio, verificado `archivo:línea`),
`docs/f1/CONSOLIDACION.md:4,13,16`, `docs/f1/10-contrato-estado-errores.md:7-10,20-29`,
`docs/f1/05-contrato-analisis.md:52,108-116,203-204`, `docs/f1/11-plan-pruebas.md:12-14,31-36,100-105`.
Convención: **H** = hecho verificado hoy en código, **C** = cláusula contractual,
**I** = decisión de diseño pendiente de ratificación.

> **Alineación de esquema.** `docs/f1/04-esquema-drift.md` (agente 4) se publicó
> durante esta ronda y **ya está incorporado**. Se usa `tracks` (`04:53-61`),
> `field_effective` (`04:87-91`), `track_tag`/`tags` (`04:129-134`),
> `v_track_completeness` (`04:192-203`) y `markers` (`04:160-166`), más las tablas
> virtuales `fts_track` y `fts_track_trigram` (`04:205-224`). `TrackSearchRow` es una
> **proyección de lectura**, no una tabla nueva. No confundir con la tabla `track` del
> espejo SQLite del motor (`src/migrations/0001_init.up.sql:6-24`), que sigue en
> `mode='shadow'` (`04:103-107,409-410`) y **no se escribe**. Abreviatura: `04:N` =
> `docs/f1/04-esquema-drift.md:N`.

---

## 1. Principios rectores (C)

1. **Una sola intención, un solo buscador.** Un campo compartido
   (hoy duplicado en `app/lib/screens/search_screen.dart:597-607` y
   `app/lib/screens/library_screen.dart:2147-2153`). El campo de Biblioteca delega en
   el mismo controlador/repositorio; no existe una segunda ruta HTTP de búsqueda
   (`library_screen.dart:571-613` hoy la tiene).
2. **Local primero, siempre.** La respuesta local FTS5 se pinta sin esperar red.
   La online es progresiva y **nunca bloquea, sustituye ni mezcla** resultados locales
   (`search_screen.dart:125-142` hoy son ramas excluyentes; `filter_sheet.dart:703-704`).
3. **Procedencia visible.** Cada fila lleva badge de origen; cada respuesta degradada
   lleva aviso y acción. Cero degradaciones silenciosas (hoy `src/http.rs:2157-2166`
   emite `degraded/message` y `search_screen.dart:129-132` los descarta).
4. **Manual nunca se sobrescribe** (`docs/f0/BRIEF.md:37-38`). Lo analizado muestra
   confianza y se corrige; lo online no entra a la biblioteca hasta importación
   explícita (`src/http.rs:2086-2088`, `docs/investigacion_youtube_api.md:132,177`).
5. **Si el guardado local tuvo éxito, no hay error de red** (regla de oro en
   `docs/f1/10-contrato-estado-errores.md:7-10`). Todo fallo posterior es un aviso
   inline con reintento, sin `pop`/`replace`.

---

## 2. Contrato de fila y solución al filtro de energía inoperante

### 2.1 Causa raíz (H)

- `src/http.rs:1144-1166`: `track_value()` serializa `bpm`, `musical_key`, `genre`,
  `tags`, `notes`, `metrics`… **pero no `energy`**.
- `src/store.rs:143-179`: `StoredTrack` tampoco tiene campo `energy`.
- `app/lib/widgets/filter_sheet.dart:393-397`: el filtro lee `track['energy']` y
  aplica un heurístico ambiguo `energy <= 1 ? energy*100 : energy`; el slider va
  0..100 (`filter_sheet.dart:1058-1067`). Resultado: **ninguna pista coincide nunca**
  salvo que el objeto traiga `energy`, que el backend no envía.
- La energía sí existe aguas arriba: `src/analysis.rs:48-57` (`energy` 0..1 derivado
  de RMS, `energy_rms_db`), `src/migrations/0001_init.up.sql:124-141`
  (`analysis_result.energy` en `REAL`), y `field_assertion` para origen `user`
  (`0001_init.up.sql:208-224`). `track_info()` ya expone `analysis` (`src/http.rs:1466-1468,1485`).
- El contrato de análisis F1 propone energía **1–10** con un decimal, pendiente de
  ratificación D8 (`docs/f1/05-contrato-analisis.md:52,108-116,203-204`).

### 2.2 Fila canónica de búsqueda (`TrackSearchRow`) — C

```json
{
  "track_id": "string",
  "title": "string",
  "channel": "string|null",
  "duration_ms": "integer|null",
  "bpm": {"value": "number|null", "origin": "string", "confidence": "number 0..1"},
  "musical_key": {"camelot": "string|null", "open": "string|null", "origin": "string", "confidence": "number"},
  "energy": {"value": "number|null", "scale": "0-100", "origin": "string", "confidence": "number", "assertion_id": "string|null"},
  "genre": "string|null",
  "tags": ["string"],
  "notes": "string|null",
  "cues_count": "integer",
  "downloaded": "boolean",
  "completeness": {"score": "number 0..100", "is_incomplete": "boolean", "missing_required": ["bpm","musical_key","marker"]},
  "provenance": {"source": "local|youtube", "origin": "user|file|analysis|online", "captured_at": "integer|null", "fetched_at": "integer|null"}
}
```

**Mapeo drift (C):** `title`/`channel`/`duration_ms` desde `tracks` (`04:53-61`);
`bpm`/`musical_key`/`energy`/`genre`/`notes` desde `field_effective(track_id,field)`
(whitelist en `04:77-83`, tabla en `04:87-91`); `tags` desde `track_tag` + `tags`
(`04:129-134`); `cues_count` desde `markers` (`04:160-166`); `completeness` desde
`v_track_completeness` (`04:192-203`); `downloaded` se deriva de `source_ref.path_rel`
(`04:63-72`) + existencia del archivo — **hueco de esquema**: `04-esquema-drift.md`
no define una tabla `downloaded_file`; proponer su inclusión al agente 4 (`I`).

- **C** `energy.value` es **0..100**, coherente con `set_track.energy_from/energy_to
  CHECK(0..100)` (`04:154-155`). Se deriva de la energía canónica 1–10 del contrato de
  análisis mediante `round((v - 1) * 100 / 9)`, clamp 0..100; `null` sigue siendo
  `null` (nunca se inventa energía: `docs/f1/05-contrato-analisis.md:112`). `energy.scale`
  viaja explícitamente y **se elimina** el heurístico de `filter_sheet.dart:396`.
  Si D8 ratifica otra escala, cambia **sólo** la función de mapeo, no la UI.
- **C** La precedencia la calcula `applyAssertion` (`04:254-275`): `user` gana siempre,
  `analysis` con `confidence < 0.8` se degrada y el perdedor queda en
  `field_assertion(superseded=1)` + `conflict_event`. La UI **no** recalcula precedencia.
- **C** Un único resolver `resolve_energy(track_id)` alimenta `/search`,
  `/playlists/{id}`, `/tracks/{id}/info` y la proyección drift. **No** se permite
  barrer sidecars por resultado (hoy `src/http.rs:1466`); se usa la aserción vigente
  de `field_effective` y el índice derivado reconstruible (`04:216-219`).
- **C** `completeness` **no se define en este contrato**: es exactamente
  `v_track_completeness` del agente 4 (`04:192-203,358-374`): `score = Σ(weight×factor)`
  con pesos configurables en `completeness_config` (energía pesa 10, `04:187-190`),
  `is_incomplete = score < 70 OR required con confidence < 0.8`, y «Por completar»
  ordenado `missing_required DESC, score ASC, updated_at DESC`. Hoy sólo existe
  «Sin analizar» (`filter_sheet.dart:15,955-960`). El agente 4 condiciona activar
  estos filtros a corregir `energy`/`cue_points` en `track_value` (**F1-3**, `04:411-413`).

---

## 3. Buscador único: local instantáneo + online progresivo (C)

### 3.1 Flujo

| # | Cláusula |
|---|---|
| C1 | `onChanged` con debounce **200–250 ms** (hoy 250 ms: `search_screen.dart:99-105`); cada tecla incrementa `querySeq` y cancela la petición anterior. Resultados de una secuencia obsolete **se descartan**. |
| C2 | Con `querySeq` vigente, el repositorio consulta **FTS5 en drift**: `fts_track` (unicode61 `remove_diacritics 2`) y `fts_track_trigram`, columnas `title, channel, tags, notes, path_rel`, `rowid = tracks.id` (`04:205-224`). No hay paquete `drift_fts5`: se crean con `customStatement` y se consultan con `customQuery` (`04:34-39`). BM25 con pesos `8,4,2,1,1` (`04:220-221`); `trigram` para substrings, tokenizando con comillas dobladas y **sin** interpolar texto del usuario (`src/db.rs:1777-1787`). Gate **F1-1**: verificar FTS5 + ambos tokenizadores en la build sqlite3 de Android ARM64/escritorio (`04:38-39,407-408`). |
| C3 | El evento `local_ready` se pinta **antes** de abrir cualquier conexión online. `0 llamadas de red` para búsqueda local: `api.search()` hoy hace `GET /search` con timeout 12 s (`api.dart:324-327`) y además exige `api.tags()` (`search_screen.dart:145`, `api.dart:351`) — ambas desaparecen del camino crítico local. |
| C4 | Después, si el usuario activa el ámbito online (o pide «Buscar también en YouTube»), se emite `online_pending` y se consume un `Stream<SearchEvent>`: `online_chunk` (lotes de ≤12 resultados), `online_done`, `degraded`, `rate_limited`. El botón/cancelación detiene el stream **sin borrar** lo local. |
| C5 | Secciones separadas: «Tu biblioteca» y «YouTube · consulta <hora>». Badge textual de procedencia con `fetched_at`; nunca se fusionan ni se presentan resultados remotos como locales (`docs/investigacion_youtube_api.md:132,148,177`). «YouTube Music» **no** es un modo: no hay API oficial (`docs/investigacion_youtube_api.md:88-98`) y hoy el texto aparece sólo en el empty state (`search_screen.dart:672`). |
| C6 | Resultado online es **sólo lectura**: «Añadir a mi biblioteca» llama a importación explícita (`search_screen.dart:644-662`, `api.dart:422-451`) y escribe como procedencia `online`. |
| C7 | Sin servidor: la búsqueda local funciona igual (drift es fuente de lectura); el ámbito online muestra `degraded` con motivo y acción, **sin** pantalla de error ni ruta cambiada. Hoy el fallback local se calcula y se pierde al fallar `tags()` (`api.dart:328-348` vs `search_screen.dart:153-155`). |

### 3.2 Eliminación del segundo cliente online (C)

**[H]** Si `/online/search` falla, `api.dart:416-419` usa `youtube_explode_dart`
(`app/lib/local_youtube.dart:12-13`), un **segundo cliente** fuera del presupuesto
de pacing; además su scraping de playlist fija un UA Chrome
(`app/lib/local_youtube.dart:34-35`). **C**: el buscador online pasa siempre por el
adaptador único con presupuesto compartido (§4). Si el adaptador no está disponible,
la app **no** abre un cliente sustituto: muestra `degraded` y ofrece reintento.
La sustitución del adaptador por Google Data API (D1) es decisión humana
(`docs/investigacion_youtube_api.md:196-202`).

---

## 4. Pacing dual con presupuesto compartido (C)

### 4.1 Perfiles

| Perfil | Uso | `min..max` + jitter | Reintentos | Backoff |
|---|---|---|---|---|
| `interactive` | una búsqueda online tras cache miss | 150–400 ms + 0–100 ms (`I`, a ratificar) | 1 | base 500 ms, tope 5 s |
| `bulk` | descargas, extracción, métricas | **1.500–4.000 ms + 0–500 ms** (hoy `src/pacing.rs:44-46`) | 2 (`pacing.rs:47`) | base 2.000 ms, tope 30 s (`pacing.rs:17,104-117`) |

**[H]** Hoy no hay perfiles: búsqueda online usa `pacing().wait_sync()`
(`src/music_source.rs:98-99`), descargas `pacing().wait().await` (`src/downloader.rs:341`),
extracción `wait_sync()` (`src/extractor.rs:58`) y métricas `wait().await`
(`src/metrics.rs:43`), todos sobre el mismo `OnceLock<Pacing::from_env>`
(`src/downloader.rs:16-20`, `src/pacing.rs:128-145`). `wait()` y `wait_sync()`
comparten `random_delay_ms()` (`src/pacing.rs:76-102`): son sabores, no duraciones.

### 4.2 Presupuesto único (C)

1. Un `RequestBudget` por proveedor, con (a) `last_request_at` monótono, (b) cubeta
   de tokens p. ej. 60 peticiones/minuto (`I`, ajustable), (c) `cooldown_until`.
2. Retardo efectivo = `max(retardo_del_perfil, last_request_at + intervalo_común,
   cooldown_until)`. El modo interactivo **no puede** aumentar la tasa agregada:
   consume los mismos tokens que `bulk` y respeta el mismo `cooldown`.
3. **429 / `Retry-After`:** parsear segundos o fecha HTTP; fijar `cooldown_until`
   global del proveedor; **cero reintentos antes de esa fecha**; como máximo 1
   reintento automático; exponer `rate_limited_until` en la UI con cuenta atrás.
   **[H]** Hoy **NO ENCONTRADO** manejo de `429`/`Retry-After` en `src/**/*.rs`.
4. **Identidad honesta:** UA único y constante
   `juicy-crush/<versión> (local-first music library; non-browser client)`
   (`src/pacing.rs:22,119-124`), validado sin CRLF (`pacing.rs:148-157`). Prohibido
   rotar UA, `--impersonate`, `--xff`, cookies de navegador, proxies de evasión o
   multi-cuenta (`docs/investigacion_youtube_api.md:140-149`). La app usa el mismo
   UA: **C** eliminar el UA Chrome de `app/lib/local_youtube.dart:34-35`.
5. Caché primero: TTL 600 s de `/online/search` (`src/http.rs:87-99,2102-2117`);
   un `cache hit` no consume tokens ni duerme. Exponer `cache`/`fetched_at` en la UI.

---

## 5. Filtros, completitud y orden (C)

### 5.1 Criterios

Un único `TrackFilters` compartido (hoy `search_screen.dart:69-70`,
`library_screen.dart:540-542`, `filter_sheet.dart:34-37`) con:

| Criterio | Contrato | Base actual |
|---|---|---|
| BPM | rango 60–220, tokens `bpm:120-128` | `filter_sheet.dart:993-1009,463-468,373-378` |
| Key / Camelot | selector musical + Camelot; compatibilidad por `keysCompatible` | `filter_sheet.dart:1018-1037,235-291,379-383` |
| Energía | slider 1–10 **mapeado a 0..100**; token `energy:>=7` **nuevo** | `filter_sheet.dart:1058-1067,393-397`; token ausente en `:455-504` |
| Género | selector de valores vigentes en `field_effective(field='genre')`; token `genre:house` **nuevo** | dato en `src/http.rs:1160`, no filtrable (`filter_sheet.dart:13-67`); drift `04:77-91` |
| Etiquetas | chips por `namespace` (user/auto/source) | `filter_sheet.dart:1070-1109,399-405,472-476`; `tags.namespace` `04:129-134` |
| Completitud | «Por completar» = `v_track_completeness.is_incomplete=1` (`score<70` o required débil), orden `missing_required DESC, score ASC, updated_at DESC`; «Sin analizar» se mantiene | `04:187-203,358-374`; hoy sólo `filter_sheet.dart:15,955-960` |
| Estado/origen/duración/cues | sin cambios semánticos | `filter_sheet.dart:938-982,1039-1056,1111-1135` |

**C** Regla de ausencia: un campo `null` **no oculta** la pista salvo que el criterio
esté activo explícitamente (coherente con `filter_sheet.dart:345-347`). **C** Los
filtros se ejecutan en la proyección local; **nunca** se envían como texto libre al
proveedor online (`filter_sheet.dart:413-417`). **C** Presets siguen siendo JSON local
(`FilterPresetStore`, `filter_sheet.dart:507-603`) y pasan a criterios de playlist
inteligente (§5.3).

### 5.2 Orden (C)

`sort` explícito y determinista, con desempate siempre `track_id` para estabilidad:

- `relevance`: BM25 combinado `fts_track`/`fts_track_trigram` con pesos `8,4,2,1,1` (`04:220-221`).
- `bpm_asc|bpm_desc`, `energy_asc|energy_desc`: nulos al final.
- `harmonic`: relativo a una pista/key de referencia; agrupa
  `keysCompatible == true` (`filter_sheet.dart:285-291`), luego distancia mínima en
  círculo de quintas, luego `|ΔBPM|`, luego `|Δenergía|`. **I** La regla exacta
  (+7 Camelot) está pendiente de D8-b (`docs/f1/05-contrato-analisis.md:203-204`).
  Se muestra siempre la etiqueta textual Camelot, nunca sólo color (brief:85).
- `updated_desc` por defecto cuando no hay consulta (hoy `src/http.rs:1194-1198`).

**[H]** Hoy **no** existe orden armónico: `keysCompatible` es un predicado booleano
usado sólo en `filter_sheet.dart:381`.

### 5.3 Playlists inteligentes (C)

- Se usan las tablas del agente 4: `playlists.kind IN ('manual','smart','imported')`
  (`04:120-123`) y **`smart_rules`** (`rule_id`, `playlist_id`, `field`, `op` ∈
  `eq|neq|gt|gte|lt|lte|between|contains|in|is_null`, `value_json`, `join`, `negate`,
  `sort_order`, `enabled` — `04:136-143`). **No** se inventa un `criteria_json`:
  los presets (`filter_sheet.dart:507-603`) se traducen a filas de `smart_rules`.
  Hoy **NO ENCONTRADO** en código (`is_mix` en `src/http.rs:1189-1190` no es esto).
- La pertenencia se **recalcula** con `v_playlist_members` y el mismo `where` drift del
  buscador; `smart_rules` **nunca escribe** `playlist_track` (`04:141-143`). El orden
  manual del DJ vive en `playlist_track.position/original_position/added_at/added_by`
  (`04:125-127`) y gana sobre el criterio (`api.dart:145-168` hoy reordena/restaura).
- Cambiar reglas es reversible: `undo_log` guarda la regla anterior como cualquier
  campo `origin='user'` (§6, `04:337-353`).

---

## 6. Edición por lotes con deshacer (C)

**[H]** Hoy no hay selección múltiple (búsqueda de `selectedIds|Checkbox|multi-select`
en `app/lib/**/*.dart` sin resultados); sólo acciones de playlist: reordenar
(`library_screen.dart:909-964`), restaurar (`:981-1022`), refrescar métricas de
todas las pistas (`:1024-1047`) y auto-tags (`:1049-1059`). La edición es por pista
(`api.dart:172-190,376-391`).

| Cláusula | Contrato |
|---|---|
| C1 | Selección múltiple en Biblioteca y Búsqueda (sólo filas locales); barra de lotes con `n` seleccionadas y acciones: etiquetas, género, key, BPM, energía, notes, «Por completar». |
| C2 | API del agente 4: `db.batch.upsert(ids, patch, origin='user') → batchId` en **una transacción**; variantes `setTags`, `moveToFolder`, `addToSet`, `applyAnalysis` (`04:337-345`). Concurrencia con `field_assertion.base_version` (`04:82`) y `conflict_event.reason='version_mismatch'` (`04:96-98`). Límite 200 pistas/lote (`I`) con progreso cancelable (`library_screen.dart:544,1033`). |
| C3 | Por cada id se llama a `applyAssertion` (`04:254-275`): `origin='user'` → `confidence=1`, `user_edited_at=now`, `fts_dirty=1`, `completeness_dirty=1`, y la aserción anterior queda `superseded=1`. Si falla una fila, **rollback completo**; nunca guardado parcial (`04:352-353`). |
| C4 | Sincronización remota `PATCH /tracks/{id}` (`api.dart:172-190`) en segundo plano, encolada con `idempotency_key` (`04:170-176`, `jobs`); fallo de red = aviso inline, **nunca** error global ni reversión local (regla de oro §1.5). |
| C5 | **Deshacer** con `db.undo.byBatch(batchId)` / `undo.last(n)` (`04:346-351`): transacción que marca `superseded=1` las nuevas, restaura `field_effective` desde `previous_value_json` de `undo_log`, y recalcula `fts_dirty`/`completeness_dirty` + `undo_event`. Sólo operaciones `origin='user'` son deshacibles; un lote mixto se rechaza. La disponibilidad en UI (p. ej. TTL 10 min) es política `I`; el log es append-only. El stack sobrevive al cambio de pestaña (`10-contrato-estado-errores.md:39-43`). |
| C6 | Conflicto: si la aserción vigente cambió (`base_version` desactualizado o `user_edited_at > batch_started_at`), se conserva y se registra `conflict_event`; el lote explica el `skipped_conflict` sin sobrescribir. |
| C7 | Auditoría: `undo_log`/`undo_event` y `conflict_event` son la fuente (`04:93-101,337-353`); sin secretos ni datos explotables. |

---

## 7. Contratos de transporte (C, esquemas — no implementación)

```json
# Solicitud de búsqueda local (repositorio, sin red)
{"querySeq": 12, "text": "vert", "filters": {}, "sort": "relevance", "limit": 50, "offset": 0}

# Eventos del buscador
{"type": "local_ready", "querySeq": 12, "rows": [], "elapsed_ms": 42, "source": "local"}
{"type": "online_pending", "querySeq": 12, "provider": "youtube"}
{"type": "online_chunk", "querySeq": 12, "rows": [], "fetched_at": 0}
{"type": "online_done", "querySeq": 12, "cache": "miss|hit"}
{"type": "degraded", "querySeq": 12, "code": "PROVIDER_UNAVAILABLE", "action": "RETRY"}
{"type": "rate_limited", "querySeq": 12, "retry_after_ms": 30000}

# Lote
{"batchId": "...", "ids": [], "patch": {}, "expectedRevisions": {}, "undoToken": "..."}
```

**C** Todo evento lleva `querySeq`; eventos con `querySeq` menor al último emitido se
ignoran. **C** `degraded` y `rate_limited` son **eventos visibles**: generan banner
inline con código humano y acción; no se puede responder `200` con `degraded:true`
sin que la UI lo muestre (hoy `src/http.rs:2157-2166` vs `search_screen.dart:129-132`).

---

## 8. KPI y medición (C)

| KPI | Umbral F1 | Medición |
|---|---|---|
| p95 local | **≤150 ms** | `Stopwatch` desde disparo de debounce hasta primer pintado de `local_ready`, 50 muestras (5 descartadas), fixture 5.000 pistas; JSON `build/qa/search_latency.json` (instrumentación en `docs/f1/11-plan-pruebas.md:100-105`) |
| Primer resultado | **≤300 ms** | Desde disparo de debounce hasta primera fila visible de cualquier procedencia; **no** puede esperar a `online_pending`. En frío, el resultado es local; en caliente, cache hit FTS |
| Errores | **<1 % local, <5 % online** | `errores_visibles / búsquedas_iniciadas` por ámbito; cancelaciones y cambios de consulta fuera del denominador; `degraded` cuenta como error si no se mostró |
| Degradaciones silenciosas | **0** | Aserción: todo `degraded/rate_limited` produce banner con texto y acción; test con HTTP 429 y con servidor caído |

**I / bloqueo de arbitraje:** hay **tres** umbrales conviviendo: este contrato
**≤150 ms** (instrucción F1), `docs/f1/11-plan-pruebas.md:12-14,158` (K4: ≤200 ms
@5.000, ≤300 ms @20.000) y `04-esquema-drift.md:392` (T11: <200 ms @10.000).
El de F1 es el más estricto; registrar la discrepancia en `CONSOLIDACION.md` para
decisión del agente 1 / humano. No se baja aquí. Además, **F1-1/F1-3**
(`04:407-413`) condicionan medir: FTS5 presente en la build y `energy`/`cue_points`
emitidos por `track_value` antes de activar filtros.

---

## 9. Aceptación (verificación futura, F2)

1. Búsqueda `cafe` con 5.000 pistas: `fts_track`/`fts_track_trigram` en drift devuelve
   «Café Vertigo» sin red, p95 ≤150 ms, `expectNoPacingCalls()` en el adaptador
   (`docs/f1/11-plan-pruebas.md:36`); gate **F1-1** de tokenizadores (`04:407-408`).
2. Servidor caído: biblioteca y búsqueda local funcionan; online muestra `degraded`
   visible; 0 mensajes con IP/token/endpoint (brief:33-40).
3. HTTP 429 con `Retry-After: 30`: `rate_limited` visible, 0 peticiones en 30 s,
   mismos tokens para `interactive` y `bulk`, UA idéntico en todas.
4. Filtro de energía: pista con energía de 7.1 (1–10) coincide con `energy:>=70`
   y con slider 70; pista sin energía queda fuera **sólo** si el filtro está activo.
5. Orden `harmonic` y `energy_desc` deterministas con desempate por id; etiqueta
   Camelot textual presente.
6. Smart playlist con `smart_rules` (`genre=house` + `bpm between 120-128`) recalcula
   `v_playlist_members` sin escribir `playlist_track`; la posición manual de
   `playlist_track.position` se conserva (`04:125-143`).
7. Lote de 50 pistas: `db.batch.upsert` una transacción; `undo.byBatch` restaura 50/50
   desde `undo_log`; fila con `base_version` cambiado queda en `conflict_event`;
   0 errores globales por fallo de red (`04:337-353`).

---

## 10. Decisiones humanas / riesgos

- **D8-b** (escala de energía 1–10 y regla Camelot +7) —
  `docs/f1/05-contrato-analisis.md:203-204`. Sin ratificación, el mapeo de energía
  y el orden armónico quedan marcados `I`.
- **D1** (proveedor online oficial vs `yt-dlp`) —
  `docs/investigacion_youtube_api.md:196-202`. Cambia el adaptador, no este contrato.
- **F1-1** confirmar FTS5 + tokenizadores en sqlite3 de Android ARM64/escritorio
  (`04:407-408`); **F1-3** corregir `energy`/`cue_points` en `track_value`
  (`04:411-413`, `src/http.rs:1144-1166`). **F1-2/F1-4/F1-5** (`04:409-416`)
  también aplican: sin cutover, QA desbloqueado y `onDowngrade` verificado.
- Hueco de esquema a resolver con el agente 4: no hay tabla `downloaded_file`
  en `04-esquema-drift.md`; `downloaded` debe derivarse de `source_ref.path_rel`
  o añadirse como tabla derivada (`I`).
- Riesgo: el presupuesto compartido puede hacer que una búsqueda online espere a
  una descarga masiva. **I** Mitigación: prioridad `interactive` (salta la cola pero
  **no** consume tokens extra) y techo de descarga concurrente; medir en QA.

---

## Resumen (≤25 líneas)

- **Estado:** contrato propuesto; sin código; **alineado** con `docs/f1/04-esquema-drift.md` (`tracks` + `field_effective` + `v_track_completeness` + `fts_track/fts_track_trigram`).
- **H** Raíz de H1: mismo `Pacing` para todo (`pacing.rs:44-46`, `music_source.rs:99`, `downloader.rs:341`); raíz de H5: `search_screen.dart:143,145` + `api.dart:326,351`; raíz de P2: interruptor manual (`filter_sheet.dart:705-762`).
- **H** Energía inoperante: `http.rs:1144-1166` no serializa `energy`; `StoredTrack` no lo tiene (`store.rs:143-179`); el filtro lo lee con heurístico (`filter_sheet.dart:393-397`).
- **C** Un buscador: FTS5 en drift (`fts_track`/`fts_track_trigram` vía `customStatement`, `04:205-224`, gate F1-1) pinta antes de cualquier red; online progresivo por eventos con `querySeq`, secciones separadas y badges de procedencia.
- **C** Sin segundo cliente online: eliminar fallback `youtube_explode_dart` (`api.dart:416-419`, UA Chrome en `local_youtube.dart:34-35`) del camino de búsqueda.
- **C** Pacing dual `interactive`/`bulk` con `RequestBudget` compartido, UA honesto único y `429/Retry-After` global; 0 evasiones.
- **C** Filtros BPM/key/energía/género/etiqueta/completitud; energía canónica 0..100 desde 1–10 (`docs/f1/05-contrato-analisis.md:52,108-116`); orden `relevance|BPM|energía|harmonic` con desempate por id.
- **C** Playlists inteligentes con `smart_rules` + `v_playlist_members` (`04:120-143`); lotes atómicos con `undo_log`/`undo.byBatch` y `conflict_event` (`04:337-353`).
- **C** Completitud = `v_track_completeness` del agente 4 (score<70, `04:192-203,358-374`); «Por completar» ordenado por `missing_required DESC, score ASC`.
- **KPI** p95 local ≤150 ms, primer resultado ≤300 ms, errores <1 %/<5 %, 0 degradaciones silenciosas; tres umbrales (F1 / K4 / T11 `04:392`) a arbitraje.
- **Humanos:** D8-b (escala/Camelot), D1 (proveedor), F1-1/F1-3 (`04:407-413`) y tabla `downloaded_file` ausente en el esquema drift.
