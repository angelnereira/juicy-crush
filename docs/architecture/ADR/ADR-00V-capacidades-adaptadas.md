# ADR-00V — Capacidades adaptadas del análisis SnapTube

Estado: ACEPTADO 2026-12-09 · Ejecución F1–F3 de `docs/auditoria-v0.1/ADAPTACION_SNAPTUBE.md`

## Contexto

El análisis estático del APK `com.snaptube.premium` entregó 13 capacidades
`C01–C13` con clasificación `R` (replicable con código propio), `T` (depende de
servicio de tercero no documentado) y `A+V` (no verificable sin captura
dinámica). El usuario ordenó implementar de inmediato lo aprovechable.

## Decisión

Adoptar los patrones `R` como módulos propios, verificables con fixtures
sintéticos y **0 sockets salientes**:

- `src/media_format.rs`: `Format`/`FormatDescriptor` opcional, clasificador,
  validador de campos prohibidos, `QualityOption`, `QualityPolicy`
  determinista y `QualityCatalogPort` en `NoOp`.
- `src/range_transport.rs`: `RangePlanner`, `LocalHttpFixture` (206/416/
  `Content-Range`), `HttpRangeDownloader`, `HeaderStore` con offset y
  `ResumeManager` con SHA-256 del ensamblado.
- `src/session_cache.rs`: reloj inyectable, TTL, traza de `unknown`,
  `StoragePermissionPort`, `DownloadJob` auditable e inventario con corte.
- `src/feature_flags.rs`: flags versionados, `off` por defecto y snapshot
  alterado ⇒ `Rejected`.
- Dart: `UrlNormalizer` puro, `MetadataMapper` con `Unmapped(reason)`,
  `QualityOption`/`QualityPolicy` y `QualitySelector` sobre `JuicyChipRail`,
  habilitado sólo con `authorization_ref`. 416 en `ChunkedDownloader`.

**No se adopta** la pipa de adquisición de YouTube (Innertube/`playerResponse`,
URLs firmadas, `signatureCipher`/`n`, `poToken`/BotGuard, catálogo `itag` del
servicio). Motivo técnico: hay **0 aristas verificadas** en el grafo del
análisis, no hay tabla estática de calidades y el contrato es
`inferred-candidate-not-authoritative`; sin la captura A+V no existe un
contrato de runtime que implementar. Además contradice `AGENTS.md`, `ADR-00Y`
y las decisiones H-1/H-3. Queda `BLOQUEADO_HUMANO`.

## Consecuencias

- Positivo: transporte y reanudación reutilizables para **fuentes autorizadas**;
  contratos versionados; guardas anti-fabricación de calidades y anti-endpoints.
- Negativo: 4 módulos Rust nuevos y 4 archivos Dart nuevos que mantener;
  el selector de calidad queda deshabilitado sin procedencia.
- Rollback: los módulos están desconectados del flujo de importación; basta
  retirar las declaraciones en `src/lib.rs`/`data.dart` y los tests.

## Alternativas descartadas

- Copiar la tabla itag de `evidence/formats.md` §A: fuentes `pending`, no
  evidencia del APK; las convenciones abiertas tampoco coinciden entre sí.
- Implementar el descargador de YouTube con `yt-dlp`: retirado en ADR-00Y.
- `Wrap` de chips en el selector: patrón ya corregido por `JuicyChipRail`.
