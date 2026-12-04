# F2 wave 1 · Agente 3 — Sistema de diseño y componentes

Estado: **entregado**. Sin commit ni push. Propiedad respetada: `app/lib/design/**`,
10 widgets nuevos, `app/test/design/**` y este informe. No se editaron widgets ni
pantallas existentes (`source_ids`: assigning `.kaizen/assignments/2026-12-02.log`,
alcance `docs/f1/03-sistema-diseno.md:239-261`).

Fuentes verificadas (leídas esta sesión): `docs/f1/03-sistema-diseno.md:8-50,52-181,223-283`;
`docs/f1/CONSOLIDACION.md:23-42`; `DECISIONS.md` D-F1-13/D-F1-17;
`docs/f1/05-contrato-analisis.md:48-55,108-116`;
`docs/f1/06-contrato-jobs.md:13-47`; `docs/f1/08-contrato-sets.md:25-48,75,95-112`.

## 1. Tokens (única fuente → salidas generadas)

| Archivo | Rol | `source_id` |
|---|---|---|
| `app/lib/design/tokens.json` | única fuente editable: semilla violeta `0xFF6750A4`, naranja `0xFFFFA726` + `onAccent`, grilla 0/8/16/24/32/40/48, radios 8/16/24, táctil 48, mini-player 72, fila 72, chip 32, punto 4, Roboto, `tnum`, motion 150/250/400, umbrales 0,8 y 500 ms | `tokens.json:4-56` |
| `app/lib/design/generate_tokens.dart` | generador (lee JSON, escribe ambos artefactos) | `generate_tokens.dart:9-14` |
| `app/lib/design/tokens.g.dart` | salida generada; **no editar** | `tokens.g.dart:1-49` |
| `app/lib/design/contrast-report.json` | 12 pares, `allPass: true`; mínimo normal 7,187:1, UI 5,886:1 | `contrast-report.json:96` |
| `app/lib/design/tokens.dart` | API pública + `JuicyTheme.apply()` | `tokens.dart:9,23,84,114,142,161,171,182` |
| `app/lib/design/view_models.dart` | modelos de vista planos, sin BD/red | `view_models.dart:9-393` |
| `app/lib/design/design.dart` | barrel de tokens + view models | `design.dart:1-4` |
| `app/lib/widgets/dj_widgets.dart` | barrel de los 10 componentes | `dj_widgets.dart:1-12` |

**Regeneración** (el toolchain Flutter no permite `dart run` con `package:flutter`):
desde `app/`, `flutter test test/design/tokens_sync_test.dart`.

API de tokens: `JuicyAccentUse`, `JuicyColors` (`scheme`, `accentPlay/Progress/
Confidence/Alert`, `onAccent`, `camelotTone(code)`), `JuicyMetrics` (`s0…s6`,
`radiusS/M/L`, `touchMin`, `miniPlayerH`, `rowH`, `chipH`, `cueDot`, `icon`,
`progressH`, `waveH`, `cardRadius`, `chipRadius`, `touchSize`), `JuicyType`
(`display/headline/title/body/label`, `numeric(TextStyle)`), `JuicyMotion`
(`fast/medium/slow`, `easeOut/easeInOut`), `JuicyTokens` (`colors/metrics/type/motion`),
`context.juicy`, `context.designMotion(Duration)` y `JuicyTheme.apply()`.

## 2. API pública exacta de componentes (para agentes 7 y 10)

Importar `package:juicy_crush_app/widgets/dj_widgets.dart` y
`package:juicy_crush_app/design/design.dart`.

