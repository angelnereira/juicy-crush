# Brechas de UI frente a la referencia de YouTube Music

Fecha: 2026-12-09 (actualizada con las capturas reales adjuntadas).
Fuentes: `docs/auditoria-v0.1/UI_REFERENCIA_2026-12-09.md` (transcripción exacta
de las 8 capturas reales, manda sobre la descripción anterior) y
`docs/REFERENCIA_VISUAL_YTMUSIC_2026-11-29.md`. Esta auditoría se hizo
renderizando las pantallas reales:

```bash
cd app && flutter test --update-goldens test/captures/captures_test.dart
```

PNG resultantes en `app/test/captures/capturas/`: `01_home`, `02_search`,
`03_library`, `04_settings`, `05_home_miniplayer`, `06_now_playing`.

## Estado del arnés (ya corregido)

- Se cargan las fuentes Roboto reales del SDK y MaterialIcons: sin el peso
  500/600 el texto `w500` no se pintaba y parecía que faltaban etiquetas.
- Se aplica `AmbientBackground` como en `main.dart`: sin él el fondo era blanco.
- Se aíslan `flutter_secure_storage` y `path_provider` y `baseUrl=''`: sin
  eso la prueba se colgaba 10 minutos esperando HTTP real.
- Datos sembrados: 3 playlists y 17 pistas en `SharedPreferences`.

## Matriz de brechas

| # | Pantalla | Referencia | Estado real (captura) | Brecha |
|---|----------|-----------|----------------------|--------|
| 1 | Inicio | Cabecera «Music» con notificación con badge y avatar | Círculo play + «Music» + refresh | Falta badge y avatar |
| 2 | Inicio | Chips: Podcasts / Energize / Relax / Feel good / Party | Energize / Relax / Feel good / Party / Workout, el 5º cortado | Añadir Podcasts y asegurar scroll sin corte |
| 3 | Inicio | «Quick picks» con conteo de reproducciones (46M, 38K…) | «Song mixes» con título y «Mix para ti», sin conteo | Mostrar `view_count` formateado |
| 4 | Inicio | Portadas coloridas dominando cada tarjeta y Speed dial | Tarjetas totalmente oscuras, sin carátula | `JuicyArtwork` sin URL no pinta nada en las tarjetas grandes; hace falta placeholder con color |
| 5 | Inicio | Mini-player persistente sobre la nav | Sólo aparece si hay pista seleccionada (`05_home_miniplayer` sí lo muestra) | Decisión previa: oculto sin pista. Mantener, pero asegurar que con pista sea idéntico |
| 6 | Búsqueda | «Type to search» + micrófono + botón de filtros | Campo sin placeholder visible, con flecha atrás + micro | Falta placeholder legible y botón de filtros |
| 7 | Búsqueda | «Recent searches» con miniaturas e historial | «Tendencias y tops» con listas públicas reales (frecuencia, fecha, `source_id`); se retiró el historial que se escribía al reproducir | Cambio intencional 2026-12-11: la etiqueta anterior era engañosa; no se inventan búsquedas |
| 8 | Búsqueda | Fila «New music videos» con tarjetas | Encabezado y sección vacía | Poblar desde biblioteca local cuando no hay red |
| 9 | Búsqueda | Categorías New releases / Charts / Moods & genres | 3 tarjetas, la tercera cortada | Ajustar ancho/scroll para que no se corte |
| 10 | Biblioteca | Chips legibles sobre fondo oscuro | Chips blancos con texto gris clarísimo: contraste malo | Corregir colores de `ChoiceChip` |
| 11 | Reproductor | Arte a sangre completa con degradado derivado de la portada | Carátula en tarjeta redondeada con logo | Rediseñar a sangre completa |
| 12 | Reproductor | Barra superior: chevron abajo, auriculares, cast, menú | «Ahora suena» + menú | Añadir los 4 iconos |
| 13 | Reproductor | Título grande con chevron y artista | Título y artista sin chevron | Añadir chevron de detalles |
| 14 | Reproductor | Transporte shuffle / anterior / play grande / siguiente / repeat | No visible en el primer viewport (espectro y estado ocupan) | Subir el transporte y hacerlo protagonista |
| 15 | Reproductor | Cola «Peli De Terror Mix» + chips de modo + lista reordenable | Espectro RGB y chips de BPM/duración | Añadir sección de cola, chips de modo y lista |
| 16 | Reproductor alternativo | Chips like / dislike / Lyrics / comentarios / guardar con cifras | Chips de estado, BPM, duración | Añadir métricas de primera clase con fecha de consulta |
| 17 | Novedades | Página propia: back, título grande, tarjeta destacada, carrusel «Albums & singles», mini-player | Sólo un acceso desde Búsqueda | Falta pantalla/sección dedicada |

## Criterios de salida

- `flutter analyze` limpio y `flutter test` en verde (161 tests + capturas).
- Regenerar capturas y revisarlas: ninguna tarjeta grande sin carátula, ningún
  texto invisible, ningún chip con contraste deficiente.
