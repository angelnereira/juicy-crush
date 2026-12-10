# DECISIONS.md — juicy-crush

Registro de decisiones trazables. Ninguna entrada representa aprobación humana
salvo que diga explícitamente `APROBADO_HUMANO`; en F0 **no se emitió ninguna**.

## F0 — Diagnóstico (2026-12-01)

| ID | Decisión | Estado | Dueño / evidencia |
|----|----------|--------|-------------------|
| D-F0-01 | F0 es sólo diagnóstico; cero cambios de código de producto | **CERRADA** | 12/12 informes en `docs/f0/`; `git status` sin cambios de `src/` ni `app/lib/` |
| D-F0-02 | Cerrar F0 con 12/12 informes y matriz consolidada | **CERRADA** | `docs/f0/MATRIZ_HIPOTESIS.md` |
| D-F0-03 | La fuente de verdad será la BD local; el motor Rust queda como ayudante opcional | **APROBADA POR EQUIPO (F1 ADR)** | Agentes 1 y 4; `docs/f0/01-arquitecto.md`, `04-datos.md` |
| D-F0-04 | El blob de `SharedPreferences` no se convierte en fuente de verdad | **VETO DEL ARQUITECTO** | `local_library.dart:3-23`; `main.dart:150-152` |
| D-F0-05 | La BD SQLite en Rust es espejo *shadow* sin consumidor; no declararla fuente de verdad | **ABIERTA → F1** | `0001_init.up.sql:243-255`; `/search` escanea snapshot `http.rs:2247-2288` |
| D-F0-06 | Adoptar BD local en Flutter: **drift 2.35.4 (MIT)** | **APROBADO_HUMANO (2026-12-01)** | Elección del usuario; agente 12 debe verificar licencia e integridad antes de F2 |
| D-F0-07 | Dos perfiles de pacing: interactivo (baja latencia) y descargas (respeta límites); UA honesto sin rotación | **ABIERTA → F1** | Agentes 1, 7, 12; `pacing.rs:44-46`, `music_source.rs:99`, `downloader.rs:341` |
| D-F0-08 | «Tap = sonar»: reproducir archivo local sin descarga previa obligatoria y con estado «preparando» si hace falta red | **ABIERTA → F1** | Agentes 2, 9; `selected_track.dart:10`, `local_audio.dart:196-235` |
| D-F0-09 | Resultado de importación parcial: clasificar por `job.failed`, mostrar «18 de 20, 2 fallaron» inline, sin cambiar de pantalla | **ABIERTA → F1** | Agentes 6, 10; `home_screen.dart:162-166,185`, `api.dart:84` |
| D-F0-10 | Sets como entidad nueva; **no** sustituir playlists por sets sin confirmación humana | **ABIERTA → F1 / HUMANO** | Agente 8: entidad NO ENCONTRADA; agente 2 la eleva a puerta |
| D-F0-11 | Corregir el overflow `5 + pct * 9 / 10` que rompe el análisis en segundo plano | **APROBADA PARA F2** | `http.rs:2563`; `wait=true` funciona porque pasa `progress=None` (`:2641`) |
| D-F0-12 | Unificar los dos mapas Camelot (`db.rs:268,280` vs `recommend.rs:68-69,406-409`) y fijar escala de energía 1–10 | **ABIERTA → F1 / HUMANO D8** | Agentes 5, 8 |
| D-F0-13 | Vetos de seguridad V1–V5 bloquean F2 hasta resolución | **REGISTRADA — BLOQUEA F2** | `docs/f0/12-revisor.md`; `http.rs:251-254,301,310-326,589-594`, `settings_screen.dart:195-198` |
| D-F0-14 | Sin IA externa, sin envío de biblioteca y sin credenciales de usuario en código/logs | **VIGENTE** | Principio local-first; `docs/f0/BRIEF.md` |
| D-F0-15 | QA en dispositivo, push del tag y CI de Flutter bloqueados por facturación/token/USB | **BLOQUEADO_HUMANO** | `docs/f0/11-qa.md`; `docs/ESTADO_QA_DISPOSITIVO.md:67-78` |
| D-F0-16 | Aviso legal del README desactualizado (rotación de UA ya no existe) y licencias GPL/AGPL/formatos DJ requieren dictamen | **BLOQUEADO_HUMANO** | `README.md:19,331,361,364` vs `pacing.rs:19-22` |

