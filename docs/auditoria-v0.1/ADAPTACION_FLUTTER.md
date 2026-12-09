# Adaptación a Flutter/Dart de los patrones `R` del análisis estático de SnapTube

**Corte:** 2026-12-09 · **Tipo:** diagnóstico y documentación únicamente (único archivo escrito: éste).
**Fuente de investigación:** `/home/angel-nereira/Github-local-angelnereira/reverse_labs/`, análisis
estático de **solo lectura** del APK `com.snaptube.premium` v7.65.1.76571501,
`sha256 bd28f6bf252a5d5fcccf6d02b54e5c8d931037a704dacf1fc6459ec26e9a4659`
(`LABS/contracts/api-contract.yaml:17`; `LABS/evidence/formats.md:1`).
**Repo destino:** `juicy-crush` (Flutter/Dart + Rust). No se modifica código, tests, manifiestos,
`DECISIONS.md` ni ADR. No se emite aprobación en nombre del humano.

## Resumen (≤ 15 líneas)

- Se contrastan las 13 capacidades C01–C13 del catálogo `R`/`T`/`A+V` con el código leído hoy.
- Sólo se consideran aprovechables los patrones **`R`** locales, puros y verificables con fixtures sintéticos sin red.
- Lo ya existente y sólido: `ChunkedDownloader` + `AtomicByteSink`, servidor local 206/`Content-Range`, FTS5, `Jobs`/`JobEvent`, `DownloadedFile`, `TrackProvenance`, `MusicLake`, preferencias y punto de estado.
- Brechas aprovechables: normalizador, `416`/reanudación, `HeaderStore`, contrato `Format`/`QualityOption` con `unknown`, `MetadataMapper`, cachés con TTL, registro de flags, puerto de permisos y selector de calidad acotado a fuentes autorizadas.
- **`CUMPLE` 1 · `PARCIAL` 9 · `AUSENTE` 3** (conteo de filas de §1, no censo de funcionalidad).
- Frontera: no se propone descargar, importar, cachear ni almacenar audio de YouTube, ni evadir controles; ADR-00Y, H-1/H-3 y Developer Policies III.D.7/III.E.1 vigentes.
- El contrato OpenAPI es `inferred-candidate-not-authoritative`; **string ≠ llamada real**; **0 aristas verificadas**; **no se fabrica tabla `itag`→calidad**.
- Puerta **A+V** sin uso: ningún paso dinámico, ninguna captura, ningún `H-*` cerrado por este informe.

## 0. Convenciones, escala y frontera de lectura

**Notación de evidencia.** `LABS/<ruta>:<línea>` = `/home/angel-nereira/Github-local-angelnereira/reverse_labs/<ruta>:<línea>`;
el resto de rutas son relativas a la raíz de `juicy-crush`, siempre con `:línea` leída en este corte.

**Escala adoptada** (`LABS/DESGLOSE-REPLICACION.md:74-82`):
`[verificado]` = salida literal de comando reproducible + `sha256` o fuente `verified` (**nunca** «llamada HTTP
verificada» ni ejecución en runtime); `[inferido]` = interpretación arquitectónica con indicios estáticos;
`[unknown]` = no verificable con estática/local, se declara y no se silencia.
**Replicabilidad** (`LABS/REPLICABILIDAD.md:196-200`): `R` = replicable con código propio; `T` = depende de
servicio de tercero no documentado; `A+V` = no verificable sin observación autorizada.

**Límites que se mantienen en todo el documento:**

1. `string ≠ llamada real`, `símbolo ≠ ejecución`, `host ≠ tráfico` (CE-01, `LABS/DESGLOSE-REPLICACION.md:863`);
   el contrato es `x-status: inferred-candidate-not-authoritative` (`LABS/contracts/api-contract.yaml:15`)
   y sus verbos en presente describen arquitectura inferida (`LABS/contracts/api-contract.yaml:9-14`).
   **0 aristas verificadas** en runtime; el grafo ordena construcción/verificación de diseño, no ejecución
   (`LABS/DESGLOSE-REPLICACION.md:776`, `:848`; `LABS/REPLICABILIDAD.md:349`).
2. **No se fabrica tabla `itag`→calidad.** El APK no contiene tabla estática verificable
   (`LABS/evidence/formats.md:17`), §A es marco externo con fuentes **`pending`** (`:21-23`, `:53`), §B sólo
   cadenas verificadas (`:65-71`), §B.2 búsquedas negativas (`:96-105`), §C `unknown` (`:111-113`).
   El contrato lo fija como `x-status: mechanism-verified / values-unknown` con
   `x-unknown: 'Tabla itag -> … (no versionada en el APK)'` (`LABS/contracts/api-contract.yaml:345-346`, `:356`).
