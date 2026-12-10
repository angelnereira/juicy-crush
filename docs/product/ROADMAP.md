# Hoja de ruta — Juicy Crush

Fecha: 2026-12-07. Deriva de `docs/auditoria-v0.1/CONSOLIDACION.md` §8 (propuesta,
**no ejecutada** por la auditoría) y de la línea base v0.1 §15 (fases 0–6).
Fuentes: `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md` y
`docs/auditoria-v0.1/CONSOLIDACION.md`. Gobernanza: `AGENTS.md`; decisiones:
`DECISIONS.md`.

**Estado actual:** la auditoría F0-v0.1 está cerrada con el veredicto «la aplicación hoy
es un descargador de YouTube con biblioteca, no una biblioteca con integración de
YouTube». Los lotes **1, 2, 3, 4 y 7 están ejecutados**; el lote **5/6 está en ejecución**. Las
puertas **H-1 a H-4 fueron respondidas por el usuario el 2026-12-07** (`DECISIONS.md`);
ningún agente las cerró por él. Siguen `BLOQUEADO_HUMANO` H-5 (facturación/GitHub
Actions), H-6 (QA en dispositivo) y H-7 (dictamen legal de licencias).

**Regla de ejecución:** lotes pequeños, en orden; cada uno incluye tests, ADR si cambia
un contrato, documentación y rollback. Antes de tocar código, aplicar el procedimiento
obligatorio de `AGENTS.md` §14.2 y verificar el estado real del archivo (los estados de
la auditoría son de 2026-12-07).

## Puertas humanas (CONSOLIDACION.md §7)

| Gate | Decisión requerida | Bloquea |
|------|--------------------|---------|
| **H-1 — APROBADO_HUMANO 2026-12-07** | Qué hacer con la descarga desde YouTube: retirarla o mantenerla sólo con autorización escrita aplicable (`local_audio.dart:384-451`, `local_youtube.dart:476-520`, `downloader.rs`) | Lotes 2 y 3 |
| **H-2 — APROBADO_HUMANO 2026-12-07** | Congelar el historial de métricas (`metrics.rs:125-147`) hasta revisar la política aplicable | Lote 6 |
| **H-3 — APROBADO_HUMANO 2026-12-07** | Lista de fuentes autorizadas del servicio de adquisición (D-04) | Lote 2 |
| **H-4 — APROBADO_HUMANO 2026-12-07** | Aprobar `AGENTS.md` y el cambio de misión de `README.md`/`Cargo.toml` más el ADR de separación adquisición/YouTube | Lote 7 |
| H-5 | Facturación de GitHub Actions (bloquea Windows y CI) | releases |
| H-6 | QA en dispositivo (Pixel no visible; v0.5.0 no instalada) | validación |
| H-7 | Dictamen legal sobre licencias yt-dlp/ffmpeg (`D-F0-16`) | publicación |

> El lote 7 quedó ejecutado: `AGENTS.md`, `docs/product/`, `docs/architecture/`,
> ADR-00Y, `README.md` y `Cargo.toml`. H-4 fue aprobada por el usuario; no hace
> falta una nueva aprobación para esos archivos.

## Lotes 1–7

