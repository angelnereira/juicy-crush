# F1 · 03 — Sistema de diseño y especificación de pantallas (2026-12-01)

Agente 3 (Diseño UI/Interacción). **Sin código**: única salida escrita este archivo.
Entradas: `docs/f0/03-ui-diseno.md` (auditoría propia, `F0:§`), `docs/f0/PROYECTO.md:27-36`
(alcance F1), contratos de los informes F0 02/04/08/10 y código verificado hoy.
`source_ids` = `ruta:línea`. Leyenda: **H**=hecho leído, **I**=inferencia, **R**=regla propuesta.

## 0. Principios (R)

1. **Una intención por pantalla**: 4 destinos fijos; «Ahora suena» deja de ser destino y pasa a hoja
   (F0:12; `main.dart:251-270`). La sesión de audio **permanece montada** aunque cambie el destino,
   porque `dispose()` de la pantalla actual desadjunta el handler y detiene la reproducción
   (`now_playing_screen.dart:153-168`; `docs/f0/10-estado-errores-nav.md:35`).
2. **Cero literales de diseño en código escrito a mano**: una única fuente `design/tokens.json`
   genera `app/lib/theme/tokens.g.dart` y `web/tokens.css` (salidas generadas, no editables). En el
   código sólo se leen tokens: `context.colors/type/metrics/motion` (`theme.dart:225-239`). Hoy los
   tokens viven en `theme.dart:4-139` y no hay fichero generado (H; F0:25-29).
3. **Dato denso sin ruido**: máximo 2 acciones por fila y 1 acción primaria por pantalla (K8,
   `docs/f0/PROYECTO.md:23`); el desbordaje va a un menú, nunca a más botones visibles.
4. **Procedencia visible**: todo valor editado muestra origen (`manual | archivo | analizado | online`),
   confianza y fecha; lo manual nunca se sobrescribe (`docs/f0/04-datos.md:255-275`).
5. **El colour no es el único canal**: naranja y tonos Camelot siempre acompañados de texto/forma.

## 1. Sistema de tokens

### 1.1 Color (R)

| Token | Rol permitido | Origen | Prohibido |
|---|---|---|---|
| `color.primary` / `onPrimary` (violeta) | selección de nav, foco, único botón primario, vínculo activo | `ColorScheme.fromSeed(seed: tokens.seed.violet, brightness: dark)`; semilla canónica `0xFF6750A4` ya presente (`theme.dart:6,146-155`) | acento de progreso |
| `color.surface*` / `onSurface*` / `outline*` | superficies, texto y bordes; pares semánticos M3 (`theme.dart:152-176`) | esquema generado | RGB arbitrario |
| `accent.play` | **reproducción**: cabezal y progreso de pista en mini-player y reproductor | derivado naranja del mismo JSON, con par `onAccent` AA | nav, CTA, chips |
| `accent.progress` | **progreso** de cola de trabajos (determinado «n de m») | ídem | botones |
| `accent.confidence` | **confianza**: sólo cuando `confidence < 0.8` (umbral del motor, `docs/f0/04-datos.md:270`) | ídem | datos manuales |
| `accent.alert` | **alerta**: banners inline de aviso/error y su barra lateral | ídem; `error` M3 queda para confirmaciones destructivas | estado normal |
| `camelot.tone.1A … 12B` | punto/subrayado de 4 dp junto a la etiqueta textual | 12 tonos generados por rotación HSL desde la semilla, **nunca** literales en widgets | portar información sin texto |

**Regla de oro del naranja (R)**: 4 usos allowlisted (`play`, `progress`, `confidence`, `alert`); 0 usos en
navegación, botones primarios, chips BPM/key/energía, etiquetas, cues A–D ni tonos Camelot.
Hoy no existe token naranja (F0:27; `theme.dart:4-13`), por lo que es adición de marca → objeción O1.

### 1.2 Geometría, tipografía y movimiento (R)

