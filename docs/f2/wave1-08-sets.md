# F2 · Wave 1 · Sets y compatibilidad (agente 8)

Fecha: 2026-12-02 · Estado: **implementado, 45/45 pruebas propias en verde** · Sin commit ni push.

## 1. Alcance y propiedad

Archivos creados (propiedad exclusiva, sin tocar pantallas existentes ni `models.dart`):

| Archivo | Contenido |
|---|---|
| `app/lib/domain/sets.dart` | Dominio puro: entidades, 16 razones, 9 funciones, export/import |
| `app/lib/screens/sets_screen.dart` | Pantalla con línea de tiempo reutilizada y un solo botón primario |
| `app/test/domain/sets_test.dart` | 19 casos de compatibilidad + 24 pruebas de función/UI |
| `docs/f2/wave1-08-sets.md` | Este informe |

No se editaron `app/lib/models.dart`, `src/**`, `app/lib/design/**` ni `app/lib/widgets/**`.

## 2. Fuentes verificadas (`source_ids`)

Convención del repo: `ruta:línea`, leídas el 2026-12-01/02. No se dispone de normativa externa con ID `PA-XXX-000`; toda afirmación aquí se apoya en código o decisión interna verificable (K-10 no aplica: no se cita norma externa).

| source_id | Hecho verificado |
|---|---|
| `docs/f1/08-contrato-sets.md:22-52` | Entidades `Set`, `SetEntry`, `Transition`, `CompatibilityEval` |
| `docs/f1/08-contrato-sets.md:54-67` | Invariantes I1–I7 y precedencia manual |
| `docs/f1/08-contrato-sets.md:79-95` | Reglas C1–C4, B1–B3, E1–E4, D0 y semántica de estados |
| `docs/f1/08-contrato-sets.md:99-114` | Catálogo de 16 razones legibles |
| `docs/f1/08-contrato-sets.md:119-134` | Funciones puras F1–F9 |
| `docs/f1/08-contrato-sets.md:142-154` | Duración y curva de energía (ejemplo 390/405 s) |
| `docs/f1/08-contrato-sets.md:160-192` | `suggest_next` opt-in y planes con confirmación/deshacer |
| `docs/f1/08-contrato-sets.md:198-211` | Preescucha offline y razón audible |
| `docs/f1/08-contrato-sets.md:219-255` | 19 TC y casos de función |
| `docs/f1/08-contrato-sets.md:262-291` | Contrato M3U/JSON `juicy-crush-set-v1` y round-trip |
| `DECISIONS.md:90-108` | D-F1-13: rueda canónica `db.rs:268-294` (Am=1A, C=1B); `recommend.rs` rotado +7 como adaptador; +7 y energía bajo D8 |
| `DECISIONS.md:41` | D-F2-03: camelot canónico + adaptador +7 con `gates:["D8"]` |
| `src/db.rs:268-294` | Tablas canónicas por clase de tónica |
| `src/recommend.rs:41-93, 319-353` | Base de umbrales 3 % y precedencia manual (dato histórico, no rueda canónica) |
| `app/lib/widgets/set_timeline.dart:1-40` | Componente del agente 3 reutilizado por la pantalla |
| `app/lib/design/view_models.dart:200-268` | `SetView`, `SetEntryView`, `TransitionEvalView`, `SetCompatStatus` |

## 3. Decisiones aplicadas

