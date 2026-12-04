# F1 · Contrato de dominio — Sets y compatibilidad

Estado: **propuesta para aprobación** (F1 autorizado el 2026-12-01, `DECISIONS.md:31`).
Dueño: agente 8 · Aprobadores: agentes 1, 2, 3, 4, 12 (`docs/f1/CONSOLIDACION.md:17,23-35`).
Origen: `docs/f0/08-sets-compat.md` (F0, sin código modificado).
Convención: **[H]** hecho verificado en F0 · **[R]** regla del contrato · **[GATE]** requiere humano · **[?]** sin fuente verificada.

---

## 0. Límites y dependencias

- **[H]** No existe entidad Set hoy (F0 §1: `app/lib/models.dart:1-96`, `src/store.rs:143-177`, sin rutas `/sets` en `src/http.rs`). **[R]** Set es **entidad nueva**; no sustituye ni degrada Playlist sin confirmación humana (**D-F0-10 abierta**, `DECISIONS.md:19`).
- **[H]** La cola actual es memoria volátil (`now_playing_screen.dart:180-183,290-311`). **[R]** La cola es proyección de `Set.entries`; el set es persistente en la BD local (fuente de verdad, `DECISIONS.md:12`).
- **[H]** Existen **dos mapas Camelot incompatibles**: `db.rs:267-287` (`a minor→1`, `C→1B`) vs `recommend.rs:68-74,407-409` (`A minor→8A`, `C→8B`). **[R/GATE]** Canonizar el segundo (por clase de tónica, cubierto por tests) exige migración del índice y decisión humana **D8** (`DECISIONS.md:21`; `PROYECTO.md:40`).
- **[H]** Energía vive hoy en `AnalysisResult.energy` 0–1 (`src/analysis.rs:51,343`) y la app admite 0–1 o 0–100 (`filter_sheet.dart:393-396`). **[R/GATE]** Escala canónica objetivo **1–10** (D-F0-12/D8, `DECISIONS.md:21`); conversión y umbrales quedan marcados como pendientes de D8.
- **[R]** Dependencias: `docs/f1/04-esquema-drift.md` (persistencia), `05-contrato-analisis.md` (confianza), `09-contrato-reproduccion.md` (preescucha), `12-resolucion-vetos.md` (licencias).

---

## 1. Entidades e invariantes

```text
Set {
  id: String, title: String, created_at: u64, updated_at: u64,
  entries: List<SetEntry>, transitions: List<Transition>,
  notes?: String, policy_version: String
}
SetEntry {
  track_id: String, order: u32,
  in_sec: f64, out_sec: f64,
  energy_override?: f64,          // 1–10, escrito por el DJ
  notes?: String,                 // manual
  source: "manual"|"file"|"analizado"|"online"
}
Transition {
  from_order: u32, to_order: u32,
  kind: "cut"|"crossfade", overlap_sec: f64,   // 0 si cut
  notes?: String,                 // nota de empalme, manual
  eval: CompatibilityEval         // derivada, NO editable
}
CompatibilityEval {
  status: "ok"|"warn"|"block"|"unknown",
  compatible: bool,               // status ∈ {ok, warn}
  score: f64,                     // 0..1, redondeado a 3 decimales
  reason_codes: List<String>,     // ordenados, sin duplicados
  explanation: String,            // texto legible en español
  evidence_refs: List<String>,    // snapshot:/analysis:/metrics:/manual:
  policy_version: String,
  gates: List<String>             // p.ej. ["D8"] si aplica
}
SetIssue { code: String, order?: u32, message: String }
```

**Invariantes [R]:**
- I1 `entries.order` único y contiguo desde 1; un `track_id` no se repite dentro de un set.
- I2 `0 ≤ in_sec < out_sec ≤ duration_secs` de la pista (`duration_secs` existe: `src/store.rs:148`). Si no hay duración, `SetIssue UNKNOWN_DURATION`, nunca excepción en UI.
- I3 `overlap_sec = 0` para `cut`; para `crossfade`, `0 < overlap_sec ≤ min(salida A, entrada B)`, con `salida A = out_sec(A) − in_sec(A)`.
- I4 `transition.from_order + 1 == transition.to_order`; una transición por vecindad.
- I5 **Lo manual nunca se sobreescribe**: `energy_override`, `notes`, `in_sec`, `out_sec` y `Transition.notes` sólo cambian por acción explícita del DJ (BRIEF.md:37-38; patrón vigente `recommend.rs:95-114`). El análisis propone, no escribe.
- I6 `eval` se recalcula al cambiar pista, política o datos analizados; no se persiste como verdad (se guarda como caché con `policy_version`).
- I7 Ninguna operación de este contrato elimina ni reordena Playlist; `POST /playlists/{id}/sync` y `watch` pueden sustituir orden local (`DJ_WORKFLOW.md:27,331-332`) → el set es independiente de esa fuente.