- Sin colores literales en widgets nuevos (`test/design/no_literals_test.dart`).
- Sin exponer ajustes técnicos de servidor/red al usuario.
- Sin descarga de audio desde YouTube: la retirada (ADR-00Y) sigue vigente.

## Cierre (2026-12-09)

Trabajo ejecutado por cuatro escuadras en paralelo con archivos disjuntos, más
la pantalla nueva de Novedades:

| # | Estado |
|---|--------|
| 1-5 | **Corregido**: avatar + badge, Podcasts, «Quick picks» con reproducciones, carátulas con degradado, Speed dial con títulos, mini-player verificado |
| 6-9 | **Corregido**: placeholder, filtros, recientes con miniatura, «New music videos» poblado desde la biblioteca local, categorías completas |
| 10 | **Corregido**: chips oscuros con contraste alto |
| 11-16 | **Corregido**: `NowPlayingHero` a sangre completa, barra superior con 4 iconos, transporte protagonista, métricas/Lyrics/guardar con procedencia honesta, cola con chips de modo |
| 17 | **Corregido**: pantalla `NewReleasesScreen` con título en dos líneas, tarjeta destacada, carrusel «Albums & singles», badge `E`, mini-player y navegación inferior |

Verificación final: `flutter analyze` limpio, **173/173 tests Flutter** y
8 PNG regenerados. Las capturas se revisaron una por una; no quedan tarjetas
grandes vacías, textos invisibles ni chips de bajo contraste.

**Actualización 2026-12-09:** el usuario adjuntó las capturas reales (7 de
pantallas + 1 del modal de opciones). La transcripción está en
`UI_REFERENCIA_2026-12-09.md`; el trabajo de ajuste se ejecuta en escuadras
paralelas y se consolida al final de la ronda.

## Cierre de la ronda con capturas reales (2026-12-09)

El usuario adjuntó 7 capturas de pantalla + 1 del modal de opciones. La
transcripción exacta está en `UI_REFERENCIA_2026-12-09.md`. Se ejecutó en
escuadras paralelas con archivos disjuntos:

- **Armazón**: nav de 3 destinos (`Home`/`Search`/`Library`, bookmark), ajustes
  por avatar, mini-player gris con cast y pausa plana, y `main.dart` usando
  `initJuicyAudioService()` (`androidStopForegroundOnPause: false`).
- **Inicio**: círculo rojo + Music, campana con badge, sparkle, avatar, chips,
  «Song mixes» con «Play all» contorneado y **lista vertical** de pistas con
  carátulas, badges ✓/E, reproducciones y menú; «Forgotten favorites» y
  «Covers and remixes».
- **Búsqueda**: filtro separado, tiles de recientes, consultas con historial y
  `↗`, categorías pequeñas, «New music videos» con chevron.
- **Biblioteca**: cabecera con historial/lupa/sparkle/avatar, «Recent activity»
  con chevron, «New» blanco, subtítulos con propietario y conteos, detalle de
  playlist por ruta.
- **Detalle de playlist**: collage de dos carátulas, metadatos, botones
  circulares, «Add a song»/«Refine», lista de pistas, mini-player y nav.
- **Reproductor**: fondo granate derivado de la portada, carátula cuadrada
  centrada, pill de auriculares/vídeo, chips like/dislike/Lyrics/comentarios/
  Save, transporte blanco grande, «Destiny Mix» y cola con chips de modo.

### Requisitos de audio añadidos en la misma ronda

- **Reproducción**: `playing` sólo con confirmación del stream real de
  `just_audio`, generaciones/cancelaciones protegidas en saltos, pausa y
  reanudación sin re-resolver ni usar red, `requestPlayback()` en
  `selected_track.dart` y sesión nativa estable con la app minimizada.
- **Estado de persistencia local**: `LocalTrackStatus {missing, importing,
  available}` en Drift con stream de cambios, fachada en `LocalLibrary` y
  `LocalStatusChip` visible en Inicio, Biblioteca, Reproductor y modal.
- **Modal de opciones**: hoja inferior según la captura 8, con «Editar
  metadata», «Editar etiquetas», «Exportar audio», «Importar audio» (grants,
  sin YouTube), me gusta persistente, acciones de cola reales y borrado con
  confirmación reforzada que no toca el archivo.

**Validación final de la ronda de capsulillas:** `flutter analyze` limpio,
**224/224 tests Flutter**, **98 Rust**, 9 PNG regenerados, 11 guardas
estáticas + 4 guardas `chip_rail_guard_test.dart` + 3 pruebas
`chip_rail_test.dart`. Cero `Wrap`/`runSpacing` en pantallas principales.

## Patrón único de capsulillas (2026-12-09)

El usuario detectó un defecto **recurrente**: los grupos de chips se envuelven
en varias filas con `Wrap`, quedan desalineados, truncan texto y generan ruido
visual. Solución estructural, no parche por pantalla:

- **`app/lib/widgets/juicy_chip_rail.dart`**: `JuicyChipRail` = una sola fila
  de altura fija, `SingleChildScrollView` horizontal, `ScrollBehavior` base
  (barra invisible), separación uniforme por tokens y `JuicyRailItem` para
  normalizar altura.
- Regla de producto: **si no caben, se deslizan lateralmente; si un botón no
  aporta, se quita**. Nunca `Wrap`/`runSpacing` en pantallas principales.
- Migración de todos los grupos: métricas del reproductor (Me gusta, Lyrics,
  comentarios, Save), preparación DJ, modos de cola, chips de ánimo del Inicio,
  pestañas de Biblioteca, etiquetas de Búsqueda, edición de tags del modal,
  panel de filtros y detalle de playlist. El `LocalStatusChip` sale de la línea
  de metadatos y pasa a un espacio fijo alineado.
- **Guardas**: `app/test/widgets/chip_rail_test.dart` (3 pruebas de
  comportamiento) y `chip_rail_guard_test.dart` (4 guardas estáticas que
  prohíben `Wrap` en pantallas principales y exigen `JuicyChipRail`).

## Punto de estado persistente (2026-12-09)

Indicador mínimo del **archivo de audio** de una pista:
`app/lib/widgets/local_status_dot.dart` (`LocalStatusDot`, también `fromFacts`).

- **Regla**: un dot por pista y en TODAS las superficies donde aparece una
  canción: Inicio y sus tarjetas, Biblioteca, Búsqueda, Reproductor, detalle de
  playlist, Novedades y modal de opciones. Excepción justificada:
  `now_playing_hero.dart` no lista pistas ni conoce el estado; pinta la carátula
  de la pista actual y expone el slot `status`, que la pantalla rellena con el dot.
- **Tres estados**: gris «Sin descargar» (`outlineVariant`), ámbar/terciario
  «Importando…» (`tertiary`), violeta/primario «En el dispositivo» (`primary`).
  Sin colores literales (todo del `ColorScheme`), sin `Wrap` ni animaciones;
  diámetro por defecto = unidad de rejilla (`JuicyMetrics.grid`); semántica
  «Estado del archivo de audio: …» y tooltip con la misma etiqueta.
- **Guardas**: `app/test/widgets/local_status_dot_test.dart` (6 pruebas de
  widget/literales), `app/test/widgets/status_dot_guard_test.dart` (3 guardas
  estáticas sobre las 9 superficies) y la prueba «Punto de estado persistente»
  en `app/test/captures/ui_guard_test.dart` (exige el dot en el reproductor y
  prohíbe `Color(0x` y `Wrap(` en el componente).
- **Integración en curso**: las escuadras están añadiendo el dot ahora; las
  guardas pueden fallar temporalmente hasta que todas las superficies lo usen.
  ADR-00Y sigue vigente: `importing` es importación autorizada de archivos del
  usuario, no descarga de audio desde YouTube.

## Cierre de la ronda Music Lake / dot (2026-12-09)

- **`LocalStatusDot`** en las 9 superficies, con hueco fijo y alineado, tres
  estados derivados de `LocalTrackStatusFacts` y refresco por `statusChanges`.
  Sin tooltip en filas con pulsación larga para no robar el gesto. Se retiraron
  el `LocalStatusChip` y el chip «Descargada» de las filas allí donde el dot ya
  daba la información: menos ruido, mismo significado.
- **Music Lake**: `src/music_lake.rs` (dedup SHA-256, `place()` idempotente,
  referencias por Track ID, `GET /library/lake`, import cableada) y
  `app/lib/music_lake.dart` + reconciliación idempotente en Drift.
- **Búsqueda por metadata**: `searchMetadata` sobre FTS5 con `highlight()`,
  `field_effective(lyrics)` y plegado de diacríticos; grupo «Metadata local»
  en Búsqueda, sin migrar el esquema.
- **ADR-00W** y decisiones `D-LAKE-01..04` registradas.

**Validación:** `flutter analyze` limpio, **246/246 tests Flutter**,
**102 Rust**, 9 capturas regeneradas y guardas de dot/chips en verde.

**Migración a Music Lake (`D-LAKE-05`)**: pasó de pendiente en ADR-00W a **autorizada/ejecutable** (`APROBADO_HUMANO 2026-12-09`); journal de rollback en `.juicy-crush/lake-migration-rollback.json` y copia de seguridad en `.juicy-crush/migration-backup/`; resultados de la ejecución por el coordinador.

## Ejecución de la migración Music Lake (2026-12-09)

97 MP3 → 92 contenidos únicos en `/mixes/MusicLake`, 5 duplicados evitados,
92 referencias por Track ID, 34 manifiestos reescritos a rutas canónicas
relativas, 97 originales en `.juicy-crush/migration-backup/` y journal en
`.juicy-crush/lake-migration-rollback.json`. Idempotencia y rollback real
verificados. Estado final: migrado.