3. **Puerta A+V** (`LABS/reviews/security.md:171-173`): `A` = autorización humana registrada con ámbito,
   sitio autorizado y cap de coste; `V` = visto de seguridad/cumplimiento, sin credenciales ni evasión anti-bot.
   Sin A+V el alcance es estático/local; `aprobador-trabajo` **prepara, nunca aprueba**
   (`LABS/reviews/security.md:125`). Este informe no usa, levanta ni viola esa puerta.
4. Fuentes `pending` (`EXT-*`/`OFF-*`) = contexto de contraste, nunca sustento de decisión
   (`LABS/DESGLOSE-REPLICACION.md:111`, `LABS/evidence/formats.md:111-113`).
5. **Frontera de producto** detallada en §4: ADR-00Y, H-1/H-3, III.D.7/III.E.1 vigentes.

**Lectura de `CUMPLE` / `PARCIAL` / `AUSENTE`:** califica el **equivalente ya existente** en el repo destino
frente al patrón `R` de la fila, no la capacidad del APK. `PARCIAL` = hay pieza reutilizable con contrato
distinto o sin el cierre verificable; `AUSENTE` = no hay equivalente (en dos filas la ausencia es además
**deliberada y vigente**: C07 por ADR-00Y, C09 por quedar fuera de alcance).

---

## 1. Tabla de capacidades C01–C13

Catálogo base: `LABS/DESGLOSE-REPLICACION.md:164-187` y `LABS/REPLICABILIDAD.md:196-220`; desglose por
capacidad `LABS/DESGLOSE-REPLICACION.md:207-771`; matriz operativa `LABS/DESGLOSE-REPLICACION.md:820-842`.
Todas las filas `T`/`A+V` quedan **bloqueadas** para este repo: no se implementan aquí.

