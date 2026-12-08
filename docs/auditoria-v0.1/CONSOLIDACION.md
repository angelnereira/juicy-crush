# Auditoría F0-v0.1 — Consolidación contra la línea base v0.1

Fecha: 2026-12-07 · Commit auditado: `d202bc6` (v0.5.0) · Estado: **CERRADA (diagnóstico)**

> **Cómo se hizo.** Las 12 escuadras se lanzaron en paralelo y 11 cayeron por el
> límite de uso del proveedor antes de escribir. Sólo la escuadra 09 entregó
> (`09-reproduccion.md`). El coordinador hizo el resto directamente con las
> mismas reglas: sólo lectura, evidencia `ruta:línea` leída hoy. Los puntos
> críticos del informe 09 fueron re-verificados por el coordinador.
> Lo que no se llegó a leer está marcado **NO VERIFICADO**, no se presume.

Etiquetas: **[H]** hecho leído en código · **[I]** inferencia · **[?]** desconocido.

## 1. Veredicto

**La aplicación hoy es un descargador de YouTube con biblioteca, no una biblioteca con integración de YouTube.** Es justo lo contrario de la misión de la línea base (sección 1: «no debe convertirse en un simple descargador»).

Hay mucho que preservar: el motor Rust, el esquema Drift, el reproductor local, el sistema de jobs, el análisis de audio y el control de acceso del motor están bien construidos y con tests en verde. La desviación está en **tres decisiones de arquitectura**, no en la calidad del código:

1. La adquisición de audio no existe como servicio: hay **dos descargadores de YouTube** cableados a YouTube (§3.1).
2. **Reproducir dispara la descarga** desde YouTube cuando no hay archivo local (§3.2).
3. **No hay procedencia ni derechos** registrados por archivo, así que no se puede validar ninguna autorización (§3.3).

## 2. KPI de la ronda

| KPI | Objetivo | Resultado |
|-----|----------|-----------|
| Cambios en código de producto | 0 | **0** (`git status`: sólo `docs/auditoria-v0.1/` sin seguimiento) |
| `AGENTS.md` modificado | 0 | **0** (no existe todavía en el repo) |
| FR con evidencia | 28/28 | **28/28** clasificados (13 re-verificados en la segunda pasada, §10) |
| NFR con evidencia | 12/12 | **12/12** clasificados (3 re-verificados en la segunda pasada, §10) |
| Informes de escuadra | 12/12 | **1/12** (09); 11 fallidas por límite de uso; resto cubierto por el coordinador |
| Aprobaciones emitidas por agentes | 0 | **0** |

Tests ejecutados hoy: **Rust 82 passed** (`cargo test`), **Flutter 158 passed** (`flutter test`), `flutter analyze`: *No issues found*.

## 3. Desviaciones respecto de los invariantes v0.1

### 3.1 Adquisición ≠ YouTube — DESVIADO

| Ruta | Tecnología | Evidencia |
|------|-----------|-----------|
| Descargador Rust | `yt-dlp -f … -x --audio-quality …` | [H] `src/downloader.rs:542-558`, ejecución `:594` |
| Extracción de playlists/métricas | `yt-dlp --flat-playlist --dump-single-json` | [H] `src/extractor.rs:48-59`, `src/metrics.rs:40-51` |
| Descargador Dart | `youtube_explode_dart` + `Range` + transcode a MP3 | [H] `app/lib/local_youtube.dart:476-520`; dependencia `app/pubspec.yaml:44` |

- [H] No hay trait/interfaz de adaptador de fuentes ni validación de autorización. Búsqueda de `provenance|licen[sc]e|rights|authorized` en `src/*.rs`: sólo aparece procedencia de *campos de análisis* (`analysis_contract.rs:62-72`), no de archivos.
- [H] Lo único parecido a un permiso es el grant de un solo uso para importar archivos locales: [H] `src/http.rs:464-465`, `:2298-2318`. Es un buen cimiento para el adaptador «archivo del usuario».
- [H] El propio nombre del paquete declara la misión antigua: «CLI en Rust para listar y descargar en lotes audio de YouTube» (`Cargo.toml:5`, `README.md:3`).

### 3.2 YouTube no habilita descarga offline por defecto — INCUMPLIDO

