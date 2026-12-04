# Informe ejecutivo F0 — Rediseño de juicy-crush

Fecha: 2026-12-01 · Fase: **F0 Diagnóstico (cerrado)** · 12/12 escuadras

## 1. Resumen ejecutivo

El repositorio ya incorpora un corte local-first parcial (motor Rust embebido,
reproductor en segundo plano, edición de metadata, análisis real con ffmpeg),
pero **la experiencia sigue siendo la de un reproductor online-first**, no la
de una biblioteca de DJ local-first.

Tres hallazgos explican la mayoría de los síntomas:

1. **La interacción no está cableada a la intención.** Tocar una pista sólo
   publica un notificador (`selected_track.dart:10`) y el listener no llama a
   `play()` (`now_playing_screen.dart:375-390`). Hace falta un segundo toque.
2. **La persistencia real no está donde la UI cree.** La metadata se escribe en
   `state.json` del motor (`http.rs:1381-1406`) y la app sólo guarda localmente
   **en el `catch`** (`api.dart:186-189`) como un blob de `SharedPreferences`
   (`local_library.dart:3-23`). No hay BD local en Flutter ni índice FTS con
   consumidor.
3. **Los datos DJ existen en el motor pero no llegan a la interfaz.** El DSP es
   real (BPM, energía, cromagrama; `analysis.rs:158-421`), el recomendador es
   puro y explicable (`recommend.rs:197-387`), pero la app no expone `analyze`
   ni `recommend` en `api.dart` y dibuja una onda sintética
   (`waveform_strip.dart:7-11`).

**Veredicto global:** P1, P2, P3, P5, P6 y P7 confirmados; P4 y H4 parciales;
H1, H3, H5, H6, H7 y H8 confirmadas; H2 y H9 parciales (con sub-claims
refutados). La línea base de pruebas está en verde, pero **ningún test cubre
P1–P7**. El revisor levanta **5 vetos** que bloquean F2.

## 2. Causa raíz de P1–P7

| ID | Causa raíz verificada |
|----|------------------------|
| **P1** | `pacing.rs:44-46` (1.500–4.000 ms + 500 ms jitter) se aplica antes de buscar en `music_source.rs:99`. La rama «Mi biblioteca» no usa pacing pero va al servidor con 12 s (`api.dart:326,351`) y hace escaneo lineal (`http.rs:2238-2289`). El campo `degraded` del servidor se descarta en la UI (`http.rs:2157-2166` vs `search_screen.dart:129-132`); hay reintento manual. |
| **P2** | `SearchScopeRow` (`filter_sheet.dart:705-762`) obliga a elegir fuente; `_online` es un bool en `search_screen.dart:75`. Las fuentes nunca se mezclan (`search_screen.dart:125-142`). «YouTube Music» es sólo texto de estado vacío (`:672`), no un modo. |
| **P3** | `library_screen.dart:2041` → `selected_track.dart:10` → `now_playing_screen.dart:375-390` (no reproduce). El arranque real sólo ocurre en el segundo toque sobre el overlay (`main.dart:202-209` → `_togglePlay` `:228-248`). Además `local_audio.dart:201` descarga antes de `setFilePath/play` (`:224-235`) sin estado «preparando». |
| **P4** | El contrato confunde «guardar» con «terminar el job»: `http.rs:678` persiste antes de `http.rs:726-805`; el `catch(_)` genérico llama a `_fail()` (`home_screen.dart:162-166`), el SSE `onError` también (`:185`) y `jsonDecode` no está guardado (`api.dart:494`). **No hay `pop`/`pushReplacement` en ningún catch**: la sensación de expulsión viene de `_fail()` sustituyendo todo el cuerpo por `_empty(...)` (`library_screen.dart:865-872,2253-2260`). La ruta SSE activa (`HomeScreen`) está huérfana (`main.dart:7-11`). |
| **P5** | `api.tags()` no tiene fallback offline (`api.dart:351`) dentro del mismo `try` (`search_screen.dart:143-155`): los resultados locales se ocultan con un error. La metadata online es de sólo lectura (`search_screen.dart:293,345`) y el play final exige segundo toque (`:521-525`). |
| **P6** | Mini-player de 112/168 dp (`now_playing_overlay.dart:14,146`) con 5 transportes (`:256,279-321`); filas de hasta 5 controles con botones de 30×26 dp (`library_screen.dart:1927-1957,2038-2059`); doble editor BPM/key (`library_screen.dart:1481` + `now_playing_screen.dart:619`) y dos buscadores; jerga `bpm: key:` (`search_screen.dart:600`); grilla 4 dp, fontSize 10/11 y sin números tabulares (`theme.dart:81,159`). |
| **P7** | Navegación de 4 pestañas con «Ahora suena» (`main.dart:250-271`); sin Sets ni Añadir; `PREPARAR` no tiene destino. `HomeScreen` (cola, banners, importación) es inalcanzable desde la nav. |