| Grupo | Tokens F1 | Estado F0 / evidencia |
|---|---|---|
| Grilla y tamaños | `space.0/1/2/3/4/5/6` = **0/8/16/24/32/40/48** dp; `radius.s/m/l` = 8/16/24; `touch.min` = **48**; `miniplayer.h` = **72** (incluye inset); `row.h` = 72; `chip.h` = 32 con área táctil 48 (`MaterialTapTargetSize.padded`) | grilla actual 4 (`theme.dart:81`), espaciadores 10/14 fuera de grilla (`library_screen.dart:2166,2208`), mini-player ≥120 (F0:12) |
| Tipografía | **Una sola familia**: `Roboto` por token `type.family` (sin assets; `app/pubspec.yaml:86-93` tiene `fonts:` comentado). Escala única por roles `display/headline/title/body/label` desde `Typography.material2021` (`theme.dart:155`) — 0 `fontSize` literales. Números: `FontFeature.tabularFigures()` en `type.numeric` para BPM, duración, energía, contadores y tiempos de entrada/salida | font 12 (`theme.dart:167`), 11/10 (`library_screen.dart:364,378,2470`) y 0 `fontFeatures` en `app/lib/**` (F0:26) |
| Contraste | `contrast.normal ≥ 4,5:1`, `contrast.large ≥ 3:1` (≥18 dp o ≥14 dp bold), `contrast.ui ≥ 3:1`; reporte generado `design/contrast-report.json` para **cada par** `onX`/`XContainer`, incluido el fondo compuesto con halos (`ambient_background.dart:50,60-80`) | AA no verificado; 0 pruebas en `app/test/**` (F0:28) |
| Movimiento | `motion.fast=150`, `medium=250`, `slow=400` ms; curvas `easeOutCubic / easeInOutCubic` ya tokenizadas (`theme.dart:20-27`); `motionDuration()` → `Duration.zero` con `MediaQuery.disableAnimationsOf` (`theme.dart:236-239`) para **todo** `Animated*`/`TweenAnimationBuilder` | tokens existen pero no se aplican a nav (`main.dart:234-242`, F0:30) |
| Densidad | `visualDensity: standard` (eliminar `compact` de `theme.dart:159` y `appearance.dart:51`); `touch.min` en todos los controles, incluidas las flechas 30×26 actuales (`library_screen.dart:1934-1946`) | F0:29 |

### 1.3 Camelot con etiqueta textual (R)

`CamelotChipView { code: '8A', name: 'Am', tone: CamelotTone, origin, confidence }`.
Toda representación muestra **`8A · Am`** (código + nombre musical) y un punto de color de 4 dp;
si el nombre no está disponible, se muestra `8A · tonalidad sin nombre`. El tono nunca sustituye al
texto. Base de compatibilidad: `camelot()/camelot_compatibility()` (`docs/f0/08-sets-compat.md:44`),
mapeo 8A↔8B y ±1 (`:50-51`). La regla +7 sigue sin decidir y **no debe mostrarse como compatible**
sin aprobación humana (`:52`; objeción O3).

## 2. Componentes de datos densos (API y estados)

Las firmas son **especificación**, no código implementado. `Acción` = botón que ejecuta una acción;
el tirador de arrastre es gesto con área ≥48 dp y **no cuenta** para el límite de 2 acciones.

### 2.1 `MetricChip` — BPM / key / energía
```
MetricChip({MetricKind kind, MetricValue value, Provenance? provenance,
            double? confidence, bool missing, bool compact})
```
- **Estados**: `valor` (tabular; `124 BPM`, `8A · Am`, `Energía 62/100`), `sin dato` («Por completar»),
  `analizado` (confidence <0.8 → prefijo «≈» + `accent.confidence`), `manual` (sin prefijo), `desactivado`.
- **Interacción**: pasivo en la fila (0 acciones); la procedencia se abre en el editor, no en la lista.
- **Nota de datos**: la energía no es campo de pista hoy (`docs/f0/08-sets-compat.md:15`); F1 propone
  normalizar a **0–100** (`track_energy.energy_0_100`, `docs/f0/04-datos.md:226`) para evitar la
  ambigüedad 0–1 / 0–100 detectada en `08-sets-compat.md:63` (objeción O2).

