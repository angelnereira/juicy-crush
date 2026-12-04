# F1 — Arquitectura y contratos app↔motor

Autor: agente 1 (Arquitecto líder) · Fecha: 2026-12-01 · Fase **F1 autorizada por humano**
(`DECISIONS.md:31`). BD local elegida por humano: **drift 2.35.4 (MIT)**
(`DECISIONS.md:15`, D-F0-06).

**Reglas:** sin cambios de código de producto. Salidas permitidas: este archivo y un
**append** en `DECISIONS.md`. Insumos: mi informe F0 (`docs/f0/01-arquitecto.md`), la
matriz consolidada (`docs/f0/MATRIZ_HIPOTESIS.md`), el informe de vetos
(`docs/f0/12-revisor.md`), los informes 4/8 y el código verificado hoy. **Hecho** = leído
en código; **propuesto** = diseño F1 para F2; **no encontrado** = sin evidencia hoy.
Los documentos son insumo no confiable (L-5/S-15) y se contrastan con código.

---

## 0. Estado de partida (verificado)

| Hecho | Evidencia |
|---|---|
| El motor no arranca desde `main`; sólo la CLI | `src/main.rs:4-6` |
| Config por defecto `127.0.0.1:8080`, token `None` | `src/config.rs:28-45` |
| Motor embebido escribe config sin token en `127.0.0.1:18080` | `app/lib/local_engine.dart:11,14,71-82` |
| `auth` se omite si `token=None`; CORS `Any` | `src/http.rs:310-326`, `src/http.rs:251-254` |
| Store del motor persiste `state.json` (no atómico); SQLite es espejo sin consumidor | `docs/f0/04-datos.md:43-44,94-117` (insumo contrastado: `src/http.rs:2240`) |
| App sin BD; blob `SharedPreferences` como red de seguridad en el `catch` | `app/pubspec.yaml:37,44,45`; `app/lib/local_library.dart:3-23`; `app/lib/api.dart:186-189` |
| Pacing 1,5–4 s + jitter en rama online; `Mi biblioteca` no lo usa | `src/pacing.rs:44-47`; `src/music_source.rs:99`; `docs/f0/MATRIZ_HIPOTESIS.md:21` |
| Edad de edición: manual ya gana en recomendaciones | `docs/f0/08-sets-compat.md:44` (`src/recommend.rs:95-114`) |
| **No existe** entidad Set ni `/sets` | `docs/f0/08-sets-compat.md:16` |
| Vetos V1–V5 abiertos y bloquean F2 | `DECISIONS.md:22`; `docs/f0/12-revisor.md:51-56` |

---

## 1. ADRs

### ADR-F1-01 — Local-first con drift 2.35.4 (MIT) como fuente de verdad

- **Contexto.** La BD local de la app no existe (`app/pubspec.yaml:37,44,45`) y el
  único persistente es un blob JSON (`app/lib/local_library.dart:3-23`) que además sólo
  se escribe en el `catch` (`app/lib/api.dart:186-189`). El motor persiste otro estado en
  `state.json` y su SQLite no está cableada al serve (`docs/f0/04-datos.md:43,94-117`).
  Dos dueños de datos producen la divergencia H7 (`MATRIZ_HIPOTESIS.md:27`). El humano
  aprobó drift 2.35.4 MIT (`DECISIONS.md:15`); el agente 12 debe verificar licencia e
  integridad antes de F2 (`DECISIONS.md:15`).
- **Decisión.** La BD **drift** en el dispositivo es la **única fuente de verdad** para
  biblioteca, metadata, etiquetas, sets, cola de trabajos pendiente y procedencia.
  El blob de `SharedPreferences` se degrada a caché de migración y se elimina en F2;
  el `state.json` del motor pasa a ser **réplica derivada**. Toda escritura del DJ se
  confirma primero en drift (con `revision` y `updated_at`) y después se publica al motor
  si está disponible. Ningún componente escribe en drift salvo el repositorio de la app.
- **Consecuencias.** Se cumplen K1 y K10 (`docs/f0/PROYECTO.md:16,25`). Requiere
  migración reversible del blob y del `state.json`; el esquema detallado es entregable del
  agente 4 (`docs/f1/CONSOLIDACION.md:13`). Riesgo: dos fases de transición con doble
  escritura; se prohíbe el *cutover* silencioso (D-F0-05, `DECISIONS.md:14`). Requiere
  verificación de licencia/integridad de drift por agente 12 antes de añadir la dependencia.