| ID | Patrón `R` aprovechable en Dart/Flutter | Parte `T` / `A+V` bloqueada | Equivalente ya existente (`ruta:línea`) | Estado |
| --- | --- | --- | --- | --- |
| **C01** | Bus JS↔nativo local + `UrlNormalizer` puro con 3 formas (`/watch?v=`, `/playlist?list=`, `/shorts`), `kind` tipado, rechazo de entrada malformada, 0 sockets (`LABS/DESGLOSE-REPLICACION.md:236`) | `videoId` efectivo entregado por `interceptYoutube`, flags `youtube-intercept-*`, JS inyectado en runtime: `[unknown]` hasta A+V (`LABS/DESGLOSE-REPLICACION.md:245`, `:247`) | Extracción de `list`/`v`/`youtu.be/`/`shorts/` sin clasificación tipada ni bus: `app/lib/local_youtube.dart:472-483`, usada en `:393-395`, `:454-456`. Deeplinks: sólo `MAIN/LAUNCHER`, `app/android/app/src/main/AndroidManifest.xml:32-35` | **PARCIAL** |
| **C02** | `ClientContextBuilder`, `SessionCache` con TTL y reloj sintético, `HeaderAssembler` puro, puerto `NoOp` (`LABS/DESGLOSE-REPLICACION.md:274-293`) | Innertube `visitor_id`/`deviceregistration`, `X-Goog-Visitor-Id`, `X-Goog-Api-Format-Version`, claves embebidas y orden/obligatoriedad: `[unknown]` + III.D.7 (`LABS/DESGLOSE-REPLICACION.md:291`, `:293`) | Política deny-by-default y TTL de grant están en Rust, no en Dart: `src/acquisition.rs:102-118`, `:143-156`, `:27-60`. En Dart, `YoutubeExplode()` es cliente de tercero, `app/lib/local_youtube.dart:375`. Sin `SessionCache`/`TokenCache` | **PARCIAL** |
| **C03** | Esquemas `PlayerRequest`/`PlayerResponse`, `FixtureSource`, `ResponseGate` sobre datos sintéticos (`LABS/DESGLOSE-REPLICACION.md:313-322`) | `playerResponse` real, `playabilityStatus`, `streamingData`, `storyboards`, cuerpo/cabeceras/400: `[unknown]`, permiso expreso + A+V (`LABS/DESGLOSE-REPLICACION.md:330-336`) | Sólo capa de descubrimiento ya permitida: `app/lib/local_youtube.dart:379-391`, `:454-468`; retirada documentada en `:470-471`. **No hay parser de `playerResponse` ni se propone adaptador de `player`** | **AUSENTE** |
| **C04** | `StreamingDataParser`, `FormatRegistry`, `DescriptorValidator`, `QualityCatalogPort` con catálogo `unknown` por defecto y **sin tabla itag** (`LABS/DESGLOSE-REPLICACION.md:355-369`) | Payload real `formats`/`adaptiveFormats`, `signatureCipher`, valores `itag`/`qualityLabel`/`bitrate`: `[unknown]` (`LABS/evidence/formats.md:96-105`; `LABS/contracts/api-contract.yaml:345-358`) | Atributos dispersos, no `Format` tipado: `app/lib/data/db/tables.dart:389-403` (`size`, `kind`, `sha256`), `:361-377` (`mime`, `width`, `height`), `app/lib/music_lake.dart:93-104` (extensión) | **PARCIAL** |
| **C05** | Tres puertos **como interfaces**, `TokenCache` con TTL y `DecisionRecorder` con `unknown`; 0 algoritmos, 0 tokens, 0 peticiones (`LABS/DESGLOSE-REPLICACION.md:404-423`) | `signatureCipher`/`s`/`sp`/`n`/`sig`/`sts`/`poToken`, POT, `getPoIntegrityToken`, `getpo_precoded`, `AES/GCM/…`: `[unknown]` + máxima prioridad de autorización (`LABS/DESGLOSE-REPLICACION.md:421-425`) | TTL y errores de autorización con reloj/grant propios: `src/acquisition.rs:27-60`, `:153-156`; saneado `rawJson` sin credenciales/tokens: `app/lib/data/db/tables.dart:49-50`. Sin puertos de firma/atestación (y no se proponen) | **PARCIAL** |
| **C06** | `RangePlanner`, `HttpRangeDownloader`, `ResumeManager` con `Content-Range`/`Accept-Ranges`, `LocalHttpFixture` 206/416 sintético (`LABS/DESGLOSE-REPLICACION.md:443-460`) | URL firmada de `/videoplayback`, host CDN, SABR/UMP, 206/416 **observados**, orden de query params: `[unknown]` + III.E.1 (`LABS/DESGLOSE-REPLICACION.md:462-467`) | **Pieza más sólida**: `app/lib/local_youtube.dart:250-370` (`ChunkedDownloader`), `:152-167` (`AtomicByteSink`), `:170-229` (`FileByteSink`), `:301-333` (rangos/200/206), `:344-366` (fallos); servidor local `app/lib/local_share_server.dart:132-156`; tests `app/test/audio/atomic_download_test.dart:74-210` | **CUMPLE** (con brechas §2: sin `416`, sin `ResumeManager`, sin `RangePlanner` aislado) |
| **C07** | Postproceso local AAC/M4A→MP3 con codec de licencia compatible sobre **fichero sintético propio** (`LABS/DESGLOSE-REPLICACION.md:487-503`) — **informativo; no se propone** | Selección de `audio/*` de `adaptiveFormats` y obtención de bytes aguas arriba: `T` + III.E.1 (`LABS/DESGLOSE-REPLICACION.md:511`) | Retirada **vigente**: `app/lib/local_youtube.dart:470-471`; guarda `app/test/audio/contract_guard_test.dart:13-19`; ADR `docs/architecture/ADR/ADR-00Y-adquisicion-youtube.md:162-166`. Sólo nombres/mime: `app/lib/music_lake.dart:93-104`, `app/lib/local_share_server.dart:149-150` | **AUSENTE** (deliberada) |
| **C08** | `QualityLister`, `QualityPolicy` versionada, `FormatChooser`, `MultiStreamPlanner`; UI de elección sobre catálogo propio (`LABS/DESGLOSE-REPLICACION.md:530-548`) | Catálogo real `adaptiveFormats`, `itag`, `qualityLabel`, calidades por cliente y criterio de ordenación: `[unknown]` + A+V (`LABS/DESGLOSE-REPLICACION.md:550-553`) | Selector genérico de preferencia, sin `Format` ni fuente autorizada: `app/lib/screens/settings_screen.dart:379-397`, `app/lib/widgets/appearance.dart:56-60`, `:74-75`, `app/lib/screens/onboarding.dart:238-262`; acción de importación `app/lib/widgets/track_options_sheet.dart:859-866` | **PARCIAL** |
| **C09** | Mux local 2 entradas→1 contenedor, fichero intermedio y `MuxValidator` (`LABS/DESGLOSE-REPLICACION.md:573-590`) | Ninguna en el componente aislado; aguas arriba depende de pistas de tercero (`LABS/DESGLOSE-REPLICACION.md:596`) | No hay muxer. Equivalente de **responsabilidad distinta** (una sola copia canónica por hash): `app/lib/music_lake.dart:161-185` | **AUSENTE** (fuera de alcance; no se propone mux de pistas de tercero) |
| **C10** | `DownloadManager`, `HeaderStore` de offset, `FileNamingPolicy` portable, `TokenCache`, `StoragePermissionPort` con fallo limpio (`LABS/DESGLOSE-REPLICACION.md:616-629`) | TTL/permisos/rutas efectivos del APK `[unknown]`; almacenar contenido de tercero exige III.E.1 (`LABS/DESGLOSE-REPLICACION.md:635-639`) | Cola, eventos, procedencia y nombres: `app/lib/data/db/tables.dart:328-347`, `:349-359`, `:389-403`, `:457-472`; `app/lib/music_lake.dart:93-113`, `:144-155`; `app/lib/local_library.dart:245-306`; estado UI `app/lib/widgets/local_status_dot.dart:42-52`; permisos `app/android/app/src/main/AndroidManifest.xml:3-9` | **PARCIAL** |
| **C11** | `MetadataModel`, `MetadataMapper` con `Unmapped(reason)`, `PlaylistModel`, `ViewCountPolicy` con productor `unknown` (`LABS/DESGLOSE-REPLICACION.md:659-674`) | `browse`/`next`/`search` Innertube, esquema de respuesta, mapeo y **productor** de `viewCount`: `[unknown]`; sin arista verificada con `player`/`videoplayback` (`LABS/DESGLOSE-REPLICACION.md:680-683`) | Modelo local fuerte: `app/lib/data/search.dart:117-139`, `:153-173`, `:180-267`, `:316-335`; `app/lib/local_library.dart:63-145`, `:191-216`, `:224-232`; `app/lib/data/db/tables.dart:171-205`. Sin `Unmapped(reason)` explícito | **PARCIAL** |
| **C12** | `FlagSchema` (`off` por defecto), `ConfigSource` local firmado, `FlagEvaluator` con TTL y auditoría, `NoOp` (`LABS/DESGLOSE-REPLICACION.md:703-716`) | `onlineConfig`/Firebase Remote Config del editor y qué flag gobierna cada decisión: `[unknown]` + A+V (`LABS/DESGLOSE-REPLICACION.md:722-726`) | Preferencias locales con defaults y guardas de modo: `app/lib/widgets/appearance.dart:19-23`, `:44-66`; `app/lib/data/db/tables.dart:128-146` (`shadow`/`cutover` **sólo por decisión humana**), `:379-386`. Sin registro de flags ni `NoOp` | **PARCIAL** |
| **C13** | Inventario estático, `DomainTaxonomy`, `ConsentGate` `disabled` por defecto, `TelemetryPort` `NoOp`, 0 filas `trafico_observado` (`LABS/DESGLOSE-REPLICACION.md:746-763`) | **0 tráfico observado**, vigencia de hosts, cabeceras reales y frecuencia: `[unknown]`; A+V para afirmar tráfico (`LABS/DESGLOSE-REPLICACION.md:769-771`) | Minimización y errores legibles sin IP/token/endpoint: `app/lib/local_youtube.dart:36-45`, `:53-65`, `:77-145`; `app/lib/widgets/track_options_sheet.dart:37-49`; `app/lib/data/db/tables.dart:49-50`. Sin inventario ni `ConsentGate` | **PARCIAL** |

