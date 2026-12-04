# Proyecto Kaizen — Rediseño de juicy-crush como biblioteca de DJ local-first

Registrado: 2026-12-01 · Coordinador: `kaizen-equipo` · Fase actual: **F0 Diagnóstico**

## Objetivo

Convertir juicy-crush de «reproductor con búsqueda online» en una **biblioteca
de DJ local-first** donde la BD local sea la fuente de verdad, el motor Rust un
ayudante opcional, y los datos del audio (BPM, tonalidad, energía, marcadores)
hagan posible preparar mixes precisos sin red.

## KPI verificables (definición y medición)

| # | KPI | Medición | Objetivo |
|---|-----|----------|----------|
| K1 | Biblioteca operativa sin red | Casos de prueba E2E en modo avión: buscar, organizar, editar, armar set, reproducir archivo local | 5/5 pasan con motor Rust detenido |
| K2 | Tap = sonar | Test de widget + integración: tocar fila produce `AudioSource` y `playing==true` | 100% de filas locales; sin descarga previa obligatoria |
| K3 | Importar sin falso error | Test de integración con timeout/SSE roto tras persistir | 0 mensajes de error y 0 cambios de ruta si el guardado tuvo éxito |
| K4 | Latencia de búsqueda local | Percentil p95 sobre biblioteca de 5.000 canciones, sin red | ≤ 200 ms; sin pacing de 1,5–4 s en la ruta interactiva |
| K5 | Procedencia y confianza | % de campos clave con `source` y `confidence` en BD/test | 100% de los campos del modelo objetivo |
| K6 | Edición por lotes | Test widget: seleccionar N filas y aplicar carpeta/etiqueta/género/energía/valoración + deshacer | 5/5 acciones con deshacer atómico |
| K7 | Sets y compatibilidad | Test unitario: pares vecinos exponen delta BPM, compatibilidad Camelot y energía; set se exporta | 100% de pares con razón explicable; M3U y JSON válidos |
| K8 | Criterios visuales | Auditoría de pantallas + tests de widget | 0 filas >2 acciones, 0 pantallas >1 acción primaria, mini-player ≤72 dp |
| K9 | Calidad de código | `cargo test`, `flutter test`, `flutter analyze` | Verde; 0 issues de analyze |
| K10 | Persistencia | Reiniciar app y motor tras editar metadata | 100% de ediciones manuales conservadas; 0 sobreescrituras por análisis |

## Alcance por fase

- **F0** (actual): diagnóstico sin código; 12 informes + matriz H1–H9 +
  causas raíz P1–P7 + auditoría de pantallas + DECISIONS.md.
- **F1**: modelo de datos, contratos app↔motor, especificación de pantallas y
  sistema de diseño. Aprobación de agentes 1, 2, 3, 4, 12.
- **F2**: implementación por impacto (a)–(j).
- **F3**: revisión cruzada por cambio, máximo 3 ciclos.
- **F4**: verificación Android/Linux con red normal, lenta y sin red.

## Puertas humanas (no las cruza un agente)

D1 (Google Cloud/API key), D5 (retención/cutover), D6 (IA externa),
D7 (permisos de notificación), D8 (BPM ×2/÷2), D9 (degradación de búsqueda),
facturación/GitHub Actions y QA en dispositivo físico.