## F1 — Modelo y diseño (autorizado 2026-12-01)

| ID | Decisión | Estado | Dueño |
|----|----------|--------|-------|
| D-F1-00 | Ejecutar F1 completo: modelo de datos, contratos app↔motor, 6 pantallas, sistema de diseño y resolución de vetos, **sin código de producto** | **AUTORIZADO_HUMANO** | 12 escuadras |
| D-F1-01 | Aprobación de F1 requiere a los agentes 1, 2, 3, 4 y 12; sin consenso en una ronda decide el 1 y registra objeción | **EN CURSO** | 1, 2, 3, 4, 12 |

## F2 — Implementación (iniciada 2026-12-01)

| ID | Decisión | Estado | Dueño |
|----|----------|--------|-------|
| D-F2-00 | Iniciar F2 previa instrucción «Continue» del usuario tras el cierre de F1; alcance limitado a lo no bloqueado por puertas humanas | **REGISTRADA** | `kaizen-equipo` |
| D-F2-01 | Wave 1 con archivos disjuntos: datos (4), jobs+seguridad Rust (6), audio (9), diseño (3), sets (8), análisis (5) | **EN CURSO** | 4, 6, 9, 3, 8, 5 |
| D-F2-02 | G1–G5 se implementan en código pero el veto no se levanta hasta tests verdes y reauditoría del agente 12 | **VIGENTE** | 6, 12 |
| D-F2-03 | Camelot canónico `db.rs:268-294`; `recommend.rs` como adaptador rotado +7 con `gates:["D8"]` | **APROBADA POR ARBITRAJE** | 1 (D-F1-13) |
| D-F2-04 | KPI canónico K4 p95 ≤200 ms @5.000; ¬150 ms y 300 ms son objetivos internos | **APROBADA POR ARBITRAJE** | 1 (D-F1-14) |
| D-F2-05 | `downloaded_file` entra en esquema v1 | **APROBADA POR ARBITRAJE** | 1 (D-F1-15) |

## Reglas de cierre de fase

- F0 requiere aprobación de los 12: **12/12 informes entregados**; veredicto
  plasmado en `docs/f0/MATRIZ_HIPOTESIS.md`.
- F1 requiere aprobación de 1, 2, 3, 4 y 12. Sin consenso en una ronda decide
  el agente 1 y registra la objeción aquí.
- F3: máximo 3 ciclos de revisión; luego arbitra el agente 1.
- Ningún agente ejecuta gasto, pagos, acciones ofensivas ni cambios
  regulatorios sin humano.

## F1 — Arquitectura y contratos (append del agente 1, 2026-12-01)

Registro añadido por APPEND; no modifica las entradas anteriores. Evidencia:
`docs/f1/01-arquitectura-contratos.md`. Ninguna entrada de esta sección es aprobación
humana salvo que diga explícitamente `APROBADO_HUMANO`.