| Lote | Alcance | Archivos | Riesgo | Criterio de salida (prueba) | Rollback | Estado (2026-12-07) |
|------|---------|----------|--------|-----------------------------|----------|---------------------|
| 1 | Cerrar S-1 y S-3: limpiar el nombre de archivo en el servidor de compartición y ocultar el token en «Diagnóstico» | `local_share_server.dart`, `settings_screen.dart` | Bajo | Test con `..%2F` debe dar 404; token no visible en la UI | Revertir el commit | **Ejecutado**: token ofuscado y validación estricta del nombre de archivo |
| 2 | **Requiere H-1 y H-3.** Módulo de adquisición en Rust con `SourceAdapter` y política de autorización; primer adaptador: archivo del usuario (reutiliza grants); YouTube queda sólo como adaptador de descubrimiento | nuevo `src/acquisition.rs`, `src/downloader.rs`, `src/extractor.rs` | Alto | Fuente sin autorización → rechazo antes de descargar; importar archivo local sin credenciales YouTube | Módulo nuevo sin conectar hasta validar | **Ejecutado**: `src/acquisition.rs` con `SourceAdapter`, política deny-by-default y adaptador de archivos del usuario; 7 tests verdes. **Conectado a `/library/import`**: valida autorización antes de consumir el grant y escribe `user_file` en la procedencia (98 tests Rust) |
| 3 | **Requiere H-1.** Sacar la descarga del camino de reproducción: sin archivo local ⇒ «no disponible», con acción explícita aparte | `local_audio.dart:384-451`, `:1116-1128`, `test/audio/source_resolution_test.dart` | Alto | Sin archivo y sin red ⇒ error local, cero peticiones | Revertir resolvedor y su test | **Ejecutado**: `resolve()` sin descarga YouTube; test reescrito; 158 Flutter tests verdes |
| 4 | Procedencia por archivo: origen, licencia, referencia de autorización, fecha | `model.rs`, `tables.dart`, `library_index.dart:54-60` | Medio | Migración versionada; archivo sin procedencia queda «origen desconocido» | Migración `down` | **Ejecutado**: `StoredTrack.provenance` con default; esquema Drift v2 con `TrackProvenance` y migración 1→2; procedencia visible en el editor de pista; ADR-00Z |
| 5 | Núcleo de biblioteca: conservar nombre original, identidad por hash de contenido, manifiesto de playlist versionado | `local_library.dart`, `model.rs`, `export.rs` | Medio | Importar dos veces el mismo archivo ⇒ una copia; tres playlists ⇒ un archivo | Mantener lectura del formato anterior | Pendiente; **reutilizar `app/lib/data/export.dart`** (§10 CONSOLIDACION), que ya tiene formato versionado, SHA-256 y procedencia pero no tiene consumidores: cablearlo al barrel, la UI y tests en vez de escribir un manifiesto nuevo |
| 6 | **Requiere H-2.** Reproductor (historial, restauración) y YouTube (fecha de consulta visible, congelar historial) | `local_audio.dart`, `metrics.rs`, UI | Bajo–medio | Test offline de reproducción | Revertir | **Ejecutado**: `frozen_metrics()` conserva cifras y fecha, congela tendencia/historial; restauración de sesión cableada sin autoplay; tener en cuenta que `analysis_feed.dart` tampoco tiene consumidor |
| 7 | **Requiere H-4.** `AGENTS.md`, misión en `README.md` y `Cargo.toml`, ADR de separación adquisición/YouTube | docs | Bajo | Revisión humana | Revertir | **Ejecutado**: `AGENTS.md`, `docs/product/`, `docs/architecture/`, ADR-00Y, `README.md` y `Cargo.toml` |

Notas de ejecución:

- Lote 2: `FR-001`, `FR-002`, `FR-027`; preservar el motor Rust de jobs (SSE, retry,
  resume, cancel) y el grant de un solo uso para importar archivos locales (`§4`).
- Lote 3: `FR-010`, `NFR-001`; el test actual fija como esperada la descarga al reproducir
  (`source_resolution_test.dart:173-181`) y debe cambiar con el resolvedor.
- Lote 4: `FR-002`, `NFR-005`; sin datos de derechos no puede existir el filtro «sólo
  autorizado» del lote de exportación.
- Lote 6: `FR-023`; no crear series históricas ni métricas derivadas sin revisar reglas
  y aprobaciones (baseline §8.2).

## Fases 0–6 de la línea base (§15)