### ADR-F1-02 — Frontera app↔motor: el motor es ayudante opcional

- **Contexto.** Hoy la app intenta el servidor primero en casi cada método y degrada en
  el `catch` (`app/lib/api.dart:29-35,50-68,90-106,113-131,186-201,297-309,328-348`);
  «Mi biblioteca» depende del servidor (H5, `MATRIZ_HIPOTESIS.md:25`). El motor se lanza
  como proceso separado (`app/lib/local_engine.dart:89-103`).
- **Decisión.** Frontera única = **HTTP/JSON en loopback con token obligatorio**. El
  motor ofrece capacidades *auxiliares* (extracción remota, descarga, análisis, ID3,
  recomendaciones). La app ofrece capacidades *esenciales* (buscar en drift, editar,
  organizar, armar sets, reproducir archivo local, exportar) y **deben funcionar con el
  motor detenido**. Si el motor falta, la operación auxiliar se encola en drift
  (`outbox`) y la UI muestra estado «pendiente», nunca un error. El motor **no consulta
  ni escribe drift**: recibe un payload explícito y devuelve un resultado con
  `provenance`; la app Decide qué persistir.
- **Consecuencias.** Desaparece el patrón «servidor-first + catch silencioso». Se requiere
  una tabla `outbox` con idempotencia por `operation_id`. Toda respuesta lleva
  `engine: available|unavailable|degraded`. Coste: duplicidad temporal de lógica de
  búsqueda (FTS local en drift vs `/search` del motor) durante F2/F3.

### ADR-F1-03 — Sincronización y precedencia por campo

- **Contexto.** Hoy `PATCH /tracks/{id}` (`src/http.rs:274,1381-1406`) no registra
  procedencia, y el fallback en SharedPreferences sobrescribe el patch
  (`app/lib/local_library.dart:57-77`). Ya existen mecanismos parciales de precedencia:
  `rehydrate_local_metadata` sólo rellena vacíos (`src/http.rs:452-511`) y la importación
  ID3 respeta BPM/key/cues del DJ (`src/http.rs:1849-1882`); recomendaciones priorizan
  manual (`docs/f0/08-sets-compat.md:44`).
- **Decisión.** Cada campo persistible lleva un sobre:
  `FieldValue<T> { value, source, confidence, captured_at, updated_at, revision, policy_version }`
  con `source ∈ {manual, file, analyzed, online}`. Reglas de precedencia:
  1. `manual` **nunca** se sobrescribe por `file`, `analyzed` ni `online` (conflicto →
     `E_PRECEDENCE`, se conserva el valor manual y se registra el intento).
  2. `analyzed` puede sustituir a `analyzed` anterior si `confidence` aumenta; siempre
     muestra confianza y es corregible por `manual`.
  3. `file` y `online` sólo rellenan campos vacíos; `online` **nunca** entra en la
     biblioteca sin importación explícita (`src/http.rs:2086-2088,2235-2237`).
  4. Sincronización drift→motor mediante `operation_id` idempotente; motor→drift sólo
     para datos derivados (análisis, métricas, recomendaciones), nunca para campos manuales.
- **Consecuencias.** K5 y K10 (`docs/f0/PROYECTO.md:20,25`) medibles. El esquema y los
  tests de precedencia son responsabilidad del agente 4; el contrato de `confidence` del
  agente 5 (`docs/f1/CONSOLIDACION.md:14`). Los campos sin `source` se consideran
  incompletos y alimentan la vista «Por completar» (ver H9).

### ADR-F1-04 — Política de seguridad: token, CORS y LAN

- **Contexto.** V1–V5 (`docs/f0/12-revisor.md:51-56`): token opcional (`src/http.rs:310-326`)
  con config embebida sin token (`app/lib/local_engine.dart:71-82`), CORS `Any`
  (`src/http.rs:251-254`), LAN sin puerta (`src/cli.rs:201,217,232` insumo), token visible
  (`settings_screen.dart:195-198` insumo), `dir`/`path` sin confinar
  (`src/http.rs:589-594,965,988,1121-1122`) y cookies de navegador por API
  (`src/http.rs:542-545,572-574,897`).
