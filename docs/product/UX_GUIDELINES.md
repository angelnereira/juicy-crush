# Guías de UX — Juicy Crush

Resumen de la línea base v0.1 §13 (`docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md`) con la
regla transversal de no exponer ajustes técnicos al usuario. Complementa `AGENTS.md` y
`docs/product/ROADMAP.md`; no introduce objetivos nuevos. La interfaz actual se considera
deuda de producto y debe evaluarse como rediseño completo, reutilizando lo que funciona.

## Principios de experiencia

- Referencia de familiaridad, jerarquía visual y fluidez: portadas grandes, listas
  densas y legibles, navegación clara, mini-reproductor persistente y pantalla «Ahora
  suena». **Identidad propia**: no copiar logos, recursos, tipografías ni pantallas de
  terceros.
- Cuatro experiencias que se sienten como un solo producto pero siguen separadas en
  arquitectura: biblioteca/reproductor, preparación DJ, descubrimiento/comunidad e IA.
- Offline-first visible: buscar, reproducir, editar y preparar música local funciona sin
  red; los estados remotos se muestran como fallos aislados y recuperables.
- Las referencias externas (YouTube) se etiquetan como tales y muestran la fecha de
  consulta; nunca se presentan como audio local ni como métricas en directo.
- Los resultados de IA son verificables y requieren vista previa antes de ejecutar
  acciones; nunca publican ni eliminan sin confirmación.

## Arquitectura de navegación (§13.1)

| Destino | Contenido |
|---------|-----------|
| Inicio | Continuar escuchando, añadidos recientes, playlists fijadas, actividad local, tareas pendientes y atajos DJ. |
| Explorar | Tendencias Panamá/global, listas editoriales, música nueva, referencias YouTube y fuentes conectadas. |
| Biblioteca | Canciones, artistas, álbumes, géneros, playlists, carpetas, descargas/importaciones y contenido offline. |
| Buscar | Búsqueda universal con filtros Local / Playlist / YouTube / Todo y resultados agrupados. |
| Reproductor | Mini-player persistente; pantalla completa con carátula, controles, cola y acceso al modo DJ. |
| Preparación DJ | Waveform, BPM, tonalidad, beatgrid, hot cues, loops, marcadores, stems y exportación a Mixxx. |
| Sincronización | Dispositivos emparejados, actividad, progreso, elementos fijados, espacio y conflictos. |
| Compartir | Playlists exportadas, recibidas, publicadas y colecciones comunitarias en fase futura. |

## Pantallas y componentes clave (§13.2)

| Pantalla | Diseño y comportamiento |
|----------|-------------------------|
| Home | Hero con playlist/continuar; carruseles horizontales de portadas; secciones «Escuchado recientemente», «Tu biblioteca», «Preparar para DJ» y tareas. |
| Search | Campo prominente, historial, sugerencias, filtros de ámbito; resultados agrupados por canción, playlist, artista y vídeo externo. |
| Library | Chips Canciones / Playlists / Álbumes / Artistas / Géneros; filtros, ordenar, selección múltiple y acciones masivas. |
| Playlist detail | Portada, título/autor, conteo y duración, botones principales, lista numerada, reordenamiento, compartir/exportar y «Enviar a Mixxx». |
| Now Playing | Artwork dominante, título/artista, scrubber, controles, cola, salida/dispositivo; waveform opcional al activar DJ mode. |
| Track detail/editor | Metadata original vs editada, artwork, archivo/calidad, tags, notas, fuentes, BPM/key y acceso a marcadores. |
| DJ Prep | Waveform ampliada, beatgrid, zoom, BPM/key, botones hot cue codificados por color, loop y panel de análisis. |
| Import Center | Cola de adquisiciones/importación, fuente, progreso, duplicados detectados, metadata y tareas de análisis/stems. |
| Sync Center | Tarjetas por dispositivo, conectividad, última sincronización, progreso, contenido pendiente y conflictos. |
| YouTube Explore | Charts regionales/globales con etiqueta de fuente y última consulta; abrir vídeo/playlist en contexto autorizado. |
| AI workspace | Panel conversacional contextual, resultados verificables, acciones propuestas y vista previa antes de ejecutar. |

## Distribución por dispositivo (§13.3)

