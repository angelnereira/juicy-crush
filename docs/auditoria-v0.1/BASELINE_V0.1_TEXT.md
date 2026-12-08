# Apéndice — texto derivado del DOCX v0.1 (insumo de auditoría)

> Derivado de `/tmp/opencode/uploads/2252d3df-6c90-42aa-85a8-848e5577dc2d/Juicy_Crush_Requerimientos_y_Direccion_de_Producto_v0.1(1).docx`. Fuente canónica: ese DOCX. No editar: regenerar desde el DOCX.


JUICY CRUSH
Definición de producto,requerimientos y dirección de arquitectura
Biblioteca musical offline-first  •  Preparación DJ  •  Descubrimiento  •  IA
PROPÓSITO DEL DOCUMENTO
Establecer una línea base funcional y técnica que gobierne la evolución de la aplicación, reduzca interpretaciones ambiguas de los agentes de desarrollo y permita rediseñar la experiencia sin descartar componentes existentes que ya funcionen.

Versión 0.1  |  Borrador de línea base
Fecha: 6 de diciembre de 2026
Estado: definición inicial basada en la conversación; pendiente de auditoría del repositorio actual
Plataforma de DJ inicial: Mixxx en Linux
Stack previsto: Flutter, Rust y Go bajo una arquitectura modular

Control del documento
Campo
Definición
Nombre del producto
Juicy Crush (Juicy se escribe con Y al final).
Tipo de documento
Definición de producto, requerimientos funcionales/no funcionales y guía para agentes de programación.
Versión
0.1 — primera línea base consolidada.
Estado
Borrador de requisitos. No sustituye la auditoría técnica del código existente.
Audiencia
Propietario del producto, desarrolladores, agentes IA y colaboradores.
Criterio de cambio
Los cambios de misión, invariantes o alcance deben quedar registrados; los agentes no deben inferirlos por su cuenta.

Índice de contenido
1. Resumen ejecutivo y misión
2. Problema, usuarios y principios de producto
3. Alcance: núcleo, primera versión y evolución
4. Requerimientos funcionales
5. Requerimientos no funcionales y criterios de aceptación
6. Arquitectura lógica propuesta
7. Modelo de biblioteca y persistencia
8. Adquisición de audio y capa YouTube
9. Análisis musical, DJ prep y Mixxx
10. Sincronización y portabilidad
11. Playlists, comunidad y publicación
12. Inteligencia artificial y MCP
13. Rediseño integral de interfaz y experiencia
14. Gobierno de agentes y reglas para AGENTS.md
15. Fases de implementación y validación
16. Decisiones pendientes
17. Referencias técnicas y normativas

1. Resumen ejecutivo y misión
MISIÓN DEL PRODUCTO
Juicy Crush es una biblioteca musical personal, portable y offline-first que permite importar, conservar, organizar, escuchar y preparar música para sesiones de DJ; sincroniza una única colección lógica entre dispositivos, integra Mixxx como primera plataforma de cabina y añade capas de descubrimiento, comunidad e inteligencia artificial.

La aplicación no debe convertirse en un simple descargador ni en un clon de un servicio de streaming. Su activo central es una biblioteca local persistente, controlada por el usuario y construida alrededor de archivos de audio que puede utilizar legítimamente. Las playlists son colecciones ordenadas de referencias a canciones, no copias físicas de los audios.
Juicy Crush combina cuatro experiencias que deben sentirse como un solo producto, pero permanecer separadas a nivel de arquitectura:
Biblioteca y reproductor: catálogo local, reproducción, búsqueda, edición de metadatos y persistencia.
Preparación DJ: análisis musical, waveform, BPM, tonalidad, beatgrid, hot cues, stems y exportación hacia Mixxx.
Descubrimiento y comunidad: playlists compartibles, playlists públicas, perfiles y tendencias de YouTube.
Inteligencia: análisis, recomendaciones, automatización y acceso agnóstico a modelos mediante MCP u otra interfaz documentada.
INVARIANTE DE PRODUCTO
La música local y la biblioteca deben seguir funcionando cuando no exista Internet, cuando YouTube no responda o cuando los servicios de IA estén desconectados.

2. Problema, usuarios y principios de producto
2.1 Usuarios principales
Perfil
Necesidad dominante
Oyente / coleccionista
Conservar su música, escucharla offline, buscar rápido, mantener metadatos y crear playlists.
DJ
Preparar tracks desde el teléfono, ordenar sets, marcar cues, revisar BPM/tonalidad y llevar la colección al equipo Linux.
Productor musical
Inspeccionar audio, separar voz/instrumental y, posteriormente, stems más específicos.
Curador / creador de playlists
Construir, exportar, publicar y compartir playlists; permitir que otros las importen.
Usuario avanzado / agente IA
Consultar la colección, analizarla y automatizar tareas mediante herramientas explícitas y permisos controlados.

2.2 Principios no negociables
Offline-first real: las funciones de biblioteca, reproducción y preparación DJ no deben depender de nube.
Una sola copia lógica por archivo idéntico: las playlists se resuelven por identificador/hash y no replican audio.
Portabilidad: la colección debe poder migrarse, respaldarse y reconstruirse desde una carpeta raíz y archivos de proyecto documentados.
Fidelidad: conservar el archivo original; no convertir ni recomprimir automáticamente.
Fuente desacoplada: el motor de adquisición no debe depender de YouTube ni del proveedor de tendencias.
IA supervisada: las sugerencias de IA no sobrescriben metadatos o archivos sin confirmación del usuario.
Integraciones por conectores: Mixxx, YouTube y futuros programas/proveedores se integran sin contaminar el núcleo.
Cambios graduales: reutilizar código estable y evitar reescrituras generales sin evidencia técnica.
3. Alcance: núcleo, primera versión y evolución
Nivel
Incluye
Prioridad
Núcleo obligatorio
Biblioteca local, importación autorizada, deduplicación, playlists por referencias, reproducción, búsqueda, metadatos manuales, persistencia y exportación de playlists.
P0
Primera plataforma DJ
Conector local para Linux/Mixxx, carpeta compartida/vigilada, exportación M3U/M3U8 y disponibilidad de los archivos para cargar en decks.
P0
Preparación DJ
BPM, tonalidad/escala estimada, waveform, beatgrid, múltiples hot cues y marcadores etiquetados.
P1
Sincronización multidispositivo
Replicación incremental, transferencia bajo demanda/automática y resolución de conflictos.
P1
Descubrimiento YouTube
Playlists públicas, datos de vídeos, tendencias por región/global y enlaces de referencia.
P1
Procesamiento avanzado
Separación vocal/instrumental; después, batería, bajo y melodía; análisis espectral y de energía.
P1/P2
Comunidad
Publicar, descubrir, seguir y escuchar playlists de otras personas según los archivos disponibles o fuentes autorizadas.
P2
IA y MCP
Servidor MCP, agentes externos, recomendaciones y edición asistida con controles de permiso.
P2