| ID | Decisión | Estado | Dueño / evidencia |
|----|----------|--------|-------------------|
| D-F1-02 | ADR-F1-01: drift 2.35.4 (MIT) es la única fuente de verdad; blob de SharedPreferences y `state.json` del motor pasan a derivados; sin cutover silencioso | **APROBADA POR EQUIPO (condicionada a D-F0-06)** | Agente 1; `docs/f1/01-arquitectura-contratos.md` §1 · ADR-F1-01 |
| D-F1-03 | ADR-F1-02: frontera app↔motor = HTTP/JSON en loopback con token; motor = ayudante opcional; buscar/editar/organizar/sets/reproducir/exportar funcionan sin motor | **APROBADA POR EQUIPO** | Agente 1; ADR-F1-02 |
| D-F1-04 | ADR-F1-03: sincronización y precedencia por campo con `FieldValue{source,confidence,revision}`; manual nunca se sobrescribe; analizado corregible; online sólo con importación explícita | **APROBADA POR EQUIPO** | Agente 1; ADR-F1-03 |
| D-F1-05 | ADR-F1-04: seguridad deny-by-default — token obligatorio en todo listen, CORS allowlist, LAN off + TLS, `dir`/`path` confinados, sin cookies-from-browser por HTTP, proceso no detached | **PROPUESTA AL AGENTE 12** | Agente 1 → 12; ADR-F1-04, §4 |
| D-F1-06 | Contratos app↔motor de search, import, jobs/SSE, tags/analysis, play/preaudición, export y sets; errores tipados; `degraded` ≠ `error` | **APROBADO POR EQUIPO (diseño)** | Agente 1; §2 |
| D-F1-07 | Arbitraje A1 enmendado, A2/A3/A6 aceptados, A5 absorbido por seguridad, A4 condicionado a los agentes 2/3 | **ARBITRADA** | Agente 1; §3 |
| D-F1-08 | H2 queda PARCIAL (no existe modo «YouTube Music»); H9 queda con completitud AUSENTE — corrijo la cita de mi F0 (`filter_sheet.dart:1018='Key'`, `:1058='Energía mínima'`) | **CERRADA POR MATRIZ** | Agentes 1 y 12; `docs/f0/MATRIZ_HIPOTESIS.md:9-17`; §3 |
| D-F1-09 | Propuesta de resolución V1–V5 enviada al agente 12; el arquitecto **no levanta vetos**; `D-F0-13` sigue bloqueando F2 | **PENDIENTE DE CONTRARREVISIÓN** | Agente 1 → 12; §4 |
| D-F1-10 | **Veredicto F1 del agente 1: APROBAR_CONDICIONADO.** Sin consenso en la ronda (agentes 2, 3, 4 y 12 PENDIENTES en `docs/f1/CONSOLIDACION.md:27-30`), decide el agente 1 y registra objeciones | **ARBITRADO — F2 BLOQUEADO** | Agente 1; `DECISIONS.md:38-39`; §5 |
| D-F1-11 | Condiciones para F2: (1) agente 12 reverify V1–V5; (2) veredictos de 2/3/4 y cierre de esquema y `confidence`; (3) verificación de licencia/integridad de drift; (4) puertas humanas D-F0-10/12/15/16; (5) corrección de `README.md:331,361` y del overflow `src/http.rs:2563` | **ABIERTA — BLOQUEA F2** | Agente 1; §5 |
| D-F1-12 | Objeciones registradas: O-1 vetos V1–V5 abiertos (agente 12); O-2 veredictos ausentes de 2/3/4 (objeción formal por ausencia, no desacuerdo); O-3 puertas humanas; O-4 política de compatibilidad de sets bloqueada | **REGISTRADAS** | Agente 1; §5 |

### Nota de cierre de ronda

- Este append **no** contiene `APROBADO_HUMANO`; la autorización de F1 es `D-F1-00`.
- F2 no empieza hasta que `docs/f1/CONSOLIDACION.md:25-31` cierre los cinco veredictos
  y se levante `D-F0-13` con evidencia del agente 12.
- El agente 1 no aprueba en nombre del humano ni de los agentes 2, 3, 4 o 12.

## Cierre de F1 — arbitraje final del agente 1 (2026-12-01)

Append de cierre; **no modifica** las entradas anteriores. Insumo:
`docs/f1/CONSOLIDACION.md:3-4` (12/12 informes) y `:27-31` (5/5 aprobadores con
`APROBAR_CONDICIONADO`). No hay desacuerdo de fondo: hay condiciones. Ratifico el
veredicto `D-F1-10`: **APROBAR_CONDICIONADO**. Esta sección **no contiene
`APROBADO_HUMANO`** y no levanta veto alguno.

### D-F1-13 — Rueda Camelot canónica (una sola para F2)

- **Decisión:** canónica = **`src/db.rs:268-294` (Am=1A, C=1B)**, la rueda estándar,
  según el contrato del agente 5 (`docs/f1/05-contrato-analisis.md:99-106`; anclas
  `src/db.rs:2344-2345`) y coherente con la etiqueta ID3 TKEY (`src/export.rs:218-220`).