- [H] `AudioSourceResolver.resolve()` intenta, en orden: archivo local → servidor → **`downloadYouTube`**. `app/lib/local_audio.dart:384-451` (rama YouTube `:432-449`).
- [H] Esa rama escribe en `juicy-crush/offline` dentro del dispositivo: `local_audio.dart:1109`, `:1116-1128`.
- [H] Hay un test que fija ese comportamiento como esperado: `app/test/audio/source_resolution_test.dart:173-181` (según informe 09).
- [H] La conversión a MP3 ocurre en el dispositivo: `local_youtube.dart:507-510`.

### 3.3 Procedencia y derechos — AUSENTE

- [H] `Track` en Rust no tiene origen, licencia ni autorización: `src/model.rs:27-40`.
- [H] `SourceRef` en Drift tiene `kind`, `sha256`, `path_rel`, pero no licencia/permiso: `app/lib/data/db/tables.dart:35-59`.
- [H] El índice Drift asume YouTube para toda pista: `kind: 'youtube'` fijo en `app/lib/data/library_index.dart:54-60`.

### 3.4 Biblioteca = núcleo — PARCIAL

- [H] Identidad de pista = **ID de vídeo de YouTube**, no hash de contenido: `local_library.dart:55-65`, `library_index.dart:29-31`.
- [H] El hash SHA-256 sí existe, pero sólo en el lado Rust para archivos descargados: `src/db.rs:1387-1391`, `src/integrity.rs:28-36`.
- [H] El nombre original no se conserva: se renombra a `<id> - <título>.mp3` (`local_library.dart:10-17`) y `NN - título` en Rust (`model.rs:43-52`).
- [H] Las playlists embeben copias de los objetos de pista dentro de un único blob en SharedPreferences: `local_library.dart:20`, `:33-35`, `:97`.

### 3.5 Mixxx sin tocar su base de datos — CUMPLE

- [H] Búsqueda de `mixxx.db|track_locations` en `src/` y `app/lib/`: **NO ENCONTRADO**. Integración por M3U/M3U8.

### 3.6 Métricas de YouTube — DESVIADO (riesgo de política)

- [H] Se guarda historial de hasta 20 lecturas por pista y un `trend_score` derivado: `src/metrics.rs:125-147`; se expone en `src/http.rs:2400`. La línea base pide no crear series históricas ni métricas derivadas sin revisar las reglas aplicables (sección 8.2).

## 4. Componentes sólidos a preservar

| Componente | Evidencia | Por qué se preserva |
|------------|-----------|---------------------|
| Motor Rust: jobs asíncronos con SSE, retry, resume, cancel | [H] `src/http.rs:437-443` | Base del servicio de adquisición (FR-027) |
| Importación local con grant de un solo uso | [H] `src/http.rs:2298-2318` | Primer adaptador de fuente autorizado (FR-001) |
| Control de acceso del motor: token por arranque, allowlist Host/Origin, redacción de secretos | [H] `src/auth.rs:16-40`, `:218-224` | NFR-008 en el motor |
| Integridad: SHA-256 y escritura atómica | [H] `src/integrity.rs`, `src/db.rs:1387`, `src/export.rs:95-96`, `.part` en `local_youtube.dart:501` | NFR-004 |
| Esquema Drift: aserciones, valor efectivo, conflictes, estado de sync | [H] `tables.dart:63-127` | Procedencia de metadatos y sync multidispositivo |
| «El valor manual nunca se sobrescribe» | [H] `src/analysis_contract.rs:554-557` | NFR-005 |
| Reproductor local con cola, repeat, seek, volumen | [H] `local_audio.dart:716-1337` (informe 09) | FR-010 |
| Análisis de audio real y sidecars portables | [H] `src/analysis.rs:659-665`, `src/export.rs:443-468` | FR-013, FR-020 |
| Stems aproximados etiquetados como tales | [H] `app/lib/analysis/stem_separator.dart:17,32` | FR-015 sin engañar al usuario |
| Migraciones versionadas | [H] `src/db.rs:96`, `src/migrations/` | NFR-012 |

## 5. Matriz de brechas

Estado: CUMPLE · PARCIAL · DESVIADO · AUSENTE · NO VERIFICADO.

### Requerimientos funcionales