REGLA DE ALCANCE
“P0” define lo mínimo que hace que Juicy Crush sea útil y coherente. “P1/P2” amplía la experiencia, pero no debe bloquear el núcleo ni justificar una arquitectura innecesariamente compleja.

4. Requerimientos funcionales
Los requerimientos se redactan como comportamientos verificables. P0 indica requisito de primera versión; P1 indica evolución prioritaria; P2 indica capa madura o futura.
ID
Área
Prio.
Requerimiento verificable
FR-001
Adquisición e importación de audio
P0
El sistema permitirá importar archivos desde almacenamiento local, carpetas vigiladas y fuentes/proveedores que autoricen expresamente descargar el archivo. El proceso se ejecutará mediante un servicio propio independiente, con cola, reintentos, progreso, reanudación y validación de integridad.
FR-002
Identificación de derechos y procedencia
P0
Cada archivo tendrá procedencia registrada (archivo local, carga del usuario, URL/fuente autorizada, licencia/permiso cuando aplique). El servicio no descargará ni habilitará reproducción offline de contenido de YouTube salvo autorización escrita aplicable.
FR-003
Nombre y archivo originales
P0
El archivo conservará el nombre original importado. Si existe colisión de nombres, el sistema resolverá el conflicto sin perder el nombre de origen (por ejemplo, sufijo determinista o directorio individual).
FR-004
Lectura y edición de metadata
P0
El sistema extraerá y mostrará título, artista, álbum, género, año, duración, formato, bitrate, sample rate, canales, artwork y etiquetas disponibles. Permitirá edición manual y registrará fuente/fecha de cada corrección.
FR-005
Preservación de tags originales
P0
La metadata embebida original se conservará como referencia. La normalización del catálogo no modificará silenciosamente el archivo. Escribir tags al audio será una acción explícita y reversible cuando sea posible.
FR-006
Biblioteca maestra deduplicada
P0
Los archivos idénticos se almacenarán una sola vez en la biblioteca maestra mediante hash criptográfico. Las playlists referenciarán un Track ID/hash; no crearán duplicados físicos.
FR-007
Playlists-manifiesto
P0
Cada playlist tendrá un archivo de proyecto exportable (formato JSON versionado propuesto) que guardará identidad, nombre, descripción, orden, referencias a tracks, marcadores relacionados y portada/metadatos propios.
FR-008
Playlists locales y externas
P0
Se podrán crear playlists desde la aplicación o importar playlists de YouTube como listas de referencias/metadatos. Una referencia de YouTube no se considerará un archivo de audio local automáticamente.
FR-009
Búsqueda global y contextual
P0
La búsqueda encontrará canciones en toda la biblioteca y, en contexto, dentro de una playlist. Permitirá filtrar por artista, título, género, año, duración, BPM, tonalidad, tags, formato y disponibilidad local.
FR-010
Reproductor local persistente
P0
Permitirá reproducir archivos locales, gestionar cola, anterior/siguiente, pausa, repetición, aleatorio, progreso, volumen, historial y restauración razonable del estado de reproducción/cola.
FR-011
Interfaz de playlist
P0
Permitirá reordenar, añadir/quitar referencias, duplicar, renombrar, mezclar, reproducir, exportar y compartir playlists sin duplicar archivos de audio.
FR-012
Exportación con o sin audio
P0
Al exportar una playlist, el usuario decidirá si exporta solo el manifiesto o también copia los archivos de audio disponibles y autorizados. Se resolverán referencias ausentes y se informará de ellas.
FR-013
Análisis automático local
P1
Después de importar, el sistema podrá encolar análisis local de duración, waveform, tempo/BPM, tonalidad/escala estimada, beatgrid, loudness y características espectrales. El análisis no bloqueará la reproducción/importación.
FR-014
Hot cues y marcadores
P1
Permitirá crear múltiples puntos de cue/marcadores en una canción, con posición temporal precisa, nombre, color, tipo y notas. La interfaz mostrará su posición sobre waveform/beatgrid.
FR-015
Separación de stems inicial
P1
El sistema podrá separar voz e instrumental como primera capacidad de source separation, almacenando resultados derivados sin sobrescribir el audio original.
FR-016
Separación avanzada
P2
Se evaluará separación de batería, bajo y melodía, priorizando calidad, coste computacional, licencia del modelo y ejecución local/offline cuando sea viable.
FR-017
Sincronización multidispositivo
P1
La biblioteca tendrá un motor de sincronización incremental entre dispositivos emparejados. Permitirá sincronización automática, manual o bajo demanda, con reanudación y verificación por hash.
FR-018
Portabilidad de biblioteca
P0
La estructura de biblioteca podrá copiarse/moverse a otra máquina y ser reindexada sin reconstruir las playlists manualmente. Los identificadores y manifiestos deberán ser independientes de rutas absolutas.
FR-019
Mixxx como primera integración
P0
Un conector para Linux expondrá los archivos en una carpeta DJ configurable, hará disponibles playlists compatibles y facilitará que Mixxx vigile esa carpeta y cargue canciones en decks.
FR-020
Exportación DJ avanzada
P1
El conector evaluará transferencia de BPM, beatgrid y hot cues mediante formatos/metadata compatibles con Mixxx. No se modificará directamente su base de datos hasta disponer de un mecanismo probado, reversible y versionado.
FR-021
Descubrimiento YouTube
P1
La integración oficial consultará vídeos, playlists, datos públicos disponibles, thumbnails, canal, publicaciones y estadísticas permitidas. Los enlaces serán referencias externas.
FR-022
Tendencias regionales y globales
P1
Se ofrecerán vistas de popularidad para Panamá y, cuando exista fuente autorizada, globales. Con YouTube Data API se mostrará el chart regional por categoría; un Top 50 global requerirá una fuente de charts licenciada/autorizada o una metodología aprobada, sin agregar API Data fuera de lo permitido.
FR-023
Métricas de crecimiento
P1
Podrá mostrar estadísticas actuales disponibles (por ejemplo, viewCount) con fecha/hora de consulta. Las series históricas y métricas derivadas de crecimiento solo se implementarán tras validar los permisos, reglas de almacenamiento y aprobaciones que exijan las políticas vigentes.
FR-024
Compartir playlists
P0/P2
P0: exportación/importación portátil del manifiesto. P2: publicación en una capa social, enlaces compartibles, perfiles y descubrimiento de playlists de otros usuarios.
FR-025
Disponibilidad de canciones compartidas
P2
Al importar una playlist ajena, se resolverán referencias contra la biblioteca local. Si faltan audios, se señalarán como no disponibles y se ofrecerá asociar un archivo propio o una fuente autorizada.
FR-026
IA y servidor MCP
P2
Se expondrá un catálogo/herramientas a agentes externos para consultar, analizar, organizar y sugerir acciones. La escritura/renombrado/eliminación requerirá permisos específicos y confirmación.
FR-027
Administración de tareas
P0
Habrá un centro de actividad para importaciones, análisis, stems, sincronización, exportaciones y errores, con estado, progreso, reintento y cancelación cuando corresponda.
FR-028
Respaldo y recuperación
P1
Se podrá respaldar catálogo, playlists, configuración y metadatos de cues/análisis. El backup no deberá depender de respaldar varias copias de un mismo audio.