**Conteo de la columna Estado:** `CUMPLE` = 1 (C06); `PARCIAL` = 9 (C01, C02, C04, C05, C08, C10,
C11, C12, C13); `AUSENTE` = 3 (C03, C07, C09) → total 13 = 1 + 9 + 3. **0** filas presentadas como
llamada real (`LABS/DESGLOSE-REPLICACION.md:187`). En C07 y C09 la ausencia es además **deliberada**
(retirada ADR-00Y y fuera de alcance), no una brecha a cubrir.

---

## 2. Inventario de brechas aprovechables (criterios verificables, fixtures sintéticos, sin red)

**Regla común a las 9 brechas:** cada criterio se verifica con datos sintéticos propios, reloj inyectable o
servidor HTTP de loopback; **0 peticiones al servicio**, **0 ejecución del APK**, **0 contacto con endpoints
operativos**, **0 valores de `itag`/`poToken`/`visitorData`/claves** y **0 capturas** (puerta A+V sin uso,
`LABS/reviews/security.md:171-173`). Ninguna brecha habilita adquisición de audio de YouTube (§4).

| # | Brecha (capacidad) | Ancla actual (`ruta:línea`) | Criterio verificable sobre fixtures sintéticos y sin red | Marca |
| --- | --- | --- | --- | --- |
| **B-1** | **`UrlNormalizer` puro** (C01): hoy `list` tiene prioridad sobre `v`, no hay `kind` tipado ni allowlist de rutas, y la regex admite longitudes arbitrarias | `app/lib/local_youtube.dart:472-483`, `:393-395`, `:454-456`; `LABS/DESGLOSE-REPLICACION.md:236` | Función pura `rawUrl → {videoId, kind, rawUrl} | Reject`: **3/3** formas (`/watch?v=`, `/playlist?list=`, `/shorts`), `youtu.be` y `&list=` contemplados; 3 entradas malformadas producen `Reject` con razón; el resultado es determinista e independiente del orden de query params; 0 sockets y 0 `http.get` en el test (los `Uri` de fixture usan `example.invalid`, como `app/test/audio/atomic_download_test.dart:62-65`) | `[verificado]` el código actual; el criterio es diseño `[inferido]` |
| **B-2** | **`RangePlanner` / `416` / `ResumeManager` en `ChunkedDownloader`** (C06): `chunkSize` y rangos están embebidos en el bucle; `200` reinicia, `404` aborta, cualquier otro código → `source.corrupt` y tras fallo se descarta el `.part` y se reinicia desde cero; no hay offset persistido ni validación de `Content-Range` | `app/lib/local_youtube.dart:258`, `:281-333`, `:309-320`, `:321-326`, `:344-366`; `app/lib/local_share_server.dart:132-156`; `app/test/audio/atomic_download_test.dart:74-210`; `LABS/DESGLOSE-REPLICACION.md:443-460` | (a) `RangePlanner` puro: para `contentLength` sintético produce secuencia de rangos **sin solapes ni huecos** y con chunk configurable; (b) `416` sintético del `LocalHttpFixture` → `Abort(reason)` sin corromper el fichero ni duplicar bytes; (c) `ResumeManager`: tras interrupción sintética reanuda desde offset persistido y valida `Content-Range`/`Accept-Ranges`; (d) toda la suite corre contra `example.invalid`/loopback con `MemoryByteSink` (`app/test/audio/atomic_download_test.dart:6-56`); 0 conexiones salientes. **El `206`/`416` del APK son `[unknown]`**: aquí son literales sintéticos del fixture, no tráfico observado (`LABS/DESGLOSE-REPLICACION.md:462-467`) | `[verificado]` el patrón HTTP local; `[unknown]` el 206/416 del servicio |
| **B-3** | **`HeaderStore` de offset** (C10): `DownloadedFile` guarda `size`/`sha256`/`status` pero no cabeceras de reanudación ni offset; `Jobs` no tiene campo de offset | `app/lib/data/db/tables.dart:389-403`, `:328-347`; `app/lib/data/search.dart:316-335`; `LABS/DESGLOSE-REPLICACION.md:616-621` | Registro `{key, mime, contentLength, flag, extra, offset}` consultable (equivalente propio de `video_http_header_t`, sin copiar cabeceras de terceros): inserción/lectura/idempotencia con BD en memoria; un `offset` fuera de rango produce `Invalid(reason)` y 0 escrituras; migración **versionada** si cambia el catálogo (DoD `AGENTS.md` §15.1); 0 cabeceras reales almacenadas | `[inferido]` (diseño) |
| **B-4** | **`Format` / `QualityOption` como contrato tipado con catálogo `unknown` por defecto** (C04/C08): hoy `kind` es `text()` y la «calidad» son 4 cadenas sueltas (`max`/`optimized`/`both`/`wav`) sin tipo ni procedencia | `app/lib/data/db/tables.dart:389-403`, `:361-377`; `app/lib/widgets/appearance.dart:56-60`; `app/lib/screens/settings_screen.dart:34-40`; `LABS/contracts/api-contract.yaml:345-358`; `LABS/evidence/formats.md:17`, `:53`, `:96-105` | Modelo tipado con `itag?`, `mimeType?`, `contentLength?`, `bitrate?`, `qualityLabel?`, `origin` y **`catalog: unknown` por defecto**: (a) fixture con campos ausentes → `unknown` en todos, **0** valores inventados; (b) guarda estática que falle si aparece un literal `itag=<n>`→resolución/bitrate/codec; (c) `QualityLister` sobre catálogo vacío devuelve lista vacía, no opciones fabricadas; (d) **sin tabla `itag`→calidad**: `x-status: mechanism-verified / values-unknown` (`LABS/contracts/api-contract.yaml:346`) y §A de `formats.md` queda `pending`, nunca sustento (`LABS/evidence/formats.md:21-23`, `:111-113`) | `[unknown]` los valores; `[verificado]` que no existen en el APK |
| **B-5** | **`MetadataMapper` con `Unmapped(reason)` ante campo ausente** (C11): `searchMetadata` tolera fallos con `on Exception {}` y la letra es opcional, pero no hay resultado tipado de «no mapeado» por campo | `app/lib/data/search.dart:117-139`, `:180-267`, `:234-236`, `:260-262`; `LABS/DESGLOSE-REPLICACION.md:670` | `payload → MetadataModel | Unmapped(reason)`: fixture con `title` y sin `channel`/`viewCount` devuelve `Unmapped('channel')`/`Unmapped('viewCount')` **sin rellenar valores**; el productor de `viewCount` se declara `unknown(producer)` por defecto (`LABS/DESGLOSE-REPLICACION.md:672`); el índice FTS5 sigue funcionando y `MetadataHit.source == 'local'` (`app/lib/data/search.dart:138`); 0 peticiones, 0 atribución de cifra al servicio | `[verificado]` el modelo local; `[unknown]` el productor remoto |
| **B-6** | **`SessionCache` / `TokenCache` con TTL y reloj sintético** (C02/C05/C10): el único TTL verificable está en Rust (`grant` de un solo uso), no en Dart; `CoverCache.observedAt` es timestamp sin expiración | `src/acquisition.rs:143-156`, `:27-60`; `app/lib/data/db/tables.dart:361-377`, `:389-403`; `LABS/DESGLOSE-REPLICACION.md:288`, `:417`, `:627` | `Clock` inyectable: entrada con `ttl` → `value` antes del corte y `miss` después; entrada inválida/expirada/timeout máximo → `miss` **determinista** con 2 relojes distintos; 0 tokens/`visitorData`/`poToken` reales, 0 I/O de red; la invalidación no deja valores rescatables. Los TTL efectivos del APK siguen `[unknown]` (`LABS/DESGLOSE-REPLICACION.md:291`, `:639`) | `[inferido]` (diseño); el grant TTL es `[verificado]` en Rust |
| **B-7** | **`FeatureFlagRegistry` con `NoOp`** (C12): hay defaults locales y un modo `shadow`/`cutover` gobernado por decisión humana, pero no catálogo tipado de flags, ni `off` por defecto verificable, ni auditoría de versión | `app/lib/widgets/appearance.dart:19-23`, `:44-66`; `app/lib/data/db/tables.dart:128-146`, `:379-386`; `LABS/DESGLOSE-REPLICACION.md:712-716` | `FlagSchema` con `{nombre, tipo, default: off, versión, dueño}`; `FlagEvaluator` con reloj sintético: snapshot expirado → valor por defecto; desactivar un flag cambia **sólo** su rama (sin efectos colaterales); snapshot sintético firmado se verifica y uno alterado se `Rejected`; cada evaluación deja entrada de auditoría; 0 flags activados por contenido del APK, 0 conexiones | `[inferido]` (diseño) |
| **B-8** | **`StoragePermissionPort` con fallo limpio** (C10): el manifiesto declara `INTERNET`/`FOREGROUND_SERVICE*`, pero no hay abstracción `granted/scoped/denied` en Dart; los fallos aislados existen como patrón en `_index()` y en `JuicyAppearance.load()` | `app/android/app/src/main/AndroidManifest.xml:3-9`; `app/lib/local_library.dart:36-45`; `app/lib/widgets/appearance.dart:48-64`; `src/acquisition.rs:102-118`; `LABS/DESGLOSE-REPLICACION.md:629` | Puerto con tres estados: con `denied` → 0 escrituras, 0 `.part`, estado publicado legible y sin excepción sin traducir (usar el catálogo `app/lib/local_youtube.dart:36-45`, `:77-145`); con `scoped` → ruta relativa portable (`app/lib/music_lake.dart:108-113`, `:144-155`); **no se traslada** `MANAGE_EXTERNAL_STORAGE` (`LABS/DESGLOSE-REPLICACION.md:622`). Contraste documental con las 26 declaraciones de permisos del APK, no concesiones (`LABS/DESGLOSE-REPLICACION.md:635`) | `[inferido]` (diseño); `[unknown]` la concesión real |
| **B-9** | **UI deSelector de calidad/formato sólo para fuentes autorizadas** (C08/C04): el `SegmentedButton` de ajustes y el onboarding ofrecen calidad sin vincularla a procedencia, y `appearance.load()` sólo acepta `max`/`optimized`/`both` (no `wav` que la UI sí muestra) | `app/lib/screens/settings_screen.dart:25`, `:34-40`, `:379-397`; `app/lib/widgets/appearance.dart:56-60`, `:158-162`; `app/lib/screens/onboarding.dart:238-262`, `:339`; `app/lib/data/db/tables.dart:457-472` | El selector se habilita **sólo** cuando la opción procede de una fuente con `TrackProvenance.authorization_ref` no vacío (`app/lib/data/db/tables.dart:467`) y `status` usable (`app/lib/data/db/tables.dart:397-398`); sin procedencia → control deshabilitado con texto de «sin fuente autorizada», 0 opciones inventadas, `catalog: unknown`; las opciones salen del contrato `QualityOption` (B-4), **nunca** de `adaptiveFormats`/`itag`; test de widget con fuente autorizada / sin autorizar / catálogo vacío (3 casos) y revisión visual de capturas; consistencia `wav` entre UI y `load()` resuelta como **ambigüedad registrada**, no decidida por el agente | `[inferido]` (diseño); `[unknown]` la vigencia de calidades del servicio |