| ID | Estado | Evidencia / brecha |
|----|--------|--------------------|
| FR-001 | PARCIAL | Cola, reintentos y reanudación existen (`http.rs:437-443`). Falta independencia y adaptadores de fuente (§3.1). |
| FR-002 | DESVIADO | Sin procedencia ni derechos (`model.rs:27-40`, `tables.dart:35-59`); descarga YouTube por defecto (§3.2). |
| FR-003 | DESVIADO | Renombrado canónico (`local_library.dart:10-17`, `model.rs:43-52`). |
| FR-004 | PARCIAL | Aserciones por campo (`tables.dart:63-100`), edición (`local_library.dart:129-148`). Formato/bitrate/canales: NO VERIFICADO. |
| FR-005 | PARCIAL | Editar no toca el audio (`local_library.dart:129-148`). Pero la descarga transcodifica y embebe carátula (`downloader.rs:551`, `local_youtube.dart:507-510`). |
| FR-006 | PARCIAL | Hash en Rust (`db.rs:1387`); identidad por ID de vídeo en Flutter (§3.4). |
| FR-007 | PARCIAL | `playlist.json` + `m3u8` exportables (`export.rs:493-510`). En Flutter, blob sin validar versión de formato. `.jcp.json`: NO ENCONTRADO. |
| FR-008 | DESVIADO | Importa playlists como referencias (`library_index.dart:76-107`), pero una referencia **sí** se convierte en archivo al reproducir (§3.2). |
| FR-009 | PARCIAL | Filtros texto/BPM/tonalidad/tags/descargado, tope fijo 200 (`library_index.dart:109-164`). Sin género, año, duración ni formato. Usa `LIKE '%…%'`, no FTS (`:118-122`). |
| FR-010 | PARCIAL | 8/11 controles; sin historial; `restoreResume` sin invocar (`local_audio.dart:1203`, informe 09). |
| FR-011 | PARCIAL | Reordenar y deduplicar (`local_library.dart:43-104`, `http.rs:451`). Exportar/compartir desde la UI: NO VERIFICADO. |
| FR-012 | PARCIAL | Exporta manifiesto y sidecars (`export.rs:387`). Sin filtro «sólo autorizado» porque no hay datos de derechos. Copia de audio: NO VERIFICADO. |
| FR-013 | PARCIAL | Análisis real y no bloqueante (informe 09 y F0 previo). Encolado tras importar: NO VERIFICADO. |
| FR-014 | PARCIAL | Marcadores con `hot_cue` (`app/lib/data/export.dart:296,740`). Consumo en UI: NO VERIFICADO. |
| FR-015 | PARCIAL | Stems aproximados etiquetados (`stem_separator.dart:17`). |
| FR-016 | AUSENTE | `demucs|spleeter|onnx`: NO ENCONTRADO en `app/lib`, `src/analysis.rs`. |
| FR-017 | PARCIAL | Tablas de sync y conflictos (`tables.dart:104-127`). Transferencia real entre dispositivos: NO VERIFICADO. |
| FR-018 | PARCIAL | Exportación portable (`export.rs:387`). Biblioteca Flutter en blob de preferencias, no en archivos. |
| FR-019 | PARCIAL | M3U por Wi-Fi (`local_share_server.dart:66-76`). No es por carpeta vigilada; el M3U lista **todos** los audios por nombre, no una playlist (`:40-62`). |
| FR-020 | PARCIAL | Sidecars `.info.json`/`.analysis.json` (`export.rs:443-468`). Cues hacia Mixxx: NO VERIFICADO (D-10 sigue abierta). |
| FR-021 | PARCIAL | Descubre mediante `yt-dlp` (`music_source.rs:95,129-157`) y `youtube_explode_dart`, no Data API oficial. |
| FR-022 | PARCIAL | Charts = playlists configuradas (`metrics.rs:69-90`), no `mostPopular`. Etiqueta de fuente al usuario: NO VERIFICADO. |
| FR-023 | DESVIADO | Historial y tendencia derivados (§3.6). |
| FR-024 | PARCIAL | `share_plus` en ajustes (`settings_screen.dart:4`). Manifiesto `.jcp.json`: NO ENCONTRADO. |
| FR-025 | NO VERIFICADO | Búsqueda rápida en `export.rs`/`local_library.dart`: NO ENCONTRADO. |
| FR-026 | AUSENTE | `mcp` en `src/`, `app/lib`, `Cargo.toml`, `pubspec.yaml`: NO ENCONTRADO. |
| FR-027 | CUMPLE | `/jobs`, `/jobs/{id}`, `events`, `retry`, `resume`, `cancel` (`http.rs:438-443`). |
| FR-028 | PARCIAL | Recuperación e integridad sí (`integrity.rs`). Respaldo de la biblioteca: NO VERIFICADO. |

### Requerimientos no funcionales