- **Relación con la otra:** `src/recommend.rs:68-74` es **la misma rueda rotada +7**
  (Am=8A, C=8B; `src/recommend.rs:406-409`). Al ser rotación uniforme conserva
  distancias internas, pero sus etiquetas son incompatibles con la exportación y con
  la rueda canónica. En F2: un único módulo `camelot_of` con
  `policy_version="camelot-v1"`; el mapa de `recommend.rs` queda como **adaptador de
  compatibilidad** a migrar (restar 7 módulo 12 sobre claves derivadas, en modo
  `shadow`, sin cutover). La propuesta del agente 8
  (`docs/f1/08-contrato-sets.md:14,73`) queda **rechazada como rueda canónica** y
  registrada como objeción O-5 (arbitraje, no consenso).
- **Bajo puerta humana D8:** el *significado musical* del salto +7 (regla C3,
  `docs/f1/08-contrato-sets.md:84`; `docs/f0/PROYECTO.md:40`) y la escala de energía
  1–10 (`docs/f1/05-contrato-analisis.md:108-116`). Hasta D8: `SET_KEY_PLUS7` es
  `warn` con `gates:["D8"]`, nunca `ok`; la energía se mapea desde el sidecar 0–1
  con conversión explícita y bandera de gate (`docs/f1/08-contrato-sets.md:75`).

### D-F1-14 — Umbrales de latencia: contrato único

- **KPI canónico:** **K4 — p95 ≤200 ms @5.000 pistas**
  (`docs/f0/PROYECTO.md:19`), confirmado por QA (`docs/f1/11-plan-pruebas.md:12-14,158`).
  Es el único criterio de aceptación externo.
- **Objetivo interno (stretch):** **p95 ≤150 ms @5.000** y **primer resultado visible
  ≤300 ms** (`docs/f1/07-contrato-busqueda.md:287-288`). Sirven de margen de
  diseño; si se incumple el interno pero se cumple K4, se acepta con aviso, no se
  rechaza. Si se incumple K4, se rechaza aunque el interno se cumpla.
- **No son KPI:** ≤300 ms @20.000 es prueba de estrés
  (`docs/f1/11-plan-pruebas.md:14,87`); T11 <200 ms @10.000
  (`docs/f1/04-esquema-drift.md:392`) es control de regresión del mismo K4, no un
  umbral nuevo. Queda registrada la objeción O-6 del agente 7 (quería 150 ms como
  umbral F1).
- **Medición única:** `Stopwatch` desde el disparo de `debounce` hasta el primer
  pintado de `local_ready`, 50 muestras con 5 descartadas, salida
  `build/qa/search_latency.json` (`docs/f1/07-contrato-busqueda.md:287`,
  `docs/f1/11-plan-pruebas.md:100-105`) y `expectNoPacingCalls()` en la ruta local
  (`docs/f1/07-contrato-busqueda.md:305`). Sin este JSON no hay evidencia de K4.

### D-F1-15 — Hueco de esquema `downloaded_file`

- **Decisión:** **se añade en v1** del esquema drift. Enmienda al entregable del
  agente 4 (`docs/f1/04-esquema-drift.md:43-72`); objeción O-7 resuelta por arbitraje.
- **Motivo:** el agente 7 reporta que `downloaded` se deriva hoy de
  `source_ref.path_rel` + existencia del archivo
  (`docs/f1/07-contrato-busqueda.md:89-91`; `docs/f1/04-esquema-drift.md:63-72`),
  lo que exige un `stat` por fila, no distingue `presente/ausente/stale` y
  compromete K4 sobre 5.000 filas. Sin señal durable no son verificables K1 (5/5
  operaciones sin red, `docs/f0/PROYECTO.md:16`) ni K2 (100 % de filas locales con
  un toque, `:17`).
- **Forma:** tabla `downloaded_file(track_id, path_rel, sha256, size, kind, status,
  validated_at)` con índice por `track_id` y `UNIQUE(track_id,path_rel)`. Alimenta
  el estado `ready` y `source.localMissing`
  (`docs/f1/09-contrato-reproduccion.md:29,87`) y la regla «si existe archivo local,
  sonar» (`:13,155,184`). Se puebla en el seed con verificación de hash y se
  revalida al importar/exportar; **sin cutover** (F1-2). Posponerla queda rechazado.

### D-F1-16 — Cierre formal de F1