---

## 2. Política de compatibilidad `set-compat-v1`

**[H]** Reutilizable: `camelot()` / `camelot_compatibility()` (`recommend.rs:41-93`), umbrales actuales BPM ≤3 % (`:319-329`) y energía |Δ|≤0,15 (`:343-353`), prioridad manual > analizado (`:95-114`). **[R]** La política es pura, versionada y determinista; toda salida lleva razón y evidencia (estilo `recommend.rs:360-377`).

### 2.1 Canonización de datos

| Dato | Fuente canónica | Regla |
|---|---|---|
| `key` | `manual` > `analizado` > `archivo` | `camelot_of` acepta `8A` o notación (`A minor`, `C`); usa mapeo por clase de tónica de `recommend.rs:66-74`. **[GATE D8]** El mapa de `db.rs:267-287` difiere; unificarlo es decisión humana con backfill. |
| `bpm` | `manual` > `analizado` > `archivo` | Positivo y finito; se rechaza BPM ≤0 (F0 §3). |
| `energy` | `energy_override` (manual) > `analizado` | **[GATE D8]** Escala canónica **1–10**. Mientras D8 no se cierre: `e10 = 1 + 9·e01` desde el sidecar 0–1 (`analysis.rs:51`); `Δ≤1,5` equivale al 0,15 actual. Toda evaluación expone `gates:["D8"]` si usó energía convertida. |

### 2.2 Reglas

| # | Regla | Clasificación | `reason_codes` | Texto al usuario |
|---|---|---|---|---|
| C1a | Misma key (8A↔8A) | **[R]**; **[H]** 1,0 en `recommend.rs:411` | `SET_KEY_SAME` | «Misma tonalidad (8A)» |
| C1b | Mismo número, distinta letra (8A↔8B) | **[R]**; **[H]** 0,6 en `recommend.rs:88-90` | `SET_KEY_RELATIVE` | «Misma tonalidad relativa (8A → 8B)» |
| C2 | +1 / −1 en el número, misma letra | **[R]**; **[H]** 0,75 en `:82-85` | `SET_KEY_ADJACENT` | «Un paso en el círculo (8A → 9A)» |
| C3 | **+7 en el número** | **[R/GATE D8]**; **[H]** hoy 0,0 (`:413`) | `SET_KEY_PLUS7` | «Salto de quinta (+7): pendiente de decisión humana, revisar auditivamente» |
| C4 | Cualquier otra combinación | **[R]** | `SET_KEY_REJECT` | «Tonalidades lejanas: cambiaría de color» |
| B1 | ΔBPM relativo ≤3 % | **[R]**; **[H]** `:321` | `BPM_WITHIN_3_PERCENT` (ya existe) | «BPM 120 → 121 (≤3 %, sin corrección)» |
| B2 | 3 % < Δ ≤6 % | **[R]** nuevo | `SET_BPM_WARN` | «Requiere pitch o transición corta» |
| B3 | Δ >6 % | **[R]** nuevo | `SET_BPM_REJECT` | «Salto de tempo demasiado grande» |
| E1 | Sube y Δ ≤1,5 | **[R/GATE D8]**; el motor no mira dirección (`recommend.rs:343-352`) | `SET_ENERGY_UP` | «Energía en subida (6,0 → 6,6)» |
| E2 | Llano (|Δ|≤0,3) | **[R]** | `SET_ENERGY_FLAT` | «Energía estable» |
| E3 | Baja Δ ≤1,5, **sólo última transición** | **[R/GATE D8]** | `SET_ENERGY_DOWN_OK` / `SET_ENERGY_DOWN_WARN` | «Bajada al cerrar» / «Bajada en mitad del set» |
| E4 | Δ >1,5 | **[R/GATE D8]** | `SET_ENERGY_REJECT` | «Cambio brusco de energía» |
| D0 | Falta key / BPM / energía | **[R]** no bloquea la reproducción | `SET_MISSING_KEY`, `SET_MISSING_BPM`, `SET_MISSING_ENERGY` | «Sin dato: compatibilidad no verificable; analizar o editar» |