## 3. Estado de H1–H9

| H | Veredicto | Evidencia mínima |
|---|-----------|------------------|
| H1 | **Confirmada (sólo rama online)** | `music_source.rs:99` + `pacing.rs:44-47`; «Mi biblioteca» no usa pacing |
| H2 | **Parcial / literal refutada** | Fuente manual sí (`filter_sheet.dart:705-762`); «YouTube Music» no es modo, proveedor real `ytsearch12:` (`music_source.rs:95`) |
| H3 | **Confirmada** | Descarga antes de sonar (`local_audio.dart:201` vs `:224-235`), sin progreso visible |
| H4 | **Parcial** | Error tras persistir sí; `pop`/`replace` en catch **refutado** |
| H5 | **Confirmada** | `api.dart:324-349` intenta servidor 12 s; sin él `tags()` rompe el flujo |
| H6 | **Confirmada / sin ruta principal** | API local/LAN → `youtube_explode_dart` (`local_audio.dart:264-306`); binario = motor Rust |
| H7 | **Confirmada (matizada)** | PATCH `api.dart:177-181` → `state.json`; app guarda local **sólo en el catch** |
| H8 | **Confirmada (matizada)** | Sin BD en Flutter; SQLite Rust es *shadow* sin consumidor; FTS5 sin lector |
| H9 | **Parcial** | Filtros BPM/key/energía/tags sí; NO lotes, NO completitud, NO género/orden armónico/playlists inteligentes; filtro de energía inoperante (`http.rs:1144-1166`) |

Detalle completo y discrepancias resueltas: `docs/f0/MATRIZ_HIPOTESIS.md`.

## 4. Decisiones de modelo de datos (F0 → F1)

1. **BD local del lado de Flutter como fuente de verdad**; el motor Rust pasa a
   ayudante opcional (descargas, análisis, sincronía). El blob de
   `SharedPreferences` **no** puede ser la fuente de verdad (veto del
   arquitecto).
2. **Procedencia y confianza por campo** (`manual | archivo | analizado |
   online`), con precedencia explícita: manual gana siempre; el valor perdedor
   se conserva como conflicto, nunca se sobrescribe. Ya existe la tabla SQL
   `field_assertion` (`db.rs:427-431`), pero el PATCH no la alimenta.
3. **Drift 2.35.4 (MIT)** recomendada como BD Flutter; sqflite 2.4.6
   (BSD-2-Clause) como alternativa. Pendiente de aprobación del revisor y del
   humano (`DECISIONS.md` D-F0-06).
4. **No hacer cutover** del espejo SQLite aún: requiere política de retención y
   aprobación humana (D5).
5. Entidades nuevas: `Set / SetEntry / Transition`, `Folder`, `SmartPlaylist`,
   `Completion`, `Job` con estado y progreso. Energía normalizada **1–10** y un
   único mapa Camelot (hoy hay dos incompatibles: `db.rs:268,280` y
   `recommend.rs:68-69`).
6. Escritura en archivo (ID3) y sidecars como acciones explícitas del usuario,
   con backup atómico temporal+rename (patrón ya usado en `export.rs:90-97,332-346`).

## 5. Cambios por agente (entregables F0)