- 12/12 informes (`docs/f1/CONSOLIDACION.md:3`) y 5/5 veredictos
  `APROBAR_CONDICIONADO` (`:27-31`): fase de diseño **CERRADA**. Veredicto final
  ratificado: **APROBAR_CONDICIONADO**; conviven condiciones, no objeciones de fondo.
- Condiciones que permanecen: **G1–G5** (`docs/f1/12-resolucion-vetos.md:8-14,27,33,38,47,52`),
  **F1-1…F1-5** (`docs/f1/04-esquema-drift.md:407-416`), **D8**, **D-F0-10**,
  **D-F0-16**, **D1–D3** y CI/dispositivo (`D-F0-15`).
- Objeciones registradas: **O-5** (agente 8, rueda), **O-6** (agente 7, umbral),
  **O-7** (agente 7, hueco de esquema) — las tres resultan de arbitraje del agente
  1, no de consenso. Se mantienen O-1…O-4 (`D-F1-12`).

### D-F1-17 — Bloqueos de F2 y trabajo paralelo

**Bloquean el inicio de F2 (gate de entrada):**
- **G1–G5:** V1–V5 están levantadas **sólo en diseño**
  (`docs/f1/12-resolucion-vetos.md:8-12`); exigen prueba en código y reauditoría
  del agente 12. `D-F0-13` sigue vigente hasta que los cinco gates estén verdes.
- **Humanos:** D8 (+7 y escala energía), D-F0-10 (sets no sustituyen playlists),
  D-F0-16 (aviso legal, GPL/AGPL, licencias y formatos DJ), D1/D2/D3
  (proveedor/OAuth/UA-cookies).
- **CI y dispositivo:** facturación GitHub Actions, push del tag y Pixel conectado
  (`D-F0-15`; `docs/f1/04-esquema-drift.md:393,414`).
- **Evidencia previa:** licencia/integridad de drift 2.35.4 MIT antes de añadir la
  dependencia (`D-F0-06`).

**Bloquean la activación de capacidades dentro de F2 (no la escritura de código):**
- **F1-1:** verificar FTS5 + `unicode61 remove_diacritics 2` + `trigram` en Android
  ARM64 y escritorio antes de activar la búsqueda local.
- **F1-3:** emitir `energy`/`cue_points` en `track_value` antes de activar filtros
  y «Por completar».

**Puede implementarse en paralelo sin saltarse ninguna puerta ni tocar datos reales:**
1. Módulo único `camelot_of` con la rueda canónica D-F1-13, tests Am→1A / C→1B y
   función de backfill en modo `shadow` (sin ejecutar sobre biblioteca del usuario).
2. Esquema drift v1 con `downloaded_file`, FTS5 por `customStatement`, migraciones
   up/down y tests T1/T5/T6 en escritorio; activación en dispositivo supeditada a F1-1.
3. Funciones puras de sets (`validate_set`, `evaluate_pair`, `energy_curve`,
   `set_duration`) con `policy_version` y `gates:["D8"]`; sin habilitar +7 ni escala
   de energía hasta que D8 se cierre.
4. Navegación de 4 destinos, mini-player ≤72 dp, editor colapsable, errores tipados
   y banners inline, respetando O1–O5 del agente 3 y O1/O2 del agente 2.
5. Corrección del overflow `src/http.rs:2563` (`D-F0-11`, ya aprobada) y corrección
   documental de `README.md:331,361`.
6. Controles de seguridad G1–G5 con sus tests: se pueden escribir ya, pero el veto
   **no se levanta** hasta que estén verdes y el agente 12 reaudite.

**Límite:** este arbitraje no aprueba código, gasto, despliegue, salto de puertas
humanas ni levantamiento de vetos en nombre del humano o de los agentes 2, 3, 4 o 12.

## F0-v0.1 — Decisiones humanas para la ejecución (2026-12-07)

Las cuatro puertas se presentaron al usuario con opciones y fueron respondidas
el 2026-12-07. No son aprobaciones emitidas por agentes.