```dart
MetricChip({
  Key? key, required MetricKind kind, required MetricValue value,
  Provenance? provenance, double? confidence, bool missing = false,
  bool compact = false, bool disabled = false,
})                                             // dj_metric_chip.dart:10

TrackRow({
  Key? key, required TrackView track, SelectionMode mode = SelectionMode.normal,
  bool playing = false, VoidCallback? onPlay, VoidCallback? onMore,
  bool? selected, ValueChanged<bool>? onSelectionChanged, VoidCallback? onReorder,
})                                             // dj_track_row.dart:11

CollapsibleTrackEditor({
  Key? key, required String id, required List<FieldAssertion> fields,
  required List<CueMarker> cues, required WaveformData wave,
  Duration duration = Duration.zero, EditorSection initial = EditorSection.identity,
  UndoStack? undo, EditorState state = EditorState.clean, DateTime? savedAt,
  String? errorMessage, Widget? bpmDial, VoidCallback? onSave,
  VoidCallback? onCancel, ValueChanged<FieldAssertion>? onFieldChanged,
  ValueChanged<int>? onCueTap, ValueChanged<int>? onCueClear,
  ValueChanged<Duration>? onSeek,
})                                             // dj_collapsible_track_editor.dart:13

SetTimeline({
  Key? key, required SetView set, required List<TransitionEvalView> transitions,
  ValueChanged<int>? onReorder, ValueChanged<String>? onEditEntry,
  ValueChanged<int>? onEditTransition, VoidCallback? onExport,
  ValueChanged<String>? onPlayEntry,
})                                             // set_timeline.dart:11

WaveformWithMarkers({
  Key? key, required Duration duration, String? source, WaveformData? peaks,
  Duration position = Duration.zero, List<CueMarker> cues = const <CueMarker>[],
  bool readOnly = false, ValueChanged<Duration>? onSeek,
  ValueChanged<int>? onCueTap, ValueChanged<int>? onCueClear,
  String? errorMessage, FocusNode? focusNode, bool autofocus = false,
})                                             // waveform_with_markers.dart:13

BatchActionBar({
  Key? key, required int selectedCount, required List<BatchAction> actions,
  bool busy = false, String? error, String? successMessage,
  VoidCallback? onApply, ValueChanged<String>? onAction, VoidCallback? onUndo,
})                                             // batch_action_bar.dart:9

JobQueueBanner({
  Key? key, required List<JobView> jobs, ValueChanged<String>? onCancel,
  ValueChanged<String>? onRetry, bool expanded = false,
  VoidCallback? onToggleExpanded,
})                                             // dj_job_queue_banner.dart:8

InlineBanner({
  Key? key, required BannerKind kind, required String message,
  List<BannerAction> actions = const <BannerAction>[], bool dismissible = false,
  VoidCallback? onDismiss, Widget? child,
})                                             // dj_inline_banner.dart:7

JuicyMiniPlayer({
  Key? key, TrackView? track, required bool playing, required double progress,
  VoidCallback? onToggle, VoidCallback? onExpand, bool loading = false,
  bool offline = false,
})                                             // dj_mini_player.dart:9

JuicyNav({
  Key? key, required int selectedIndex, required ValueChanged<int> onDestinationSelected,
})                                             // dj_nav.dart:8
```

Modelos que deben construir los agentes 7/10 (definiciones y factories en
`view_models.dart`): `Provenance(kind,{date,confidence})`, `CamelotKey(code,name)`,
`MetricValue.bpm/key/energy/missing/duration`, `TrackView({id,title,…})`,
`CueMarker(index,position,{name,provenance})`, `WaveformData({peaks,illustrative,
analyzing,progress})`, `SetView(id,title,entries,{policyVersion})`,
`SetEntryView(trackId,title,order,inSec,outSec,…)`,
`TransitionEvalView(status,reasonCodes,explanation,policyVersion,{deltaBpm,keyFrom,
keyTo,energyFrom,energyTo,gates})`, `JobView(id,status,completed,total,{…})`,
`BatchAction(id,label)`, `BannerAction(label,onPressed)`, `FieldAssertion`,
`UndoStack({onUndo,canUndo})`; enums `MetricKind`, `SelectionMode`, `ProvenanceKind`,
`BannerKind`, `EditorSection`, `EditorState`, `SetCompatStatus`, `JobStatus`.

### Desviaciones deliberadas de la firma de especificación (documentadas)

- `WaveformWithMarkers.source` es `String?` etiqueta, **no** `AudioSource`: el
  widget no toca `just_audio` ni red; el agente 9 conserva la fuente real fuera
  del widget (`docs/f2/wave1-09-repro.md`).