### 2.2 `TrackRow` — fila de canción (≤2 acciones)
```
TrackRow({TrackView track, SelectionMode mode, bool playing,
          void Function()? onPlay, void Function()? onMore, bool? selected})
```
- **Contenido**: carátula 48 + título + artista + chips `BPM · key(Camelot) · energía · duración` (F0:13,36).
- **Estados**: normal → `[play, ⋮]`; selección → `[checkbox, ⋮]`; reproduciendo → play cambia a pausa;
  reordenación → el tirador es gesto y ↑/↓ se mudan al `⋮` (hoy 5 controles, F0:13); `metadata cargando` →
  chips «…» sin spinner infinito; `sin carátula` → placeholder del tema.
- **Semántica**: botón «Reproducir <título>», botón «Más acciones de <título>», valor de chips leído.

### 2.3 `CollapsibleTrackEditor` — editor único
```
CollapsibleTrackEditor({TrackId id, List<FieldAssertion> fields, List<CueMarker> cues,
                        WaveformData wave, EditorSection initial, UndoStack undo})
EditorSection { identity, dj, markers, tags, notes, file }
```
- **Estructura**: 6 `ExpansionTile` con una sola sección abierta; sustituye a los dos editores actuales
  (`library_screen.dart:1481`; `now_playing_screen.dart:619`; F0:16,38). `BpmDial` aparece **una** vez
  (`bpm_dial.dart:39-130`).
- **Estados**: `collapsed/expanded`, `clean/dirty`, `saving` (local primero; PATCH encolado,
  `docs/f0/04-datos.md:259-268`), `saved` («Guardado en este dispositivo · 01 dic»), `conflict` (gana
  manual, se explica), `error` (inline, sin cerrar la hoja), `undo` disponible.
- **Procedencia por campo**: `Manual · 01 dic` / `Analizado · 0,72 · corregir` / `Archivo · 29 nov`;
  confianza <0.8 ⇒ degradar y pedir corrección (`docs/f0/04-datos.md:270`).
- **Acciones**: 1 primaria «Guardar» + «Deshacer»; «Cancelar» secundaria. Marcadores se editan sobre la
  onda compartida, no en 4 campos de texto aislados (`track_editor_sheet.dart:248-332`, F0:38).

### 2.4 `SetTimeline` — línea de tiempo con transiciones
```
SetTimeline({SetView set, List<TransitionEval> transitions,
             onReorder, onEditEntry, onEditTransition, onExport})
SetEntry { trackId, order, inSec, outSec, energyOverride?, notes? }
TransitionEval { deltaBpm, keyFrom, keyTo, energyFrom, energyTo, compatible,
                 reasonCodes, explanation, policyVersion }
```
- Modelo alineado con `docs/f0/08-sets-compat.md:25-38`. Cada tarjeta: carátula, título, `in/out` en
  números tabulares, flecha de energía y `<2 acciones` (play + ⋮); arrastre = gesto.
- **Estados de la transición (entre tarjetas)**: `compatible` (texto verde del rol M3 `primary`/`tertiary`
  según esquema, nunca colour-only), `advertencia` (`accent.alert` + razón), `incompatible`, `sin dato`
  (`SET_MISSING_DATA`, no bloquea; `:61`), `policy pendiente` (+7, sin veredicto).
- **Criterio de razón**: siempre visible `ΔBPM`, `8A → 9A · etiqueta`, flecha de energía y
  `reasonCodes` legibles con `policy_version` (`:33-35,63`). Curva de energía derivada (`energy_curve`,
  `:73`); la cola de reproducción es proyección de `set.entries` (`:38`).

