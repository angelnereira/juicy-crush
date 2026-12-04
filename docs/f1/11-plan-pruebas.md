# F1 — Plan de pruebas ejecutable para F2 (escuadra 11)

Fecha: 2026-12-01 · Entrada: `docs/f0/11-qa.md` (F0 QA) · Fase: **F1 (sin código)**.
Salida única: este archivo. No se escribe código de producto ni tests todavía:
todo lo aquí descrito es una especificación que F2 implementará.

## 0. Base verificada y convenciones

- Línea base factual: `cargo check` OK, `cargo test` 51+4 OK, `flutter analyze`
  «No issues found!», `flutter test` 10/10 OK, **cobertura P1–P7 = 0**
  (`docs/f0/11-qa.md:26`; `docs/f0/INFORME_EJECUTIVO.md:103-110`).
- KPI canónicos K1–K10: `docs/f0/PROYECTO.md:14-25`. K4 fija **p95 ≤200 ms con
  5.000 canciones**; el objetivo de 20.000 canciones de F0 (`11-qa.md:157`) se
  mantiene como *estrés* con p95 ≤300 ms, sin sustituir al KPI canónico.
- Instrumentación pendiente: latencia y batería sin medir en arm64
  (`docs/f0/INFORME_EJECUTIVO.md:114-115`; `docs/f0/05-analisis-audio.md:99`).
- Vetos V1–V5 y ausencia de gates de secretos/licencias en CI:
  `docs/f0/12-revisor.md:9-13,25,63`.
- Convención de fixtures: `fixtures/synthetic_library.json` con 5.000 / 20.000
  filas deterministas (`id=t00001…`, `title=Boi Listen N`, `artist=DJ Sintético`,
  `bpm=120…140`, `musical_key` de Camelot, `energy` 1–10, `tags` manuales y
  `auto:*`), semilla fija, sin datos personales ni secretos. Se inyecta vía
  `SharedPreferences.setMockInitialValues` y un `http.Client` falso; **ningún
  test F2 usa red real ni dispositivo**.
- Convención de nombres: sufijo `_test.dart` en `app/test/`, `_test.rs` en
  `tests/`. Todo test P1–P7 lleva en el nombre el id del problema y el KPI
  (`play_tap_p3_k2_test.dart`), de modo que la matriz §6 sea verificable por grep.

## 1. Catálogo de tests F2 (archivo, pasos, aserción, fallo de hoy)

### P1 — búsqueda lenta / errores / reintentos manuales

| Archivo | Pasos y aserción concreta | Falla hoy por |
|---|---|---|
| `app/test/search_offline_p1_k1_test.dart` | Cargar 5.000 pistas sintéticas; `baseUrl='http://127.0.0.1:1'`; buscar `Boi`; `expect(count, greaterThan(0))`, `expect(source,'local')`, `expect(find.text('Reintentar'), findsNothing)`, y `Stopwatch.elapsed < 200 ms` en 50 consultas (p95). | `api.dart:324-348` intenta servidor 12 s antes del fallback; `search_screen.dart:724-731` muestra reintento. |
| `app/test/search_latency_p1_k4_test.dart` | 5.000 filas (K4) y 20.000 (estrés): descartar 5 calentamientos, 50 mediciones, `p95 ≤200 ms` / `≤300 ms`. `expectNoPacingCalls()` en el stub del adaptador. | `music_source.rs:99` + `pacing.rs:44-47` (1,5–4 s + jitter). |
| `app/test/search_degraded_p1_k1_test.dart` | Servidor falso devuelve `degraded:true` con resultados locales: `expect(results visibles, >0)`, `expect(banner de degradación, findsOneWidget)`, `expect(manualRetry, findsNothing)`. | `http.rs:2304-2315` emite `degraded` y la UI lo descarta. |

### P2 — elección manual de fuente

| Archivo | Pasos y aserción concreta | Falla hoy por |
|---|---|---|
| `app/test/source_selection_p2_k1_test.dart` | Pump de Buscar con un solo campo: `expect(find.byType(SearchScopeRow), findsNothing)`; escribir texto → resultados locales en el primer frame y resultados online progresivos **sin acción del usuario**; `expect(_onlineToggleTaps, 0)`. | `filter_sheet.dart:705-755` y `search_screen.dart:615-621`. |

### P3 — tocar no reproduce