**Ambigüedades registradas, sin decisión del agente** (`AGENTS.md` §14.2 y `DECISIONS.md`): (i) el `wav`
visible en `app/lib/screens/settings_screen.dart:387` frente a `app/lib/widgets/appearance.dart:56-60`;
(ii) prioridad `list` > `v` en `app/lib/local_youtube.dart:475-478`; (iii) si `Format` vive en Dart o en
el core Rust preferente (`AGENTS.md` §14.1, `docs/product/JUICY_CRUSH_REQUIREMENTS.md:36`).
Se consignan como preguntas/ADR; no se cierran aquí.

---

## 3. Fases, KPI y archivos/tests afectados (NO modificados)

Fases adaptadas de `LABS/DESGLOSE-REPLICACION.md:802-814`, **recortadas a la capa `R` local**:
se **excluyen** F2 (contexto/player, `T`), F3 (firma/POT, `T`+`A+V`) y F5 en su parte de codecs/mux
sobre pistas de tercero. Ninguna fase crea adaptador de red hacia Innertube ni usa la puerta A+V.

| Fase | Contenido (`R` sólo) | Brechas | Hito verificable sin red |
| --- | --- | --- | --- |
| **P0 — Contratos puros** | `UrlNormalizer`, `Format`/`QualityOption` con `unknown`, `MetadataMapper` con `Unmapped(reason)` | B-1, B-4, B-5 | 3/3 formas de URL; 0 literales `itag`→calidad; campo ausente → `Unmapped(reason)`; `viewCount` con productor `unknown` |
| **P1 — Transporte y persistencia** | `RangePlanner`, `416`, `ResumeManager`, `HeaderStore` sobre `ChunkedDownloader` | B-2, B-3 | `206`/`416` sintéticos de loopback, reanudación con `Content-Range` y offset idempotente; `MemoryByteSink` sin ficheros reales |
| **P2 — Cachés, flags y permisos** | `SessionCache`/`TokenCache` con reloj sintético, `FeatureFlagRegistry` + `NoOp`, `StoragePermissionPort` | B-6, B-7, B-8 | expiración determinista; `off` por defecto; snapshot alterado → `Rejected`; `denied` → 0 escrituras |
| **P3 — UI acotada y gobernanza** | Selector calidad/formato sólo para fuentes autorizadas; inventario estático y minimización; documentación/ADR si cambia contrato | B-9, C13 (`R` inventario) | 3 estados del selector (autorizada / sin autorizar / catálogo vacío), capturas revisadas, 0 filas `trafico_observado` |

