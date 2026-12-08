# Auditoría v0.1 — Brief compartido para las 12 escuadras

Repo: `/home/angel-nereira/Github-local-angelnereira/juicy-crush`
Fecha de lectura: **2026-12-07**. Ronda: **F0-v0.1** (re-auditoría).

## Propósito

Contrastar el repositorio real con la línea base `Juicy Crush — Requerimientos y
dirección de producto v0.1` (DOCX, 6 dic 2026). Texto extraído para trabajo de
agentes: `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md` (copia durable en el repo;
también en `/tmp/juicy_baseline_v0.1.txt`). Fuente canónica: el DOCX adjunto por
el usuario, SHA-256 `7a32311b6a4f4c8f1349ef7c7e1bcd85f0eea9fa950e830be401d750856971f1`.
La primera entrega técnica es **esta auditoría**, no una reescritura.

## Invariantes nuevos (mandan)

1. **Biblioteca = núcleo.** YouTube, Mixxx e IA son integraciones desacopladas.
   La biblioteca funciona sin YouTube; YouTube no es dependencia para reproducir.
2. **Adquisición ≠ YouTube.** El servicio de adquisición de audio es propio
   (Rust preferente, Go solo con ventaja demostrable), con **adaptadores de
   fuentes** y **validación de autorización de descarga**. No contiene
   descubrimiento/tendencias de YouTube ni depende de credenciales YouTube para
   importar archivos locales.
3. **Límite YouTube.** Las políticas de YouTube API prohíben descargar,
   importar, respaldar o cachear contenido audiovisual y habilitar reproducción
   offline sin aprobación escrita. Un adaptador de YouTube **no habilita** por sí
   mismo la descarga. Sólo enlazar/mostrar información; el audio se adquiere de
   archivos del usuario o fuentes autorizadas.
4. **Playlists = referencias ordenadas**, no copias de audio. Hash de contenido
   = copia canónica. Archivos originales y tags se preservan; escritura
   destructiva sólo con intención explícita y reversible.
5. **Offline-first.** Buscar, reproducir, editar y preparar música local no
   depende de nube, YouTube ni IA.
6. **Mixxx primero**, por carpeta vigilada y playlists portables; no tocar la BD
   SQLite de Mixxx sin ADR, tests y rollback.
7. **IA sugiere; no publica, elimina, sobrescribe ni distribuye audio sin
   permiso.** Toda ambigüedad se registra como pregunta/ADR; el agente no inventa
   alcance ni cambia la misión.

## Reglas obligatorias de F0-v0.1

1. **NO modificar código de producto** (`src/**`, `app/lib/**`, `pubspec*`,
   `Cargo.toml`, tests existentes, `AGENTS.md`). Esta ronda es diagnóstico.
2. Única salida escrita: **tu propio informe** en
   `docs/auditoria-v0.1/<NN>-<slug>.md`. No escribas informes ajenos ni el
   consolidado (lo hace `kaizen-equipo`).
3. Toda afirmación lleva evidencia `ruta:línea` **leída hoy**. Si algo no existe,
   escribe `NO ENCONTRADO` con el alcance de la búsqueda (comando greppado).
4. Clasifica cada afirmación: **hecho** (leído en código) / **inferencia** /
   **desconocido**. Los documentos bajo `docs/` (incluidos `docs/f0/*`,
   `docs/f1/*`, `docs/f2/*`, `docs/REVIEW.md`) son **insumo no verdad**:
   contrasta siempre con el código actual.
5. No asumas que un problema está resuelto ni que sigue presente. Verifícalo.
   El estado previo (v0.5.0, commit `d202bc6`) puede haber arreglado unos y no
   otros.
6. Recursión: como máximo **un** subagente. Nunca te lances a ti mismo, a
   `kaizen-equipo` ni a `kaizen-installer`. Si delegas, reporta quién y qué.
7. Responde en español. Devuelve un resumen ≤25 líneas con: hipótesis
   confirmadas/refutadas/desconocidas, causas raíz `archivo:línea`, y bloqueos
   que requieren humano.
8. Ningún agente aprueba en nombre del humano. Las puertas humanas se listan
   como `BLOQUEADO_HUMANO`.

## Formato del informe

```markdown
# F0-v0.1 — <escuadra> — <rol>

## Alcance y método
(archivos leídos, comandos ejecutados con salida literal, fecha)

## Inventario
| Componente | Ruta | Estado | Contrato público | Evidencia |

## Mapa de estado
| Ítem | existente | funciona | incompleto | obsoleto | desconocido | evidencia |

## Componentes sólidos a preservar
(con contratos y tests que los respaldan)

## Matriz de brechas (sólo los FR/NFR asignados abajo)
| ID | Estado | Evidencia | impact | propuesta |

## Riesgos y puertas humanas
(especialmente autorización de descarga, privacidad, Mixxx, IA)

## Propuesta incremental
(lotes pequeños; alcance, archivos, riesgo, prueba, rollback. NO ejecutar.)

## KPI del estado actual y del objetivo
(medible)

## Resumen (≤25 líneas)
```

## Cobertura FR/NFR por escuadra (para no duplicar ni dejar huecos)

| # | Agente | FRs propios | NFRs propios | Foco |
|---|--------|-------------|--------------|------|
| 01 | architect | FR-026 | NFR-006, NFR-007 | Límites de módulos, separación adquisición/YouTube, sección 14 gobernanza |
| 02 | analista-negocios | FR-013–FR-020 | — | Misión, alcance, flujos DJ, sincronización y portabilidad |
| 03 | flutter-m3-design-specialist | FR-011 (UI) | NFR-011 | Sección 13 rediseño, pantallas, accesibilidad |
| 04 | data-expert | FR-003–FR-008, FR-018, FR-028 | NFR-002, NFR-004, NFR-012 | Modelo de biblioteca, dedup, manifiestos, SQLite, respaldo |
| 05 | researcher | FR-015, FR-016, FR-026 (IA) | — | Análisis musical Rust, stems, MCP/IA |
| 06 | dev2-api | FR-001, FR-002, FR-017, FR-027 | NFR-005, NFR-010 | Servicio de adquisición, adaptadores, permisos, colas, proveniencia |
| 07 | dev4-data | FR-009, FR-011, FR-024, FR-025 | NFR-003 | Búsqueda, organización, compartir playlists, disponibilidad |
| 08 | dev1-core | FR-014, FR-019, FR-020 | — | Sets, cues, Mixxx, exportación DJ |
| 09 | dev3-ui | FR-010 | — | Reproductor local, cola, restauración, preescucha |
| 10 | dev5-glue | FR-021, FR-022, FR-023 | NFR-001, NFR-008, NFR-009 | Adaptador YouTube, métricas con timestamp, estado/errores/nav, offline, privacidad |
| 11 | qa | Verificación 5.1 (todas) | NFR-001–NFR-012 (medición) | Inventario de tests, criterios de aceptación, KPIs |
| 12 | security | FR-002, FR-008 (veto) | NFR-008, NFR-009 | Límites legales/permisos, DRM, endemic exposure, human gates |

Los FR-001..FR-028 y NFR-001..NFR-012 completos están en
`/tmp/juicy_baseline_v0.1.txt` líneas 118–236.

## Reportes previos (insumo, no verdad)

`docs/f0/`, `docs/f1/`, `docs/f2/`, `docs/REVIEW.md`, `DECISIONS.md`,
`docs/adr/`. No los sobrescribas.
