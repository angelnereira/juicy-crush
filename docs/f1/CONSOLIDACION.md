# Consolidación F1 — modelo, contratos, pantallas y diseño

Estado: **12/12 informes recibidos**; arbitraje final del agente 1 en curso. Fase autorizada por el humano el
2026-12-01. BD local elegida: drift 2.35.4 MIT (`DECISIONS.md` D-F0-06).

## Entregables esperados

| # | Archivo | Contenido |
|---|---------|-----------|
| 1 | `docs/f1/01-arquitectura-contratos.md` | ADRs, contratos app↔motor, arbitraje A1–A6, veredicto |
| 2 | `docs/f1/02-especificacion-flujos.md` | 6 pantallas, 5 flujos, KPI, veredicto |
| 3 | `docs/f1/03-sistema-diseno.md` | Tokens, componentes, wireframes, a11y, veredicto |
| 4 | `docs/f1/04-esquema-drift.md` | Esquema, migraciones, procedencia/confianza, lotes |
| 5 | `docs/f1/05-contrato-analisis.md` | Payload, confidence, presupuesto, Camelot/energía |
| 6 | `docs/f1/06-contrato-jobs.md` | Jobs, SSE+polling, parciales, cancelación |
| 7 | `docs/f1/07-contrato-busqueda.md` | Pacing dual, FTS5, filtros, lotes |
| 8 | `docs/f1/08-contrato-sets.md` | Dominio, reglas, casos, exportación |
| 9 | `docs/f1/09-contrato-reproduccion.md` | Tap=sonar, preparando, cola, preescucha |
| 10 | `docs/f1/10-contrato-estado-errores.md` | Estado, errores, nav 4 destinos |
| 11 | `docs/f1/11-plan-pruebas.md` | Tests P1–P7, CI, rendimiento, K1–K10 |
| 12 | `docs/f1/12-resolucion-vetos.md` | V1–V5, licencias, legal, veredicto |

## Aprobación requerida (agentes 1, 2, 3, 4, 12)

| Agente | Veredicto | Condiciones / objeciones |
|--------|-----------|--------------------------|
| 1 Arquitecto | **APROBAR_CONDICIONADO** | Contrarrevisión V1–V5, veredictos de 2/3/4, verificar licencia drift; objeciones O-1…O-4; A4 condicionado a 2/3 |
| 2 Flujos DJ | **APROBAR_CONDICIONADO** | O1 no sustituir playlists por sets (D-F0-10), O2 sin descarga silenciosa, O3/O4 energía y +7 (D8), O5 contrato H7, O6 D9, O7 V1–V5/licencias, O8 KPI en dispositivo |
| 3 Diseño UI | **APROBAR_CONDICIONADO** | O1–O5: acento naranja (humano), energía 0–100 vs 0–1, +7 sin decidir, toolchain de tokens, tipografía/tema claro |
| 4 Datos | **APROBAR_CONDICIONADO** | F1-1 FTS5 en ARM64, F1-2 sin cutover, F1-3 contrato `energy`/`cue_points`, F1-4 CI, F1-5 `onDowngrade`; licencia drift verificada |
| 7 Búsqueda | (no aprobador) | Alinearse a la rueda/escala que fije el 1; añadir `downloaded_file` o posponer (arbitraje en curso); 0 degradaciones silenciosas |
| 8 Sets | (no aprobador) | +7 queda `warn` bajo D8; canonizar la rueda que fije el 1; M3U/JSON como contrato primario |
| 12 Revisor | **APROBAR_CONDICIONADO** | V1–V5 levantadas **en diseño**; G1–G5 exigen prueba en código; humano para D1–D3, GPL/AGPL, licencias y aviso legal |

**Resultado de aprobación F1:** 5/5 aprobadores con `APROBAR_CONDICIONADO`,
0 rechazos → hay consenso condicionado; no hace falta aplicar la regla de
desempate del agente 1 salvo para las tres discrepancias técnicas enviadas a
arbitraje.

Sin consenso en una ronda decide el agente 1 y registra la objeción en
`DECISIONS.md`. F2 no empieza hasta cerrar esta tabla y levantar los vetos que
bloquean (`DECISIONS.md` D-F0-13).

## Discrepancia técnica a arbitrar en el cierre de F1

El agente 5 propone como rueda canónica `src/db.rs:268-294` (Am=1A, C=1B) y
considera `recommend.rs:68-69` la misma rueda rotada +7 con etiquetas
discrepantes. El agente 8 propone canonizar `recommend.rs:68-74`. El agente 1
debe fijar una sola rueda en el ADR correspondiente antes de F2 (puerta D8).