| Archivo | Pasos y aserción concreta | Falla hoy por |
|---|---|---|
| `app/test/play_tap_p3_k2_test.dart` | API falsa con 1 pista local ya en disco; `tester.tap(find.byTooltip('Ahora suena'))`; bombear; `expect(fakeTransport.playIndexCalls, 1)`, `expect(audio.isPlaying, true)`, `expect(downloadCalls, 0)`. | `selected_track.dart:10` y `now_playing_screen.dart:375-390` no llaman a play. |
| `app/test/time_to_sound_p3_k2_test.dart` | Medir desde el tap hasta `positionStream>0` (`local_audio.dart:63`): p95 ≤1,5 s con caché, ≤8 s si hay descarga; en este caso `expect(bufferingVisibleFromTap1, true)`. | `local_audio.dart:201` descarga antes de `setFilePath/play` sin estado visible. |
| `app/test/audio_handler_p3_k2_test.dart` | `attach(fake)` + `playFromMediaId('t00001')`: `expect(playQueueIndex, índice)`, cola recortada a 200 (`audio_handler.dart:96,162-180`). | Sin test hoy; contrato no ejercitado. |

### P4 — importar con falso error

| Archivo | Pasos y aserción concreta | Falla hoy por |
|---|---|---|
| `app/test/import_partial_p4_k3_test.dart` | 20 rutas falsas, 2 lanzan excepción: `expect(find.textContaining('18 de 20'), findsOneWidget)`, `expect(find.byType(LibraryScreen), findsOneWidget)`, `expect(globalErrorBanner, findsNothing)`, `expect(persistedTracks, 18)`. | `library_screen.dart:1190-1242` ya avisa; el test congela el contrato y detecta regresiones. |
| `app/test/import_sse_broken_p4_k3_test.dart` | Guardar 18 filas; después SSE `onError`/`jsonDecode` lanzan: `expect(errorMessages, isEmpty)`, `expect(currentRoute, LibraryScreen)`, `expect(rows, 18)`. | `api.dart:475-503` y `home_screen.dart:170-171` (ruta huérfana). |
| `tests/import_partial_p4_k3_test.rs` | POST 20 items, 2 inválidos: status 2xx sin error global, 18 filas persistidas, `0` rutas de archivo expuestas; sin `pop/replace`. | `tests/api.rs:31-105` no cubre importación. |

### P5 — buscar → metadata → reproducir

| Archivo | Pasos y aserción concreta | Falla hoy por |
|---|---|---|
| `app/test/metadata_flow_p5_k1_test.dart` | Servidor caído: buscar `Boi` → abrir editor → guardar BPM 128/key 8A (procedencia `manual`) → tocar play: `expect(saved, true)`, `expect(manualWins, true)`, `expect(audio.isPlaying, true)`, `expect(taps, 1)`. | `api.dart:351` (`tags()` sin fallback) rompe el `try` en `search_screen.dart:143-155`; además P3. |

### P6 — saturación visual

| Archivo | Pasos y aserción concreta | Falla hoy por |
|---|---|---|
| `app/test/ui_contract_p6_k8_test.dart` | Auditoría de widgets: por fila `expect(actionButtons, lessThanOrEqualTo(2))`; por pantalla `expect(primaryActions, lessThanOrEqualTo(1))`; `expect(find.byTooltip('Ahora suena'), findsNothing)` en resultados; `expect(hint, 'Busca una canción…')`. | `library_screen.dart:1927-2054`, `search_screen.dart:600`. |
| `app/test/mini_player_height_p6_k8_test.dart` | `tester.getSize(find.byType(JuicyNowPlayingOverlay)).height ≤72` plegado; desplegado ≤72 o sustituido por hoja completa. | `now_playing_overlay.dart:144-147` (112/168 dp). |

### P7 — identidad de biblioteca

| Archivo | Pasos y aserción concreta | Falla hoy por |
|---|---|---|
| `app/test/nav_library_p7_k8_test.dart` | `expect(labels, ['Biblioteca','Sets','Añadir','Ajustes'])`, `expect('Ahora suena', findsNothing)`, `expect(prepararDestino, findsOneWidget)`. | `main.dart:250-271`. |

### Escenarios transversales obligatorios