**Semántica [R]:** `ok` = todas las reglas favorables; `warn` = avisos sin bloqueo (B2, E3 en mitad, C3 con D8 abierta); `block` = al menos una regla `*_REJECT`; `unknown` = falta dato (no bloquea, se muestra como «sin verificar»). `compatible = status ∈ {ok, warn}`. `reason_codes` se ordenan alfabéticamente y se deduplican (`recommend.rs:361-362`). `score` es la media ponderada de señales, redondeada a 3 decimales (`recommend.rs:358-372`); **nunca** se muestra sin su explicación.

### 2.3 Catálogo de razones legibles

| code | severity | explicación |
|---|---|---|
| `BPM_WITHIN_3_PERCENT` | ok | BPM del par dentro del 3 % |
| `SET_BPM_WARN` | warn | 3–6 %: requiere pitch o empalme corto |
| `SET_BPM_REJECT` | block | >6 %: salto de tempo excesivo |
| `SET_KEY_SAME` | ok | misma key Camelot (o dos notaciones equivalentes) |
| `SET_KEY_RELATIVE` | ok | mismo número Camelot, distinta letra |
| `SET_KEY_ADJACENT` | ok | ±1 en el círculo, misma letra |
| `SET_KEY_PLUS7` | warn + GATE D8 | +7: regla pendiente de aprobación humana |
| `SET_KEY_REJECT` | block | tonalidad lejana |
| `SET_ENERGY_UP` | ok | subida suave |
| `SET_ENERGY_FLAT` | ok | energía estable |
| `SET_ENERGY_DOWN_OK` | ok | bajada permitida al cierre |
| `SET_ENERGY_DOWN_WARN` | warn | bajada en mitad del set |
| `SET_ENERGY_REJECT` | block | salto de energía >1,5 |
| `SET_MISSING_KEY` / `SET_MISSING_BPM` / `SET_MISSING_ENERGY` | unknown | dato ausente, no verificable |

---

## 3. Funciones puras del dominio

Todas sin red, sin DB y sin reloj; deterministas (mismo input → mismo output), estilo `recommend.rs:197`. Se especifican en Rust/Dart, se implementan en F2.

| Función | Firma | Contrato |
|---|---|---|
| F1 `camelot_of` | `(key: String, scale?: String) -> Option<(u8,char)>` | Canoniza a `(1..12,'A'|'B')`; `None` si no interpretable. Base `recommend.rs:41-75`. **[GATE D8]** unificar con `db.rs:267-287`. |
| F2 `evaluate_pair` | `(a: TrackFacts, b: TrackFacts, policy, is_last: bool) -> CompatibilityEval` | Aplica §2.2; `is_last` habilita E3. Devuelve status, score, razones y evidencia. |
| F3 `validate_set` | `(set: Set) -> Vec<SetIssue>` | I1–I4, duración desconocida, pista sin archivo local. **Nunca** lanza excepción hacia UI. |
| F4 `energy_curve` | `(entries, samples: u32) -> Vec<(f64,f64)>` | Ver §4. Sin energía → hueco explícito `null`, nunca 0 inventado. |
| F5 `set_duration` | `(entries, transitions) -> f64` | Ver §4. |
| F6 `suggest_next` | `(current, candidates, policy, limit) -> List<Suggestion>` | Ver §5. Orden estable: score desc, luego `track_id` (`recommend.rs:379-385`). |
| F7 `plan_harmonic_order` | `(entries, policy) -> OrderPlan` | Ver §6. Devuelve **plan**, no aplica. |
| F8 `plan_energy_order` | `(entries, direction: "up"|"down") -> OrderPlan` | Ver §6. Devuelve **plan**, no aplica. |
| F9 `preview_transition` | `(set, from_order, overlap_sec, tail_sec) -> PreviewSpec` | Ver §7. Sólo especificación; la ejecución es del contrato de reproducción. |

**[R]** `TrackFacts = {track_id, bpm?, key?, energy?, source, duration_secs?}`. **[R]** Toda firma expone `policy_version` en su salida cuando aplica. **[R]** Las funciones no escriben archivos ni envían telemetría.

---

