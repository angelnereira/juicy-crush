# Brechas de UI frente a la referencia de YouTube Music

Fecha: 2026-12-09. Fuente de la referencia: `docs/REFERENCIA_VISUAL_YTMUSIC_2026-11-29.md`
(descripción de las 5 capturas aportadas por el usuario). Las capturas originales
**no están en esta sesión**; para una comparación píxel a píxel hay que
volver a subirlas. Esta auditoría se hizo renderizando las pantallas reales:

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
| 7 | Búsqueda | «Recent searches» con miniaturas e historial | Encabezado y texto de vacío | Poblar con búsquedas/pistas recientes con carátula |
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

**Límite:** las capturas originales del usuario no están disponibles en esta
sesión. La comparación se hizo contra su descripción documentada; para exigir
«casi exactamente igual» a nivel de píxel hay que volver a adjuntarlas.