- **Móvil:** navegación inferior (Inicio, Explorar, Biblioteca, Buscar), mini-player
  sobre la navegación y reproductor a pantalla completa. Los controles DJ avanzados no
  saturan la escucha cotidiana: se accede desde «Preparar DJ».
- **Escritorio Linux:** navegación lateral persistente, contenido central y panel derecho
  opcional para cola/reproductor. En modo DJ, waveform y marcadores ocupan el área
  principal; tareas y sync en segundo plano. Funciona bien con teclado, mouse y
  pantallas anchas.

## Sistema visual (§13.4)

- Tema oscuro como opción inicial recomendada, con tema claro y respeto a la preferencia
  del sistema.
- Jerarquía basada en portadas, tipografía legible y listas compactas; evitar paneles
  excesivamente vacíos o tarjetas repetitivas.
- Un solo color de acento propio para acciones primarias; colores consistentes para cues
  y estados de tarea.
- Microinteracciones breves, transiciones discretas y feedback inmediato al añadir canción,
  guardar cue o iniciar sync.
- Player siempre accesible; controles críticos de reproducción nunca en menús profundos.
- Listas virtualizadas/paginadas para 100.000 canciones; skeleton/loading, estados vacíos
  explicativos.

## Wireframes de referencia (estructura, no arte final, §13.5)

| Zona | Móvil | Escritorio Linux |
|------|-------|------------------|
| Navegación | Barra inferior: Inicio, Explorar, Biblioteca y Buscar | Sidebar: Inicio, Explorar, Biblioteca, Playlists, Preparación DJ, Mixxx y Sincronización |
| Contenido | Una columna vertical con hero/playlist, carruseles y listas compactas | Área central amplia con tablas/listas, filtros, selección múltiple y paneles configurables |
| Reproductor | Mini-player fijo sobre la navegación; al tocarlo abre Now Playing | Panel inferior o lateral persistente con artwork, scrubber, controles y cola |
| DJ mode | Pantalla dedicada con waveform táctil, zoom, BPM/key y cues grandes | Vista de preparación con waveform amplia, beatgrid, hot cues, stems y acciones rápidas |
| Conectividad | Sync Center simplificado: dispositivos, progreso, errores y «Enviar a Mixxx» | Panel de dispositivos, carpeta de destino, logs del conector y estado de Mixxx |

## Regla transversal: no mostrar ajustes técnicos de servidor/red al usuario

- La interfaz ordinaria **no expone** URL base del motor, rutas de archivos del
  servidor, puertos, tokens, CORS, credenciales, parámetros de red ni identificadores
  internos de tareas. El estado de red se expresa en términos de producto («sin conexión»,
  «disponible offline», «reintentar»), nunca como configuración cruda.
- Los errores se muestran inline, con acción concreta y sin volcar detalles técnicos ni
  secretos; cumplir `NFR-008` (seguridad local), `NFR-009` (privacidad) y `NFR-010`
  (observabilidad sin tokens).
- Existe un diálogo «Diagnóstico» oculto tras **Acerca de → 5 toques → Diagnóstico**
  (`app/lib/screens/settings_screen.dart:215-239`) que hoy muestra URL base, ruta y
  token. **El token no debe mostrarse en claro**: su ocultamiento está en ejecución por
  otra escuadra (lote 1 de `docs/product/ROADMAP.md`), no se afirma aquí que ya esté
  resuelto. Diálogo técnico ≠ ajuste del usuario: no promoverlo a navegación ni a
  pantalla de ajustes ordinaria.
- La validación visual de cualquier cambio de UI es parte del Definition of Done
  (`AGENTS.md` §15.1): captures o revisión, incluidos estados offline, vacíos y de error.
  Accesibilidad según `NFR-011`: controles táctiles amplios, contraste, teclado en
  escritorio, etiquetas semánticas y escalado tipográfico.

## Fuentes

- Línea base §13: `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md` (DOCX fuente canónica).
- Estado real y riesgos S-3 (token visible): `docs/auditoria-v0.1/CONSOLIDACION.md` §6.
- Requisitos: `docs/product/JUICY_CRUSH_REQUIREMENTS.md` · Hoja de ruta: `docs/product/ROADMAP.md`.