| ID | Decisión | Estado | Consecuencia |
|----|----------|--------|--------------|
| H-1 | Retirar la descarga de audio de YouTube del camino de reproducción: sin archivo local, la pista se marca «no disponible» | **APROBADO_HUMANO 2026-12-07** | Lote 3 de `docs/product/ROADMAP.md`: `local_audio.dart` y su test |
| H-2 | Congelar el historial de métricas y el `trend_score` derivado; conservar fecha de consulta | **APROBADO_HUMANO 2026-12-07** | Lote 6: `src/metrics.rs` |
| H-3 | Primer adaptador del servicio de adquisición: sólamente archivos del usuario, sin credenciales de YouTube | **APROBADO_HUMANO 2026-12-07** | Lote 2: `src/acquisition.rs` |
| H-4 | Actualizar documentación markdown e integrar la línea base v0.1 en `AGENTS.md` sin borrar instrucciones válidas | **APROBADO_HUMANO 2026-12-07** | Lote 7: `AGENTS.md`, `docs/product/`, `docs/architecture/`, `README.md`, `Cargo.toml` |

Nota: desarrollar el servicio propio de adquisición **no elimina** las restricciones
aplicables a YouTube (ADR-00Y). H-5 (facturación/GitHub Actions) y H-6 (QA en
dispositivo) siguen **BLOQUEADO_HUMANO**; H-7 (dictamen legal de licencias) sigue
abierta como `D-F0-16`.

## Decisiones de producto — Music Lake y estado de audio (2026-12-09)

| ID | Decisión | Estado |
|----|----------|--------|
| D-LAKE-01 | Carpeta común `MusicLake` para todos los audios; playlists por referencia a Track ID; dedup por SHA-256 | **APROBADO_HUMANO 2026-12-09** (petición explícita del usuario) |
| D-LAKE-02 | Indicador mínimo de estado (punto de color) persistente en toda la interfaz: sin descargar / importando / en el dispositivo | **APROBADO_HUMANO 2026-12-09** |
| D-LAKE-03 | Búsqueda avanzada por metadata y nombre de canción, extensible a letra | **APROBADO_HUMANO 2026-12-09** |
| D-LAKE-04 | La descarga de audio desde YouTube sigue retirada; Music Lake no la habilita (ADR-00Y) | **VIGENTE** |
| D-LAKE-05 | Ejecutar migración de bibliotecas existentes a Music Lake (inventario, hash, reescritura de referencias, journal y backup según ADR-00W). El humano autorizó ejecutar migraciones sin miedo: no hay usuarios en producción ni servidor central, sólo la app compilada | **APROBADO_HUMANO 2026-12-09** |

Ningún agente aprobó estas decisiones: las planteó el usuario y se registran
aquí para trazabilidad. `D-LAKE-05` registra la autorización humana ya emitida;
no la amplía, no ejecuta la migración y no consigna resultados de ejecución.

**Ejecución de D-LAKE-05 (2026-12-09):** migración aplicada sobre `/mixes`
(97 MP3 → 92 únicos, 5 duplicados evitados, 92 referencias, 34 manifiestos
reescritos, 0 errores). Rollback real probado y revertido con nueva aplicación.
Resultados completos en `docs/architecture/ADR/ADR-00W-music-lake.md`.

## Ambigüedad detectada en el contraste de capacidades (2026-12-09)

- **A-ADAPT-01**: la UI de Ajustes ofrece la opción de calidad `WAV`
  (`app/lib/screens/settings_screen.dart:379-397`), pero `JuicyAppearance.load()`
  (`app/lib/widgets/appearance.dart:56-60`) sólo acepta `max`/`optimized`/`both`.
  Detectado en `ADAPTACION_FLUTTER.md` B-9. Se registra como **pregunta/ADR**, no
  la decide un agente: ¿WAV es perfil de exportación, de importación o se retira
  del selector? Estado: **RESUELTA 2026-12-09** por la consistencia aplicada en
  la ejecución F1–F3 (orden explícita del humano): la UI ofrece `wav` y
  `JuicyAppearance.load()` pasa a aceptarlo. Ver §«Ejecución F1–F3» más abajo;
  no es una decisión nueva emitida por un agente.

## Ejecución F1–F3 de las capacidades adaptadas (2026-12-09)