| ID | Estado | Evidencia / brecha |
|----|--------|--------------------|
| NFR-001 | PARCIAL | Un archivo local suena sin red (informe 09). Pero el fallback remoto está en el camino de reproducción (§3.2). |
| NFR-002 | NO VERIFICADO | Prueba más grande: 5.000 pistas (`app/test/e2e/p1_search_latency_k4_e2e_test.dart:1,8`). |
| NFR-003 | PARCIAL | P95 ≤ 200 ms a 5.000 pistas medido en test. Búsqueda sin índice de texto (`library_index.dart:118-122`). |
| NFR-004 | CUMPLE | SHA-256 y escritura atómica (§4). |
| NFR-005 | PARCIAL | Metadatos manuales protegidos (`analysis_contract.rs:554-557`). El nombre y el formato originales se reemplazan. |
| NFR-006 | CUMPLE | Flutter; artefactos Android y Linux en `dist/`. |
| NFR-007 | PARCIAL | JSON y M3U8 documentados en código; manifiesto de playlist sin versión comprobable. |
| NFR-008 | DESVIADO | Motor: bien (`auth.rs`). `LocalShareServer`: escucha en toda la red, sin autenticación, CORS `*` (`local_share_server.dart:20,62,127`). |
| NFR-009 | PARCIAL | Sin IA remota encontrada. El diálogo «Diagnóstico» muestra el **token en claro** (`settings_screen.dart:238-239`). |
| NFR-010 | PARCIAL | Token redactado en errores (`auth.rs:27-29`). Logs estructurados: NO VERIFICADO. |
| NFR-011 | PARCIAL | Semántica y controles presentes (informe 09). Teclado en escritorio y contraste: NO VERIFICADO en esta ronda. |
| NFR-012 | PARCIAL | Migraciones de BD (`db.rs:96`). Versión de manifiesto de playlist sin validar. |

## 6. Riesgos de seguridad hallados (no explotados, sólo leídos)

| # | Riesgo | Evidencia | Tipo |
|---|--------|-----------|------|
| S-1 | El servidor de compartición une el nombre pedido a la ruta sin limpiar `..`: posible lectura de archivos fuera de la carpeta de audio | `local_share_server.dart:98-101` | [I] no probado |
| S-2 | Sin emparejamiento: cualquier equipo de la red puede listar y descargar los audios del teléfono | `local_share_server.dart:20`, `:62-76` | [H] |
| S-3 | Token visible en pantalla | `settings_screen.dart:238-239` | [H] |

## 7. Puertas humanas (ninguna puede cerrar un agente)

| Gate | Decisión requerida | Bloquea |
|------|-------------------|---------|
| **H-1** | Qué hacer con la descarga desde YouTube: retirarla, o mantenerla sólo con autorización escrita aplicable. Afecta a `local_audio.dart:384-451`, `local_youtube.dart:476-520`, `downloader.rs` | Lotes 2 y 3 |
| **H-2** | Si se congela el historial de métricas (`metrics.rs:125-147`) hasta revisar la política aplicable | Lote 6 |
| **H-3** | Lista de fuentes autorizadas del servicio de adquisición (D-04) | Lote 2 |
| **H-4** | Aprobar el borrador de `AGENTS.md` y el cambio de misión de `README.md`/`Cargo.toml` | Lote 7 |
| H-5 | Facturación de GitHub Actions (bloquea Windows y CI) | releases |
| H-6 | QA en dispositivo: el Pixel no estaba visible; v0.5.0 no instalada | validación |
| H-7 | Dictamen legal sobre licencias (yt-dlp/ffmpeg) — ya abierto como `D-F0-16` | publicación |

## 8. Hoja de ruta propuesta (no ejecutada)

Lotes pequeños, en orden. Cada uno lleva tests, ADR si cambia un contrato y rollback.