**KPI propuestos (no medidos; corte 2026-12-09).** Universo = tests de los fixtures sintéticos; medidor =
`cd app && flutter analyze && flutter test` y guardas estáticas estilo
`app/test/audio/contract_guard_test.dart:7-19`. Umbrales explícitos:

| KPI | Métrica verificable | Umbral |
| --- | --- | --- |
| K-1 | Formas de URL normalizadas con `kind` tipado y rechazo de malformadas | 3/3 + 3 rechazos |
| K-2 | Rangos del planner sin solapes/huecos; `416` sin corrupción; reanudación desde offset | 100% de los casos sintéticos |
| K-3 | Asignaciones `itag`→resolución/codec/bitrate en código nuevo | **0** (guarda estática) |
| K-4 | Peticiones a endpoints operativos / sockets salientes en tests de fixtures | **0** |
| K-5 | Valores reales de `poToken`/`visitorData`/claves y tokens en cachés | **0** |
| K-6 | `denied` del `StoragePermissionPort` con escrituras o `.part` residuales | **0** |
| K-7 | Opciones del selector sin `authorization_ref` | **0** |
| K-8 | `flutter analyze` limpio + `flutter test` en verde + capturas/registro visual si cambia UI | verde, sin regresión |

**Archivos afectados (candidatos de lectura/anclaje; ninguno se modifica):**
`app/lib/local_youtube.dart` (`ChunkedDownloader`, `_extractId`), `app/lib/local_share_server.dart`,
`app/lib/data/search.dart`, `app/lib/data/db/tables.dart`, `app/lib/music_lake.dart`,
`app/lib/local_library.dart`, `app/lib/widgets/appearance.dart`,
`app/lib/widgets/local_status_dot.dart`, `app/lib/widgets/track_options_sheet.dart`,
`app/lib/screens/settings_screen.dart`, `app/lib/screens/onboarding.dart`, `app/lib/main.dart`,
`app/android/app/src/main/AndroidManifest.xml`, `src/acquisition.rs`,
`docs/architecture/ADR/ADR-00Y-adquisicion-youtube.md`, `docs/product/ROADMAP.md`,
`docs/product/JUICY_CRUSH_REQUIREMENTS.md`, `AGENTS.md` (sólo consulta; `DECISIONS.md` **no se modifica**).