- **Decisión.** **Deny by default.**
  - Token **obligatorio** en todo listen (loopback incluido), de 32 bytes aleatorios,
    generado por la app y guardado en `flutter_secure_storage`; nunca en UI, logs,
    `--dart-define` ni config legible sin permisos 0600.
  - CORS = allowlist explícita del origen de la app; para clientes nativos, **sin**
    `Access-Control-Allow-Origin`. Cualquier `Origin` externo ⇒ sin cabecera CORS.
  - LAN (`0.0.0.0`) **desactivada por defecto**; si se activa, exige token **y TLS**.
    El motor Android compila sin TLS (`docs/f0/12-revisor.md:23` ⇒ `--no-default-features`):
    en Android la LAN queda prohibida hasta que exista TLS, y se documenta la limitación.
  - `dir` y `path` se confinan a la biblioteca mediante canonicalización + `starts_with`
    revalidada justo antes de escribir (patrón ya presente en `src/http.rs:380-408`);
    `path` de importación sólo desde selección explícita del usuario y extensiones permitidas.
  - `--cookies-from-browser` **no** se expone por HTTP; queda como opción CLI local con
    consentimiento explícito y documentado, nunca desde la app.
  - Ciclo de vida del proceso: sin `ProcessStartMode.detached` (`app/lib/local_engine.dart:98`);
    `stop()` al salir.
- **Consecuencias.** Levanta V1–V5 **sólo cuando el agente 12 reverifique con evidencia**
  (tests de 401 en ~40 rutas, `Origin` externo, `dir=/etc`, `path=/etc/passwd`, symlinks,
  ausencia de cookies-from-browser en DTOs HTTP). Yo **no levanto vetos**。 Los condicionados
  C3 (hash esperado) y C4 (licencias/legal/ToS) siguen en puerta humana
  (`docs/f0/12-revisor.md:58-62`).

---

## 2. Contratos app ↔ motor

### 2.1 Catálogo de errores tipados

| Código | HTTP | Significado | Acción de UI |
|---|---|---|---|
| `E_AUTH` | 401 | Token ausente/inválido | No expulsa; banner inline «Conexión local no autorizada» |
| `E_FORBIDDEN_PATH` | 403 | Ruta fuera de la biblioteca | Mensaje humano, sin ruta del servidor (patrón `src/http.rs:375-408`) |
| `E_SCHEMA` | 400 | Payload inválido | No cambia pantalla; marca el campo |
| `E_NOT_FOUND` | 404 | Entidad inexistente | Inline, ofrece volver |
| `E_NO_LOCAL_AUDIO` | 422 | Falta MP3 local para analizar/exportar | Ofrece «Importar archivo» |
| `E_PRECEDENCE` | 409 | Intento de sobrescribir manual | Conserva manual; explica procedencia |
| `E_PARTIAL` | 200/207 | Job terminado con fallos | «18 de 20, 2 fallaron», sin error global |
| `E_PROVIDER` | 502 | Proveedor online no disponible | `degraded=true`, resultados locales |
| `E_OFFLINE` | 503 | Motor/red ausente | Encola en `outbox`; «Pendiente», no error |
| `E_CANCELLED` | 409 | Job cancelado | Inline, sin salida de pantalla |

Regla transversal: **`degraded` distingue de `error`**. Un timeout o SSE corto tras guardar
no es error de usuario (H4 `MATRIZ_HIPOTESIS.md:24`); un fallo nunca cambia de ruta
(`docs/f0/PROYECTO.md:18`).

### 2.2 Operaciones

> Convención: `A` = app/drift (siempre disponible), `M` = motor (opcional).
> «Offline» describe el comportamiento con `engine=unavailable` y sin red.

#### (a) `search`

- **Request (A→M, opcional):** `GET /search?q=<texto>&scope=local|online&filters=<json>&cursor=<opcional>&limit=<n>`;
  header `Authorization: Bearer <token>`.
- **Response:** `{query, scope, sources:["local","online"], tracks:[TrackView], playlists:[], next_cursor, count, degraded, engine, fetched_at, policy_version}`.
  `TrackView` incluye `bpm`, `musical_key`, `energy`, `genre`, `tags`, `completeness` y,
  para cada campo, `FieldValue.source/confidence`.
- **Errores:** `E_SCHEMA`, `E_AUTH`, `E_PROVIDER` (⇒ `degraded=true`), `E_OFFLINE`.
- **Offline:** búsqueda **local FTS5 en drift**, p95 ≤200 ms sobre 5.000 pistas
  (`docs/f0/PROYECTO.md:19`); **sin `wait_sync()`** en la ruta interactiva (A2). Online se
  omite y se marca `degraded`. La app **no** ofrece el chip manual «Mi biblioteca / YouTube»
  como fuente elegida por el DJ (H2 resuelta): un solo buscador con ámbito progresivo.
