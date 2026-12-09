# SYSTEM_OVERVIEW — Mapa real de capas y contratos UI ↔ motor

Fecha: 2026-12-07 · Estado: documentación de arquitectura (no ejecuta cambios de código). Línea base: v0.1 más auditoría F0-v0.1 (cerrada, diagnóstico).

> **Cómo leer este documento.** `CONSOLIDACION.md:N`, `BASELINE_V0.1_TEXT.md:N` y
> `BRIEF.md:N` abreviaban `docs/auditoria-v0.1/CONSOLIDACION.md`,
> `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md` y `docs/auditoria-v0.1/BRIEF.md`;
> son líneas leídas para esta documentación. Las rutas de código (`src/…:N`,
> `app/lib/…:N`) se citan **tal como las reporta la auditoría**: no han sido
> re-leídas ni re-verificadas en esta tarea. Etiquetas: **[EXISTE]**, **[PARCIAL]**,
> **[PROPUESTO]**, **[RETIRAR]**, **[FUTURO]**, **[AUSENTE]**. Lo marcado
> PROPUESTO/FUTURO **no está implementado**: aquí se documenta, no se ejecuta.

## 1. Misión y alineación con la línea base v0.1

Juicy Crush es una biblioteca musical personal, portable y offline-first para
importar, conservar, organizar, escuchar y preparar música para sesiones de DJ;
Mixxx es la primera plataforma de cabina y el descubrimiento/IA son capas
desacopladas (`BASELINE_V0.1_TEXT.md:55-57`, decisión central en `:676-687`).
La biblioteca, la búsqueda, la edición y la preparación funcionan sin Internet,
sin YouTube y sin IA (`BASELINE_V0.1_TEXT.md:63-64`, `:82-89`; `BRIEF.md:32-38`).

El diagnóstico de la auditoría es explícito: hoy la aplicación es «un
descargador de YouTube con biblioteca, no una biblioteca con integración de
YouTube», justo lo contrario de la misión (`CONSOLIDACION.md:16`). La desviación
está en tres decisiones de arquitectura — adquisición acoplada a YouTube,
reproducción que dispara descarga y ausencia de procedencia/derechos
(`CONSOLIDACION.md:18-22`) — no en la calidad del código: hay componentes sólidos
que se preservan (`CONSOLIDACION.md:79-92`).

## 2. Mapa de capas (separación objetivo)

```
   Flutter — UI + reproductor local, cola, tareas, biblioteca
        │  API local tipada (HTTP/gRPC) + SSE de jobs · [contrato §4]
        ▼
   Motor Rust local — catálogo SQLite/Drift, jobs, análisis, hashing, integridad
        ▲  comandos/eventos validados (los conectores NO escriben el catálogo)
        │
   Servicio de adquisición (NUEVO, Rust preferente) — SourceAdapter + autorización
        ├── adaptador 1: archivos del usuario (grants de un solo uso)
        └── (futuro) fuentes con licencia/autorización explícita

   Adaptador YouTube — playlists, metadata, métricas con timestamp  → referencias
        └── NUNCA audio local ni reproducción offline por defecto

   Mixxx ← M3U/M3U8 + carpeta vigilada ← export del motor (sin tocar mixxxdb.sqlite)

   IA / MCP (FUTURO) → sólo lectura y sugerencias; sin permisos destructivos
```