## 4. Puntos de entrada/salida, curva de energía y duración

**Puntos [R]:** `in_sec` y `out_sec` se definen **por pista**, sobre el archivo local. Se editan con onda y arrastre; se guardan manualmente; se muestran como `mm:ss`. Valor por defecto al crear un entry: `in_sec = 0`, `out_sec = duration_secs` (si se desconoce, `SetIssue UNKNOWN_DURATION` y el DJ debe fijarlo). Un `cue_point` existente (`store.rs:161-163`, máx. 4) se puede *copiar* a `in_sec` mediante acción explícita, nunca automáticamente.

**Duración [R]:**
```
segmento_i = out_sec(i) - in_sec(i)
set_duration = Σ segmento_i - Σ overlap_sec(t)   // t = crossfade entre vecinos
```
Con `cut` (`overlap=0`) resulta `Σ segmento_i`. Si `overlap > min(segmento_i, segmento_i+1)` → `SetIssue OVERLAP_TOO_LONG`, no se recorta en silencio.

**Curva [R]:** sobre la línea de tiempo reproducida, para cada pista se interpola linealmente desde `energy(in_sec)` hasta `energy(out_sec)`; en un crossfade se interpola entre la salida de A y la entrada de B durante `overlap_sec`. `energy_curve` devuelve `samples` pares `(t_sec, energy_1_10)`; si falta energía, el tramo se marca `null` y se dibuja discontinuo (no se rellena con 0 ni con la media).

**Ejemplo [R]:** `A{in=0,out=200,energy=6,0}`, `B{in=15,out=220,energy=6,6}`, `crossfade overlap=15`.
- `set_duration = 200 + 205 − 15 = 390 s` (sin crossfade: 405 s).
- Curva: 6,0 plana en A; entre `t=185..200` sube 6,0 → 6,6; 6,6 plana en B.
- Transición `A→B`: `cut` (sin solape) o `crossfade 15 s`; en ambos casos `eval` se calcula con los valores de energía **en los puntos de salida/entrada**, no con la media de la pista.

---

## 5. Sugerencia «siguiente compatible»

**[R]** Acción **opt-in**: el DJ pulsa «Siguiente compatible»; el sistema **nunca** añade pistas por su cuenta (prohíbe el auto-orden y el auto-sync del set; `DJ_WORKFLOW.md:27,331-332` describe ese riesgo en playlists).

```
Suggestion { track_id, title, eval: CompatibilityEval,
             reason_codes, explanation, evidence_refs, score }
suggest_next(current, candidates, policy, limit):
  1. descartar track_id ya presente en el set y el propio current
  2. evaluate_pair(current, candidato, policy, is_last=false)
  3. conservar status ∈ {ok, warn}; los block se ocultan y los unknown se agrupan aparte
  4. ordenar por score desc, luego track_id asc (recommend.rs:379-385)
  5. truncar a limit (default 10, máx. 100, como http.rs:2753)
  6. cada sugerencia expone su explicación y sus refs antes de aceptarse
```

**[H]** La base ya existe en `recommend.rs:197-387` y en `GET /tracks/{id}/recommendations` (`http.rs:2731-2762`), pero la app no la consume (F0 §1). **[R]** Reutilizar el motor como ayudante opcional; **si no hay motor o no hay análisis**, el set sigue funcionando y la sugerencia se marca «sin verificar» (BRIEF.md:34). **[R]** Aceptar una sugerencia añade un `SetEntry` al final y recalcula la transición; es deshacible.

---

## 6. Acciones explícitas: «Orden armónico» y «Por energía»

**[R]** Ninguna de las dos se ejecuta en segundo plano, al importar, al sincronizar ni al analizar. Requieren botón explícito, **previsualización del plan** y confirmación; siempre ofrecen deshacer atómico (BRIEF.md:39-40).

| Acción | Función | Orden resultante | Respeta |
|---|---|---|---|
| **Orden armónico** | `plan_harmonic_order` | Greedy estable desde el entry actual: elige el vecino con `C1 > C2 > C3 > C4` y mejor `B`; empates por `order` original y luego `track_id`. Si todo es `block`, mantiene el orden y avisa. | `in_sec`, `out_sec`, notas y overrides: **intactos**; `eval` se recalcula. |
| **Por energía** | `plan_energy_order` | `"up"` (ascendente, por defecto) o `"down"` (explícito). Empates por `order` original y `track_id`. | Igual; sólo reordena `entries.order`. |

