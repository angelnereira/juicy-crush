# Adaptación de capacidades del análisis SnapTube a Juicy Crush

Fecha: 2026-12-09 · Coordinador: `kaizen-equipo` · Estado: **diagnóstico / propuesta**

## 1. Fuentes y frontera

| Elemento | Valor |
|---|---|
| Investigación | `/home/angel-nereira/Github-local-angelnereira/reverse_labs/` |
| Artefacto | APK `com.snaptube.premium` v7.65.1.76571501, sha256 `bd28f6bf252a5d5fcccf6d02b54e5c8d931037a704dacf1fc6459ec26e9a4659` |
| Corte | 2026-12-09 · análisis **estático/local de solo lectura** |
| Entregables clave | `DESGLOSE-REPLICACION.md` (C01–C13, CE-C##.n), `REPLICABILIDAD.md`, `evidence/formats.md`, `contracts/*`, `reviews/*` |
| Marcaje obligatorio | `[verificado]` = literal/comando+hash; `[inferido]`; `[unknown]`. **0 aristas verificadas** del grafo; *string ≠ llamada real*. No fabricar tabla `itag→calidad`, no presentar `api-contract.yaml` como autoritativo. |

**Frontera vigente (no negociable por un agente):**

- `AGENTS.md`: YouTube es **sólo descubrimiento/metadatos/tendencias**; la descarga requiere autorización escrita aplicable.
- `ADR-00Y`: el servicio propio de adquisición **no elimina** las restricciones; la descarga de audio de YouTube está retirada (`H-1`, `H-3` aprobadas por el humano el 2026-12-07).
- YouTube Developer Policies **III.D.7 / III.E.1** citadas en la propia investigación.
- Puerta **A+V** del análisis `reverse_labs`: 0 capturas dinámicas, 0 ejecuciones del APK, 0 `adb`, 0 credenciales. `needs-human/2026-12-09-puerta-captura-dinamica.md` está `open`, **never approved**.
- `reviews/retador-decisiones.md` (`BLOCK` preventivo), `reviews/security.md` (5 condiciones), `reviews/cumplimiento-panama.md` (`CHANGES_REQUESTED`, C-03: ningún paso que exceda el análisis estático/local).

**Conclusión de encuadre:** de SnapTube se pueden aprovechar **patrones de ingeniería genéricos** (R: transporte por rangos, gestión de descargas, persistencia, contratos de formato/calidad, caché con TTL, flags, inventario, modelo de información). **No** se puede aprovechar su pipa de adquisición de YouTube (`T` + `A+V`: Innertube, `playerResponse`, URLs firmadas, `poToken`/BotGuard, catálogo `itag` del servicio). Cualquier paso dinámico o descarga de YouTube es `BLOQUEADO_HUMANO`.

## 2. Matriz de capacidades C01–C13 → Flutter/Dart + Rust

`CUMPLE` = ya existe en Juicy Crush · `PARCIAL` = cimiento útil · `AUSENTE` = hueco aprovechable.

| C | Capacidad de la investigación | Clase | Equivalente en Juicy Crush (evidencia) | Estado | Decisión |
|---|---|---|---|---|---|
| C01 | Captura/normalización de URL, bus de mensajes | `R` (parseo) / `T` (JS↔nativo del APK) | `app/lib/local_youtube.dart:472` `_extractId`; `app/lib/api.dart:474` `importPlaylist`; `app/android/app/src/main/AndroidManifest.xml:32,45,53` intent-filters | PARCIAL | Aprovechar `UrlNormalizer` puro sobre 3 formas de URL; sin inyectar JS ni copiar el bus |
| C02 | Contexto/sesión, cabeceras, caché con TTL | `T` + `A+V` (Innertube) | `src/acquisition.rs` (`Authorization`, grants), `src/http/paths.rs` (`GRANT_TTL_SECS`, `LibraryRoot`) | PARCIAL | Sólo el patrón `SessionCache`/`TokenCache` con reloj sintético, aplicado a **nuestros** grants; `DeviceRegistrationPort` en NoOp |
| C03 | Resolución de metadatos / `player` | `T` + `A+V` | `src/music_source.rs`, `src/extractor.rs` (descubrimiento), `app/lib/data/search.dart` | PARCIAL | **No** implementar `PlayerRequest`/`TransportPort` contra Innertube; mantener adaptador de descubrimiento desacoplado |
| C04 | Formatos/calidades, `Format`/`FormatRegistry` | `R` (parseo) sobre `T` (payload) | `src/downloader.rs:26` `QualityProfile` (retirado el downloader), `app/lib/widgets/appearance.dart` (calidad en Ajustes) | PARCIAL | Contrato `Format`/`FormatClassifier`/`DescriptorValidator` **genérico** con fixtures sintéticos; `QualityCatalogPort` en NoOp y catálogo `unknown` por defecto. **Sin tabla itag→calidad** |
| C05 | Firma/cipher/`n`/POT/atestación | `T` + `A+V` | `src/acquisition.rs` `check_authorization` deny-by-default | CUMPLE (como NoOp) | **Bloqueado.** Sólo se documentan los tres puertos sin implementación de red. Ningún algoritmo de descifrado, ningún token |
| C06 | Transporte por rangos (RFC 9110), 206/416, reanudación | `R` sobre `T` (URL firmada) | `app/lib/local_youtube.dart:256` `ChunkedDownloader` (`Range`, `.part`, reintentos), `app/lib/local_share_server.dart:132-152` (`Content-Range`, `partialContent`, `Accept-Ranges`), `src/export.rs:121` `copy_verified` | PARCIAL | **Mayor valor aprovechable**: `RangePlanner`, 416, `ResumeManager` con offset persistido y `HeaderStore`. Fixture HTTP local, 0 conexiones salientes |
| C07 | Audio→MP3 local, `TagWriter` | `R` (postproceso) / contenido aguas arriba `T` | `src/http.rs:664` `ffprobe_path`, `:2034` lectura ID3; `app/lib/local_audio.dart` resolución local; `src/export.rs` `TrackLink`/`MetadataAssertion` | PARCIAL | Postproceso **sólo sobre archivos del usuario autorizados** y como exportación explícita (decisión D-03 conserva original). Sin entrada YouTube |
| C08 | Selector multi-calidad, `QualityPolicy` | `R` (selector) / `T` (catálogo) | `src/downloader.rs:26-76` `QualityProfile` (retirado), `app/lib/widgets/appearance.dart` | PARCIAL | `QualityOption`/`QualityPolicy` determinista con `denylist` y `unknown` por defecto; sin inventar calidades ofrecidas por el servicio |
| C09 | Mux/remux local | `R` | — | AUSENTE | Sin valor ahora: producto de audio. Diferir; no usar `libvideo_v1.so` ni código del APK |
| C10 | Persistencia: `DownloadJob`, `HeaderStore`, gestor, naming, permisos, TTL | `R` | `src/music_lake.rs:36` `LakeEntry`, `:163` `place()`, `:233` `add_reference`; `src/lake_migration.rs:39,43,104,122,147,358,830,1019`; `src/export.rs:90` `write_link_index`; `src/http.rs` jobs/SSE; `app/lib/data/db/tables.dart:328,349,389` (`Jobs`, `JobEvent`, `DownloadedFile`); `app/lib/music_lake.dart` | **CUMPLE en gran parte** | Completar `HeaderStore`/offset persistido, `StoragePermissionPort` fallo limpio y `TokenCache` TTL con reloj sintético |
| C11 | Información: título, canal, vistas, duración, letra | `T` + `A+V` (Innertube) / `R` modelo local | `app/lib/data/search.dart:117-171` (`MetadataField`, `MetadataHit`, `highlight()`, `lyrics`), `src/store.rs` `StoredTrack`, `app/lib/data/db/tables.dart:35` `SourceRef` | PARCIAL | `MetadataMapper` con `Unmapped(reason)` ante campo ausente; **0 valores atribuidos al servicio**; la letra se busca sobre `field_effective` local |
| C12 | Flags/configuración remota | `R` (mecanismo) / `T` (servicios del editor) | `app/lib/widgets/appearance.dart` (preferencias), `src/config.rs` `Config`, `src/cli.rs` | PARCIAL | `FeatureFlagRegistry` versionado con NoOp por defecto, sin contactar `onlineConfig`/Firebase Remote Config |
| C13 | Inventario/índice, telemetría | `R` (inventario) / `A+V` (tráfico) | `src/lake_migration.rs:358` `inventory`, `src/http.rs` `GET /library/lake`, `docs/auditoria-v0.1/*`, `.kaizen/*` | CUMPLE (inventario) | Mantener inventario con hash y corte; **no** replicar ads/telemetría ni afirmar tráfico observado |

## 3. Lo que sí vale la pena adaptar (sin red, con fixtures sintéticos)

Ordenado por valor para Juicy Crush, todo verificable con `cargo test` / `flutter test` sobre datos propios:

1. **C06+C10 `RangePlanner` / 416 / `ResumeManager` / `HeaderStore`**: hoy `ChunkedDownloader` cubre rangos y reintentos, y el servidor local cubre 206, pero falta la reanudación con offset persistido y la coherencia `Content-Range` en una interrupción sintética. Es la capacidad más transferible de toda la investigación y sirve para **fuentes autorizadas**.
2. **C04+C08 contrato `Format`/`QualityOption`**: descriptor tipado, `DescriptorValidator` (itags/formatos duplicados, campos ausentes → salida determinista), `FormatClassifier` por `mimeType`, y `QualityCatalogPort` en NoOp devolviendo `unknown`. Prohibido fabricar `18→360p` o `137→1080p`.
3. **C10 `DownloadJob` auditable + `StoragePermissionPort`**: estados, offset, `Content-Range` y fallo limpio con permiso denegado, apoyados en `Jobs`/`JobEvent` de Drift.
4. **C02/C05/C10 `TokenCache`/`SessionCache` con reloj sintético**: TTL, expiración e invalidación deterministas, 0 tokens reales; aplicable a grants propios.
5. **C11 `MetadataMapper` con `Unmapped(reason)`**: no inventar valores cuando falta un campo; contraste con `MetadataHit`/`MetadataField` existentes.
6. **C12 `FeatureFlagRegistry`**: flags versionados, NoOp por defecto, sin servicios remotos.
7. **C01 `UrlNormalizer` puro**: 3 formas de URL, 0 red, rechazo de entradas malformadas.

## 4. Fases y KPI propuestos

| Fase | Entregable | Salida verificable |
|---|---|---|
| F0 | Este mapa + informes `ADAPTACION_RUST.md` / `ADAPTACION_FLUTTER.md` | 13/13 capacidades con clase R/T/A+V y evidencia `ruta:línea` |
| F1 | Contratos `Format`/`QualityOption`/`DownloadJob` + fixtures sintéticos | 0 sockets salientes; salidas deterministas; 0 tablas itag fabricadas |
| F2 | Transporte por rangos y reanudación sobre fuentes autorizadas | 206/416 con fixture local; interrupción → reanudación desde offset; integridad SHA-256 |
| F3 | Caché TTL, flags, `MetadataMapper`, permisos | reloj sintético; `denied` falla limpio; campo ausente ⇒ `Unmapped` |

KPI de la ronda: **13/13 capacidades clasificadas**, **0 propuestas de descarga de YouTube**, **0 endpoints no documentados**, **0 valores de token/clave reales**, tests en verde (`cargo test`, `flutter test`, `flutter analyze`).

## 5. Puertas humanas

| Gate | Decisión requerida | Estado |
|---|---|---|
| A+V / `D1` del paquete `needs-human` | Autorizar o no un paso dinámico (captura, `adb`, ejecución de código generado) | **BLOQUEADO_HUMANO** (por defecto NO) |
| Descarga/importación/cache de audio de YouTube | Autorización escrita aplicable + revisión legal | **BLOQUEADO_HUMANO** (ADR-00Y, H-1/H-3, III.D.7/III.E.1) |
| Firma/POT/Innertube | Autorización expresa por paso | **BLOQUEADO_HUMANO** |
| H-5 / H-6 / H-7 | Facturación, QA en dispositivo, dictamen legal | **BLOQUEADO_HUMANO** |

Ningún agente aprueba en nombre del humano. La adaptación de patrones `R` **no requiere** abrir estas puertas porque se verifica con fixtures sintéticos propios y fuentes autorizadas.

## 6. Consolidación de las dos escuadras de contraste (2026-12-09)

| Escuadra | Informe | Clasificación | Brechas | Fases |
|---|---|---|---|---|
| Rust | `ADAPTACION_RUST.md` (149 líneas) | 3 `CUMPLE`, 5 `PARCIAL`, 3 `AUSENTE`, 2 `NO APLICA` | 9 (B-01…B-09) con `CE-R##.n` | F-R0…F-R4 |
| Flutter/Dart | `ADAPTACION_FLUTTER.md` (208 líneas, 152 citas verificadas, 0 inválidas) | 1 `CUMPLE`, 9 `PARCIAL`, 3 `AUSENTE` | 9 (B-1…B-9) | 4 fases `R`-only |

**Convergencia (lo que ambas consideran aprovechable, sin red y con fixtures sintéticos):**

1. `RangePlanner` / 416 / `ResumeManager` y `HeaderStore` con offset persistido y coherencia `Content-Range` (C06+C10).
2. `Format` / `QualityOption` como contrato tipado con `QualityCatalogPort` en `NoOp` y `catalog: unknown` por defecto; **guarda estática contra tablas `itag→calidad`** (C04+C08).
3. `DownloadJob` auditable y `StoragePermissionPort` con fallo limpio (C10, FR-027, NFR-005/008).
4. `TokenCache`/`SessionCache` con reloj sintético y TTL, 0 tokens reales (C02/C05/C10).
5. `MetadataMapper` con `Unmapped(reason)` y productor remoto `unknown` (C11).
6. `FeatureFlagRegistry` versionado con `NoOp` (C12), `UrlNormalizer` puro (C01) e inventario con corte/hash (C13).

**Aportes específicos:** Rust añade la traza de `unknown` (B-09) y la verificación offline final con IDs FR/NFR (F-R4); Flutter añade el selector de calidad **vinculado a procedencia autorizada** (B-9) y detectó la ambigüedad `WAV` registrada como `A-ADAPT-01` en `DECISIONS.md`.

**Veredicto final:** 13/13 capacidades clasificadas con evidencia, 18 brechas documentadas, **0** propuestas de descarga/importación/cache de audio de YouTube, **0** implementaciones de firma/cipher/`n`/POT, **0** tablas `itag→calidad`, **0** endpoints no documentados, **0** valores de token/clave, **0** sockets salientes, **0** archivos de código o tests modificados en esta ronda de diagnóstico.

**Siguiente paso (pendiente de autorización para ejecutar):** F1 contratos → F2 transporte por rangos y reanudación sobre fuentes autorizadas → F3 caché TTL/flags/mapper/permisos, con escuadras paralelas y archivos disjuntos. Las puertas A+V, descarga de YouTube, firma/POT/Innertube y H-5/H-6/H-7 permanecen `BLOQUEADO_HUMANO`.

## Ejecución F1–F3 (2026-12-09)

Implementado por el coordinador tras el límite de uso de las escuadras:
`media_format.rs`, `range_transport.rs`, `session_cache.rs`, `feature_flags.rs`
y `tests/adaptation_capabilities.rs` (13 tests); `url_normalizer.dart`,
`metadata_mapper.dart`, `quality_option.dart`, `quality_selector.dart` y
`test/data/adapted_capabilities_test.dart` (8 tests). `ChunkedDownloader`
añade 416 y `RangePlanner`; `appearance.load()` acepta `wav` (A-ADAPT-01).
Guardián: `scripts/check-adaptation-boundary.sh`. Sin endpoints de terceros,
sin tabla itag, sin tokens y sin descarga de audio desde YouTube.