| Capa | Estado | Responsabilidad que existe hoy | Responsabilidad objetivo | Evidencia de auditoría |
|------|--------|-------------------------------|--------------------------|------------------------|
| **Flutter (UI y reproductor)** | [EXISTE] / [PARCIAL] | UI y reproductor local con cola, repetición, seek y volumen; hay semántica y controles ([EXISTE], `CONSOLIDACION.md:89`, `:145`). | Igual, pero el resolvedor sólo usa archivos locales: sin archivo ⇒ «no disponible» y una acción de importación explícita y separada. | [RETIRAR] la rama `downloadYouTube` en `app/lib/local_audio.dart:384-451` (`:432-449`) y la escritura en `juicy-crush/offline` (`CONSOLIDACION.md:53-54`); hay un test que fija el comportamiento antiguo (`CONSOLIDACION.md:55`). Lote 3 en `CONSOLIDACION.md:176`. |
| **Motor Rust local (catálogo, jobs, análisis)** | [EXISTE] / [PARCIAL] | Jobs asíncronos con SSE, retry, resume y cancel (`CONSOLIDACION.md:83`, `:128`); SHA-256 y escritura atómica (`:86`); análisis real y sidecars (`:90`); control de acceso con token, allowlist Host/Origin y redacción de secretos (`:85`, `:144`); migraciones versionadas (`:92`); espejo Drift con aserciones y estado de sync (`:87`). | Mismo núcleo, más identidad por hash de contenido y procedencia por archivo; sin depender de servicio remoto para arrancar. | Identidad hoy por ID de vídeo (`CONSOLIDACION.md:66`), sin procedencia/licencia (`CONSOLIDACION.md:60-62`); lotes 4 y 5 en `CONSOLIDACION.md:177-178`; arranque offline en `BASELINE_V0.1_TEXT.md:329`. |
| **Servicio de adquisición (NUEVO)** | [PROPUESTO] | No existe como servicio: hay dos descargadores cableados a YouTube (`CONSOLIDACION.md:20`, `:43-45`) y no hay trait de adaptador ni validación de autorización (`CONSOLIDACION.md:47`). | Servicio propio (Rust preferente, `BASELINE_V0.1_TEXT.md:362`, `:322`) con adaptadores de fuentes, validación de derechos, cola, reanudación, checksum, metadata inicial, idempotencia y procedencia (`BASELINE_V0.1_TEXT.md:363`). **Primer adaptador: archivos del usuario**, reutilizando el grant de un solo uso ya existente (`CONSOLIDACION.md:48`, `:84`). Sin descubrimiento de YouTube ni credenciales YouTube para importar locales (`BASELINE_V0.1_TEXT.md:364`; `BRIEF.md:19-23`). | Lote 2 en `CONSOLIDACION.md:175`; FR-001 en `CONSOLIDACION.md:102`; D-04 en `BASELINE_V0.1_TEXT.md:628-630`. La lista concreta de fuentes autorizadas sigue en la puerta H-3 (`CONSOLIDACION.md:162`). |
| **Adaptador YouTube** | [EXISTE] / [PROPUESTO] / [RETIRAR] | Descarga Rust (`yt-dlp -f … -x`, `CONSOLIDACION.md:43`) y descarga Dart (`youtube_explode_dart` + transcode, `CONSOLIDACION.md:45`); extracción de playlists y métricas (`CONSOLIDACION.md:44`); historial de hasta 20 lecturas y `trend_score` (`CONSOLIDACION.md:77`). | Sólo descubrimiento: playlists públicas, vídeos/metadata, thumbnails, canal, tendencias permitidas y estadísticas públicas **con fecha/hora de consulta** (`BASELINE_V0.1_TEXT.md:369-381`); las referencias de playlist no se convierten en archivos (`BASELINE_V0.1_TEXT.md:159`). Sin audio offline salvo autorización escrita aplicable (`BASELINE_V0.1_TEXT.md:367`, `:387`). | Límites en `BRIEF.md:24-28`; FR-021/FR-023 en `CONSOLIDACION.md:122-124`; H-2 (congelar series) en `CONSOLIDACION.md:161`, `:179`. ADR-00Y fija la separación. |
| **Mixxx (M3U / carpeta vigilada)** | [PARCIAL] / [PROPUESTO] | No se encontró acceso a `mixxx.db` ni `track_locations`; la integración es por M3U/M3U8 (`CONSOLIDACION.md:71-73`). El compartir por Wi-Fi no es una carpeta vigilada y lista **todos** los audios por nombre (`CONSOLIDACION.md:119`, `:121`). | Conector Linux: carpeta DJ configurable vigilada por Mixxx, playlists M3U/M3U8 con rutas válidas para el host, nombres legibles y sin escribir `mixxxdb.sqlite` (`BASELINE_V0.1_TEXT.md:412-420`). | Criterio P0/P1 en `BASELINE_V0.1_TEXT.md:419-420`; interoperabilidad de cues/beatgrid sin probar (D-10, `CONSOLIDACION.md:121`, `BASELINE_V0.1_TEXT.md:646-648`). |
| **IA / MCP** | [AUSENTE] / [FUTURO] | No hay `mcp` en `src/`, `app/lib`, `Cargo.toml` ni `pubspec.yaml` (`CONSOLIDACION.md:127`). | Servidor MCP como interfaz, no fuente de verdad: empezar con lectura, escritura reversible con confirmación, y **sin** permisos para eliminar audio, sobrescribir archivos, publicar ni distribuir sin confirmación reforzada (`BASELINE_V0.1_TEXT.md:460-472`). La IA sugiere; no cambia la misión (`BRIEF.md:37-38`). | FR-026 en `CONSOLIDACION.md:127`; D-11 en `BASELINE_V0.1_TEXT.md:649-651`. |

## 3. Qué se preserva, qué se retira y qué se añade

**Se preserva (componentes sólidos, `CONSOLIDACION.md:81-92`):** motor Rust de
jobs con SSE/retry/resume/cancel (`:83`); importación local con grant de un solo
uso (`:84`); control de acceso del motor (`:85`); integridad SHA-256 y escritura
atómica (`:86`); esquema Drift con aserciones, valor efectivo, conflictos y sync
(`:87`); «el valor manual nunca se sobrescribe» (`:88`); reproductor local (`:89`);
análisis de audio y sidecars portables (`:90`); stems aproximados etiquetados
como tales (`:91`); migraciones versionadas (`:92`).