```
OrderPlan { before: [order], after: [order], moves: [{track_id, from, to}],
            eval_after: [CompatibilityEval], undo_snapshot: Set }
```

**[R]** `apply_order_plan(plan)` es la única escritura permitida y sustituye `entries` por `after`; no toca `Transition.notes` (se reasocian por `track_id`, no por posición). **[R]** Tras aplicar, se muestran las razones de cada nueva vecindad; si alguna es `block`, se ofrece deshacer sin salir de la pantalla.

---

## 7. Preescucha del empalme

**[R]** Botón «Preescuchar empalme» en cada `Transition`. `preview_transition` devuelve:

```
PreviewSpec { source_a: file_local, from_a: out_sec - tail_sec, to_a: out_sec,
              source_b: file_local, from_b: in_sec, dur_b: overlap_sec + fade_sec,
              kind: "cut"|"crossfade", overlap_sec, fade_sec,
              gain_curve: "equal-power"|"linear", offline: true }
```

- **[R]** Sólo fuentes locales; **sin red** y sin descarga previa (patrón `now_playing_screen.dart:180-183`; detalle en `docs/f1/09-contrato-reproduccion.md`).
- **[R]** Por defecto `tail_sec = max(5, overlap_sec)`; `fade_sec = overlap_sec` para `crossfade`, `0,02 s` para `cut` (evita clic).
- **[R]** No modifica el set, la selección ni la cola; es cancelable; al terminar vuelve al punto anterior.
- **[R]** Si falta archivo local o duración: mostrar «Sin archivo local para preescuchar», **sin expulsar** de la pantalla (BRIEF.md:40).
- **[R]** La preescucha reproduce también la razón del eval («BPM 120 → 121; 8A → 9A; energía 6,0 → 6,6») antes o junto al audio, para que el DJ oiga y entienda el empalme.

---

## 8. Tabla completa de casos de prueba

Energía en escala canónica 1–10; entre paréntesis el valor 0–1 del sidecar (`e10 = 1+9·e01`). `ΔBPM% = |b−a|/a`. `status` calculado con `is_last=false` salvo TC-15.

| TC | BPM A/B | Key A/B | Energía A/B | Esperado | `reason_codes` |
|---|---|---|---|---|---|
| 01 | 120/121 | 8A/8A | 6,0 (0,55) / 6,6 (0,62) | ok · compatible | `BPM_WITHIN_3_PERCENT`, `SET_KEY_SAME`, `SET_ENERGY_UP` |
| 02 | 124/126 | 8A/9A | 6,4 / 6,4 | ok · compatible | `BPM_WITHIN_3_PERCENT`, `SET_KEY_ADJACENT`, `SET_ENERGY_FLAT` |
| 03 | 120/118 | 8A/7A | 5,5 / 6,1 | ok · compatible | `BPM_WITHIN_3_PERCENT`, `SET_KEY_ADJACENT`, `SET_ENERGY_UP` |
| 04 | 122/122 | 8A/8B | 7,3 / 7,2 | ok · compatible | `BPM_WITHIN_3_PERCENT`, `SET_KEY_RELATIVE`, `SET_ENERGY_FLAT` |
| 05 | 120/120 | 8A/3B | 6,4 / 6,9 | **warn** · compatible · `gates:["D8"]` | `SET_KEY_PLUS7`, `SET_ENERGY_UP` |
| 06 | 120/120 | 8A/2A | 6,0 / 6,2 | block | `SET_KEY_REJECT`, `SET_ENERGY_FLAT` |
| 07 | 100/110 | 8A/8A | 5,5 / 6,0 | block (Δ10 %) | `SET_BPM_REJECT`, `SET_KEY_SAME`, `SET_ENERGY_UP` |
| 08 | 120/124 | 8A/8A | 6,0 / 6,2 | warn (Δ3,33 %) | `SET_BPM_WARN`, `SET_KEY_SAME`, `SET_ENERGY_FLAT` |
| 09 | 120/120 | 8A/8A | 2,8 (0,20) / 9,1 (0,90) | block (Δ6,3) | `SET_ENERGY_REJECT`, `SET_KEY_SAME` |
| 10 | 120/120 | null/8A | null/6,4 | unknown · no bloquea | `SET_MISSING_KEY`, `SET_MISSING_ENERGY` |
| 11 | 120/123,6 | 8A/8A | 6,0/6,0 | ok (Δ exacto 3 %, límite inclusivo) | `BPM_WITHIN_3_PERCENT`, `SET_KEY_SAME`, `SET_ENERGY_FLAT` |
| 12 | 120/123,61 | 8A/8A | 6,0/6,0 | warn (justo sobre 3 %) | `SET_BPM_WARN`, `SET_KEY_SAME`, `SET_ENERGY_FLAT` |
| 13 | 120/127,2 | 8A/8A | 6,0/6,0 | warn (Δ exacto 6 %, límite inclusivo) | `SET_BPM_WARN`, `SET_KEY_SAME`, `SET_ENERGY_FLAT` |
| 14 | 120/127,21 | 8A/8A | 6,0/6,0 | block (justo sobre 6 %) | `SET_BPM_REJECT`, `SET_KEY_SAME`, `SET_ENERGY_FLAT` |
| 15 | 120/120 | 8A/8A | 7,0/5,8 (Δ1,2) | ok si `is_last=true`; warn si no | `SET_KEY_SAME`, `SET_ENERGY_DOWN_OK` / `SET_ENERGY_DOWN_WARN` |
| 16 | 120/120 | 8A/8A | 6,0/7,5 (Δ exacto 1,5) | ok · límite inclusivo | `SET_KEY_SAME`, `SET_ENERGY_UP` |
| 17 | 120/120 | `A minor`/`8A` | 6,4/6,4 | ok (misma key, dos notaciones) | `SET_KEY_SAME` (misma key tras canonizar) |
| 18 | 0/120 | 8A/8A | 6,0/6,0 | unknown · BPM inválido | `SET_MISSING_BPM`, `SET_KEY_SAME` |
| 19 | 120/120 | `no-es-una-nota`/8A | 6,0/6,0 | unknown | `SET_MISSING_KEY`, `SET_ENERGY_FLAT` |