| Archivo | Pasos y aserción concreta | KPI |
|---|---|---|
| `app/test/offline_e2e_test.dart` | Motor Rust detenido + sin red: cinco flujos (buscar, organizar, editar, armar set, reproducir archivo local) → `expect(passed, 5)`, `expect(networkCalls, 0)`. | K1 (5/5) |
| `app/test/server_down_test.dart` | `HttpOverrides` que rechaza conexiones: búsqueda, metadata y play funcionan; `expect(textoCon(IP\|endpoint\|stacktrace), findsNothing)`. | K1, K3 |
| `app/test/tags_corrupt_test.dart` | `tagEntries(['no-es-lista', 123, {'tag': null}, null, 'auto:rock'])`: sin excepción, sin entradas vacías, `manual`/`auto` separados; BD sin escritura. | K5, K10 |
| `app/test/library_20k_test.dart` | 20.000 filas: p95 búsqueda ≤300 ms; 10 scrolls con `SchedulerBinding.addTimingsCallback`: ≥99 % frames ≤16 ms; sin crecimiento de memoria >10 %. | K4, K8 |
| `app/test/batch_edit_test.dart` | Seleccionar 3 filas; aplicar carpeta, etiqueta, género, energía y valoración; `expect(patches, 15)`, `expect(undoRestoresAll, true)`, operación atómica (todo o nada). | K6 (5/5) |
| `app/test/undo_cue_test.dart` | Limpiar cue, pulsar deshacer: `expect(cueRestored, true)` y `expect(persistedOnce, true)`. | K6, K10 |
| `app/test/full_chain_test.dart` | Cadena completa: buscar → ver metadata → editar → armar set → exportar M3U/JSON → reproducir → cerrar/reabrir: `expect(allSteps, true)`, `expect(manualMetadataPreserved, true)`. | K1, K5, K7, K10 |
| `app/test/provenance_test.dart` | Campos `bpm/key/energy/tags` con `source` y `confidence`; análisis de baja confianza no sobrescribe manual; el valor perdedor se conserva como conflicto. | K5 |
| `app/test/sets_compat_test.dart` | Pares vecinos: delta BPM, compatibilidad Camelot (+7), flecha de energía; export M3U y JSON válidos. | K7 |
| `app/test/persistence_restart_test.dart` | Editar, reiniciar app y motor, reeditar: 100 % manual conservado, 0 sobreescrituras por análisis. | K10 |
| `tests/api.rs` (4 casos nuevos) | `partial_import_keeps_successful_rows`, `corrupt_tags_are_ignored_without_writing_library`, `search_local_index_p95_under_300ms` (20k), `search_offline_marks_local_provenance` (`degraded:false`). | K3, K4, K5 |

Nota de ejecución: cada test lleva una aserción «centinela» que hoy falla
(`expect` sobre `playIndexCalls`, `SearchScopeRow`, `degraded`, 18 filas); F2
debe conservar el test y hacerlo pasar, nunca borrarlo ni marcarlo `@skip`.

## 2. Instrumentación de latencia p95 y batería

**p95 (K4).** En Dart: `Stopwatch` alrededor de la llamada de búsqueda, 50
repeticiones sobre la misma fixture, descartar las 5 primeras, ordenar y tomar
el elemento en el índice `ceil(0.95·n)-1`. Publicar el número en
`build/qa/search_latency.json` con `{fixture, n, p50, p95, max, red, commit}`.
En Rust: `criterion`/`Instant` dentro del test de `search` con la misma fixture.
En perfil real: `flutter run --profile` + DevTools Timeline; el flag de
diagnóstico debe estar **desactivado en release** y no incluir IPs ni tokens.

**Batería (F4, arm64).** Protocolo: Pixel 8 Pro con batería 40–80 %, brillo
fijo, mismo APK, `adb shell dumpsys batterystats --reset` antes y
`adb shell dumpsys batterystats <pkg>` después de 30 min de guion (búsqueda +
10 min de reproducción + edición). Registrar `%` consumido, `mAh` estimado y
`wake lock` del motor. Umbral propuesto F2: **≤10 % de consumo adicional frente
a la línea base (pantalla encendida, sin app)** y 0 wake locks huérfanos tras
cerrar (`local_engine.dart:98` usa `detached`: vetar si persiste, revisor V/C1).
Todo valor es **medición**, nunca estimación: si no hay dispositivo se reporta
«sin medir» (`05-analisis-audio.md:98-99`).

**Red lenta / sin red.** Linux: `unshare -n` para sin red y proxy con retardo
1,5 s + 1 % pérdida para lenta. Android: modo avión y `adb shell` con proxy
forzado; `adb reverse` sólo para el atajo de UI, **no** cuenta como offline.

## 3. Cambios de CI propuestos (no aplicados)

Hoy `ci.yml:30-42` sólo ejecuta Rust en push/PR; Flutter se verifica en
`release.yml:49-57` y `releases.yml:57-58`. Propuesta para `ci.yml`:

1. Añadir `subosito/flutter-action@v2` fijado a `3.47.6` (coherente con
   `release.yml:32`) con caché; step en `app/`: `flutter pub get`, verificar
   `git diff --exit-code -- app/pubspec.lock`, `flutter analyze`,
   `flutter test --coverage`, y subir `coverage/lcov.info` como artifact.