- **Rueda única canónica** (`camelotOf`, `sets.dart:154`): Am→1A, C→1B. Acepta etiquetas Camelot y notación de nota (`A minor`, `Am`, `C`, `F# major`), con bemoles equivalentes. `policy_version="camelot-v1"`.
- **Adaptador sombra** (`camelotOfLegacy`, `sets.dart:166`): parsea con la rueda de `recommend.rs` y resta 7 módulo 12. No es rueda canónica; se usa en TC-17 y queda documentado para migración (D-F2-03).
- **BPM** (`sets.dart:445-461`): ≤3 % ok · 3–6 % warn · >6 % block, con tolerancia `1e-9` para los límites inclusivos de TC-11/TC-13/TC-16.
- **Energía con dirección** (`sets.dart:465-484`): |Δ|≤0,3 llana; subida Δ≤1,5 ok; bajada Δ≤1,5 ok sólo en la última transición, warn en mitad; Δ>1,5 block. Falta de dato → `unknown`, nunca excepción.
- **+7** (`sets.dart:401-417`): `SET_KEY_PLUS7` = warn + `gates:["D8"]`, jamás ok. Las cinco reglas de energía y +7 suman 6 códigos con gate D8 (`sets.dart:225-268`).
- **Escala 1–10**: `energyFrom01` (`sets.dart:175`) es explícita; `TrackFacts.energyFromSidecar` marca la conversión. El dominio **no aplica** la escala ni el +7 como verdad: los deja pendientes de humano.

## 4. API pública

### 4.1 Constantes y tipos (`app/lib/domain/sets.dart`)

| Símbolo | Línea | Descripción |
|---|---|---|
| `kSetFormat`, `kSetPolicyVersion`, `kCamelotPolicyVersion`, `kGateD8` | 17–26 | `juicy-crush-set-v1`, `set-compat-v1`, `camelot-v1`, `D8` |
| `CamelotKey(number, letter)` | 39 | Par canónico 1..12 / A\|B, con `label`, `==`, `hashCode` |
| `camelotOf(key, {scale})` | 154 | F1 · canoniza a rueda canónica; `null` si no interpretable |
| `camelotOfLegacy(key, {scale})` | 166 | Adaptador sombra rotado +7 |
| `energyFrom01(e01)` | 175 | Conversión 0–1 → 1–10, explícita y con gate |
| `ReasonCode(code, status, score, explanation, evidenceRefs, policyVersion, gate)` | 182 | Cada una de las 16 razones con sus cuatro campos obligatorios |
| `buildReasonCatalog({evidenceRefs, policyVersion})` | 225 | Los 16 códigos con estado, peso y texto en español |
| `CompatibilityEval` | 271 | `status`, `compatible`, `score` (3 decimales), `reasonCodes`, `explanation`, `evidenceRefs`, `policyVersion`, `gates`, `reasons` |
| `TrackFacts` | 355 | Hechos efectivos: `bpm`, `key`, `scale`, `energy`, `energyFromSidecar`, `source`, `durationSecs`, `file`, `sha256`, `evidenceRefs` |
| `SetEntry`, `Transition`, `SetIssue`, `Set` (`DjSet`) | 528, 650, 707, 719 | Entidades inmutables con `copyWith`/`toJson`/`fromJson` |
| `EnergySample(tSec, energy)` | 879 | `energy == null` = hueco explícito |
| `Suggestion`, `OrderMove`, `OrderPlan`, `PreviewSpec`, `SetImportResult` | 1024, 1084, 1093, 1298, 1433 | Resultados de las acciones explícitas |

### 4.2 Funciones puras