**Casos de función [R]:**

| Función | Caso | Resultado |
|---|---|---|
| `set_duration` | A{0,200}, B{15,220}, crossfade 15 | 390 s; sin crossfade 405 s |
| `set_duration` | crossfade 40 con segmento B de 20 s | `SetIssue OVERLAP_TOO_LONG` |
| `validate_set` | `in_sec=120, out_sec=90` | `SetIssue BAD_IN_OUT` (no excepción) |
| `validate_set` | IDs duplicados / `order` 1,3 | `SetIssue DUPLICATE_TRACK` / `NON_CONTIGUOUS_ORDER` |
| `energy_curve` | tramo sin energía | par `null`, curva discontinua |
| `suggest_next` | 3 candidatos con scores 0,9 / 0,9 / 0,7 | orden por `track_id` entre empatados; `limit=2` |
| `plan_harmonic_order` | pares C4 + C1 disponibles | elige C1; notas y puntos intactos |
| `plan_energy_order("up")` | energías 7,0 / 5,0 / 6,0 | orden 5,0 → 6,0 → 7,0; `undo_snapshot` válido |
| `preview_transition` | sin archivo local | mensaje inline, sin cambio de pantalla |
| `evaluate_pair` | mismo input, dos llamadas | `CompatibilityEval` idéntico (determinismo) |

---

## 9. Contrato de exportación M3U / JSON

**[H]** Base existente: `GET /playlists/{id}/export?format=m3u|json` (`http.rs:1499-1558`) y archivos `playlist.json`/`playlist.m3u8` con rutas relativas y manifiesto `juicy-crush-portable-v1` (`export.rs:350-493`, `:455-463`, `:472-490`). El cliente ya tiene `exportPlaylistText`/`exportPlaylistFiles` (`api.dart:223-246`).

**[R]** Nuevo contrato para sets, sin cambiar el de playlists:

- **M3U (`set.m3u8`, UTF-8):** `#EXTM3U`, `#PLAYLIST:<título>`, y por entry `#EXTINF:<duración_segmento>,<título>` + **ruta relativa** al MP3 (`out_dir` como base, `export.rs:132-139`). **[R]** M3U **vainilla**: no se inventan directivas propietarias; la compatibilidad vive en el JSON hermano. Un reproductor ajeno ve una lista ordenada reproducible.
- **JSON (`set.json`):** `format: "juicy-crush-set-v1"`, `policy_version`, `created_at`, `updated_at`, `entries[]` y `transitions[]` con `eval{status,score,reason_codes,explanation,evidence_refs,gates}`. Incluye `in_sec`, `out_sec`, `energy_override`, `notes`, `source` y `sha256` de cada archivo (`export.rs:402,450`).

