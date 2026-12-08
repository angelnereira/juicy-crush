# Juicy Crush — Requerimientos (índice y resumen v0.1)

Índice de los 28 requerimientos funcionales (FR-001…FR-028) y 12 no funcionales
(NFR-001…NFR-012) de la línea base v0.1.

**Línea base canónica derivada:** `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md`
(secciones 4 y 5; no editar: regenerar desde el DOCX).
**Fuente canónica:** DOCX `Juicy_Crush_Requerimientos_y_Direccion_de_Producto_v0.1(1).docx`,
6 dic 2026, SHA-256 `7a32311b6a4f4c8f1349ef7c7e1bcd85f0eea9fa950e830be401d750856971f1`.
**Estado real del código:** `docs/auditoria-v0.1/CONSOLIDACION.md` §5 y §10 (auditoría
cerrada el 2026-12-07). Esos estados son un diagnóstico con evidencia `ruta:línea`, no una
verificación permanente: antes de planificar un lote hay que releer el código.

## Resumen por áreas

- **Núcleo P0:** importación autorizada, procedencia, nombre original, metadatos editables,
  deduplicación por hash, playlists-manifiesto, búsqueda, reproductor local y exportación.
- **DJ P0/P1:** Mixxx por carpeta vigilada y M3U/M3U8, análisis local, BPM/tonalidad,
  beatgrid, hot cues, stems y exportación DJ sin tocar la BD de Mixxx.
- **Descubrimiento P1/P2:** YouTube como fuente de referencias, metadatos y tendencias
  permitidas, con timestamp de consulta; sin audio offline por defecto.
- **Portabilidad y sync P0/P1:** biblioteca reindexable sin rutas absolutas, sincronización
  incremental, resolución de conflictos y respaldo.
- **Comunidad e IA P2:** manifiestos compartibles, MCP y sugerencias con permisos
  específicos; publicación/eliminación sólo con confirmación humana.
- **Transversales:** offline-first, escala 100.000 pistas, integridad por hash,
  no pérdida de datos, multiplataforma, formatos versionados, seguridad local, privacidad,
  observabilidad sin secretos, accesibilidad y migraciones.

## Requerimientos funcionales

P0 = primera versión · P1 = evolución prioritaria · P2 = capa madura/futura.