### 2.5 `WaveformWithMarkers` — onda con marcadores (un solo widget)
```
WaveformWithMarkers({AudioSource source, WaveformData? peaks, Duration position,
                     Duration duration, List<CueMarker> cues, bool readOnly,
                     ValueChanged<Duration>? onSeek, ValueChanged<int>? onCueTap,
                     ValueChanged<int>? onCueClear})
```
- Unifica `WaveformStrip` (`waveform_strip.dart:12-127`), `CuePad` (`cue_pad.dart:67-167`) y la
  mini-onda del overlay (`now_playing_overlay.dart:367-402`) — hoy 3 superficies (F0:40).
- **Estados**: `sin análisis` (barra determinista **etiquetada** «Onda ilustrativa», nunca presentada
  como real), `analizando` (progreso determinado), `lista` (picos reales + confianza), `sin audio`
  (mensaje, no spinner), `error`. Marcadores A–D siempre con **letra + etiqueta + color**, área ≥48 dp.
- **Semántica coherente**: `Semantics.onTap` hace seek a la posición tocada, igual que el gesto; ±5 s
  quedan en `onIncrease/onDecrease` (hoy difieren: `waveform_strip.dart:79` vs `:86-95`, F0:63).
  «Quitar cue» tiene acción de menú equivalente al long-press (`cue_pad.dart:127-132`, F0:64).

### 2.6 `BatchActionBar` — barra de acciones por lotes
```
BatchActionBar({int selectedCount, List<BatchAction> actions, bool busy,
                String? error, void Function()? onUndo})
```
- **Estados**: oculta (0 seleccionadas), visible (≥1: «3 pistas seleccionadas»), `busy`, `éxito con
  deshacer`, `error con deshacer`. 1 primaria «Aplicar» + ⋮ con el resto; aparece entre mini-player y
  nav; `SnackBar` sólo para confirmaciones (F0:65). Objetivo K6: 5/5 acciones con deshacer atómico
  (`docs/f0/PROYECTO.md:21`). Hoy NO ENCONTRADO (F0:41).

### 2.7 `JobQueueBanner` — cola de trabajos
```
JobQueueBanner({List<JobView> jobs, onCancel, onRetry, bool expanded})
```
- **Estados**: `idle`, `ejecutando` («3 de 12», cancelable >500 ms, `accent.progress`), `hecho` (sin
  error aunque haya timeout posterior), `fallido` (razón en lenguaje humano + reintentar), `conflicto`
  (gana lo manual). Reutiliza el patrón de `_progressCard` (`library_screen.dart:2065-2118`) y el
  banner huérfano (`home_screen.dart:441-489`), hoy duplicados (F0:42-43). Nunca sustituye la pantalla.

### 2.8 `InlineBanner` — banners inline
```
InlineBanner({BannerKind kind, String message, List<BannerAction> actions, bool dismissible})
BannerKind { info, success, warning, error }
```
- Aparece **dentro** de la tarjeta/pantalla conservando el contenido; un solo `liveRegion`; `warning/error`
  usan `accent.alert`; 0 `push`/`replace` en `catch` (ya es 0, `docs/f0/10-estado-errores-nav.md:23`) y
  0 pantallas de error que reemplazan el cuerpo (`library_screen.dart:2253-2260`, F0:65).

### 2.9 `JuicyMiniPlayer` — mini-player ≤72 dp
```
JuicyMiniPlayer({TrackView track, bool playing, double progress,
                 void Function()? onToggle, void Function()? onExpand})
```
- **Altura total ≤72 dp incluido el inset**, sobre la `NavigationBar`, visible en **los 4 destinos**
  (mover `_globalOverlay()` fuera de `_index != 2`, `main.dart:246`; `docs/f0/10-estado-errores-nav.md:35(c)`).
  2 acciones: play/pausa y expandir; cerrar/«Ahora suena» vive en la hoja expandida.
- **Estados**: oculto (sin pista), compacto, expandido (hoja modal, **no** barra más alta), reproduciendo,
  pausado, cargando, sin conexión. Sustituye el overlay de 112/168 dp (`now_playing_overlay.dart:14,146`)
  y deja `MiniPlayer` muerto (`mini_player.dart:20`) fuera del árbol.