2. Rust: mantener `cargo fmt --all -- --check`; cambiar `cargo test --all --locked`
   por `cargo test --all-targets --locked` y añadir `cargo build --release`
   (ya existe en `:42`) para que PR y release ejecuten exactamente lo mismo.
3. **Gate de secretos**: `gitleaks detect` sobre el diff/PR + guard que falle si
   aparece `JUICY_TOKEN` en `--dart-define` de cualquier workflow, si el cuadro
   de diagnóstico referencia `widget.settings.token`
   (`settings_screen.dart:195-198`), o si un `config.toml`/`*.json` versionado
   contiene un bearer. 0 hallazgos = pase; cualquier hallazgo bloquea el PR.
4. **Gate de licencias**: `cargo deny check licenses` con allowlist
   MIT/Apache-2.0/BSD-*/Unlicense y denegación explícita de GPL/AGPL en
   artefactos distribuidos; para Dart, inventario de `flutter pub deps` con
   revisión obligatoria de `youtube_explode_dart` (licencia NO encontrada en el
   repo, `12-revisor.md:46`). El gate detecta, **no dictamina**: la decisión
   legal sigue siendo puerta humana (C4).
5. Modo local: crear un único guion `scripts/qa-local-gates.sh` que ejecute la
   misma secuencia (Rust + Flutter + secretos + licencias) sin GitHub, para no
   depender de Actions mientras dure el bloqueo de facturación.

## 4. Mapeo test → K1–K10

| KPI | Tests que lo verifican | Umbral |
|---|---|---|
| K1 | `search_offline_p1_k1_test`, `source_selection_p2_k1_test`, `metadata_flow_p5_k1_test`, `offline_e2e_test`, `full_chain_test` | 5/5 flujos con motor detenido y 0 llamadas de red |
| K2 | `play_tap_p3_k2_test`, `time_to_sound_p3_k2_test`, `audio_handler_p3_k2_test` | 100 % filas locales, 1 toque, TTA p95 ≤1,5 s/≤8 s |
| K3 | `import_partial_p4_k3_test`, `import_sse_broken_p4_k3_test`, `tests/import_partial_p4_k3_test.rs`, `server_down_test` | 0 errores falsos, 0 cambios de ruta |
| K4 | `search_latency_p1_k4_test`, `library_20k_test`, `tests/search_local_index_p95_under_300ms` | p95 ≤200 ms @5.000; ≤300 ms @20.000; 0 pacing |
| K5 | `provenance_test`, `tags_corrupt_test`, `full_chain_test` | 100 % campos con `source`/`confidence` |
| K6 | `batch_edit_test`, `undo_cue_test` | 5/5 acciones con deshacer atómico |
| K7 | `sets_compat_test`, `full_chain_test` | 100 % pares explicables; M3U/JSON válidos |
| K8 | `ui_contract_p6_k8_test`, `mini_player_height_p6_k8_test`, `nav_library_p7_k8_test`, `library_20k_test` | ≤2 acciones/fila, ≤1 primaria, mini-player ≤72 dp |
| K9 | `ci.yml` (fmt, cargo test, flutter analyze/test, gates) + `scripts/qa-local-gates.sh` | verde, 0 issues de analyze, 0 secretos, licencias permitidas |
| K10 | `persistence_restart_test`, `undo_cue_test`, `tags_corrupt_test`, `full_chain_test` | 100 % manual conservado, 0 sobreescrituras |

## 5. Definición de «CI en verde»

Se considera verde **sólo** si, en dos ejecuciones consecutivas del mismo commit:

1. `cargo fmt --all -- --check`, `cargo test --all-targets --locked` y
   `cargo build --release` terminan con código 0 (51+4 tests base + 4 nuevos).
2. `flutter analyze` da 0 issues y `flutter test` pasa el 100 % de la suite F2
   (base 10 + ~20 nuevos), con 0 tests `@skip`, 0 flaky y artefacto de
   cobertura publicado.
3. Gate de secretos: 0 hallazgos; gate de licencias: 0 dependencias denegadas;
   `pubspec.lock` y `Cargo.lock` sin cambios inesperados.
4. Los umbrales K1–K10 de la tabla §4 se cumplen y el JSON de p95 se adjunta.
5. El resultado queda registrado por commit con evidencia (salida literal de
   comandos + versión de Flutter/Rust). Un PR con Flutter rojo **no** se fusiona,
   aunque Rust esté verde.