**Se retira del camino de reproducción:** la rama que descarga de YouTube al
pulsar play (`CONSOLIDACION.md:53-56`), incluido el transcode en el dispositivo
(`:56`) y el test que lo considera esperado (`:55`). Decisión registrada en
`docs/architecture/ADR/ADR-00Y-adquisicion-youtube.md`. Los dos descargadores
YouTube (`CONSOLIDACION.md:43`, `:45`) quedan fuera del servicio de adquisición;
su retirada definitiva del repositorio exige inventario, tests y evidencia
(`BASELINE_V0.1_TEXT.md:562`), no una eliminación silenciosa.

**Se añade (propuesto, no implementado):** módulo `SourceAdapter` con política de
autorización y primer adaptador de archivos del usuario (lote 2,
`CONSOLIDACION.md:175`); resolvedor local sin fallback remoto (lote 3, `:176`);
procedencia por archivo (lote 4, `:177`); biblioteca con nombre original, hash
canónico y manifiesto versionado reutilizando `app/lib/data/export.dart` (lote 5,
`:178` y `:210`). Aislamiento de red y ocultar el token son previos (lote 1,
`:174`; riesgos S-1/S-2/S-3 en `:151-154`).

## 4. Contratos UI ↔ motor

| Contrato | Estado hoy | Contrato objetivo | Evidencia de auditoría |
|----------|-----------|-------------------|------------------------|
| **Transporte y autenticación** | HTTP local en Rust con token por arranque, allowlist Host/Origin y secretos redactados en errores. | API interna tipada (gRPC o HTTP local, decisión de implementación); mismo motor sin servidor remoto para iniciar. | `CONSOLIDACION.md:85`, `:144` (`src/auth.rs:16-40`, `:218-224`, `:27-29`); `BASELINE_V0.1_TEXT.md:325`, `:329`. |
| **Tareas largas** | `/jobs`, `/jobs/{id}`, SSE `events`, `retry`, `resume`, `cancel` — FR-027 CUMPLE. | ID, estado, porcentaje, cancelación y resultado reproducible; centro de actividad para importar, analizar, stems, sync y exportar. | `CONSOLIDACION.md:83`, `:128` (`src/http.rs:437-443`); `BASELINE_V0.1_TEXT.md:235`, `:326`. |
| **Reproducción** | Resolvedor local → servidor → `downloadYouTube`; el fallback remoto está en el camino de reproducción. | Sólo archivos presentes localmente; si no hay archivo, error local «no disponible» y acción explícita aparte; cero peticiones en modo offline. | `CONSOLIDACION.md:53-56`, `:135`; lote 3 en `CONSOLIDACION.md:176`; NFR-001 en `BASELINE_V0.1_TEXT.md:245-247`. |
| **Datos del catálogo** | Track sin origen/licencia (`src/model.rs:27-40`); `SourceRef` Drift sin licencia/permiso (`tables.dart:35-59`); índice fija `kind: 'youtube'` (`library_index.dart:54-60`); identidad por ID de vídeo (`:66`). | Conectores envían eventos/comandos validados, nunca escriben directamente el catálogo; cada archivo con origen, licencia/permiso, referencia de autorización y fecha; identidad por hash de contenido. | `CONSOLIDACION.md:60-62`, `:66-68`; `BASELINE_V0.1_TEXT.md:327`, `:135`, `:335`, `:354`. |
| **Formatos portables** | Formato versionado con SHA-256 y validación de versión en `app/lib/data/export.dart`, pero huérfano; la UI exporta por otra vía. | Manifiestos versionados y exportables sin depender de clases internas; compatibilidad con versiones no soportadas; conectar el formato existente en vez de escribir otro. | `CONSOLIDACION.md:197`, `:199`, `:207`; `BASELINE_V0.1_TEXT.md:328`, `:443-444`. |
| **Servicios locales / red** | `LocalShareServer` escucha en toda la red, sin autenticación y CORS `*`; el diálogo de diagnóstico muestra el token en claro. | Servicios vinculados a loopback/LAN de forma explícita, emparejamiento y sin exponer puertos públicos por defecto; sanitizar nombres de archivo. | `CONSOLIDACION.md:142-143`, `:151-154`; lote 1 en `:174`; NFR-008 en `BASELINE_V0.1_TEXT.md:266-268`. |
| **Observabilidad** | Salida por `eprintln!/println!`; token redactado en errores; sin logging estructurado. | Logs estructurados con ID de tarea y diagnósticos exportables, sin tokens ni contenido sensible. | `CONSOLIDACION.md:144`, `:207`; `BASELINE_V0.1_TEXT.md:273-274`. |

## 5. Flujos objetivo (contratos en uso)