| Lote | Alcance | Archivos | Riesgo | Prueba | Rollback |
|------|---------|----------|--------|--------|----------|
| 1 | Cerrar S-1 y S-3: limpiar el nombre de archivo en el servidor de compartición y ocultar el token en «Diagnóstico» | `local_share_server.dart`, `settings_screen.dart` | Bajo | Test con `..%2F` debe dar 404 | Revertir el commit |
| 2 | **Requiere H-1 y H-3.** Crear módulo de adquisición en Rust con `SourceAdapter` y política de autorización. Primer adaptador: archivo del usuario (reutiliza grants). YouTube queda sólo como adaptador de descubrimiento | nuevo `src/acquisition.rs`, `src/downloader.rs`, `src/extractor.rs` | Alto | Test: fuente sin autorización → rechazo antes de descargar; importar archivo local sin credenciales YouTube | Mantener el módulo nuevo sin conectar hasta validar |
| 3 | **Requiere H-1.** Sacar la descarga del camino de reproducción: sin archivo local ⇒ «no disponible», con acción explícita aparte | `local_audio.dart:384-451`, `:1116-1128`, `test/audio/source_resolution_test.dart` | Alto | Sin archivo y sin red ⇒ error local, cero peticiones | Revertir el resolvedor y su test |
| 4 | Procedencia por archivo: origen, licencia, referencia de autorización, fecha | `model.rs`, `tables.dart`, `library_index.dart:54-60` | Medio | Migración versionada; archivo sin procedencia queda «origen desconocido» | Migración `down` |
| 5 | Núcleo de biblioteca: conservar nombre original, identidad por hash de contenido, manifiesto de playlist versionado | `local_library.dart`, `model.rs`, `export.rs` | Medio | Importar dos veces el mismo archivo ⇒ una copia; tres playlists ⇒ un archivo | Mantener lectura del formato anterior |
| 6 | **Requiere H-2.** Reproductor (historial, restauración) y YouTube (fecha de consulta visible, congelar historial) | `local_audio.dart`, `metrics.rs`, UI | Bajo–medio | Test offline de reproducción | Revertir |
| 7 | **Requiere H-4.** `AGENTS.md`, misión en `README.md` y `Cargo.toml`, ADR de separación adquisición/YouTube | docs | Bajo | Revisión humana | Revertir |

Fuera de esta hoja de ruta, por ser fase posterior de la línea base: stems reales, servidor MCP, compartir playlists (`.jcp.json`), prueba a 100.000 pistas.

## 9. Límites de esta auditoría

- 11 de 12 áreas las cubrió el coordinador en una pasada breve; **no** se leyeron `analysis.rs`, `store.rs`, `db.rs` ni las pantallas de Library/Search de forma completa. Lo marcado NO VERIFICADO necesita una lectura dedicada antes de planificar su lote.
- Sólo lectura estática más ejecución de tests. Nada se probó en dispositivo.
- S-1 es una inferencia a partir del código; no se intentó explotar.

## 10. Segunda pasada — cierre de puntos NO VERIFICADO

Lectura adicional del 2026-12-07. **Los estados de esta tabla sustituyen a los de la sección 5** para los IDs indicados.

| ID | Estado final | Evidencia |
|----|--------------|-----------|
| FR-004 | **INCOMPLETO** | No se exponen formato, bitrate, sample rate ni canales: sin coincidencias en `library_screen.dart`, `now_playing_screen.dart`, `http.rs`, `store.rs`. Sí título/canal/duración/carátula (`model.rs:27-40`). |
| FR-007 | **PARCIAL — componente huérfano** | Existe formato portable versionado con SHA-256 y validación de versión: `app/lib/data/export.dart:20,342,583-584`. Pero **no tiene consumidores**: no está en el barrel `app/lib/data/data.dart:1-21` y la búsqueda de `buildLibraryExportFrom\|importLibraryExport` fuera de ese archivo dio 0 resultados, también en `app/test/`. La UI exporta por otra vía: `api.dart:429-443` → `http.rs:461-462` → `export.rs:387`. |
| FR-011 | **CUMPLE (UI)** | Exportar JSON/M3U y compartir: `library_screen.dart:1206-1231,2536-2559,2572-2612`. |
| FR-012 | **PARCIAL** | El export del motor escribe manifiesto y sidecars (`export.rs:386-...`); `fs::copy` en `export.rs:126` es para **importar**, no para exportar audio. No hay opción «exportar con audio» ni filtro por autorización. |
| FR-013 | **INCOMPLETO** | Sólo análisis manual: ruta `/tracks/{id}/analyze` (`http.rs:456`). NO ENCONTRADO auto-encolado tras importar. `app/lib/data/analysis_feed.dart` tampoco tiene consumidor en la UI (búsqueda: 0). |
| FR-014 | **CUMPLE en la app** | `CuePad` y marcadores con posición, saltos y modo fijar: `now_playing_screen.dart:16,70,525-568`. La interoperabilidad de cues con Mixxx sigue sin probar (D-10). |
| FR-017 | **INCOMPLETO** | Esquema de sincronización y conflictos (`tables.dart:104-127`); `DeviceSyncState` se siembra en `app/lib/data/seed.dart:48` sin implementación de transferencia entre dispositivos. |
| FR-024 | **PARCIAL** | Compartir archivos exportados (`library_screen.dart:1206-1231`). `.jcp.json`: NO ENCONTRADO. |
| FR-025 | **AUSENTE** | Sin lógica de referencias compartidas no resueltas (búsqueda en `export.rs`, `local_library.dart`, pantallas). |
| FR-028 | **AUSENTE** | `/playlists/{id}/restore` restaura el **orden** de una playlist (`http.rs:1731-1741`); no hay respaldo/recuperación de la biblioteca. |
| NFR-002 | **NO VERIFICADO** | Sin prueba de 100.000 pistas. La prueba mayor es de 5.000 (`p1_search_latency_k4_e2e_test.dart:1,8`). |
| NFR-010 | **PARCIAL** | Salida por `eprintln!/println!` en `cli.rs`, `downloader.rs:391-421`, `http.rs:407-422`; no hay logging estructurado. El token sí se redacta (`auth.rs:27-29`). |
| NFR-011 | **PARCIAL** | Hay `FocusNode` en búsqueda y widgets (`search_screen.dart:451`, `waveform_with_markers.dart:26-54`). NO ENCONTRADO `Shortcuts`/`CallbackShortcuts` globales. |

