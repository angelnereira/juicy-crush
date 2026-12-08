# ADR-00Z — Procedencia de la copia local en el catálogo

Estado: ACEPTADO 2026-12-07 (lote 4, FR-002; H-4 aprobada por el humano)

## Contexto

La auditoría F0-v0.1 constató que no existía procedencia ni derechos por archivo
(`CONSOLIDACION.md` §3.3): `Track` en Rust no tenía origen/licencia y `SourceRef`
en Drift sólo guardaba `kind` y `sha256`. Sin esos datos no se puede aplicar una
política de autorización y una referencia de YouTube podía confundirse con un
archivo adquirido.

## Decisión

1. **Rust**: `StoredTrack.provenance` registra `origin_kind`, `license`,
   `authorization_ref` y `acquired_at`. Los estados antiguos cargan con
   `#[serde(default)]`. Las pistas importadas desde una fuente remota se marcan
   `youtube_reference`, nunca como archivos adquiridos.
2. **Drift**: esquema v2 con la tabla `TrackProvenance` (PK `track_id`, FK a
   `Tracks` con `onDelete: cascade`). La migración 1→2 crea sólo esa tabla; una
   instalación nueva la crea con `createAll`.
3. **Política**: la tabla es un **registro**, no un permiso. `unknown` sin
   licencia significa «no adquirida»; `src/acquisition.rs` mantiene
   `check_authorization` deny-by-default.
4. **UI**: la hoja de editor de pista muestra la procedencia en modo de sólo
   lectura, con texto explícito para `youtube_reference` y `unknown`. No ofrece
   acción de descarga.

## Consecuencias

- Positivo: se puede auditar el origen de cada copia y exportar la procedencia
  (el formato portable de `app/lib/data/export.dart` ya la incluía).
- Positivo: migración estrecha y reversible; no se reescribe el JSON del motor.
- Negativo: `schemaVersion` pasa de 1 a 2; las copias con versión superior
  deben rechazarse en lugar de degradarse silenciosamente.
- Conectado (2026-12-08): `/library/import` valida la autorización con
  `UserFileAdapter::authorize` **antes** de consumir el grant y registra
  `user_file` + `user-provided` + referencia del grant en `StoredTrack`.
  Los archivos importados quedan, por tanto, marcados como adquiridos.

## Alternativas descartadas

- Guardar la procedencia dentro de `SourceRef.rawJson`: mezclaría datos de
  fuente con derechos y perdería consultabilidad.
- Añadir columnas a `Tracks`: mezclaría identidad musical con procedencia de
  la copia física (una misma pista puede tener varias fuentes).
- Tratar la procedencia como autorización: eliminaría la política
  deny-by-default y contradiría el ADR-00Y.

## Rollback

Bajar `schemaVersion` a 1 y eliminar la tabla con migración `down`
(`DROP TABLE track_provenance`); el JSON del motor no se modifica.