1. **Importación autorizada [PROPUESTO]:** el usuario elige un archivo → grant de
   un solo uso ya existente → el servicio de adquisición valida autorización →
   hash y deduplicación → el motor cataloga con procedencia → la UI lo muestra.
   Una fuente sin autorización se rechaza **antes** de descargar; importar un
   archivo local no requiere credenciales YouTube (`CONSOLIDACION.md:175`).
2. **Reproducción offline [PROPUESTO]:** el resolvedor sólo consulta el archivo
   local; sin archivo, «no disponible» y acción de importación separada
   (`CONSOLIDACION.md:176`). Hoy un archivo local suena sin red, pero el fallback
   remoto sigue en el camino (`CONSOLIDACION.md:135`).
3. **Descubrimiento YouTube [PROPUESTO]:** consulta de playlists/metadata con
   timestamp → referencia ordenada en la playlist; nunca conversión automática en
   archivo local (`CONSOLIDACION.md:77`, `:109`; `BASELINE_V0.1_TEXT.md:159`,
   `:381-383`). Las series históricas quedan congeladas hasta revisión (H-2,
   `CONSOLIDACION.md:161`).
4. **DJ → Mixxx [PARCIAL]:** el motor exporta M3U/M3U8 y archivos a la carpeta
   vigilada; Mixxx carga los tracks sin que la app escriba su base SQLite
   (`CONSOLIDACION.md:73`; `BASELINE_V0.1_TEXT.md:417-420`). El pase de cues y
   beatgrid requiere prueba de ida/vuelta (D-10, `CONSOLIDACION.md:121`).
5. **IA/MCP [FUTURO]:** herramientas de lectura y sugerencias sobre el catálogo;
   cualquier escritura o acción social exige permiso y confirmación humanas
   (`BASELINE_V0.1_TEXT.md:460-472`).

## 6. Puertas humanas — estado documental

- **H-1** (qué hacer con la descarga YouTube, `CONSOLIDACION.md:160`): el
  ADR-00Y registra la decisión humana de **retirar la descarga del reproductor**;
  su implementación (lote 3, `CONSOLIDACION.md:176`) sigue pendiente y no la
  ejecuta este documento.
- **H-2** (congelar el historial de métricas, `CONSOLIDACION.md:161`): **pendiente**.
- **H-3** (lista de fuentes autorizadas, `CONSOLIDACION.md:162`): **pendiente**;
  mientras tanto, el único adaptador habilitado es el de archivos del usuario.
- **H-4** (misión en `README.md`/`Cargo.toml` y ADR de separación,
  `CONSOLIDACION.md:163`): cubierta por los cuatro archivos de esta tarea. La
  aprobación es humana y no es emitida por ningún agente.
- H-5, H-6 y H-7 (`CONSOLIDACION.md:164-166`) quedan fuera de este alcance.

## 7. Fuentes

- `docs/auditoria-v0.1/CONSOLIDACION.md` — §§1, 3, 4, 7, 8 y 10 (veredicto,
  desviaciones, componentes a preservar, puertas, hoja de ruta y segunda pasada).
- `docs/auditoria-v0.1/BRIEF.md` — invariantes nuevos (§«Invariantes nuevos»).
- `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md` — §§6, 8, 15 y 16 (arquitectura,
  adquisición/YouTube, fases y decisiones pendientes), con apoyo de §§1, 4, 5, 9,
  12 y 14.
- `docs/architecture/ADR/ADR-00Y-adquisicion-youtube.md` — decisión de separación.

## 8. Music Lake y estado persistente (2026-12-09)

- **Music Lake** (`ADR-00W`): carpeta común `<raíz>/MusicLake` donde vive cada
  audio una sola vez, con nombre canónico y dedup por SHA-256. Las playlists
  guardan referencias por Track ID; nunca copias físicas. La importación
  autorizada (`src/acquisition.rs`, grants) es el único camino de entrada; la
  descarga desde YouTube sigue retirada (`ADR-00Y`).
- **Estado del archivo**: `LocalTrackStatus {missing, importing, available}`
  en Drift con stream de cambios, fachada en `LocalLibrary` y punto de color
  `LocalStatusDot` visible en las 9 superficies. Señales reales
  (`LocalTrackStatusFacts`), sin valores inventados.
- **Búsqueda**: FTS5 sobre título, artista, tags, notas y ruta relativa;
  extensible a letra cuando esté disponible, sin migración de esquema.
- **Migración de bibliotecas existentes (`D-LAKE-05`)**: pasó de pendiente en ADR-00W a **autorizada/ejecutable** (`APROBADO_HUMANO 2026-12-09`); journal de rollback en `.juicy-crush/lake-migration-rollback.json` y copia de seguridad en `.juicy-crush/migration-backup/`; resultados de la ejecución por el coordinador.