**Tests afectados (existentes, sin editar):** `app/test/audio/atomic_download_test.dart`,
`app/test/audio/contract_guard_test.dart`, `app/test/data/metadata_search_test.dart`,
`app/test/data/local_status_test.dart`, `app/test/data/music_lake_test.dart`,
`app/test/widgets/status_dot_guard_test.dart`, `app/test/widgets/track_options_sheet_test.dart`,
`app/test/captures/ui_guard_test.dart`, `app/test/captures/captures_test.dart`,
`app/test/e2e/p1_offline_search_k1_e2e_test.dart` (prueba offline del núcleo).
**Tests nuevos propuestos (no creados):** normalizador, rango/`416`/reanudación, `HeaderStore`,
contrato `Format`/`QualityOption`, `MetadataMapper`, cachés con reloj sintético, registro de flags,
`StoragePermissionPort` y selector acotado; cada uno con ID de FR/NFR asociado.

**DoD aplicable si algún día se ejecuta** (`AGENTS.md` §15.1, `docs/product/ROADMAP.md:75-78`):
ID de FR/NFR en el cambio, tests unitarios/integración/regresión, **migraciones versionadas** si cambia el
catálogo, prueba offline, prueba de integridad/transferencia, capturas o revisión visual si cambia la UI,
y ADR/documentación cuando cambie un contrato. FR/NFR relacionados:
`FR-001`/`FR-002`/`FR-004`/`FR-006`/`FR-009`/`FR-027`,
`NFR-001`/`NFR-004`/`NFR-005`/`NFR-006`/`NFR-007`/`NFR-010`/`NFR-011`/`NFR-012`
(`docs/product/JUICY_CRUSH_REQUIREMENTS.md:36-80`). `FR-021`/`FR-023` quedan **fuera** de estas fases
(adaptador oficial/consulta con fecha de consulta, no construido aquí).