### 2.10 `JuicyNav` — nav de 4 destinos
```
JuicyNav({int selectedIndex, void Function(int) onDestinationSelected})
```
- Etiquetas exactas: **Biblioteca · Sets · Añadir · Ajustes**; 0 «Ahora suena». «Añadir» conecta al
  flujo de importación **vivo** (`library_screen.dart:1137-1186`), no al `HomeScreen` huérfano
  (`docs/f0/10-estado-errores-nav.md:35(d)`); mantener `NowPlayingScreen` montada con `Offstage` para no
  detener audio (`:35(b)`; `now_playing_screen.dart:153-168`). `IndexedStack` conserva estado (`:35(e)`).

## 3. Wireframes de texto (6 pantallas)

```
1) BIBLIOTECA                         2) SETS                            3) AÑADIR
┌──────────────────────────────┐    ┌──────────────────────────────┐  ┌──────────────────────────────┐
│ Biblioteca        [+ Añadir] │    │ Sets             [Nuevo set] │  │ Añadir                       │
│ [Carpetas|Canciones|Etiquetas]│    │ Set actual · 8 pistas        │  │ [ un campo · URL/archivo ]   │
│ ⊢ Raíz / /Mixes / /Pendientes│    │ ┌─ pista A  0:00→3:20 ─────┐ │  │ Progreso: 3 de 12  [Cancelar]│
│ Buscar en biblioteca      🔍 │    │ │ [▶] [⋮]  124 8A·Am ↑62  │ │  │ ── locales ────────────────── │
│ [Filtros (2)] 24 de 310  [⋮] │    │ └─ Δ+1 · 8A→9A ↑ · reasons ┘ │  │ ✔ en biblioteca  [Ver]       │
│ ┌ carátula  Título  [▶][⋮] ┐ │    │ ┌─ pista B  0:15→3:40 ─────┐ │  │ ── online (progresivo) ───── │
│ │ artista · 124 · 8A·Am ·62│ │    │ │ onda + marcadores A B C D │ │  │ resultado [+]  YouTube·fecha│
│ └──────────────────────────┘ │    │ └──────────────────────────┘ │  │ [Cola de trabajos]           │
│ InlineBanner: guardado ✓     │    │ Curva de energía ▂▃▅▆        │  │ InlineBanner: sin red, caché │
├──────────────────────────────┤    │ Curva de energía ▂▃▅▆        │  │ InlineBanner: sin red, caché │
│ Mini-player 72dp [▶][⤢]      │    │ [Exportar M3U/JSON] (en ⋮)   │  │ InlineBanner: sin red, caché │
│ Biblioteca Sets Añadir Ajustes│    │ Mini-player · 4 destinos      │  │ Mini-player · 4 destinos      │
└──────────────────────────────┘    └──────────────────────────────┘  └──────────────────────────────┘

4) AJUSTES                            5) EDITOR (hoja)                  6) REPRODUCTOR / PREESCUCHA
┌──────────────────────────────┐    ┌──────────────────────────────┐  ┌──────────────────────────────┐
│ Ajustes                      │    │ ⋮ arrastrar · Editar pista    │  │ ⋮ abajo · Reproducir         │
│ Preferencias                 │    │ ▾ Identidad   guardado 01 dic │  │ carátula · Título             │
│  Tema: Oscuro (único)        │    │ ▸ DJ        124 BPM · 8A·Am   │  │ artista · 124 · 8A·Am · 62    │
│  Calidad · Idioma            │    │ ▸ Marcadores [onda A B C D]   │  │ onda + marcadores A B C D     │
│ Modo local                   │    │ ▸ Etiquetas · Notas · Archivo │  │ 0:42 / 3:20  [▶] [⋮]         │
│ Acerca de → diagnóstico      │    │ Origen: Manual ≈0,72 Analizado│  │ Cola (proyección del set)     │
│ (token enmascarado)          │    │ [Deshacer]      [Guardar]     │  │ Letra/Etiquetas/Métricas (⋮)  │
│ Mini-player · 4 destinos     │    │ Sin navegación de pestañas    │  │ Sin pestaña «Ahora suena»     │
└──────────────────────────────┘    └──────────────────────────────┘  └──────────────────────────────┘
```
Nota: la sección «Archivo» del editor expone vincular/escribir sidecar sin sobrescribir lo manual
(`track_editor_sheet.dart:204-246`, `docs/f0/04-datos.md:246-249`); la exportación M3U/JSON del set va al
menú `⋮`, no a 6 botones sobre el contenido (`library_screen.dart:2554-2601`, F0:14).