| Fase | Entregables | Salida verificable | Relación con los lotes |
|------|-------------|--------------------|------------------------|
| 0 — Auditoría | Inventario del repo, mapa de arquitectura, tests, componentes sólidos, brechas y plan incremental | No se ha perdido funcionalidad existente; se conoce el punto de partida | **Cerrada**: `docs/auditoria-v0.1/CONSOLIDACION.md` |
| 1 — Biblioteca núcleo | Importación local/autorizada, catalogación, deduplicación, playlists-manifiesto, búsqueda, edición manual y reproductor | Biblioteca offline usable y portable; archivos idénticos no se duplican | Lotes 2, 4 y 5; reproductor del lote 3 |
| 2 — Preparación DJ | Waveform, BPM, tonalidad, beatgrid, cues y tareas de análisis | Playlist de DJ preparada desde móvil/escritorio | Sin lote propio en §8: capacidades existentes a preservar (§4 CONSOLIDACION) |
| 3 — Mixxx | Daemon/conector Linux, carpeta vigilada, exportación M3U/M3U8, envío desde móvil | Mixxx carga desde la carpeta sincronizada y reproduce los tracks | Conector actual por M3U/M3U8 (§3.5); manifiesto del lote 5 |
| 4 — Sync robusto | Pairing, sync incremental, transferencia reanudable, conflictos, pin offline | Dos o más dispositivos mantienen réplicas coherentes | Sin lote propio en §8: esquema Drift existente, transferencia NO VERIFICADA (`FR-017`) |
| 5 — YouTube discovery | Playlists, búsquedas, métricas públicas permitidas, charts regionales/globales | Descubrimiento enlazado sin mezclar audio YouTube con vault local | Lotes 2 (adaptador de descubrimiento) y 6 (métricas) |
| 6 — IA / stems / comunidad | Vocal/instrumental, MCP, sugerencias, perfiles, playlists públicas y social | Automatización supervisada y publicación segura | Fuera de esta hoja de ruta (fase posterior de la línea base) |

**Fuera de esta hoja de ruta** (CONSOLIDACION.md §8): stems reales, servidor MCP,
compartir playlists (`.jcp.json`) y prueba a 100.000 pistas.

**Criterios de salida comunes:** Definition of Done de `AGENTS.md` §15.1 (ID de
requisito, tests, migraciones, prueba offline, prueba de integridad, revisión visual si
hay UI, documentación y ADR cuando cambie un contrato). Cada lote lleva su prueba y su
rollback en la tabla anterior; ninguno se da por cerrado por un agente sin revisión
humana cuando hay una puerta H-* implicada.

**Retirada del descargador yt-dlp (2026-12-07):** `download_all` falla explícitamente, `/download`, `/retry` y `/resume` responden 410, el subcomando CLI `download` no consulta YouTube y Flutter retiró `startDownload`, el interruptor «Descarga automática» y la rama de descarga del reproductor. Ver `docs/architecture/ADR/ADR-00Y-adquisicion-youtube.md`.

## Ronda Music Lake y estado persistente (2026-12-09)

- **Music Lake**: carpeta común con todos los audios una sola vez; dedup por
  SHA-256; playlists por referencia a Track ID. ADR-00W.
- **Punto de estado**: `LocalStatusDot` en las 9 superficies, tres estados
  derivados de señales reales, sin colores literales. Guardas en
  `status_dot_guard_test.dart` y `ui_guard_test.dart`.
- **Búsqueda por metadata**: título, artista, tags, notas y extensible a letra
  sobre FTS5, sin migrar el esquema.
- **Migración (`D-LAKE-05`)**: pasó de pendiente en ADR-00W a **autorizada/ejecutable** (`APROBADO_HUMANO 2026-12-09`); journal de rollback en `.juicy-crush/lake-migration-rollback.json` y copia de seguridad en `.juicy-crush/migration-backup/`; los resultados de la ejecución los añade el coordinador.

## Ejecución F1–F3 — capacidades adaptadas (2026-12-09)

Orden explícita del humano de implementar las capacidades aprovechables, registrada
como `APROBADO_HUMANO 2026-12-09` en `DECISIONS.md` (E-ADAPT-01) y con contrato
técnico en `docs/architecture/ADR/ADR-00V-capacidades-adaptadas.md`. Diagnóstico
previo: F0 en `docs/auditoria-v0.1/ADAPTACION_SNAPTUBE.md:57-66`, con 13/13
capacidades clasificadas y 18 brechas (`ADAPTACION_RUST.md`, `ADAPTACION_FLUTTER.md`).