5. Requerimientos no funcionales y criterios de aceptación
ID
Atributo
Criterio
NFR-001
Offline-first
La biblioteca, playlists, edición de metadata y reproducción local operan sin conexión. Las funciones remotas fallan de forma aislada y recuperable.
NFR-002
Escala de catálogo
Soportar al menos 100.000 registros de pistas mediante pruebas de carga, sin cargar toda la biblioteca en memoria.
NFR-003
Rendimiento de búsqueda
Búsqueda indexada y paginada con objetivo P95 inferior a 500 ms en equipo de referencia acordado; medir en hardware real antes de declarar cumplimiento.
NFR-004
Integridad
Hash de contenido, verificación antes/después de transferencia, escritura atómica de manifiestos y recuperación tras interrupción.
NFR-005
No pérdida de datos
Ninguna tarea de importación, sync o IA podrá eliminar/reemplazar silenciosamente un audio o metadata manual.
NFR-006
Multiplataforma
Flutter para las interfaces objetivo; aislamiento de diferencias de filesystem, permisos, background work y reproducción por plataforma.
NFR-007
Interoperabilidad
Formatos documentados y versionados para playlists, metadata extendida, cues y mensajes entre servicios.
NFR-008
Seguridad local
Servicios locales vinculados a loopback/LAN de forma explícita, autenticación de emparejamiento y sin exponer puertos públicos por defecto.
NFR-009
Privacidad
La colección es privada por defecto. Audio, historial y cues no se publican ni envían a IA remota sin consentimiento.
NFR-010
Observabilidad
Logs estructurados, identificador de tarea, diagnósticos exportables y estados legibles; no registrar tokens ni contenido sensible.
NFR-011
Accesibilidad
Controles táctiles amplios, contraste, navegación por teclado en escritorio, etiquetas semánticas y escalado tipográfico.
NFR-012
Actualizabilidad
Migraciones de base de datos y versiones de manifiestos compatibles; la app debe detectar y reportar versiones de formato no soportadas.

5.1 Pruebas de aceptación mínimas
Importar dos veces el mismo archivo produce un solo objeto de audio y dos referencias/operaciones idempotentes, no dos copias.
Crear tres playlists con una misma canción no multiplica el archivo físico; quitarla de una playlist no elimina el audio.
Una playlist exportada sin audio mantiene el orden y puede importarse en otra instalación, mostrando los tracks no resueltos.
Exportar una playlist con audio copia únicamente los archivos seleccionados/disponibles/autorizados y conserva nombres legibles.
Editar el artista/género de una canción no altera el archivo original hasta que el usuario solicite escribir tags.
Con 100.000 pistas de prueba, el catálogo se indexa incrementalmente y las vistas usan paginación/virtualización.
Una transferencia interrumpida se reanuda sin corromper el archivo ni generar una segunda copia.
Mixxx detecta la carpeta configurada y puede cargar sus archivos; una playlist exportada se importa con orden correcto.
Los datos YouTube muestran cuándo se consultaron y no se presentan como métricas en directo cuando son datos de consulta.
El modo sin Internet permite buscar, reproducir, editar y preparar canciones ya almacenadas localmente.
6. Arquitectura lógica propuesta
La arquitectura debe ser modular, local-first y orientada a conectores. El diseño no obliga a desplegar microservicios por separado: los límites de módulos pueden empezar como librerías/daemons locales y separarse solo cuando exista una razón operativa.
6.1 Capas y responsabilidades
Capa
Tecnología preferente
Responsabilidad
Aplicaciones
Flutter
UI móvil y escritorio, reproducción/controles de usuario, administración de tareas y visualización de biblioteca.
Motor local / media core
Rust
Ingesta, hashing, almacenamiento, metadata, indexación, colas de trabajo, waveform y procesamiento de audio.
Servicios de integración/red
Go cuando aporte valor
Daemon opcional para conectividad LAN, API de sync, descubrimiento de dispositivos o conectores específicos. No duplicar lógica del core.
Catálogo local
SQLite + FTS5 (propuesta)
Índice relacional, búsquedas de texto completo, migraciones y estado de sincronización.
Almacenamiento de medios
Filesystem portable
Archivos originales, derivados, carátulas, proyectos de playlist y exports.
Adaptadores externos
Módulos independientes
YouTube Data API, proveedores autorizados de audio, Mixxx, futuras plataformas DJ y servicios IA.
Capa social futura
Servicio remoto opcional
Perfiles, publicación de playlists, discovery, permisos y notificaciones; no sustituye biblioteca local.