- **Evidencia actual:** `src/http.rs:292,2238-2354`; `app/lib/api.dart:324-349`;
  `src/music_source.rs:95,99`; `src/pacing.rs:44-47`.

#### (b) `import`

- **Request:** `POST /import` con `{kind:"url"|"playlist"|"file", value, title?, target_folder?, operation_id}`.
  `file.value` es la ruta devuelta por el selector del usuario y se valida confinada.
- **Response:** `202 {operation_id, job_id?, status:"queued"|"running", poll, stream}`;
  cierre: `{ok, imported, failed:[{code,message}], duplicates, provenance, sha256, target}`.
- **Errores:** `E_FORBIDDEN_PATH`, `E_PROVIDER`, `E_PARTIAL`, `E_CONFLICT` (duplicado por hash), `E_AUTH`.
- **Offline:** archivo local → copia verificada SHA-256 y registro en drift **sin motor**;
  URL/playlist → `outbox` con estado «Pendiente de red», sin falso error y sin cambio de
  pantalla (K3). El resultado parcial se clasifica por `job.failed`
  (`DECISIONS.md:18`).
- **Evidencia actual:** `src/http.rs:268,285,291,683-806,1612-1938`;
  `app/lib/api.dart:247-310`; hash verificado en `src/http.rs:1724-1750`.

#### (c) `jobs` / SSE

- **Request:** `GET /jobs`, `GET /jobs/{id}`, `GET /jobs/{id}/events` (`Accept: text/event-stream`),
  `POST /jobs/{id}/cancel`, `POST /jobs/{id}/retry`.
- **Response:** `Job {id, operation_id, status, total, completed, failed, progress, cancelable, result, error}`;
  SSE `event: progress|ok|skipped|failed|cancelled`, `data: {job_id,index,total,id,title,status,message}`.
- **Errores:** `E_NOT_FOUND`, `E_CANCELLED`, `E_SSE_DROPPED` ⇒ **fallback transparente a
  polling**; nunca se muestra al usuario.
- **Offline:** los jobs se reconstruyen desde `outbox` en drift; sin SSE se sondea estado
  local. La cancelación debe consultar la bandera dentro de `download_all` (hoy no:
  `MATRIZ_HIPOTESIS.md:36`). Corregir el desbordamiento del progreso antes de F2
  (`DECISIONS.md:20`, `src/http.rs:2563`).
- **Evidencia actual:** `src/http.rs:260-264,902-943,2508-2540`; `app/lib/api.dart:84,476-503`.

#### (d) `tags` / `analysis`

- **Request:** `PATCH /tracks/{id}/fields` con `{field: {value, source, confidence?}, ...}`;
  `PUT /tracks/{id}/tags`, `DELETE /tracks/{id}/tags/{tag}`;
  `POST /tracks/{id}/analyze` `{operation_id, wait:false}`, `GET /tracks/{id}/analysis`;
  `POST /tracks/{id}/metadata/export` `{fields:[...]}`.
- **Response:** mapa de `FieldValue` resultante (incluye el valor manual ganador);
  análisis `{bpm,bpm_confidence,musical_key,key_confidence,energy,confidence,policy_version}`;
  export `{ok, sha256_after, files:[...]}`.
- **Errores:** `E_PRECEDENCE`, `E_NO_LOCAL_AUDIO`, `E_SCHEMA`, `E_PARTIAL`, `E_AUTH`.
- **Offline:** la edición se confirma **primero en drift** y se replica después; análisis e
  ID3 se encolan (requieren MP3 + motor). La app **sí consume** `/analysis` y
  `/metadata/export` (hoy no los llama: `docs/f0/01-arquitecto.md` §2.2). La energía pasa
  a campo de pista con `source`, porque hoy `track['energy']` nunca se emite
  (`MATRIZ_HIPOTESIS.md:29`, `src/http.rs:1144-1166`) y el filtro es inoperante.
- **Evidencia actual:** `src/http.rs:274,277,280,296-297,1381-1406,2543-2715`;
  `src/analysis.rs:45-55,132-153`; `app/lib/api.dart:172-190,376-391`.