| Fase | Módulos (`R` only) | Salida verificable sin red | Rollback |
|------|--------------------|----------------------------|----------|
| **F1 · Contratos** | `Format`/`QualityOption` con `catalog: unknown`, `DescriptorValidator`, `FormatClassifier`, `QualityCatalogPort` en `NoOp`, `DownloadJob`; fixtures sintéticos y guarda estática | 0 tablas `itag→calidad`; 0 literales `itag=`→calidad; campo ausente ⇒ `Invalid(reason)`/`unknown`; salidas deterministas; 0 sockets salientes | Módulo nuevo sin conectar; el contrato queda sin consumidor |
| **F2 · Transporte** | `RangePlanner` (RFC 9110 / CE-07), `416` sintético, `ResumeManager`, `HeaderStore` con offset atómico y coherencia `Content-Range` sobre fuentes autorizadas | Rangos sin solapes ni huecos; `416` ⇒ `Abort` con 0 escrituras; SHA-256 del ensamblado == SHA-256 del fixture; `Content-Range` incoherente ⇒ rechazo | Desconectar del `ChunkedDownloader`; conservar rangos/`.part`/reintentos actuales y contadores de jobs |
| **F3 · Cachés, flags y permisos** | `Clock` inyectable + `SessionCache`/`TokenCache` con TTL, `FeatureFlagRegistry` versionado con `off` por defecto, `MetadataMapper` con `Unmapped(reason)`, `StoragePermissionPort` `granted|scoped|denied`, `UrlNormalizer` e inventario con corte/hash | Expiración determinista; snapshot alterado ⇒ `Rejected`; `denied` ⇒ 0 escrituras y 0 `.part`; `unknown` declarado; 0 filas `trafico_observado`; 0 flags activos por defecto; 0 tokens reales | Volver a `Instant::now()`/`store::now()` y a los defaults estáticos; grant de un solo uso intacto; journal del lago como red de seguridad |

**KPI de la ronda** (medibles sin red; umbrales de `ADAPTACION_FLUTTER.md:134-143`
y `ADAPTACION_RUST.md:134`): 0 propuestas de descarga/importación/cache de audio de
YouTube, 0 implementaciones de firma/cipher/`n`/POT, 0 endpoints no documentados,
0 valores de token/clave, 0 sockets salientes en fixtures, 0 `[inferido]`
promovidos a `[verificado]`; `cargo test`, `flutter test` y `flutter analyze` en
verde sin reducir las guardas existentes. **Las cifras de tests las añade el
coordinador al cierre**; esta hoja de ruta no las consigna.

**Gobernanza:** aplica el DoD de `AGENTS.md` §15.1 (ID de FR/NFR, tests, migraciones
versionadas si cambia el catálogo, prueba offline, prueba de integridad, revisión
visual si cambia la UI y ADR cuando cambie un contrato). No se adopta la pipa de
adquisición de YouTube (Innertube/`playerResponse`/URLs firmadas/POT/`itag` del
servicio) por el motivo técnico y las decisiones de producto de ADR-00V. Permanecen
`BLOQUEADO_HUMANO` A+V, descarga de YouTube, firma/POT/Innertube y H-5/H-6/H-7;
ningún agente aprueba en nombre del humano ni emite dictamen legal.

## Ejecución F1–F3 de capacidades adaptadas (2026-12-09)

`ADR-00V`. Módulos: `media_format`, `range_transport`, `session_cache`,
`feature_flags` (Rust); `UrlNormalizer`, `MetadataMapper`, `QualityOption`,
`QualitySelector` (Dart). Frontera: sin descarga de YouTube, sin firma/POT,
sin tabla itag; 0 sockets salientes en los tests. Verificación: `cargo test`
y `flutter test` en verde. La pipa de adquisición de YouTube permanece
`BLOQUEADO_HUMANO` (requiere A+V).

## Métricas públicas vs charts y sync de playlists (2026-12-09)

`docs/auditoria-v0.1/METRICAS_Y_CHARTS.md` (D-MET-01..03): separar
`PublicMetrics` de `ChartSignal` por ranking/frecuencia/tipo de señal, sin
derivar ranks desde vistas ni series propias (H-2); y cerrar el refresco de
playlists (quitar la llamada muerta a `download_all`, aplicar bajas/reorden
del watcher protegiendo ediciones locales). Se implementa tras la compilación
en curso para no mezclar el release.