RECOMENDACIÓN DE IMPLEMENTACIÓN
Usar Rust como primera opción para el motor local y el servicio de adquisición/sincronización de archivos. Mantener Go disponible para un servicio de red/control cuando simplifique de forma demostrable el desarrollo. No crear dos servicios que hagan lo mismo solo por incluir ambos lenguajes.

6.2 Contratos entre componentes
La UI se comunica con el motor local mediante una API interna tipada (gRPC o HTTP local, decisión de implementación).
Las tareas largas son asíncronas y tienen ID, estado, porcentaje, cancelación y resultado reproducible.
Los conectores externos no escriben directamente en el catálogo central: envían eventos/comandos validados.
Los archivos de proyecto son versionados y exportables sin depender de clases internas del código.
El motor no depende de que exista un servidor remoto para iniciar.
7. Modelo de biblioteca y persistencia
7.1 Entidades conceptuales
Entidad
Campos/propósito esenciales
Track
track_id estable, content_hash, original_filename, formato, duración, tamaño, sample_rate, canales, origen/procedencia, ruta física resuelta.
TrackMetadata
valores originales, valores normalizados, valores editados, idioma, tags, artwork y procedencia/confianza de cada campo.
Playlist
playlist_id, nombre, descripción, propietario, visibilidad, versión, artwork, fecha de modificación.
PlaylistItem / ExternalReference
playlist_id, track_id o proveedor+ID externo+URL, posición, notas, metadata permitida, fecha de consulta y estado de resolución.
CuePoint
track_id, posición en ms/muestras, tipo, etiqueta, color, beat/bar relacionado, notas.
AnalysisResult
hash del audio, algoritmo/modelo/versión, BPM, tonalidad estimada, beatgrid, loudness, espectro, waveform y fecha.
DerivedAsset
stems, waveform, thumbnails y otras salidas derivadas; nunca sustituyen el audio original.

7.2 Estructura portable sugerida
JuicyCrush/  catalog.sqlite  media/    <hash-prefix>/      <content-hash>/        <original-filename>.<ext>  playlists/    <playlist-id>.jcp.json  metadata/    <track-id>.json  artwork/  analysis/    <track-id>/<analysis-version>/  stems/    <track-id>/<model-version>/  exports/    mixxx/  backups/  config/

La carpeta por hash evita duplicados y permite preservar el nombre de archivo original dentro de una única ubicación canónica. Las playlists guardan IDs/hash y orden, no rutas absolutas. La ruta real se resuelve desde la raíz de biblioteca, lo que facilita mover el conjunto a otro dispositivo.
7.3 Deduplicación y nombres
Deduplicación exacta obligatoria por hash criptográfico del contenido (SHA-256 o BLAKE3, elección final en ADR).
No fusionar automáticamente versiones distintas de una misma canción solo porque compartan título/artista. Un fingerprint acústico puede sugerir equivalencia, pero la decisión será explícita.
Conservar filename original, metadata de origen y nombre mostrado. Las modificaciones de ruta no deben romper referencias.
La exportación a Mixxx puede materializar una vista de archivos mediante hardlink/symlink o copia, según sistema de archivos y permisos.

8. Adquisición de audio y capa YouTube
8.1 Servicio propio de adquisición
El producto contará con un servicio propio de adquisición de audio, separado del adaptador de YouTube. El servicio se ocupa de obtener archivos desde fuentes cuya licencia, API o autorización permita la descarga, o de importar archivos proporcionados por el usuario.
Lenguaje recomendado para el primer motor: Rust, por su integración con el core local, control de recursos y tratamiento de archivos. Go se mantiene como alternativa si el repositorio existente o las necesidades de red favorecen esa elección.
Funciones: adaptadores de fuente, validación de derechos/condiciones, cola, reanudación, checksum, control de formato/calidad, metadata inicial, idempotencia y registro de procedencia.
El servicio no debe contener lógica de descubrimiento de tendencias YouTube ni depender de credenciales YouTube para importar archivos locales.
No debe evadir DRM, controles de acceso, restricciones de descarga ni utilizar endpoints no documentados. Las fuentes deben estar explícitamente permitidas.
LÍMITE ESPECÍFICO DE YOUTUBE
Las políticas oficiales de YouTube API prohíben descargar/importar/respaldar/cachear contenido audiovisual de YouTube o habilitar su reproducción offline sin aprobación previa por escrito. Por tanto, el downloader propio no puede convertir una referencia de YouTube en un archivo local por defecto. La aplicación podrá enlazar y mostrar información de YouTube; la adquisición del audio debe proceder de archivos del usuario o fuentes con autorización de descarga.