- `SetTimeline.transitions` usa `TransitionEvalView` (equivalente de vista de
  `TransitionEval` del contrato, `docs/f1/08-contrato-sets.md:42-48`).
- `JuicyMiniPlayer.track` es nullable para representar el estado «oculto» sin
  condicionar al llamador.
- `CollapsibleTrackEditor.bpmDial` es un *slot*: el llamador inyecta su `BpmDial`
  una sola vez; este paquete no importa el widget heredado ni sus literales.
- Energía: `MetricChip` muestra `Energía n/100` según
  `docs/f1/03-sistema-diseno.md:76`; `SetTimeline` usa la escala 1–10 del contrato
  (`docs/f1/08-contrato-sets.md:75`). **No se realiza conversión automática**: D8
  sigue abierto (`DECISIONS.md` D-F1-13).

## 3. Estados y semántica

| Componente | Estados | Semántica / accesibilidad |
|---|---|---|
| `MetricChip` | valor · «Por completar» · analizado (`≈` si confidence<0,8) · manual · desactivado | un nodo `Semantics` con `BPM/Tonalidad/Energía/Duración: …`; 0 acciones; Camelot siempre `código · nombre` + punto de 4 dp (`dj_metric_chip.dart:10-80`) |
| `TrackRow` | normal `[play,⋮]` · selección `[checkbox,⋮]` · reproduciendo (pausa) · reordenación (tirador gestual) · cargando «…» · sin carátula | tooltips «Reproducir/Pausar ⟨título⟩» y «Más acciones de ⟨título⟩»; ≤2 acciones (`dj_track_row.dart:11-166`) |
| `CollapsibleTrackEditor` | 6 secciones, una abierta · clean/dirty/saving/saved/conflict/error · undo | `Semantics(expanded: …)` por sección, procedencia por campo, «corregir» si confianza baja, 1 solo `FilledButton` (`dj_collapsible_track_editor.dart:13-120`) |
| `SetTimeline` | compatible · advertencia · incompatible · sin dato · policy pendiente (+7 → «Revisar auditivamente · pendiente de D8») | ΔBPM + `8A · Am → 9A · Bm` + flecha de energía + razones legibles + `policy_version`; ≤2 acciones por tarjeta (`set_timeline.dart:11-230`) |
| `WaveformWithMarkers` | sin análisis («Onda ilustrativa») · analizando (determinado) · lista · sin audio · error | `Semantics.onTap`=seek posicional = gesto; `onIncrease/onDecrease` ±5 s con `value/increasedValue/decreasedValue`; Supr/Retroceso y menú «Quitar cue» equivalen al long-press; letra + etiqueta + color en A–D (`waveform_with_markers.dart:13-292`) |
| `BatchActionBar` | oculta (0) · visible · busy · éxito con deshacer · error con deshacer | `liveRegion` único; 1 primaria «Aplicar» + ⋮ con el resto; 5/5 acciones con `onUndo` (`batch_action_bar.dart:9-100`) |
| `JobQueueBanner` | idle · ejecutando «n de m» (cancelable >500 ms) · hecho (sin error) · fallido (razón + reintento) · conflicto (gana manual) | `liveRegion`, progreso determinado, 0 falso error tras guardar (`dj_job_queue_banner.dart:8-120`) |
| `InlineBanner` | info · success · warning · error | `liveRegion` único, conserva `child`; warning/error con `accent.alert` (`dj_inline_banner.dart:7-100`) |
| `JuicyMiniPlayer` | oculto · compacto · reproduciendo · pausado · cargando · sin conexión | altura total 72 dp, 2 acciones (play/pausa, expandir), tiempos tabulares (`dj_mini_player.dart:9-130`) |
| `JuicyNav` | 4 destinos fijos | etiquetas exactas Biblioteca · Sets · Añadir · Ajustes; 0 «Ahora suena» (`dj_nav.dart:8-60`) |