| ID | Área | Prio. | Requerimiento verificable (resumen de la línea base) |
|----|------|-------|------------------------------------------------------|
| FR-001 | Adquisición e importación de audio | P0 | Importar desde almacenamiento local, carpetas vigiladas y fuentes que autoricen expresamente la descarga, mediante servicio propio independiente con cola, reintentos, progreso, reanudación e integridad. |
| FR-002 | Identificación de derechos y procedencia | P0 | Cada archivo registra procedencia (local, carga del usuario, URL/fuente autorizada, licencia/permiso cuando aplique); sin descarga ni reproducción offline de contenido YouTube salvo autorización escrita aplicable. |
| FR-003 | Nombre y archivo originales | P0 | Conservar el nombre original importado; resolver colisiones sin perder el nombre de origen (sufijo determinista o directorio individual). |
| FR-004 | Lectura y edición de metadata | P0 | Extraer y mostrar título, artista, álbum, género, año, duración, formato, bitrate, sample rate, canales, artwork y etiquetas; edición manual con fuente/fecha de cada corrección. |
| FR-005 | Preservación de tags originales | P0 | Conservar la metadata embebida como referencia; la normalización no modifica silenciosamente el archivo; escribir tags es acción explícita y reversible cuando sea posible. |
| FR-006 | Biblioteca maestra deduplicada | P0 | Archivos idénticos se almacenan una sola vez por hash criptográfico; las playlists referencian un Track ID/hash sin duplicados físicos. |
| FR-007 | Playlists-manifiesto | P0 | Cada playlist tiene un archivo de proyecto exportable (JSON versionado propuesto) con identidad, nombre, descripción, orden, referencias, marcadores y portada/metadatos propios. |
| FR-008 | Playlists locales y externas | P0 | Crear playlists en la app o importar playlists de YouTube como referencias/metadatos; una referencia de YouTube no se considera archivo local automáticamente. |
| FR-009 | Búsqueda global y contextual | P0 | Buscar en toda la biblioteca y dentro de una playlist; filtrar por artista, título, género, año, duración, BPM, tonalidad, tags, formato y disponibilidad local. |
| FR-010 | Reproductor local persistente | P0 | Reproducir archivos locales con cola, anterior/siguiente, pausa, repetición, aleatorio, progreso, volumen, historial y restauración razonable del estado de reproducción/cola. |
| FR-011 | Interfaz de playlist | P0 | Reordenar, añadir/quitar referencias, duplicar, renombrar, mezclar, reproducir, exportar y compartir sin duplicar audio. |
| FR-012 | Exportación con o sin audio | P0 | El usuario elige manifiesto solo o manifiesto más copia de archivos disponibles y autorizados; resolver e informar referencias ausentes. |
| FR-013 | Análisis automático local | P1 | Tras importar, encolar análisis local de duración, waveform, tempo/BPM, tonalidad, beatgrid, loudness y características espectrales sin bloquear reproducción/importación. |
| FR-014 | Hot cues y marcadores | P1 | Múltiples puntos de cue/marcadores con posición precisa, nombre, color, tipo y notas, mostrados sobre waveform/beatgrid. |
| FR-015 | Separación de stems inicial | P1 | Separar voz e instrumental, almacenando resultados derivados sin sobrescribir el audio original. |
| FR-016 | Separación avanzada | P2 | Evaluar batería, bajo y melodía priorizando calidad, coste computacional, licencia del modelo y ejecución local/offline cuando sea viable. |
| FR-017 | Sincronización multidispositivo | P1 | Motor de sync incremental entre dispositivos emparejados, automático/manual/bajo demanda, con reanudación y verificación por hash. |
| FR-018 | Portabilidad de biblioteca | P0 | Copiar/mover la biblioteca a otra máquina y reindexarla sin reconstruir playlists; identificadores y manifiestos independientes de rutas absolutas. |
| FR-019 | Mixxx como primera integración | P0 | Conector Linux que expone archivos en una carpeta DJ configurable, genera playlists compatibles y permite a Mixxx vigilar la carpeta y cargar canciones en decks. |
| FR-020 | Exportación DJ avanzada | P1 | Evaluar transferencia de BPM, beatgrid y hot cues en formatos compatibles con Mixxx; no modificar su BD directamente sin mecanismo probado, reversible y versionado. |
| FR-021 | Descubrimiento YouTube | P1 | Consulta oficial de vídeos, playlists, datos públicos disponibles, thumbnails, canal, publicaciones y estadísticas permitidas; enlaces como referencias externas. |
| FR-022 | Tendencias regionales y globales | P1 | Vistas de popularidad para Panamá y, con fuente autorizada, globales; chart regional por categoría vía Data API; Top 50 global requiere fuente licenciada o metodología aprobada. |
| FR-023 | Métricas de crecimiento | P1 | Mostrar estadísticas actuales (p. ej. viewCount) con fecha/hora de consulta; series históricas y métricas derivadas sólo tras validar permisos y aprobaciones vigentes. |
| FR-024 | Compartir playlists | P0/P2 | P0: exportación/importación portátil del manifiesto. P2: publicación social, enlaces, perfiles y descubrimiento de playlists ajenas. |
| FR-025 | Disponibilidad de canciones compartidas | P2 | Resolver referencias de playlists ajenas contra la biblioteca local; marcar las que falten como no disponibles y ofrecer asociar archivo propio o fuente autorizada. |
| FR-026 | IA y servidor MCP | P2 | Catálogo/herramientas para agentes externos (consultar, analizar, organizar, sugerir); escritura/renombrado/eliminación exige permisos específicos y confirmación. |
| FR-027 | Administración de tareas | P0 | Centro de actividad para importaciones, análisis, stems, sync, exportaciones y errores, con estado, progreso, reintento y cancelación cuando corresponda. |
| FR-028 | Respaldo y recuperación | P1 | Respaldo de catálogo, playlists, configuración y metadatos de cues/análisis sin depender de respaldar varias copias del mismo audio. |