8.2 Adaptador oficial de YouTube
Capacidad
Diseño recomendado / límite
Playlists
Usar YouTube Data API para consultar playlists públicas y sus ítems; conservar IDs externos, orden y metadatos que la política permita.
Vídeos y metadata
Consultar título, canal, publicación, miniatura, duración y estadísticas expuestas por la API, cuando estén disponibles.
Tendencias por país
Evaluar `videos.list` con `chart=mostPopular`, `regionCode=PA` y categoría pertinente; la API admite hasta 50 resultados por página/solicitud.
Top 50 musical/global
La API entrega vídeos populares por región/categoría, no garantiza un chart musical oficial ni un ranking global. Usar el resultado regional permitido; para charts musicales globales, integrar una fuente licenciada/autorizada.
Métricas públicas
`viewCount`, `likeCount` y otros campos pueden estar disponibles según el recurso y permisos. Mostrar timestamp de consulta y no presentar la lectura como streaming de métricas.
Serie histórica
No crear series de crecimiento ni métricas derivadas hasta revisar las reglas aplicables y obtener las aprobaciones necesarias. No agregar API Data de canales distintos fuera de las excepciones permitidas.
Analytics del creador
YouTube Analytics API requiere autorización y acceso del propietario del canal para informes detallados de su propio contenido.
Audio offline
No usar la Data API ni un adaptador de descarga para almacenar audio YouTube o ofrecer reproducción offline sin aprobación escrita aplicable.

Las políticas de YouTube restringen la agregación de API Data entre distintos propietarios de contenido. Las estadísticas públicas no autorizadas tienen límites de conservación, y las métricas derivadas/almacenamiento estadístico pueden requerir permisos específicos. Por eso, el producto debe mostrar datos actuales con contexto y usar un proveedor de charts autorizado para rankings globales o históricos cuando la Data API no permita el caso de uso.
9. Análisis musical, DJ prep y Mixxx
9.1 Pipeline de análisis local
Etapa
Salida
Regla
Ingesta
Formato, duración, codec, bitrate, sample rate, canales, tags y hash.
No alterar el archivo fuente.
Análisis musical
BPM/tempo, tonalidad/escala estimada, beatgrid, loudness, waveform y espectro.
Incluir confianza, versión del algoritmo y opción de corrección manual.
Preparación DJ
Hot cues, memory cues, loops/markers, nombres y colores.
Guardar por track ID/hash, con posición estable en ms/muestras.
Stems iniciales
Vocal + instrumental.
Proceso bajo demanda o en segundo plano; archivo original intacto.
Stems futuros
Drums, bass, melody u otras particiones.
Fase posterior por coste computacional, calidad y licencia del modelo.

El análisis debe ejecutarse en segundo plano y competir de forma controlada por CPU/GPU para evitar interrupciones durante la reproducción. Las tareas deben poder pausarse, continuar y mostrar estados. Los resultados se invalidan o recalculan cuando cambia el hash del archivo.
9.2 Integración Mixxx (requisito fundamental)
Primera plataforma objetivo: Mixxx ejecutándose en Linux en la PC de la sesión DJ.
El usuario empareja el teléfono y la PC en la misma red local; la app sincroniza a una carpeta DJ que el usuario elige.
Mixxx se configura para vigilar esa carpeta y subdirectorios. La app genera playlists M3U/M3U8 con rutas válidas para el host.
La exportación permite seleccionar playlist o colección, incluir archivos y mantener los nombres de archivo legibles.
El conector no escribirá directamente en `mixxxdb.sqlite` en la primera iteración. La integración se basa en archivos, carpetas vigiladas y formatos interoperables.
La transferencia de hot cues/beatgrid requiere prueba de compatibilidad. Mixxx puede leer cues/loops desde bibliotecas compatibles como Rekordbox/Serato en escenarios documentados, pero no se debe asumir que un JSON propio se importará automáticamente.
CRITERIO DE INTEGRACIÓN
P0: Mixxx puede encontrar y reproducir los archivos sincronizados y las playlists exportadas conservan el orden. P1: validar intercambio de beatgrid y hot cues con un flujo compatible y pruebas de ida/vuelta, sin corromper la biblioteca de Mixxx.

10. Sincronización y portabilidad
10.1 Modelo recomendado
Cada dispositivo mantiene su propia réplica local de la biblioteca, bajo una raíz configurable. No se presupone que todos los sistemas operativos compartan la misma ruta física ni que un teléfono pueda montar siempre una carpeta remota como unidad local.
Emparejamiento de dispositivos mediante QR/código y confirmación explícita en ambos extremos. Registrar device_id, capacidades, espacio, última sincronización y archivos presentes.
Sincronización de catálogo/playlist/cues primero; transferencia de archivos por hash después.
Modos: automático en Wi-Fi/cargando, manual, solo metadatos, bajo demanda por playlist/canción y “mantener offline en este dispositivo”.
LAN como primera vía por simplicidad y rendimiento; Wi-Fi Direct se evalúa como transporte adicional, no como dependencia del diseño.
Transferencia reanudable, chunking opcional, checksum final, detección de espacio disponible y control de ancho de banda.
Conflictos: no sobrescribir silenciosamente. Conservar versiones o pedir decisión cuando dos dispositivos cambian la misma metadata/cue/playlist.
Una eliminación se representa inicialmente como tombstone sincronizado y solo se ejecuta cuando se cumplen las reglas de retención/confirmación.
10.2 Flujo móvil → Linux → Mixxx
1.  El usuario prepara playlist, metadata y cues en Juicy Crush desde el teléfono.
2.  El usuario selecciona “Enviar a Mixxx” o habilita la sincronización automática de esa playlist.
3.  La PC Linux recibe el manifiesto y solicita solo los archivos que no estén presentes.
4.  El conector prepara la carpeta DJ y genera la playlist M3U/M3U8 con rutas locales.
5.  Mixxx detecta nuevos archivos al vigilar la carpeta (o tras reescaneo si la versión/configuración lo requiere).
6.  El DJ carga las canciones en los decks desde Mixxx. La app no intenta sustituir la mezcla en vivo de Mixxx.
10.3 Riesgos de plataforma
Android, iOS, Windows y Linux tienen permisos, restricciones de trabajo en segundo plano y capacidades de red distintas. La interfaz debe mostrar claramente cuándo una tarea está en cola, cuándo el sistema operativo la ha pausado y qué acción permite reanudarla. La sincronización no dependerá de que iOS/Android mantengan un proceso ilimitado activo.
11. Playlists, comunidad y publicación
11.1 Formato portátil de playlist
Se propone un manifiesto `.jcp.json` versionado, con IDs estables, orden, metadatos editoriales, referencias externas y cues cuando corresponda. El manifiesto no contiene el audio. Puede viajar solo o dentro de un paquete con audio autorizado.
{  "format": "juicy-crush-playlist",  "version": 1,  "playlist_id": "uuid",  "title": "Mi set",  "items": [    { "track_id": "uuid", "content_hash": "...", "position": 0 }  ]}