Movimiento: `context.designMotion(d)` devuelve `Duration.zero` con
`MediaQuery.disableAnimations`; ningún widget usa `Animated*` propio, por lo que
no hay animación que se salte el token (`tokens.dart:171-179`).

## 4. Cobertura de AC y evidencia

| AC | Resultado | Prueba |
|---|---|---|
| AC-01, AC-02 | ✅ | `track_row_test.dart`, `set_timeline_test.dart`, `batch_action_bar_test.dart`: ≤2 acciones/fila, 1 `FilledButton` por barra/editor |
| AC-03, AC-04 | ✅ | `mini_player_nav_test.dart`: `getSize(...).height <= 72`, 4 etiquetas, sin «Ahora suena» |
| AC-05 | ⏭️ | requiere sesión de audio real del agente 9/10; fuera de esta propiedad |
| AC-06 | ✅ | ≥48 dp en `IconButton`; `VisualDensity.standard` + `MaterialTapTargetSize.padded` (`tokens.dart:189-194`) |
| AC-07, AC-09, AC-19 | ✅ | `no_literals_test.dart`: 0 `Color(0x…)`, 0 radios/fontSize literales, naranja restringido a 4 usos, grilla 8 dp |
| AC-08 | ✅ | `contrast-report.json`: 12/12 pares AA (incluido acento y `outline`/surface) |
| AC-10, AC-11 | ✅ | `JuicyType.numeric()` con `FontFeature('tnum')`; `metric_chip_test.dart` valida `código · nombre` y fallback textual |
| AC-12, AC-13 | ✅ | `editor_test.dart` (6 secciones, una abierta, procedencia); `set_timeline_test.dart` (10 atributos de transición + gate +7) |
| AC-14 | ✅ | `waveform_test.dart`: seek posicional, ±5 s por teclado, borrado por teclado/menú |
| AC-15, AC-16 | ✅ | `batch_action_bar_test.dart` (5 acciones + deshacer); `job_banner_test.dart` («3 de 12», cancelación >500 ms, sin falso error) |
| AC-17, AC-18 | ✅ | `inline_banner_test.dart` (un `liveRegion`, contenido conservado); `mini_player_nav_test.dart` (duración 0 con reduce) |

### Comandos ejecutados (salida literal resumida)

```
cd app && flutter test test/design/tokens_sync_test.dart
  → tokens.g.dart + contrast-report.json generados (12 pares, allPass=true). All tests passed!
cd app && flutter test test/design
  → +41: All tests passed!
cd app && flutter test
  → +146: All tests passed!
cd app && flutter analyze --no-pub
  → No issues found!
```

Durante la wave se detectaron y corrigieron fallos de compilación en el harness
de tests (`Semantics.label`/`liveRegion` no son getters en Flutter 3.47: se lee
`properties`; constructores `const` con `DateTime` no constante). El estado final
está verificado por los cuatro comandos anteriores. Se observaron ediciones
concurrentes de otro agente en `app/test/design/**`; el resultado final se validó
después de ellas.

## 5. Puertas y límites (no decididas aquí)

- **O1 (marca)**: el naranja existe como token y está confinado a `play`,
  `progress`, `confidence`, `alert` (`tokens.json:7-15`); su activación como marca
  requiere ADR y visto bueno humano (`docs/f1/03-sistema-diseno.md:268-270`).
- **O2 (energía)**: conviven `/100` en chips y `1–10` en sets; D8 decide la
  escala canónica (`DECISIONS.md` D-F1-13). No se inventa conversión.
- **O3 (+7)**: `SET_KEY_PLUS7` se muestra como «Revisar auditivamente · pendiente
  de D8» y nunca como compatible (`set_timeline.dart:175-190`).
- **O4 (toolchain)**: el generador vive dentro de la propiedad; no se tocó
  `pubspec.yaml` ni se añadió dependencia (`docs/f1/03-sistema-diseno.md:275-277`).
- **O5 (tipografía/tema)**: Roboto se aplica por token sin assets; no se eliminó
  el tema claro heredado (decisión humana).
- Sin commit, sin push, sin cambios regulatorios, sin secretos ni credenciales.