Append de registro de la orden explícita del humano de implementar las capacidades
aprovechables. **La aprobación es humana** (`APROBADO_HUMANO 2026-12-09`); este
registro no la emite, no la amplía y no decide nada nuevo. Contrato técnico:
`docs/architecture/ADR/ADR-00V-capacidades-adaptadas.md`. Evidencia de contraste:
`docs/auditoria-v0.1/ADAPTACION_SNAPTUBE.md:57-66`, `ADAPTACION_RUST.md:122-136`,
`ADAPTACION_FLUTTER.md:117-143`.

| ID | Registro | Estado | Dueño / evidencia |
|----|----------|--------|-------------------|
| E-ADAPT-01 | Ejecutar **F1** (contratos `Format`/`QualityOption`/`DownloadJob` con fixtures sintéticos), **F2** (transporte por rangos y reanudación sobre fuentes autorizadas) y **F3** (caché TTL, flags, `MetadataMapper`, permisos), con escuadras paralelas y archivos disjuntos | **APROBADO_HUMANO 2026-12-09** | Orden explícita del humano; ADR-00V; `ADAPTACION_SNAPTUBE.md:99` |
| E-ADAPT-02 | Adoptar sólo los patrones `R` (contrato `Format`/`QualityOption`, rangos/reanudación/`HeaderStore` RFC 9110, caché TTL con reloj sintético, flags versionados, `UrlNormalizer`, `MetadataMapper`, `StoragePermissionPort`, inventario); **no** adoptar la pipa de adquisición de YouTube | **REGISTRADA** (desarrollo de E-ADAPT-01) | ADR-00V §Decisión y §«Lo que NO se adopta»; `DECISIONS.md:210-213`, `:222`; `ADR-00Y` |
| A-ADAPT-01 | Consistencia aplicada: la UI ofrece `wav` y `JuicyAppearance.load()` pasa a aceptarlo; la ambigüedad queda **resuelta**, sin redefinir el significado de `wav` | **RESUELTA — APROBADO_HUMANO 2026-12-09** | Orden explícita del humano; `app/lib/screens/settings_screen.dart:379-397`, `app/lib/widgets/appearance.dart:56-60` |

**KPI de la ejecución** (verificables sin red): 0 tablas `itag→calidad`, 0 literales
`itag=`→calidad en contratos y selector, 0 sockets salientes en fixtures, 0 valores
reales de token/clave, 0 flags activos por defecto, 0 filas `trafico_observado`,
`denied` ⇒ 0 escrituras, `Unmapped(reason)` ante campo ausente y verde de
`cargo test` / `flutter test` / `flutter analyze` sin reducir guardas. **Las cifras de
tests las añade el coordinador al cierre**; aquí no se consignan.

Permanecen `BLOQUEADO_HUMANO` la puerta A+V, la descarga/importación/cache de audio
de YouTube, firma/POT/Innertube y H-5/H-6/H-7 (`DECISIONS.md:210-213`,
`ADAPTACION_SNAPTUBE.md:70-77`). Ningún agente aprueba en nombre del humano ni
emite dictamen legal.

## Reproduccion en buffer para pistas no descargadas (2026-12-10)

| ID | Decisión | Estado |
|----|----------|--------|
| D-STREAM-01 | Si una pista no tiene archivo local, el tap la reproduce en buffer en memoria (URI temporal del manifiesto de audio) sin escribir ningún archivo en la biblioteca ni en Music Lake; el punto de estado sigue en «Sin descargar». La descarga persistente con `yt-dlp` sigue retirada (410 en `/download`) | **APROBADO_HUMANO 2026-12-10** (sustituye H-1 sólo para buffer volátil) |
| D-DATA-01 | Eliminar datos e imágenes hardcodeadas/mocks del código de producción: sin consultas de ejemplo en Búsqueda y sin logo como carátula falsa; las carátulas son reales o generadas | **APROBADO_HUMANO 2026-12-10** |

## Métricas públicas vs señales de charts (2026-12-09)