## 4. Animaciones y movimiento reducido (R)

| Transición | Token | Movimiento reducido (`disableAnimations=true`) |
|---|---|---|
| Cambio de destino / `IndexedStack` | `fast` 150 ms, crossfade | 0 ms; el cambio es instantáneo y el foco se mueve al nuevo destino (`theme.dart:236-239`) |
| Abrir/cerrar hojas (editor, reproductor) | `medium` 250 ms, `easeOutCubic` | 0 ms; sin desplazamiento; estado comunicado por título + foco |
| Expandir sección del editor / `InlineBanner` | `medium` 250 ms | 0 ms; `ExpansionTile` abre sin animar; icono ▾/▸ cambia |
| Reordenar timeline / batch bar | `medium` 250 ms | 0 ms; sin `Transform.scale` ni desplazamiento; se anuncia la nueva posición |
| Pulsación de cue / play | `fast` 150 ms (`cue_pad.dart:116-121`) | 0 ms; sin escala; el estado se indica con icono y etiqueta |
| Cabezal de onda / progreso de trabajo | actualización determinada, **sin tween** | sin cambios; se mantiene legible y anunciado por semántica |

**Criterio transversal**: 100 % de `AnimatedSize/AnimatedSwitcher/TweenAnimationBuilder` pasan por
`context.motionDuration(...)`; test de widget con `MediaQuery(disableAnimations: true)` verifica
duración 0 y que todos los estados siguen siendo alcanzables por teclado. Sin autoplay, parallax ni
fade como único indicador de cambio (F0:30; `theme.dart:20-27,236-239`).

## 5. Criterios de aceptación medibles