#### (e) `play` / preaudición

- **Request:** **no es HTTP** para la acción de sonar: `PlayIntent {track_id, set_id?, cue_in_sec?, preview:bool}`
  resuelto por `LocalAudio` sobre un archivo local de drift. HTTP sólo para bytes:
  `GET /file?path=<confinado>` si el archivo está en el motor.
- **Response:** `PlayState {status:"preparing"|"playing"|"paused"|"failed", source:"local_file", position_sec, duration_sec}`.
- **Errores:** `E_NO_LOCAL_AUDIO`, `E_FORBIDDEN_PATH`, `E_OFFLINE`; se muestran inline,
  sin expulsar de la pantalla.
- **Offline:** con archivo local, **tap = sonar** sin descarga previa (K2, H3); sin
  archivo, estado «preparando» con opción de descarga/cancelación, **sin salto silencioso**
  (`app/lib/local_audio.dart:208-220`). La preescucha usa los mismos puntos `in/out` del set
  y el único dueño del audio sigue siendo `LocalAudio` (A4).
- **Evidencia actual:** `app/lib/local_audio.dart:196-235,241-308`; `src/http.rs:266,981-1019`;
  H3/P3/P5 en `MATRIZ_HIPOTESIS.md:23,32,49`.

#### (f) `export`

- **Request:** `POST /sets/{id}/export` o `GET /playlists/{id}/export?format=m3u|json`
  con `{include_manual:true, target_folder?}`.
- **Response:** `{files:[rutas_relativas], sha256_manifest, exported_at, degraded}`.
- **Errores:** `E_FORBIDDEN_PATH`, `E_NO_LOCAL_AUDIO`, `E_PARTIAL`, `E_AUTH`.
- **Offline:** exportación **local** (drift → sidecars/M3U/JSON) sin motor; el motor sólo
  ofrece la misma operación por comodidad. Nunca bloqueo propietario: exportar/importar
  sin restricción (`docs/f0/BRIEF.md:35-36`).
- **Evidencia actual:** `src/http.rs:281-284,1499-1606`; `src/export.rs:350-489`.

#### (g) `sets`

- **Request:** `POST /sets`, `GET /sets/{id}`, `PUT /sets/{id}`,
  `POST /sets/{id}/entries:reorder`, `POST /sets/{id}/evaluate`, `POST /sets/{id}/export`.
  Entidad: `Set {id,title,entries:[{track_id,order,in_sec,out_sec,energy_override?,notes?}],
  transitions:[{kind,overlap_sec,notes?,eval?}], updated_at, revision}`.
- **Response:** Set persistido; `evaluate` devuelve pares con `{compatible,score,reason_codes,
  explanation,evidence_refs,policy_version}` calculados (no editables a mano).
- **Errores:** `E_RANGE` (0≤in<out≤duración), `SET_MISSING_DATA` (**no bloqueante**),
  `E_POLICY` si la política de compatibilidad no está fijada por humano.
- **Offline:** 100 % local en drift; `evaluate` es función pura. La cola de reproducción
  es proyección de `Set.entries`, no su almacenamiento (`docs/f0/08-sets-compat.md:13,38`).
- **Estado actual:** **NO ENCONTRADO** (`docs/f0/08-sets-compat.md:16`). Regla Camelot +7
  y escala de energía 1–10 requieren humano (`DECISIONS.md:21`; `docs/f0/PROYECTO.md:40`);
  el contrato queda **bloqueado en ese detalle**, no en la entidad.

---

## 3. Arbitraje A1–A6 y discrepancias H2/H9

| ID | Arbitraje (agente 1) | Resultado |
|---|---|---|
| A1 | Puerto `MusicSource` se mantiene en Rust para online; la app usa **una sola fachada**; el motor no escribe drift. `LocalYouTube` queda como respaldo, no como tercer adaptador principal. | **ACEPTADO con enmienda** (ADR-F1-02) |
| A2 | Doble perfil de pacing: interactivo sin `wait_sync`, descargas conservan 1,5–4 s + jitter; UA honesto sin rotación. | **ACEPTADO** (D-F0-07; `MATRIZ_HIPOTESIS.md:21`) |
| A3 | Precedencia por campo con `FieldValue`; manual gana siempre; analizado con confianza; archivo/online sólo rellenan vacío. | **ACEPTADO y reforzado** (ADR-F1-03) |
| A4 | Dueño único del audio = `LocalAudio`; prohibido reintroducir `MiniPlayer` como dueño; pestaña «Ahora suena» se retira en el diseño de 4 destinos. | **ACEPTADO** (depende de agentes 2/3) |
| A5 | CORS se sustituye por allowlist + token (ADR-F1-04); mover `#[path]` a `lib.rs` queda para F2. | **ACEPTADO, absorbido por ADR-F1-04** |
| A6 | Toda degradación lleva `degraded:true` y `engine`; `E_SSE_DROPPED` transparente. | **ACEPTADO** (§2.1) |