**Consecuencia para la hoja de ruta:** el lote 5 puede **reutilizar** `app/lib/data/export.dart` en lugar de escribir un manifiesto nuevo: ya tiene formato versionado, SHA-256 y procedencia; sólo falta cablearlo al barrel, a la UI y a tests. El lote 6 debe tener en cuenta que `analysis_feed.dart` tampoco tiene consumidor.

## 11. Ejecución autorizada (2026-12-07)

El usuario aprobó H-1, H-2, H-3 y H-4 y pidió ejecutar la hoja de ruta. Cinco
agentes trabajaron en paralelo con archivos disjuntos y el coordinador integró.
Estado real verificado antes del commit:

| Lote | Resultado | Evidencia |
|------|-----------|-----------|
| 1 | Ejecutado. Token ofuscado en Diagnóstico; nombre de archivo validado antes de tocar el filesystem en el servidor de Mixxx | `settings_screen.dart`, `local_share_server.dart`; `flutter test`: 158 verdes |
| 2 | Ejecutado. `src/acquisition.rs` con `SourceAdapter`, `check_authorization` deny-by-default y `UserFileAdapter`; 5 tests unitarios + 2 de integración | `cargo test acquisition`: 7 verdes |
| 3 | Ejecutado. `resolve()` ya no descarga de YouTube; sin archivo ⇒ `localMissing` «no disponible offline» | `local_audio.dart`, `source_resolution_test.dart`: 10 verdes |
| 4 | Ejecutado. `StoredTrack.provenance` con default; Drift v2 con tabla `TrackProvenance` y migración 1→2; procedencia de sólo lectura en el editor de pista; ADR-00Z | `src/store.rs`, `src/db.rs`, `app/lib/data/db/`, `app/lib/data/provenance.dart` |
| 5 | Ejecutado. `app/lib/data/export.dart` cableado al barrel y a la UI como «Exportar biblioteca portable» | `data.dart`, `library_screen.dart` |
| 6 | Ejecutado. `frozen_metrics()` conserva cifras y `fetched_at`, sin `trend_score` ni historial; restauración de sesión cableada sin autoplay | `src/metrics.rs`, `now_playing_screen.dart` |
| 7 | Ejecutado. `AGENTS.md`, `docs/product/`, `docs/architecture/`, ADR-00Y, `README.md` y `Cargo.toml` documentación nueva |

Validación final: **Rust 93 passed / 0 failed** (74 unit + 2 acquisition + 8
analysis_contract + 9 api), **Flutter 158/158**, `flutter analyze`: *No issues
found*.

Pendiente: H-5 (facturación/GitHub Actions), H-6 (QA en dispositivo), H-7
(dictamen legal), espejo Drift de procedencia, y las ya conocidas
NO VERIFICADO de la sección 10. **Retirada ejecutada el 2026-12-07:** `download_all` falla explícitamente, `/download`, `/retry` y `/resume` responden 410, el subcomando CLI `download` no toca YouTube y Flutter perdió `startDownload`, el interruptor de descarga automática y la rama de descarga del reproductor. Detalle en `docs/architecture/ADR/ADR-00Y-adquisicion-youtube.md`.