Mientras Actions esté bloqueado, «verde» exige además ejecutar
`scripts/qa-local-gates.sh` en local y adjuntar su salida; **no** se declara
verde un workflow que no llegó a iniciarse.

## 6. Criterios de salida F4 (Android y Linux)

**Común**: mismos 5 flujos de K1 bajo tres perfiles de red — normal, lenta
(1,5 s + 1 % pérdida) y sin red —, capturas antes/después con el mismo guion de
Biblioteca, Buscar, editor y reproductor, sin capturas simuladas
(`INFORME_EJECUTIVO.md:117-123`). 0 errores visibles tras guardar, 0 IPs/tokens
en UI, 0 crashes, 0 salidas de pantalla, métricas p95/TTA/batería adjuntas.

**Android (Pixel 8 Pro, ARM64 embebido)**: 5/5 flujos en modo avión con el
motor dentro del dispositivo (no con `adb reverse`); TTA p95 ≤1,5 s con caché y
≤8 s con descarga y estado visible desde el primer toque; batería ≤10 % del
delta definido en §2, sin wake locks huérfanos; reinstalación conserva 100 % de
ediciones manuales; notificación multimedia y controles de auricular operativos
(si D7 no está aprobada, este último queda explícitamente fuera de alcance).

**Linux**: `flutter build linux --release` ejecuta el bundle; 5/5 flujos con el
motor detenido y con `unshare -n`; búsqueda p95 ≤200 ms @5.000 y ≤300 ms
@20.000; persistencia tras reinicio de app y motor; exportación M3U/JSON válida;
sin regresiones de `flutter analyze`/`flutter test` en la misma revisión.

## 7. Bloqueos que requieren humano (no los cruza QA)

- **Facturación de GitHub**: Actions no inicia («account is locked due to a
  billing issue», `docs/ESTADO_QA_DISPOSITIVO.md:67-71`). Sin esto no hay
  evidencia de CI remota; se usa `scripts/qa-local-gates.sh`.
- **Token de GitHub caducado**: `gh auth login` y push del commit/tag `v0.1.1`
  pendientes (`docs/ESTADO_QA_DISPOSITIVO.md:44-47,78`).
- **Pixel desconectado**: `adb devices` vacío hoy; conectar por USB, instalar
  `releases/v0.1.1/juicy-crush-v0.1.1.apk` y repetir el guion F4
  (`docs/ESTADO_QA_DISPOSITIVO.md:73-77`). Sin eso, batería y offline real se
  reportan **sin medir**.
- **Puertas de diseño/legal** (`PROYECTO.md:37-41`): aprobación F1 de agentes
  1/2/3/4/12 y resolución de vetos V1–V5 antes de F2; D1/D5/D8/D9, licencias
  GPL/AGPL y `youtube_explode_dart`, formatos de software de DJ. QA no las
  aprueba.

## Resumen (≤25 líneas)

- Plan F2 con ~20 archivos de test nuevos (Dart + 4 casos Rust), cada uno con
  aserción concreta y identificador P1–P7 / K1–K10; ninguno escrito aún.
- P1: p95 ≤200 ms @5.000, 0 pacing y 0 "Reintentar"; P2: un campo sin chip de
  fuente; P3: 1 toque → `playIndex` + `isPlaying`, sin descarga previa; P4:
  18/20 sin falso error ni cambio de ruta; P5: cadena completa con servidor
  caído; P6: ≤2 acciones/fila, mini-player ≤72 dp; P7: nav
  Biblioteca/Sets/Añadir/Ajustes.
- Escenarios cubiertos: offline, servidor caído, importación parcial 18/20,
  tags corruptos, 20.000 pistas, lotes, deshacer, persistencia y cadena completa.
- p95: `Stopwatch` 50 muestras (5 descartadas) + DevTools Timeline + JSON de
  evidencia; batería: `dumpsys batterystats` 30 min en Pixel, umbral propuesto
  ≤10 % del delta, sin medir hoy.
- CI propuesto: Flutter en PR (`ci.yml` hoy sólo Rust, `:30-42`), lockfiles
  inmutables, gate de secretos (0 hallazgos) y de licencias (0 denegadas), más
  `scripts/qa-local-gates.sh` mientras Actions esté caído.
- «CI en verde» exige dos ejecuciones consecutivas, 0 skips/flaky y umbrales
  K1–K10 con evidencia adjunta; F4 exige 5/5 flujos en Android y Linux bajo red
  normal/lenta/sin red con capturas reales.
- Siguen bloqueando por humano: facturación de GitHub, `gh auth login` + push
  v0.1.1, conexión del Pixel y aprobación F1 / vetos V1–V5 / licencias.