| ID | Decisión | Estado |
|----|----------|--------|
| D-MET-01 | Separar métricas públicas (vistas/likes/comentarios/suscriptores/audiencia mensual) de las señales de chart por ranking, con frecuencia y tipo de señal declarados; nunca derivar un rank desde `view_count` | **APROBADO_HUMANO 2026-12-09** (investigación del usuario) |
| D-MET-02 | Sin serie histórica ni tendencia propia (H-2 sigue vigente): la velocidad sólo se muestra si la declara la fuente del chart; el `dislike_count` público no existe y no se inventa | **VIGENTE** |
| D-MET-03 | Sincronización de playlists importadas: aplicar altas/bajas/reorden del watcher sin pisar ediciones locales (tags, cues, procedencia, dot) y retirar la llamada muerta al downloader retirado | **APROBADO_HUMANO 2026-12-09** |

Especificación completa: `docs/auditoria-v0.1/METRICAS_Y_CHARTS.md`.
| D-MET-04 | Backend intermediario de sincronización: la API key (si se usa Data API v3) vive sólo en el motor/servidor, nunca en Flutter; cadencias 15 min (tendencias) y 6–24 h (semanales); purga de metadatos a 30 días; SWR + delta `GET /charts/sync?since=`; refresco con workmanager/BGTaskScheduler. El núcleo sigue sin depender de servidor central ni cuenta | **APROBADO_HUMANO 2026-12-09** |
| D-MET-05 | Esquema Drift v3 para charts: `chart_snapshots`, `chart_entries` (con `rank_delta`), `media_metrics` y `sync_state`; requiere migración versionada 2→3 | **APROBADO_HUMANO 2026-12-09** |

**Ejecución D-MET-01..05 (2026-12-10):** modelo separado y snapshots/delta en
Rust, Drift v3 y SWR en Flutter implementados y verificados (148 Rust, 263
Flutter). Workmanager diferido: sin backend remoto configurado no hay delta
que pedir en segundo plano; el contrato `/charts/sync` ya es el estable.

## Tap-to-play en buffer, canciones y playlists (2026-12-10)

| ID | Decisión | Estado |
|----|----------|--------|
| D-STREAM-02 | Si la URI directa de buffer no abre en el dispositivo, se usa un spool temporal a MP3 (búfer volátil en caché, borrado al cambiar de pista/dispose); sigue sin persistir en biblioteca ni Music Lake | **APROBADO_HUMANO 2026-12-10** |
| D-YTM-01 | La búsqueda estilo YouTube Music clasifica canciones (canal «Artista - Topic») frente a vídeos y las pone primero, con `media_type`/`is_song` en los resultados | **APROBADO_HUMANO 2026-12-10** |
| D-LIST-01 | Añadir canciones a una playlist (referencia idempotente) y reordenarlas desde el detalle, con fallback local sin servidor | **APROBADO_HUMANO 2026-12-10** |

## Gestos, háptica, animaciones y notificaciones (2026-12-10)

| ID | Decisión | Estado |
|----|----------|--------|
| D-UX-01 | Transiciones con predictive-back en Android y fade-forwards/cupertino en el resto (`pageTransitionsTheme` en ambos temas); háptica centralizada y desactivable en Ajustes; swipe en mini-player (siguiente/anterior/abrir) y swipe-down en la carátula del reproductor para cerrar | **APROBADO_HUMANO 2026-12-10** |
| D-UX-02 | Notificaciones del sistema: reproducción con carátula real de la pista (media notification) y progreso de descargas/importaciones con `flutter_local_notifications` (best-effort, sin romper la app si no hay plugin) | **APROBADO_HUMANO 2026-12-10** |

## Correccion D-UX-02/D-UX-03 tras auditoria (2026-12-10)

| ID | Correccion | Estado |
|----|------------|--------|
| D-UX-03 | `DownloadNotifications.init()` ya NO pide `POST_NOTIFICATIONS` en frio (contradecia el manifiesto y la puerta D7): inicializa sin solicitar (iOS con permisos en false) y el permiso se pide una sola vez, contextualmente, en la primera descarga/importacion iniciada por el usuario, con try separado del init. Notificaciones de descarga con visibilidad `private`. Ademas: la cola de reproduccion publica ahora la caratula real de cada pista (antes solo la pista actual) y el mini-player abre con swipe arriba. Origen: BLOCK de `security` + observaciones de `verificador-evidencias` sobre v0.11.0. | **CORREGIDO_EN_CODIGO 2026-12-10** — el cierre formal de D7 sigue siendo humano |