```json
{
  "format": "juicy-crush-set-v1",
  "id": "s1", "title": "Viernes", "policy_version": "set-compat-v1",
  "entries": [
    {"order":1,"track_id":"t1","title":"A","file":"max/01 - A.mp3",
     "in_sec":0,"out_sec":200,"energy_override":6.0,"notes":"intro larga","source":"manual"},
    {"order":2,"track_id":"t2","title":"B","file":"max/02 - B.mp3",
     "in_sec":15,"out_sec":220,"energy":6.6,"source":"analizado"}
  ],
  "transitions": [
    {"from_order":1,"to_order":2,"kind":"crossfade","overlap_sec":15,
     "notes":"cortar antes del drop",
     "eval":{"status":"ok","compatible":true,"score":0.91,
       "reason_codes":["BPM_WITHIN_3_PERCENT","SET_KEY_ADJACENT","SET_ENERGY_UP"],
       "explanation":"BPM 120 → 121; 8A → 9A; energía 6,0 → 6,6",
       "evidence_refs":["snapshot:t2@1500","analysis:t2@v3"],
       "policy_version":"set-compat-v1","gates":[]}}
  ],
  "total_duration_sec":390,
  "notes":null
}
```

**[R]** Reglas de import/round-trip: (1) rutas **relativas**, nunca absolutas ni con credenciales/tokens (patrón `export.rs:52-55,132-139`); (2) campos desconocidos se ignoran con aviso, no error; (3) `format` desconocido → «No se puede importar este set» sin borrar nada; (4) `policy_version` distinta → recalcular `eval`, conservar notas y puntos; (5) exportar nunca modifica el set; (6) round-trip idempotente: exportar → importar → exportar da el mismo JSON salvo `updated_at`. **[R]** `total_duration_sec` es derivado y se valida con F5.

---

## 10. Viabilidad y licencias de formatos de software de DJ

**[H]** NO ENCONTRADO soporte ni dependencia de formatos de DJ en `src/*.rs` ni `app/lib/**` (alcance F0 §5). **[?]** Sin fuente primaria verificada en este informe, el estado legal y la estabilidad de esquemas quedan **sin fuente verificada**; no se asume que son libres. Escalar a agente 12 + humano/legal (`DECISIONS.md:25`, D-F0-16; K-10).

| Formato | Naturaleza observada | Viabilidad | Licencia / gate |
|---|---|---|---|
| M3U / M3U8 | Texto plano, ya exportado (`http.rs:1509-1520`, `export.rs:472-490`) | **Alta** como contrato primario; sin extensiones | **[?]** De facto, sin órgano de estandarización verificado aquí; registrar como «texto abierto», no como «estándar certificado» |
| JSON | Texto abierto, ya exportado (`http.rs:1522-1550`, `export.rs:455-463`) | **Alta** como contrato de verdad del set | **[?]** Sintaxis abierta; el *esquema* `juicy-crush-set-v1` es propio y versionado por nosotros |
| rekordbox (BD interna / XML de proveedor) | **[?]** no en repo | **Baja** sin decisión: BD binaria no documentada aquí; XML de proveedor con esquema controlado por el fabricante | **[GATE]** Verificar documentación oficial + licencia de uso/reexportación; sin ingeniería inversa de software de terceros |
| Serato (`.crate`) | **[?]** no en repo | **Baja**: formato binario no documentado aquí | **[GATE]** Igual; requiere dictamen legal antes de cualquier lectura/escritura |
| Traktor (`.nml`), djay, VirtualDJ | **[?]** no en repo | **Media**: algunos son XML de proveedor, pero la compatibilidad real depende de versión y campos propietarios | **[GATE]** Verificar cada esquema y su licencia; conector opcional, nunca bloqueante |

**[R]** Plan aprobable: (a) M3U + JSON como contrato primario y portable; (b) cada formato propietario detrás de un conector **opcional** y de una decisión humana por formato; (c) el DJ nunca se queda sin exportar porque falte un conector; (d) sin envío de biblioteca a servicios externos (`DECISIONS.md:24`).

---

## 11. Aceptación, KPI y puertas

