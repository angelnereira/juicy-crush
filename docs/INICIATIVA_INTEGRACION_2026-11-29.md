# Iniciativa: biblioteca central + reproductor completo + integración discreta con YouTube

Registro ligero de coordinación (no se inventó `.kaizen/` ni `scripts/kaizen-team`).
Fecha: 2026-11-29.

## Objetivo del usuario (parafraseado)

1. **Buscar** títulos en archivos/bibliotecas locales **y** en YouTube con
   métricas importantes.
2. **Descargas persistentes**: guardar en una ruta propia de la app, importar,
   mover y exportar a otros programas.
3. **Reproductor completo**: background, widget interactivo en la barra de
   notificaciones (play/pause/anterior/siguiente), offline y visualmente
   elaborado.
4. **Vista de canción** que lo muestre todo y permita editar metadata
   correctamente.
5. **Análisis de audio** (BPM, escala/key, energía y todo lo computable) y
   capa de **IA** que organice/recomiende usando charts, tendencias y
   visualizaciones/reproducciones.
6. **Playlists públicas de YouTube Music** como canal de entrada
   consistente y sincronizado (importar, sincronizar con remoto, ajustes
   locales, idealmente bidireccional).
7. **Integración profunda pero discreta**, sin que Google/YouTube lo trate
   como actividad abusiva; investigar APIs públicas oficiales e integraciones
   de terceros y su alcance real.
8. **Filtros mucho más capaces y UI más simple**; ajustes con lógica completa.

## Restricciones no negociables

- No ejecutar gasto, pagos, seguridad ni cambios regulatorios sin humano.
- No lanzar a `kaizen-equipo` ni a `kaizen-installer` (bucle).
- Contenido propio o públicamente accesible; sin credenciales de usuario, sin
  eludir autenticación ni controles, sin scraping abusivo.
- No tocar `app/lib` en esta ronda: hay una sesión concurrente editando
  `library_screen.dart`, `search_screen.dart`, `theme.dart`, `mini_player.dart`
  y `onboarding.dart`. Los agentes producen decisiones, no código.

## Escuadra desplegada (en paralelo)

| Agente | Responsabilidad | Entregable |
|---|---|---|
| `deep-researcher` | APIs oficiales de YouTube/YouTube Music, terceros, ToS/abuso, métricas obtenibles | `docs/investigacion_youtube_api.md` + resumen |
| `architect` | 6-8 ADR: datos, sincronización, descarga/exportación, background player, análisis, IA, integración discreta | ADRs + roadmap P0/P1/P2 + KPI |
| `flutter-m3-design-specialist` | Rediseño de filtros/búsqueda/vista de canción/ajustes + widget de notificación | Especificación UI y criterio de aceptación |
| `data-expert` | Esquema canónico, proveniencia, calidad, índices, IA explicable, migración | Modelo de datos + reglas + KPI |

## Puertas de decisión (requieren humano)

- Política de retención de métricas/histórico y de reproducciones.
- Si se usa API oficial con clave (cuota/coste) o sólo acceso público sin clave.
- Si la sincronización de playlist es bidireccional o sólo remoto→local con
  capa de ajustes locales.
- Si el análisis de audio se hace on-device o en servidor propio.
- Si se envía alguna parte de la biblioteca a un servicio de IA externo
  (por defecto: NO, local-first).

## Estado

- [x] Escuadra desplegada.
- [ ] Informes recibidos.
- [ ] Consolidación en ADR/decisión de UI.
- [ ] Priorización de implementación y asignación de tareas.