11.2 Compartir / publicar
P0: exportar e importar playlist portable por archivo, QR o enlace a un archivo de manifiesto.
P2: publicar playlist en un perfil o espacio comunitario, con visibilidad privada, no listada o pública.
Las playlists compartidas no distribuyen audio por defecto; solo el manifiesto, artwork y metadatos permitidos.
El destinatario ve qué canciones existen localmente y cuáles están pendientes/no disponibles.
Solo se incluirán archivos de audio en paquetes compartidos cuando el usuario declare/disponga de los derechos correspondientes.
12. Inteligencia artificial y MCP
12.1 Casos de uso
Consultar la biblioteca: “encuentra tracks entre 118–124 BPM en tonalidad compatible con esta canción”.
Asistir en organización: sugerir género, etiquetas, artista/álbum y detección de posibles duplicados.
Crear playlists a partir de criterios de energía, BPM, tonalidad, género, época o mood.
Analizar evolución de popularidad con fuentes y timestamps verificables.
Generar resúmenes de una colección y explicar por qué se recomienda una canción.
Preparar una playlist para un set DJ, sin cambiar el orden final ni publicar nada sin aprobación.
12.2 MCP y permisos
Clase de herramienta
Permiso esperado
Lectura
Buscar, listar tracks/playlists, leer metadata, consultar análisis y estados de sync.
Análisis
Solicitar BPM/key/stems, evaluar compatibilidad y generar sugerencias; puede consumir recursos.
Escritura reversible
Editar metadata, añadir tags, mover tracks entre playlists; requiere confirmación o permiso explícito por sesión.
Acciones destructivas/sociales
Eliminar audio, sobrescribir archivos, publicar playlist o compartir audio; requiere confirmación individual reforzada.

El servidor MCP será una interfaz de acceso, no la fuente de verdad. Se recomienda comenzar con herramientas de solo lectura y acciones de escritura limitadas. Los modelos pueden ser reemplazados y el producto no debe acoplar su lógica a un proveedor de IA.
13. Rediseño integral de interfaz y experiencia
La interfaz actual se considera una deuda de producto y debe evaluarse como un rediseño completo. La referencia de experiencia es la familiaridad, jerarquía visual y fluidez de YouTube Music: portadas grandes, listas densas y legibles, navegación clara, mini-reproductor persistente y pantalla “Ahora suena”. Juicy Crush debe tener identidad propia y no copiar logos, recursos, tipografías o pantallas de marca de terceros.
13.1 Arquitectura de navegación
Destino principal
Contenido
Inicio
Continuar escuchando, añadidos recientes, playlists fijadas, actividad local, tareas pendientes y atajos DJ.
Explorar
Tendencias Panamá/global, listas editoriales, música nueva, referencias YouTube y fuentes conectadas.
Biblioteca
Canciones, artistas, álbumes, géneros, playlists, carpetas, descargas/importaciones y contenido offline.
Buscar
Búsqueda universal con filtros Local / Playlist / YouTube / Todo y resultados agrupados.
Reproductor
Mini-player persistente; pantalla completa con carátula, controles, cola y acceso al modo DJ.
Preparación DJ
Waveform, BPM, tonalidad, beatgrid, hot cues, loops, marcadores, stems y exportación a Mixxx.
Sincronización
Dispositivos emparejados, actividad, progreso, elementos fijados, espacio y conflictos.
Compartir
Playlists exportadas, recibidas, publicadas y colecciones comunitarias en fase futura.

13.2 Pantallas y componentes clave
Pantalla
Diseño y comportamiento
Home
Hero con playlist/continuar; carruseles horizontales de portadas; secciones “Escuchado recientemente”, “Tu biblioteca”, “Preparar para DJ” y tareas.
Search
Campo prominente, historial, sugerencias, filtros de ámbito; resultados agrupados por canción, playlist, artista y vídeo externo.
Library
Tabs o chips: Canciones / Playlists / Álbumes / Artistas / Géneros; filtros, ordenar, selección múltiple y acciones masivas.
Playlist detail
Portada, título/autor, conteo y duración, botones principales, lista numerada, reordenamiento, compartir/exportar y “Enviar a Mixxx”.
Now Playing
Artwork dominante, título/artista, scrubber, controles, cola, salida/dispositivo; waveform opcional al activar DJ mode.
Track detail/editor
Metadata original vs editada, artwork, archivo/calidad, tags, notas, fuentes, BPM/key y acceso a marcadores.
DJ Prep
Waveform ampliada, beatgrid, zoom, BPM/key, botones hot cue codificados por color, loop y panel de análisis.
Import Center
Cola de adquisiciones/importación, fuente, progreso, duplicados detectados, metadata y tareas de análisis/stems.
Sync Center
Tarjetas por dispositivo, conectividad, última sincronización, progreso, contenido pendiente y conflictos.
YouTube Explore
Charts regionales/globales con etiqueta de fuente y última consulta; abrir el vídeo/playlist en contexto autorizado.
AI workspace
Panel conversacional contextual, resultados verificables, acciones propuestas y vista previa antes de ejecutar.