| ID | Criterio | Medición | Línea base F0 |
|---|---|---|---|
| AC-01 | **0 filas >2 acciones** | AST sobre `TrackRow`/`SetTimeline`: contar `IconButton/TextButton/FilledButton` visibles | 5 en reordenable (`library_screen.dart:1927-1957`) |
| AC-02 | **0 pantallas >1 acción primaria** | Test de widget: máx. 1 `FilledButton` por pantalla raíz | 1 header + 6 botones en detalle (`:2241-2245,2554-2601`) |
| AC-03 | Mini-player **≤72 dp** incluido inset | `expect(tester.getSize(...).height, lessThanOrEqualTo(72))` en los 4 destinos | ≥120 (`now_playing_overlay.dart:14,146,124`) |
| AC-04 | Nav = 4 etiquetas exactas, 0 «Ahora suena» | Inspección del árbol + grep de labels | `main.dart:251-270` |
| AC-05 | Audio sobrevive al cambio de destino | Test: handler sigue adjunto al cambiar índice | `now_playing_screen.dart:153-168` |
| AC-06 | **0 controles <48 dp**; 0 `Size(*,40)`; 0 `VisualDensity.compact` | `getSize` en escala 200 % + grep AST | `:1934-1946`; `theme.dart:159` |
| AC-07 | **0 colores/radios/fontSize literales** en código manual | Linter AST; sólo `tokens.g.dart` generado permite literales | `theme.dart:167`; `library_screen.dart:364,378,2470` |
| AC-08 | Contraste **AA verificado** para 100 % de pares | `design/contrast-report.json` en CI; ≥4,5 normal / ≥3 grande / ≥3 UI, incluido fondo compuesto | 0 pruebas (`app/test/**`) |
| AC-09 | Naranja sólo en 4 usos allowlisted | Grep de `accent.*` contra lista de 4 componentes | 0 token (`theme.dart:4-13`) |
| AC-10 | Una familia tipográfica; 100 % números tabulares | `ThemeData.fontFamily` desde token + presencia de `FontFeature.tabularFigures()` en `type.numeric` | 0 `fontFeatures` en `app/lib/**` |
| AC-11 | 100 % de chips Camelot con `código · nombre` | Test de texto en cada `MetricChip(kind: key)`; 0 color-only | `library_screen.dart:1900-1901` |
| AC-12 | **1 editor**, 6 secciones colapsables, procedencia en 100 % de campos | Conteo de `BpmDial`/editores + test de tiles | 2 editores (`library_screen.dart:1481`; `now_playing_screen.dart:619`) |
| AC-13 | 100 % de pares del set muestran ΔBPM + key + energía + razón | Test con fixture de 10 pares (`08-sets-compat.md:81-90`) | 0 pantalla Sets (F0:39) |
| AC-14 | 1 onda con marcadores; semántica `onTap`=seek posicional; borrado por teclado | Test de widget + semántica | 3 superficies (`waveform_strip.dart`, `cue_pad.dart`, `now_playing_overlay.dart`) |
| AC-15 | Lotes: 5/5 acciones con deshacer | Test K6 (`PROYECTO.md:21`) | NO ENCONTRADO (F0:41) |
| AC-16 | Cola: 100 % progreso «n de m» + cancelación; 0 falso error tras guardar | Test K3 (`PROYECTO.md:18`) | duplicada/inalcanzable (F0:42) |
| AC-17 | 0 errores que sustituyan la pantalla; 0 doble anuncio | Revisión de `_empty(error)` + `liveRegion` | `library_screen.dart:2253-2260,865-871` |
| AC-18 | 100 % de animaciones usan `motionDuration`; con reduce = 0 ms | Test con `disableAnimations: true` | nav sin transición (`main.dart:234-242`) |
| AC-19 | Grilla 8 dp: 0 espaciadores 6/10/14 dp | Linter AST de `EdgeInsets/SizedBox` | `library_screen.dart:2166,2208` |

## 6. Veredicto F1

**APROBAR_CONDICIONADO.** Se aprueba la dirección (tokens, 4 destinos, 10 componentes y AC-01…AC-19)
para entrar a F2 **sólo si** se cierran antes las siguientes objeciones; ninguna la decide el agente 3.

- **O1 — Marca (humano/ADR)**: el acento naranja no existe hoy (`theme.dart:4-13`); usarlo en
  reproducción/progreso/confianza/alerta es cambio de marca. Requiere ADR y visto bueno humano; el
  violeta actual (`theme.dart:6`) se mantiene como primario.
- **O2 — Energía (agente 4 + humano)**: normalizar 0–100 (`docs/f0/04-datos.md:226`) frente a 0–1
  (`08-sets-compat.md:63`) afecta contratos app↔motor; confirmar antes de fijar `MetricChip`.
- **O3 — Compatibilidad +7 (humano)**: regla no implementada y sin decidir (`08-sets-compat.md:52`);
  la UI debe mostrar «revisar auditivamente», nunca «compatible», hasta autorización.
- **O4 — Infraestructura de tokens (humano)**: crear `design/tokens.json` y los generadores
  `tokens.g.dart`/`tokens.css` implica nueva toolchain; F2 no debe tocar `pubspec.yaml` sin visto bueno
  (`docs/f0/10-estado-errores-nav.md:47`). Mientras tanto, los tokens de `theme.dart:4-139` son el puente.
- **O5 — Tipografía y tema claro (humano)**: Roboto del sistema evita assets (`app/pubspec.yaml:86-93`);
  exigir familia idéntica en iOS/Linux y eliminar el tema claro opcional (`appearance.dart:39-57`)
  requiere decisión de marca, no de diseño de interacción.

No objeciones a los AC: todos son verificables con las herramientas ya presentes (`flutter test`,
`flutter analyze`, grep AST y el script de contraste propuesto).