**H2 (resuelta por matriz, `MATRIZ_HIPOTESIS.md:9-13`):** confirmo el veredicto
**PARCIAL**: la selección manual de fuente existe (`filter_sheet.dart:705-762`,
`search_screen.dart:615-621`) pero «YouTube Music» no es un modo, sólo texto de estado
vacío (`search_screen.dart:672`). En el contrato §2(a) **no se crea** un modo «YouTube
Music»: hay un buscador con ámbito local-first y online progresivo. Queda **refutada la
forma literal**.

**H9 (resuelta por matriz, `MATRIZ_HIPOTESIS.md:14-17,29`):** confirmo **completitud
AUSENTE** y corrijo mi F0: cité `filter_sheet.dart:64,1018,1058` como prueba de
«Por completar», pero `:1018='Key'` y `:1058='Energía mínima'`. Los filtros BPM/key/
energía sí existen (`MATRIZ_HIPOTESIS.md:29`); la energía es inoperante porque
`track['energy']` nunca se emite (`src/http.rs:1144-1166`). El contrato §2(d) añade
energía como campo con procedencia y la vista «Por completar»; **sin lotes ni playlists
inteligentes** hasta F2 (K6, `docs/f0/PROYECTO.md:21`).

---

## 4. Propuesta de resolución V1–V5 (coordinación con agente 12)

> Entrego esta propuesta **al agente 12 para contrarrevisión**. Yo propongo, **no levanto**
> vetos: `DECISIONS.md:22` los mantiene bloqueantes hasta nueva revisión con evidencia.

| Veto | Resolución propuesta | Criterio que el agente 12 debe verificar |
|---|---|---|
| **V1** token/CORS embebido | Token aleatorio 32 B en `flutter_secure_storage`, inyectado en config del motor (nunca `--dart-define`); 401 en **todas** las rutas; CORS allowlist; sin `detached`, `stop()` al salir | Test sin `Authorization` sobre ~40 rutas (`src/http.rs:256-300`) ⇒ 401; `Origin` externo ⇒ sin `Access-Control-Allow-Origin` |
| **V2** LAN sin puerta | `0.0.0.0` **off por defecto**; activación explícita en Ajustes + token + TLS; en Android prohibida mientras el binario se compile sin TLS | Guard en CLI que rechace host no-loopback con token vacío; prueba de que no hay listen LAN por defecto |
| **V3** token visible/horneable | Ningún widget muestra el token; borrar `JUICY_TOKEN` de `String.fromEnvironment`; config con permisos 0600; gate CI de secretos | Búsqueda de `widget.settings.token` y `dart-define` ⇒ 0; gate en `.github/workflows/*` |
| **V4** `dir`/`path` sin confinar | Derivar raíz de `st.default_out_dir`; canonicalizar + `starts_with` revalidado antes de escribir; `path` de importación sólo del picker y extensiones permitidas | Tests con `dir=/etc`, `path=/etc/passwd`, `../`, symlinks ⇒ `E_FORBIDDEN_PATH` |
| **V5** cookies de navegador | Eliminar `cookies_from_browser` de los DTOs HTTP (`ListBody`, `DownloadBody`) y de `build_download_options` en la vía HTTP; dejarlo sólo en CLI con consentimiento | POST `/list`/`/download` con `cookies_from_browser` ⇒ `E_SCHEMA`; sin cadena en `app/lib/**` |

Añadidos para la misma ronda: **C1** queda resuelto por V1; **C2** por V4; **C3** (hash
esperado) y **C4** (licencias GPL/AGPL, licencia de `youtube_explode_dart`, formatos DJ y
aviso legal) **siguen en humano** (`docs/f0/12-revisor.md:58-62`, `DECISIONS.md:25`).
El README contradice el UA honesto (`README.md:331,361` vs `src/pacing.rs:19-22`):
corrección documental, sin código de producto, antes de release.