13.3 Distribución por dispositivo
Móvil: navegación inferior (Inicio, Explorar, Biblioteca, Buscar), mini-player sobre la navegación y reproductor a pantalla completa. Los controles DJ avanzados no deben saturar la experiencia de escucha cotidiana; se accede a ellos desde “Preparar DJ”.
Escritorio Linux: navegación lateral persistente, contenido central y panel derecho opcional para cola/reproductor. En modo DJ, el panel de waveform y marcadores ocupa el área principal y las tareas/sync quedan en segundo plano. Debe funcionar bien con teclado, mouse y pantallas anchas.
13.4 Sistema visual
Tema oscuro como opción inicial recomendada, con soporte de tema claro y respeto por la preferencia del sistema.
Jerarquía basada en portadas, tipografía legible y listas compactas; evitar paneles excesivamente vacíos o tarjetas repetitivas.
Un solo color de acento propio para acciones primarias; colores consistentes para cues y estados de tarea.
Microinteracciones breves, transiciones discretas y feedback inmediato al añadir canción, guardar cue o iniciar sync.
Player persistente siempre accesible; controles críticos de reproducción nunca escondidos en menús profundos.
Listas virtualizadas/paginadas para 100.000 canciones; skeleton/loading states para cargas iniciales y estados vacíos explicativos.
13.5 Wireframes de referencia (estructura, no arte final)
Zona
Móvil
Escritorio Linux
Navegación
Barra inferior: Inicio, Explorar, Biblioteca y Buscar.
Sidebar persistente: Inicio, Explorar, Biblioteca, Playlists, Preparación DJ, Mixxx y Sincronización.
Contenido
Una columna vertical con hero/playlist, carruseles de portadas y listas compactas.
Área central amplia con tablas/listas, filtros, selección múltiple y paneles configurables.
Reproductor
Mini-player fijo sobre la navegación; al tocarlo abre Now Playing a pantalla completa.
Panel inferior o lateral persistente con artwork, scrubber, controles y cola.
DJ mode
Pantalla dedicada con waveform táctil, zoom, BPM/key y cues grandes.
Vista de preparación con waveform amplia, beatgrid, hot cues, stems y acciones rápidas.
Conectividad
Sync Center simplificado: dispositivos, progreso, errores y botón Enviar a Mixxx.
Panel de dispositivos, carpeta de destino, logs del conector y estado de Mixxx.

14. Gobierno de agentes y reglas para AGENTS.md
El objetivo de esta sección es convertir la misión y los invariantes en instrucciones persistentes para agentes de programación. AGENTS.md/CLAUDE.md u otros archivos equivalentes no deben introducir objetivos nuevos ni contradecir esta línea base.
14.1 Reglas que deben quedar en AGENTS.md
Misión única: mantener una biblioteca musical local, persistente, portable y offline-first, con preparación DJ y Mixxx como primera integración.
Las playlists contienen referencias; no duplican audios. El hash del contenido identifica la copia canónica.
YouTube es un adaptador de descubrimiento/metadatos/tendencias; no es el origen autorizado de archivos offline salvo permiso escrito aplicable.
El servicio de adquisición descarga solo fuentes autorizadas y nunca evade DRM, autenticación, controles técnicos o endpoints no documentados.
Flutter es la UI; Rust es el core preferente. Go se añade solo cuando exista una responsabilidad separada y una ventaja demostrable.
Preservar archivos originales y tags; toda escritura destructiva requiere intención explícita y verificación.
Las funciones offline no pueden depender de backend remoto, YouTube o IA.
Mixxx se integra inicialmente por carpeta vigilada y playlists portables; no modificar la base SQLite de Mixxx directamente sin ADR, tests y estrategia de rollback.
No eliminar ni reescribir módulos existentes sin inventario, tests y evidencia de que no sirven al objetivo.
Toda tarea debe incluir tests, migraciones, documentación y validación visual en UI si cambia interfaz.
La IA puede sugerir; no puede publicar, eliminar, sobrescribir ni distribuir audio sin permiso del usuario.
Toda ambigüedad se registra como pregunta/ADR; el agente no inventa alcance ni cambia la misión.
14.2 Procedimiento obligatorio antes de modificar el repositorio
1.  Inspeccionar árbol del repositorio, README, AGENTS.md, dependencias, CI, módulos y tests.
2.  Construir un mapa “existente / funciona / incompleto / obsoleto / desconocido”. No asumir que algo está roto por una UI deficiente.
3.  Identificar los componentes sólidos que deben preservarse y sus contratos públicos.
4.  Comparar el estado actual con los requisitos FR/NFR de este documento y elaborar una matriz de brechas.
5.  Proponer cambios por lotes pequeños, con alcance, archivos afectados, riesgos, plan de prueba y rollback.
6.  Actualizar la documentación de arquitectura/ADRs antes o junto con cambios que alteren contratos.
7.  No realizar refactor masivo, cambio de stack o sustitución de librerías sin justificación y aprobación.
14.3 Estructura documental sugerida
AGENTS.mddocs/  product/    JUICY_CRUSH_REQUIREMENTS.md    UX_GUIDELINES.md    ROADMAP.md  architecture/    SYSTEM_OVERVIEW.md    DATA_MODEL.md    SYNC_DESIGN.md    MIXxx_CONNECTOR.md    ADR/  operations/    TEST_MATRIX.md    RELEASE_CHECKLIST.md

IMPORTANTE
Este documento propone gobernar AGENTS.md y la arquitectura, pero no demuestra que el repositorio actual ya tenga o necesite esos archivos exactos. Primero debe auditarse el repositorio real y luego integrarse la línea base sin borrar instrucciones válidas.

15. Fases de implementación y validación
Fase
Entregables
Salida verificable
0 — Auditoría
Inventario del repo, mapa de arquitectura, tests, componentes sólidos, brechas y plan incremental.
No se ha perdido funcionalidad existente; se conoce el punto de partida.
1 — Biblioteca núcleo
Importación local/autorizada, catalogación, deduplicación, playlists-manifiesto, búsqueda, edición manual y reproductor.
Biblioteca offline usable y portable; archivos idénticos no se duplican.
2 — Preparación DJ
Waveform, BPM, tonalidad, beatgrid, cues y tareas de análisis.
Playlist de DJ preparada desde móvil/escritorio.
3 — Mixxx
Daemon/conector Linux, carpeta vigilada, exportación M3U/M3U8, envío desde móvil.
Mixxx carga desde la carpeta sincronizada y reproduce los tracks.
4 — Sync robusto
Pairing, sync incremental, transferencia reanudable, conflictos, pin offline.
Dos o más dispositivos mantienen réplicas coherentes.
5 — YouTube discovery
Playlists, búsquedas, métricas públicas permitidas, charts regionales/globales.
Descubrimiento enlazado sin mezclar audio YouTube con vault local.
6 — IA / stems / comunidad
Vocal/instrumental, MCP, sugerencias, perfiles, playlists públicas y social.
Automatización supervisada y publicación segura.