| # | Agente | Informe |
|---|--------|---------|
| 1 | `architect` | `docs/f0/01-arquitecto.md` — mapa, rutas, arbitraje A1–A6 |
| 2 | `analista-negocios` | `docs/f0/02-flujos-dj.md` — 5 intenciones, KPI, vocabulario |
| 3 | `flutter-m3-design-specialist` | `docs/f0/03-ui-diseno.md` — auditoría de 112 dp, 5 controles, tokens |
| 4 | `data-expert` | `docs/f0/04-datos.md` — H7/H8/H9, esquema, migraciones, drift vs sqflite |
| 5 | `researcher` | `docs/f0/05-analisis-audio.md` — DSP real, confianza, overflow `http.rs:2563` |
| 6 | `dev2-api` | `docs/f0/06-import-jobs.md` — flujo de importación, SSE, cola |
| 7 | `dev4-data` | `docs/f0/07-busqueda-organizacion.md` — H1/H5, perfiles de pacing |
| 8 | `dev1-core` | `docs/f0/08-sets-compat.md` — modelo Set, 11 reglas, 10 casos |
| 9 | `dev3-ui` | `docs/f0/09-reproduccion.md` — traza del tap, H3, P5 |
| 10 | `dev5-glue` | `docs/f0/10-estado-errores-nav.md` — H4, estado, nav, cola |
| 11 | `qa` | `docs/f0/11-qa.md` — reproducción P1–P7, ejecución de pruebas |
| 12 | `security` | `docs/f0/12-revisor.md` — 5 vetos, licencias, legal |

**Archivos de producto modificados en F0: ninguno.** Se crearon además
`.kaizen/team/*`, `scripts/kaizen-team` y `docs/f0/{BRIEF,PROYECTO,MATRIZ_HIPOTESIS,INFORME_EJECUTIVO}.md`.

## 6. Resultados de pruebas y rendimiento (línea base)

- `cargo check`: **OK** (3,86 s).
- `cargo test`: **51 + 4 OK**, 0 fallos.
- `flutter analyze`: **«No issues found!»**.
- `flutter test`: **10/10 OK**.
- **Cobertura P1–P7: 0 tests.** CI (`ci.yml:30-42`) ejecuta sólo Rust en PR;
  Flutter se verifica tarde en `release.yml:49-57`.
- Experimento de análisis sintético: 20 s a 120 BPM → **124 ms**, BPM 123
  (+2,5 %), `key=null`, energía 0,745, confianza 0,521; BPM/key manuales
  (`999`/`8A`) **no sobrescritos**.
- Sin medición real de latencia de búsqueda ni de batería en arm64: requiere
  instrumentación (agente 11).

## 7. Capturas antes/después

**Pendientes, no simuladas.** `adb devices` está vacío, el APK publicado no se
ha podido validar y GitHub Actions está bloqueado por facturación
(`docs/ESTADO_QA_DISPOSITIVO.md:67-78`). Para F4 se capturarán, con el mismo
guion, Biblioteca, Buscar, editor y reproductor antes/después en Pixel 8 Pro y
Linux, con red normal, lenta y sin red. No se inventarán capturas en F0.

## 8. Riesgos y siguientes pasos

**Bloquean F2:** vetos V1–V5 del revisor (API embebida sin token + CORS `Any`,
LAN sin puerta de token, token visible en UI, rutas de archivo sin confinar,
cookies de navegador por API). Requieren diseño de seguridad en F1 y aprobación.

**Requieren humano:** elegir dependencia de BD, cutover/retención D5, D1
(API oficial/Google Cloud), D8 (regla Camelot +7 y escala de energía), D9
(degradación de búsqueda), licencias GPL/AGPL y aviso legal del README,
facturación/GitHub, `gh auth login` + push del tag y conectar el Pixel.

**Siguiente paso inmediato:** F1 — modelo de datos, contratos app↔motor,
especificación de las 6 pantallas y sistema de diseño, con aprobación de los
agentes 1, 2, 3, 4 y 12. La implementación (F2) no empieza sin esa aprobación
ni sin resolver los vetos V1–V5.