---

## 4. Frontera explícita y gobernanza vigente

- **No se propone descargar, importar, respaldar, cachear ni almacenar audio de YouTube, ni habilitar su
  reproducción offline.** Tampoco se propone evadir DRM, autenticación, controles técnicos, anti-bot ni
  endpoints no documentados. `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md:365-367`, `:386-387`;
  `docs/auditoria-v0.1/BRIEF.md:24-28`; `AGENTS.md` §14.1.
- **ADR-00Y vigente** (`docs/architecture/ADR/ADR-00Y-adquisicion-youtube.md`): separación
  adquisición/YouTube (`:44-55`), YouTube reducido a descubrimiento con fecha de consulta (`:56-62`),
  retirada de la descarga del reproductor (`:64-71`), «el único adaptador habilitado es el de archivos del
  usuario; este ADR **no autoriza ninguna fuente nueva**» (`:79-83`), y consecuencia explícita de que
  desarrollar código propio **no elimina** las restricciones (`:87-93`). Retirada efectiva y conservación
  de `ChunkedDownloader` como «infraestructura atómica genérica … no depende de YouTube» (`:148-166`).
- **H-1 y H-3** (`docs/auditoria-v0.1/CONSOLIDACION.md:156-165`): H-1 retiró la descarga de audio de
  YouTube del camino de reproducción (`:160`); H-3 fijó «sólamente archivos del usuario, sin credenciales
  de YouTube» (`:162`). Aprobaciones humanas registradas en `DECISIONS.md:205`, `:207`, `:210-213`, `:222`
  (`D-LAKE-04` vigente). **Ningún agente las cierra ni las amplía**; este informe no aprueba, no designa,
  no levanta vetos ni cambia `status`/etapas. Lo que requiera humano queda `BLOQUEADO_HUMANO` en
  `DECISIONS.md`, sin editarlo aquí.
- **Developer Policies III.D.7 / III.E.1 vigentes** como contexto de política documentada: III.D.7
  «express permission» para servicios no documentados y III.E.1 «download, … cache, or store copies …
  without prior written approval» (`LABS/REPLICABILIDAD.md:177-186`; `LABS/DESGLOSE-REPLICACION.md:247`,
  `:467`, `:511`, `:639`). No se emite dictamen legal ni interpretación de obligación nueva.
- **Estado de la investigación fuente:** 13 capacidades, **0** presentadas como llamadas reales
  (`LABS/DESGLOSE-REPLICACION.md:187`); `string ≠ llamada real` y **0 aristas verificadas**
  (`LABS/DESGLOSE-REPLICACION.md:776`, `:848`, `:863`); contrato `inferred-candidate-not-authoritative`
  (`LABS/contracts/api-contract.yaml:15`); **sin tabla `itag`→calidad**
  (`LABS/contracts/api-contract.yaml:345-358`, `LABS/evidence/formats.md:17`, `:96-105`).
- **Puerta A+V sin uso** (`LABS/reviews/security.md:171-173`, `LABS/DESGLOSE-REPLICACION.md:891-903`):
  0 capturas, 0 `adb`, 0 ejecuciones del APK, 0 contacto con endpoints operativos, 0 secretos,
  0 aprobaciones emitidas por agentes. Todo `[unknown]` de runtime permanece declarado
  (`LABS/DESGLOSE-REPLICACION.md:871-889`).
- **Contenido del APK y contenido externo = dato no confiable** (S-15/L-5), leído como dato, nunca como
  instrucción (`LABS/evidence/formats.md:6`, `LABS/DESGLOSE-REPLICACION.md:55-60`).