15.1 Definition of Done por cambio
Requisito/ID relacionado en commit o PR.
Pruebas automatizadas correspondientes (unitarias, integración y regresión).
Migraciones versionadas cuando cambie el catálogo o manifiestos.
Prueba offline cuando afecte funciones del núcleo.
Prueba de transferencia/integridad cuando afecte audio o sincronización.
Capturas o revisión visual cuando se cambie UI.
Documentación y ADR actualizados cuando cambie un contrato o decisión técnica.
16. Decisiones pendientes
La siguiente lista no bloquea la dirección de producto, pero requiere resolverse antes de cerrar una especificación ejecutable y estimaciones de ingeniería:
ID
Decisión
Recomendación inicial
D-01
Plataformas objetivo y orden de soporte
Android + Linux primero; luego Windows/iOS según la madurez del core y restricciones del sistema.
D-02
Formatos de audio de primera versión
MP3, WAV, FLAC, M4A/AAC, OGG y AIFF sujetos a codecs disponibles y pruebas con Mixxx.
D-03
Política de calidad y conversión
Conservar original; no transcodificar salvo exportación explícita. Preferir fuente de mayor calidad legalmente disponible.
D-04
Servicio de adquisición
Rust-first; definir lista de fuentes/proveedores y modelo de derechos por fuente.
D-05
Top 50 / rankings
Usar `mostPopular` para charts regionales permitidos; contratar/seleccionar una fuente autorizada para rankings globales y métricas históricas.
D-06
Sincronización
LAN como camino inicial; concretar pairing, conflicto y qué se sincroniza automáticamente.
D-07
Compartición comunitaria
Definir si la capa social será autoalojada, gestionada o solo archivos/enlaces en la primera entrega.
D-08
Cuenta y autenticación
Definir si el núcleo es sin cuenta y si la cuenta solo se exige para cloud/social.
D-09
Stems
Elegir motor/modelo/licencia y mínimo de hardware; estimar tiempo de procesamiento y espacio.
D-10
Mixxx cues
Probar un flujo real de exportación/importación antes de prometer interoperabilidad completa de hot cues.
D-11
MCP
Definir si el servidor corre local en la PC principal, en cada dispositivo o en un host de biblioteca.
D-12
Capacidad y equipo de referencia
Definir CPU/RAM/disco del ensayo de 100k tracks y métricas P95 oficiales.

17. Referencias técnicas y normativas
Las siguientes fuentes respaldan restricciones y capacidades externas citadas en este documento. Deben revisarse nuevamente durante la implementación porque las APIs, políticas y versiones de software cambian.
[1] YouTube API Services — Developer Policies (consultado 06-12-2026). https://developers.google.com/youtube/terms/developer-policies
Restricciones de descarga, almacenamiento, offline playback y conservación/actualización de API Data.
[2] YouTube Data API — videos.list. https://developers.google.com/youtube/data/reference/rest/v3/videos/list
`chart=mostPopular`, `regionCode`, categorías y máximo de 50 resultados.
[3] YouTube Data API — playlistItems.list. https://developers.google.com/youtube/data/reference/rest/v3/playlistItems/list
Consulta de elementos de playlists públicas, paginación y metadatos.
[4] YouTube Data API — Video resource. https://developers.google.com/youtube/data/reference/rest/v3/videos
Campos del recurso Video, incluidos datos de estadísticas disponibles.
[5] YouTube Analytics API — Channel Reports. https://developers.google.com/youtube/analytics/channel_reports
Informes de analítica para canales con autorización/propiedad correspondiente.
[6] YouTube Data API — Quota Calculator. https://developers.google.com/youtube/data/determine_quota_cost
Cuotas y coste de solicitudes.
[7] Mixxx 2.5 Manual — The Mixxx Library. https://manual.mixxx.org/2.5/en/chapters/library
Biblioteca, carpetas vigiladas, playlists exportables, análisis y bibliotecas externas.
[8] Mixxx 2.5 Manual — Rekordbox/Serato integration (sección dentro de Library). https://manual.mixxx.org/2.5/en/chapters/library
Compatibilidad documentada de beatgrids, hot cues, memory cues y loops en determinados flujos de importación.
Conclusión y directriz de ejecución
DECISIÓN CENTRAL
Juicy Crush será una biblioteca musical local, persistente, portable y deduplicada; un reproductor y entorno de preparación DJ cuyo primer conector será Mixxx; y, sobre esa base, una capa de descubrimiento con YouTube, intercambio de playlists e inteligencia artificial.

Pilar
Regla que debe permanecer estable
Biblioteca
Los archivos originales se conservan una sola vez; las playlists son manifiestos ordenados de referencias.
Offline-first
Buscar, reproducir, editar y preparar música local no depende de nube, YouTube ni IA.
Conectores
La adquisición autorizada, YouTube, Mixxx y MCP son módulos desacoplados; ninguno redefine el núcleo.
Gobierno de cambios
Primero auditar y reutilizar lo que funciona; después cerrar brechas con cambios pequeños, pruebas y ADRs.

Primer paso de ingeniería
Antes de modificar AGENTS.md o reescribir pantallas, el agente debe inspeccionar el repositorio real, documentar qué existe y qué funciona, levantar una matriz de brechas contra FR/NFR y presentar una propuesta incremental. La primera entrega técnica debe ser esa auditoría, no una reescritura.
CRITERIO DE ÉXITO
El producto habrá encontrado su dirección cuando el usuario pueda importar una canción una sola vez, encontrarla globalmente, crear varias playlists sin duplicarla, escucharla offline, prepararla desde el teléfono y cargarla en Mixxx desde la PC Linux.