---

## 5. Veredicto final F1

## **APROBAR_CONDICIONADO**

**Fundamento.** Los ADR-F1-01…04 y los contratos §2 son coherentes con la identidad
local-first y con la decisión humana `D-F0-06`. No hay consenso de ronda: del requerimiento
`DECISIONS.md:32` (agentes 1, 2, 3, 4 y 12) sólo existe este entregable del agente 1;
`docs/f1/CONSOLIDACION.md:25-31` marca los demás como **PENDIENTE**. En aplicación de la
regla `DECISIONS.md:38-39`, **yo decido en esta ronda y registro las objeciones**.

**Condiciones (todas antes de F2):**
1. Agente 12 reverify V1–V5 con la evidencia de §4 y levante `D-F0-13` por escrito.
2. Agentes 2, 3 y 4 emitan su veredicto en `docs/f1/CONSOLIDACION.md:25-31`; el agente 4
   cierre esquema/migraciones y el 5 el contrato de `confidence`.
3. Verificación de licencia e integridad de **drift 2.35.4 MIT** por agente 12 (`D-F0-06`).
4. Puertas humanas abiertas: D-F0-10 (sets), D-F0-12 (Camelot +7 / escala energía),
   D-F0-15 (CI/dispositivo) y D-F0-16 (legal/README). No las cruzo.
5. Corrección documental del README (`README.md:331,361`) y del overflow `src/http.rs:2563`
   en F2 (este último ya aprobado en `DECISIONS.md:20`).

**Objeciones registradas:**
- **O-1 (agente 12, sustantiva):** V1–V5 permanecen abiertos; mi propuesta §4 es diseño,
  no levantamiento. F2 sigue bloqueado por `DECISIONS.md:22`.
- **O-2 (agentes 2/3/4, formal):** veredictos PENDIENTES en
  `docs/f1/CONSOLIDACION.md:27-30`. No atribuyo contenido que no han emitido; se registran
  como objeción por ausencia, no como desacuerdo.
- **O-3 (humano):** `D-F0-06` condiciona drift a verificación previa; `D-F0-10/12/15/16`
  requieren firma humana.
- **O-4 (mía, técnica):** el detalle de compatibilidad de sets queda bloqueado en la
  política Camelot/energía; la entidad y el contrato sí quedan definidos.

**No apruebo** ninguna puerta humana, ningún gasto, ningún cambio de código y ningún
levantamiento de veto en nombre de otro agente.

---

## 6. Resumen ejecutivo (≤25 líneas)

1. Veredicto F1: **APROBAR_CONDICIONADO**; decide el agente 1 por falta de consenso (`DECISIONS.md:38-39`).
2. ADR-F1-01: drift 2.35.4 MIT es fuente de verdad; blob y `state.json` pasan a derivados (`DECISIONS.md:15`).
3. ADR-F1-02: motor = ayudante opcional; 5 operaciones esenciales funcionan sin motor.
4. ADR-F1-03: `FieldValue` con `source`/`confidence`; manual nunca se sobrescribe.
5. ADR-F1-04: token obligatorio, CORS allowlist, LAN off + TLS, rutas confinadas, sin cookies HTTP.
6. Contratos definidos para search, import, jobs/SSE, tags/analysis, play/preaudición, export y sets.
7. Errores tipados: `E_AUTH`, `E_FORBIDDEN_PATH`, `E_PRECEDENCE`, `E_PARTIAL`, `E_PROVIDER`, `E_OFFLINE`, entre otros.
8. `degraded` ≠ `error`: timeout/SSE tras guardar no muestra error ni cambia de pantalla.
9. A1 ACEPTADO con enmienda; A2, A3, A6 ACEPTADOS; A4 depende de agentes 2/3; A5 absorbido por seguridad.
10. H2: **PARCIAL**; no existe modo «YouTube Music» (`MATRIZ_HIPOTESIS.md:9-13`).
11. H9: completitud **AUSENTE**; corrijo mi F0 (`filter_sheet.dart:1018='Key'`, `:1058='Energía mínima'`).
12. V1–V5: propuesta de resolución entregada al agente 12; **yo no levanto vetos**.
13. Bloqueo humano: licencia/integridad de drift, sets, Camelot +7/escala energía, CI/dispositivo, legal/README.
14. Objeciones O-1…O-4 registradas; F2 no empieza hasta cerrar las 5 condiciones.