| Firma | Línea | Contrato |
|---|---|---|
| `evaluatePair(a, b, {isLast, policyVersion})` | 419 | F2 · política `set-compat-v1`; determinista; razones ordenadas y sin duplicados |
| `validateSet(set) → List<SetIssue>` | 774 | F3 · I1–I4, duración desconocida y archivo local ausente; nunca lanza |
| `setDuration(set) → double` | 867 | F5 · `Σ(out−in) − Σoverlap` |
| `energyCurve(set, {samples}) → List<EnergySample>` | 886 | F4 · lineal en tramos y rampa en crossfade; huecos `null` |
| `factsFromEntry(entry)` | 966 | Hechos desde el set, con precedencia manual |
| `recomputeEvals(set, {facts, policyVersion})` | 994 | I5/I6 · recalcula `eval` sin tocar notas ni puntos |
| `suggestNext(current, candidates, {existingIds, limit, policyVersion, unknownOut})` | 1042 | F6 · opt-in; orden score desc / `track_id` asc; límite 1..100 |
| `planHarmonicOrder(set, {facts, policyVersion})` | 1167 | F7 · greedy estable C1>C2>C3>C4; devuelve plan, no aplica |
| `planEnergyOrder(set, {direction, facts, policyVersion})` | 1226 | F8 · `up`\|`down`; empates por order y `track_id` |
| `applyOrderPlan(set, plan)` | 1256 | Única escritura: sustituye `entries`, reasocia notas por `track_id` |
| `previewTransition(set, {fromOrder, tailSec, overlapOverride})` | 1338 | F9 · `PreviewSpec` offline; sin archivo local → mensaje inline |
| `exportSetM3u(set)` | 1399 | `#EXTM3U`, `#PLAYLIST`, `#EXTINF` entero y ruta relativa; sin directivas propias |
| `exportSetJson(set)` / `importSetResult(text)` / `importSetJson(text)` | 1413 / 1454 / 1496 | JSON portable, campos desconocidos con aviso y formato desconocido rechazado |

### 4.3 Pantalla (`app/lib/screens/sets_screen.dart`)

- `SetsScreen({required Set initialSet, ValueChanged<Set>? onSetChanged})` (`:19`).
- Reutiliza `SetTimeline` del agente 3 (`:155-168`) traduciendo `Set`→`SetView` y `Transition`→`TransitionEvalView` (`:109-152`). El widget de línea de tiempo usa tokens de `context.juicy`; la pantalla no define un timeline propio.
- Un solo `FilledButton` primario (`:39-43`, `:225`): `Siguiente compatible → Confirmar plan → Deshacer`. Las dos acciones «Energía ↑/↓» son `TextButton` secundarios y tampoco aplican sin confirmar.
- Tocar una transición abre la preescucha vía `onEditTransition` → `previewTransition`; sin archivo local muestra un `SnackBar` inline, sin salir de la pantalla.
- `initState` no planifica ni reordena: la construcción de la pantalla es observational.

## 5. Invariantes

| Invariante | Implementación | Prueba |
|---|---|---|
| I1 order único/contiguo, sin track repetido | `validateSet` `sets.dart:775-801` | `sets_test.dart:268` |
| I2 `0 ≤ in < out ≤ duración`, sin excepción | `validateSet` `:802-814` | `sets_test.dart:259` |
| I3 overlap de cut 0 / crossfade acotado | `validateSet` `:827-853` | `sets_test.dart:276` |
| I4 una transición por vecindad | `validateSet` `:816-826` | `sets_test.dart:286` |
| I5 lo manual nunca se sobreescribe | `copyWith`, `recomputeEvals`, `applyOrderPlan` | `sets_test.dart:276`, `:374` |
| I6 `eval` recalculable con `policy_version` | `recomputeEvals` `:994` | `sets_test.dart:299` |
| I7 sin Playlist: el módulo no importa ni referencia Playlist | alcance de `sets.dart` | revisión de imports |

## 6. Resultados

Comando: `cd app && flutter test test/domain/sets_test.dart`
Salida literal (final): `00:00 +45: All tests passed!`
Analisis: `cd app && flutter analyze lib/domain/sets.dart lib/screens/sets_screen.dart test/domain/sets_test.dart` → `No issues found! (ran in 3.0s)`.

### 6.1 Los 19 casos de compatibilidad

Todos pasan con el status y `compatible` esperados. Resumen:

| TC | Status | Razones verificadas |
|---|---|---|
| 01–04 | ok | `BPM_WITHIN_3_PERCENT` + `SET_KEY_SAME`/`SET_KEY_ADJACENT`/`SET_KEY_RELATIVE` + energía |
| 05 | warn | `SET_KEY_PLUS7` + `SET_ENERGY_UP`, `gates:["D8"]` exacto |
| 06 | block | `SET_KEY_REJECT` + `SET_ENERGY_FLAT` |
| 07 | block | `SET_BPM_REJECT` + `SET_KEY_SAME` + `SET_ENERGY_UP` |
| 08 | warn | `SET_BPM_WARN` + `SET_KEY_SAME` + `SET_ENERGY_FLAT` |
| 09 | block | `SET_ENERGY_REJECT` + `SET_KEY_SAME` |
| 10 | unknown | `SET_MISSING_KEY` + `SET_MISSING_ENERGY`, sin gate (no hay regla de energía aplicada) |
| 11 | ok | límite inclusivo 3 % |
| 12 | warn | justo sobre 3 % |
| 13 | warn | límite inclusivo 6 % |
| 14 | block | justo sobre 6 % |
| 15 | ok | `SET_ENERGY_DOWN_OK` con `isLast=true`; variante `isLast=false` → warn con `SET_ENERGY_DOWN_WARN` |
| 16 | ok | límite inclusivo Δ1,5 |
| 17 | ok | `SET_KEY_SAME` tras canonizar `A minor` y el `8A` antiguo vía adaptador |
| 18 | unknown | `SET_MISSING_BPM` + `SET_KEY_SAME` |
| 19 | unknown | `SET_MISSING_KEY` + `SET_ENERGY_FLAT` |

Los 19 casos comprueban además explicación no vacía, `evidence_refs`, `policy_version` y ausencia de duplicados/orden alfabetico en `reasonCodes`.

### 6.2 Casos de función y UI

24 pruebas adicionales: rueda canónica y catálogo (4), invariantes y validación (6), duración/curva (3), acciones explícitas (5), exportación/round-trip (5), pantalla (1). El total incluye determinismo, I5, I6, `suggest_next` con empate por `track_id` y `limit=2`, plan armónico C1 sobre C4, plan por energía con `undo_snapshot`, preescucha sin archivo, M3U sin rutas absolutas, idempotencia JSON salvo `updated_at`, y plan→confirmar→deshacer con un solo `FilledButton`.

## 7. Hallazgos y escalamientos (outbox S-11)

Formato: `afirmación | evidencia | tipo | impacto`.

1. **El contrato usa la rueda rotada en sus etiquetas de TC, D-F1-13 la rechaza como canónica** | `docs/f1/08-contrato-sets.md:73,239` vs `DECISIONS.md:92-103` | hecho | TC-17 se ejecuta con `camelotOfLegacy('8A') → 1A`; se añade el adaptador sombra. Requiere que el integrador registre la objeción O-5 ya documentada. No bloquea.
2. **Listas de `reason_codes` parciales en 11 de 19 TC** | `docs/f1/08-contrato-sets.md:225-239` omite `BPM_WITHIN_3_PERCENT` donde BPM es igual | hecho | La implementación emite siempre la señal BPM; esas filas se verifican con `containsAll`, las 10 filas completas con igualdad exacta. Sin cambio de comportamiento.
3. **TC-10 no lleva gate D8** | `SET_MISSING_ENERGY` no está entre E1–E4 (`docs/f1/08-contrato-sets.md:326`) | inferencia | `gates` queda vacío cuando no se aplica ninguna regla de energía; la purga de puertas no se inventa.
4. **Failures ajenos en la suite completa** | `flutter test` (todas) → 5 fallos en `test/audio/*` y errores de analyze en `lib/data/models.dart:263-264`, propiedad de los agentes 4 y 9 | hecho | No se tocaron; se reporta al integrador. Las 45 pruebas de este agente pasan y sus 3 archivos analizan limpios.
5. **Puerta D8 sigue abierta** | `DECISIONS.md:104-108` | hecho | +7 y escala 1–10 se entregan como `warn`/gate, no como verdad; no se cruza la puerta.

## 8. Cierre

- Sin commit, sin push, sin cambios en ramas ni en archivos de otros agentes.
- KPI: 0 afirmaciones sin `source_ids` verificables en este informe; 19/19 TC y 26/26 casos adicionales en verde.