## Requerimientos no funcionales y criterios de aceptación

| ID | Atributo | Criterio |
|----|----------|----------|
| NFR-001 | Offline-first | Biblioteca, playlists, edición de metadata y reproducción local operan sin conexión; las funciones remotas fallan de forma aislada y recuperable. |
| NFR-002 | Escala de catálogo | Al menos 100.000 registros de pistas mediante pruebas de carga, sin cargar toda la biblioteca en memoria. |
| NFR-003 | Rendimiento de búsqueda | Búsqueda indexada y paginada, objetivo P95 < 500 ms en equipo de referencia acordado; medir en hardware real antes de declarar cumplimiento. |
| NFR-004 | Integridad | Hash de contenido, verificación antes/después de transferencia, escritura atómica de manifiestos y recuperación tras interrupción. |
| NFR-005 | No pérdida de datos | Ninguna tarea de importación, sync o IA elimina/reemplaza silenciosamente audio o metadata manual. |
| NFR-006 | Multiplataforma | Flutter para las UI objetivo; aislar diferencias de filesystem, permisos, background work y reproducción por plataforma. |
| NFR-007 | Interoperabilidad | Formatos documentados y versionados para playlists, metadata extendida, cues y mensajes entre servicios. |
| NFR-008 | Seguridad local | Servicios locales vinculados a loopback/LAN de forma explícita, autenticación de emparejamiento y sin puertos públicos por defecto. |
| NFR-009 | Privacidad | Colección privada por defecto; audio, historial y cues no se publican ni envían a IA remota sin consentimiento. |
| NFR-010 | Observabilidad | Logs estructurados, ID de tarea, diagnósticos exportables y estados legibles; sin tokens ni contenido sensible en logs. |
| NFR-011 | Accesibilidad | Controles táctiles amplios, contraste, navegación por teclado en escritorio, etiquetas semánticas y escalado tipográfico. |
| NFR-012 | Actualizabilidad | Migraciones de BD y versiones de manifiestos compatibles; la app detecta y reporta versiones de formato no soportadas. |

> Nota de umbrales: el KPI canónico acordado en `DECISIONS.md` (D-F1-14) es p95 ≤ 200 ms
> @ 5.000 pistas; el texto v0.1 fija 500 ms @ equipo de referencia por definir (D-12).
> No fusionar ambos criterios sin ADR.

## Pruebas de aceptación mínimas (baseline §5.1)

1. Importar dos veces el mismo archivo produce un solo objeto de audio y operaciones idempotentes.
2. Tres playlists con la misma canción no multiplican el archivo; quitarla de una no elimina el audio.
3. Una playlist exportada sin audio mantiene el orden y se importa en otra instalación mostrando tracks no resueltos.
4. Exportar con audio copia sólo los archivos seleccionados/disponibles/autorizados y conserva nombres legibles.
5. Editar artista/género no altera el archivo original hasta que el usuario pida escribir tags.
6. Con 100.000 pistas de prueba, el catálogo se indexa incrementalmente con paginación/virtualización.
7. Una transferencia interrumpida se reanuda sin corromper el archivo ni generar una segunda copia.
8. Mixxx detecta la carpeta configurada, reproduce los archivos e importa la playlist con el orden correcto.
9. Los datos YouTube muestran cuándo se consultaron y no se presentan como métricas en directo.
10. Sin Internet se pueden buscar, reproducir, editar y preparar canciones ya almacenadas localmente.

Las decisiones pendientes D-01…D-12 están en la baseline §16; las decisiones ya
registradas, en `DECISIONS.md` (no modificar).