**[R]** Criterios de aceptación verificables (K7 en `docs/f0/PROYECTO.md:22`):

| # | Criterio | Medición |
|---|---|---|
| A1 | 100 % de pares vecinos exponen `reason_codes` + `explanation` legible | `cargo test` sobre los 19 TC de §8 |
| A2 | Determinismo y pureza | mismo input → mismo `CompatibilityEval` (TC final de §8); 0 llamadas de red/DB en F1–F9 |
| A3 | Lo manual nunca se sobreescribe | test: analizar después de editar `in/out`, notas y `energy_override` → valores intactos |
| A4 | Acciones nunca automáticas | test widget: importar/sincronizar/analizar no cambia `entries.order`; sólo `apply_order_plan` lo cambia |
| A5 | Preescucha offline | test: sin red, `PreviewSpec` apunta a archivos locales; sin archivo → mensaje inline sin salir |
| A6 | Exportación válida | round-trip M3U + JSON (§9); sin rutas absolutas ni tokens |
| A7 | Sin regresión de Playlist | `git diff` sin cambios en contrato de playlists; D-F0-10 respetada |

**Puertas humanas [GATE] (no las cruza un agente):**
- **D8** (`DECISIONS.md:21`, `PROYECTO.md:40`): canonizar el mapa Camelot, fijar escala de energía 1–10, conversión desde 0–1 y aceptar la regla **+7**. Hasta que se cierre, C3 y E1–E4 llevan `gates:["D8"]` y se muestran como «pendiente de decisión humana», nunca como verdad.
- **D-F0-10** (`DECISIONS.md:19`): Set como entidad nueva; no sustituir playlists.
- **D-F0-16** (`DECISIONS.md:25`): dictamen legal sobre licencias de formatos DJ.
- **Agentes 1, 2, 3, 4, 12** (`CONSOLIDACION.md:23-35`): este contrato requiere sus veredictos antes de F2.

**Objeciones esperadas a registrar:** el agente 5 puede disentir de la conversión de energía; el agente 12 puede vetar cualquier conector de formato propietario; el agente 9 debe confirmar que `PreviewSpec` encaja con su contrato de reproducción.

---

## Resumen (≤25 líneas)

- **Contrato:** `Set`, `SetEntry`, `Transition`, `CompatibilityEval` con 7 invariantes (I1–I7); Set nuevo, no reemplaza Playlist (D-F0-10).
- **[H]** Base real verificada: orden persistente (`model.rs:26,59-66`), cola volátil (`now_playing_screen.dart:180-183`), recomendaciones explicables sin consumer en app (`recommend.rs:197-387`; `http.rs:2731-2762`), energía en análisis (`analysis.rs:51`).
- **[R]** Camelot: mismo número, ±1 y **+7**; el +7 queda **warn + GATE D8** porque hoy da 0,0 (`recommend.rs:413`).
- **[R/GATE D8]** Dos mapas Camelot en conflicto (`db.rs:267-287` vs `recommend.rs:68-74`) y escala de energía 1–10 pendiente de humano (`DECISIONS.md:21`).
- **[R]** BPM: ≤3 % ok, 3–6 % warn, >6 % block; energía: subida/llana ok, bajada sólo al cierre, salto >1,5 block.
- **[R]** 16 reason codes legibles, con `status`, `score`, `evidence_refs` y `policy_version`; `unknown` no bloquea.
- **[R]** 9 funciones puras; 19 casos de compatibilidad + 10 casos de función; límites inclusivos 3 %/6 %/1,5.
- **[R]** `in/out` por pista con validación; `set_duration = Σ(out−in) − Σoverlap`; curva lineal con huecos `null`, nunca valores inventados.
- **[R]** Sugerencia «siguiente compatible» opt-in; «Orden armónico» y «Por energía» con plan, confirmación y deshacer: **nunca automáticos**.
- **[R]** Preescucha del empalme offline, cancelable, sin tocar cola ni set; razón audible junto al audio.
- **[R]** Exportación M3U vainilla + `juicy-crush-set-v1` JSON con `eval`, puntos y rutas relativas; round-trip idempotente.
- **[?]** Formatos DJ propietarios sin fuente verificada: conectores opcionales bajo D-F0-16; M3U/JSON son el contrato primario.
- **Sin código modificado:** único archivo escrito `docs/f1/08-contrato-sets.md`.
