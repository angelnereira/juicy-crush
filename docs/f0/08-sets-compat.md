# F0 · Agente 8 — Sets y compatibilidad

Fecha de lectura: 2026-12-01 · Alcance: `app/lib/**`, `src/{model,store,recommend,export,http,analysis}.rs`, `docs/DJ_WORKFLOW.md`, `docs/f0/{BRIEF,PROYECTO}.md`.
Convención: **[H]** hecho leído hoy · **[I]** inferencia de dominio · **[?]** desconocido / sin fuente verificada · **[R]** regla propuesta para el dominio objetivo.

---

## 1. Qué existe hoy para PREPARAR sets

| Capacidad | Estado y evidencia |
|---|---|
| Orden de pistas en playlist | **[H]** `Vec<Track>` ordenado + `Track.index`: `src/model.rs:26`, `src/model.rs:59-66`. Reordenado en UI: `app/lib/screens/library_screen.dart:940-964`; envía la lista completa de IDs (`app/lib/api.dart:145-153`). Restaurar orden original: `library_screen.dart:981-1022`, `api.dart:158-166`. |
| Cola de reproducción | **[H]** `now_playing_screen.dart:180-204` (`_publishQueue`), `:290-311` (`_applyQueue`, `_seedQueueFromSelection`), `:323-373` (`_loadLibraryQueue`), panel «Cola de reproducción» en `:1126-1154`. **[H]** Es **sólo metadatos en memoria**, sin DB ni red en el handler (`now_playing_screen.dart:180-183`); se reconstruye desde servidor (`:325-354`) o queda reducida a la pista seleccionada si no hay servidor (`:323-324`, `:370-372`). **[I]** Es estado efímero de sesión, no un artefacto persistente. |
| Recomendaciones | **[H]** Motor puro y determinista: `src/recommend.rs:17,19-27,197-387`, con `reason_codes`, `explanation`, `evidence_refs` y `model_version` (`:360-377`). Endpoint `GET /tracks/{id}/recommendations`: `src/http.rs:2731-2762`. **[H]** **NO ENCONTRADO** consumers en la app: `app/lib/api.dart` no expone método de recomendaciones (búsqueda en `api.dart`: 73 métodos, ninguno `recommend`), y `app/lib/screens/*.dart` no referencia `recommend`. **[I]** La explicabilidad ya existe en Rust pero no llega al DJ. |
| Campos BPM / key / energía | **[H]** `StoredTrack.bpm`, `musical_key`, `notes`, `cue_points` (máx. 4): `src/store.rs:143-177` (`:151`, `:153`, `:157`, `:161-163`). **[H]** Edad de edición: lo manual gana sobre el análisis en `src/recommend.rs:95-114`. **[H]** Energía **no** es campo de pista: vive en `AnalysisResult.energy`: `src/analysis.rs:51`, calculada en `:129`, `:343`; se lee de sidecars en `src/export.rs:369-373`. **[H]** La app la consume en filtros (`app/lib/widgets/filter_sheet.dart:21,130,176,393-396`) pero no la muestra como chip (BPM/key sí: `search_screen.dart:409-416`). **[H]** `Track` de Flutter no tiene BPM/key/energía: `app/lib/models.dart:1-34`. |
| Entidad «Set» | **NO ENCONTRADO**. Alcance verificado: `app/lib/models.dart` (sólo `Track`, `TrackList`, `ProgressLine`, `RemoteFile`: `:1-96`), `app/lib/app_state.dart` (sólo ajustes: `:7-79`), `src/model.rs` (`SourceKind`, `Track`, `Playlist`: `:3-66`), `src/store.rs` (`StoredTrack`/`StoreData`, sin `struct Set`: `:143-177`), rutas en `src/http.rs` (sin `/sets`: `:278`). **[H]** «Mix» aparece sólo como etiqueta de playlist por título (`library_screen.dart:2414`) y como carpeta de salida (`app/lib/app_state.dart:22`). **[I]** Hoy un «set» sería una playlist reordenada + cola efímera; no hay entrada/salida, notas de transición ni compatibilidad entre vecinas. |

---

## 2. Modelo de dominio propuesto para Set

**[I/R]** Entidad nueva, persistente y local-first. Tipos sugeridos (no implementados):

```
Set { id, title, created_at, updated_at,
      entries: [SetEntry], transitions: [Transition], notes?: String }
SetEntry { track_id, order, in_sec, out_sec,       // entrada/salida sobre el archivo
           energy_override?: f64,                  // corrección manual, nunca sobreescrita
           notes?: String }
Transition { from_order, to_order, kind: "cut"|"crossfade",
             overlap_sec: f64, notes?: String,     // nota de transición del DJ
             eval: CompatibilityEval }             // calculada, NO editable a mano
CompatibilityEval { compatible: bool, score: f64, reason_codes: [String],
                    explanation: String, evidence_refs: [String],
                    policy_version: String }
```

Reglas de propiedad **[R]**: la BD local es fuente de verdad (BRIEF.md:34); `energy_override` y `notes` son manuales y **nunca** se sobreescriben con análisis (BRIEF.md:37-38; patrón ya vigente en `recommend.rs:95-114`); `eval` es derivada y se recalcula, no se persiste como verdad. `in_sec`/`out_sec` deben satisfacer `0 ≤ in < out ≤ duration_secs` (el dato de duración existe: `store.rs:148`). La cola de reproducción actual (`now_playing_screen.dart:290-298`) se convierte en *proyección* de `Set.entries`, no en su almacenamiento.

---

## 3. Reglas de compatibilidad explícitas y explicables

**[H]** Base reutilizable: `camelot()` y `camelot_compatibility()` en `src/recommend.rs:41-93`; mapeo canónico por clase de tónica en `:66-74`. **[H]** Umbrales actuales del motor: BPM relativo ≤3 % (`:319-329`), misma energía ≤0,15 (`:343-353`), Camelot mismo número 1,0 / adyacente 0,75 / relativo 0,6 / resto 0,0 (`:77-93`). **[H]** Prioridad de datos: manual > analizado (`:95-114`).

**[R]** Reglas objetivo para pares vecinos (política `set-compat-v1`):

| # | Regla | Clasificación | Razón mostrada al usuario |
|---|---|---|---|
| C1 | Mismo número Camelot (8A↔8B) | **[R]**; **[H]** motor ya da 0,6 (`recommend.rs:88-90`) | «Misma tonalidad relativa (8A → 8B)» |
| C2 | +1 / −1 en el número, misma letra | **[R]**; **[H]** motor da 0,75 (`recommend.rs:82-85`) | «Un paso en el círculo de Camelot (8A → 9A)» |
| C3 | +7 en el número | **[R]** (dada por la tarea); **[?]** **NO implementada**: `(8A,3B)` → 0,0 (`recommend.rs:413`). Requiere decisión humana antes de fijarla (puerta análoga a D8 en PROYECTO.md:40) | «Salto de quinta (+7): revisar auditivamente» |
| C4 | Otro número / otra letra | **[R]** | «Tonalidades lejanas: cambiaría de color» |
| B1 | ΔBPM relativo ≤3 % | **[R]**; **[H]** umbral en `recommend.rs:321` | «BPM 120 → 121 (≤3 %, sin corrrección)» |
| B2 | 3 % < Δ ≤6 % | **[I/R]** nuevo, no en código | «Requiere pitch o transición corta» |
| B3 | Δ >6 % | **[I/R]** nuevo, no en código | «Salto de tempo demasiado grande» |
| E1 | Energía sube y Δ ≤0,15 | **[I/R]**; el motor sólo mide similitud, no dirección (`recommend.rs:343-352`) | «Energía en subida (0,55 → 0,62)» |
| E2 | Δ ≤0,15 en llano | **[R]**; **[H]** `ENERGY_SIMILAR` | «Energía estable» |
| E3 | Bajada ≤0,15 | **[I/R]** permitida sólo al cierre del set | «Bajada suave al cerrar» |
| E4 | Δ >0,15 | **[I/R]** | «Cambio brusco de energía» |
| D0 | Falta BPM/key/energía | **[I/R]** no bloquear: `SET_MISSING_DATA` y pedir análisis manual | «Sin key analizada: compatibilidad no verificable» |

**[I]** La dirección de energía y el +7 son inferencias de práctica de DJ, **no** hechos del código. **[I]** Toda razón debe llevar `source_ids` internos estilo `snapshot:`/`analysis:`/`metrics:` (`recommend.rs:239-242,368-369`) y `policy_version`, de modo que el usuario pueda auditar por qué. **[?]** No se encontró normalización documentada de energía 0–1 en la app; `filter_sheet.dart:393-396` admite 0–1 o 0–100, ambigüedad a resolver en F1.

---

## 4. Funciones puras y casos de prueba

**[I]** Funciones puras propuestas (sin red, sin DB, deterministas; estilo `recommend.rs:197`):

- `camelot_of(key, scale?) -> Option<(u8,char)>` — reutilizable desde `recommend.rs:41` (hoy privada; habría que hacerla `pub` en F2).
- `evaluate_pair(a: TrackFacts, b: TrackFacts, policy) -> CompatibilityEval` — aplica C1–C4, B1–B3, E1–E4, D0; devuelve `reason_codes` ordenados y `explanation` legible.
- `energy_curve(entries, sample_points) -> Vec<(f64,f64)>` — interpola la energía normalizada entre el punto de entrada y el de salida de cada pista, ponderando por duración reproducida.
- `set_duration(entries, transitions) -> f64` — `Σ(out−in)` menos `Σ(overlap)` de transiciones `crossfade`; sin crossfade equivale a `Σ duration_secs`.
- `validate_set(set) -> Vec<SetIssue>` — rangos `in/out`, duplicados, pista sin archivo local.

Tabla de casos (reason codes **propuestos**; los marcados *existen* ya están en código):

| Par (A → B) | BPM A/B | Key A/B | Energía A/B | Resultado | `reason_codes` |
|---|---|---|---|---|---|
| 1 | 120/121 | 8A/8A | 0,55/0,62 | compatible | `BPM_WITHIN_3_PERCENT`*, `SET_KEY_SAME`, `SET_ENERGY_UP` |
| 2 | 124/126 | 8A/9A | 0,60/0,60 | compatible | `BPM_WITHIN_3_PERCENT`*, `SET_KEY_ADJACENT`, `SET_ENERGY_FLAT` |
| 3 | 120/118 | 8A/7A | 0,50/0,57 | compatible | `BPM_WITHIN_3_PERCENT`*, `SET_KEY_ADJACENT`, `SET_ENERGY_UP` |
| 4 | 122/122 | 8A/8B | 0,70/0,69 | compatible (relativo) | `SET_KEY_RELATIVE`, `SET_ENERGY_FLAT` |
| 5 | 120/120 | 8A/3B | 0,60/0,65 | revisar (+7) | `SET_KEY_PLUS7`, `SET_ENERGY_UP` — **[?]** motor hoy: 0,0 |
| 6 | 100/110 | 8A/8A | 0,50/0,55 | **incompatible** | `SET_BPM_REJECT` (Δ10 %) |
| 7 | 120/124 | 8A/2A | 0,55/0,58 | **incompatible** | `SET_BPM_WARN`, `SET_KEY_REJECT` |
| 8 | 120/120 | 8A/8A | 0,20/0,90 | **incompatible** | `SET_ENERGY_REJECT` |
| 9 | 120/120 | null/8A | null/0,60 | no verificable | `SET_MISSING_DATA` (no bloquea) |
| 10 | 120/120 | `A minor`/`8A` | 0,60/0,60 | compatible (misma key, dos notaciones) | `SET_KEY_SAME` — mapeo en `recommend.rs:68-74` |

Curva y duración **[I]**: con entradas `[{A: in=0,out=200,energy=0,55},{B: in=15,out=220,energy=0,62}]` y crossfade de 15 s, `set_duration = 200 + 205 − 15 = 390 s`; la curva sube de 0,55 a 0,62 durante la transición y se mantiene llana dentro de B. Sin crossfade: 405 s. Caso límite: `in ≥ out` o `out > duration_secs` → `SetIssue`, no excepción en UI.

---

## 5. Exportación M3U/JSON y viabilidad de formatos de DJ

**[H]** Hoy existen dos exportaciones de playlist:
- Texto `GET /playlists/{id}/export?format=m3u|json`: `src/http.rs:1499-1558`. M3U usa `#EXTM3U`, `#PLAYLIST`, `#EXTINF` y nombre `{:02} - {título}.mp3` (`:1509-1520`); JSON incluye `position,id,title,url,duration_secs,bpm,musical_key,genre,notes,tags,cue_points,lyrics` (`:1522-1550`).
- Archivos en disco `playlist.json` + `playlist.m3u8` + sidecars, con rutas **relativas** y manifiesto `juicy-crush-portable-v1`: `src/export.rs:350-493` (`:455-463`, `:472-490`), verificado en `src/export.rs:588-621`.

**[I]** Para Set: reutilizar M3U **vainilla** (lista ordenada + `#EXTINF`; la compatibilidad se guarda aparte en JSON, para no inventar extensiones que otros reproductores ignorarían) y ampliar el JSON con `entries[].in_sec/out_sec/energy_override/notes` y `transitions[].eval{reason_codes,explanation,policy_version}`. **[I]** `m3u8` ya es UTF-8 en el código actual (`export.rs:488`); mantener el virtual-key del manifest para detectar versiones al importar. **[H]** El cliente ya tiene `exportPlaylistText`/`exportPlaylistFiles` (`api.dart:223-246`), sin cambio de contrato de red.

**[I/?]** Viabilidad de formatos propietarios (rekordbox, Serato, Traktor, djay, VirtualDJ): **NO ENCONTRADO** ningún soporte ni dependencia en el repo (búsqueda en `src/*.rs` y `app/lib/**`). No asumir que son libres: el formato de base de datos de rekordbox/Serato es binario y no documentado públicamente en este repo; los formatos XML de algunos productos son esquemas de proveedor sujetos a sus términos. **[?]** Sin fuente primaria verificada en este informe: licitud, estabilidad del esquema y permisos de reexportación quedan **sin fuente verificada** → escalar a humano/legal (K-10) antes de cualquier implementación. **[R]** Plan seguro: (a) M3U + JSON abiertos como contrato primario; (b) cada formato de DJ como conector opcional detrás de decisión humana, con datos propios del usuario y sin ingeniería inversa de software de terceros; (c) nunca Bloquear al DJ si el conector no está disponible.

---

## KPI (verificables)

**[I]** Estado actual (K7 en `docs/f0/PROYECTO.md:22`): 0 % de pares vecinos con razón explicable en UI (no hay Set ni consumers de `recommend`); 2/2 formatos abiertos exportados para playlist, 0/2 con campos de set. Objetivo: 100 % de pares con `reason_codes` + explicación; M3U y JSON válidos y round-trip; medir con `cargo test` sobre `evaluate_pair` (tabla §4) + `flutter test` de exportación.

---

## Resumen (≤25 líneas)

- **Confirmado:** orden de playlist persistente (`src/model.rs:26,59-66`; `library_screen.dart:940-964`); cola de reproducción efímera (`now_playing_screen.dart:180-183,290-311`); motor de recomendaciones determinista y explicable (`src/recommend.rs:197-387`) con endpoint (`src/http.rs:2731-2762`); campos BPM/key/cues (`src/store.rs:151-163`) y energía sólo en análisis (`src/analysis.rs:51,343`).
- **Refutado:** que la app consuma recomendaciones — `api.dart` no expone método `recommend` y `screens/*.dart` no las referencia.
- **NO ENCONTRADO (alcance declarado):** entidad «Set» en `app/lib/{models,app_state}.dart`, `src/{model,store}.rs` ni rutas `/sets` en `src/http.rs`; energía como campo de pista; regla +7 de Camelot en `src/recommend.rs:77-93` (devuelve 0,0 en `:413`).
- **Causas raíz:** modeloFlutter `Track` sin DJ fields (`app/lib/models.dart:1-34`); cola en memoria reconstruida desde servidor (`now_playing_screen.dart:323-372`); energía confinada a sidecars (`export.rs:369-373`); filtros permiten energía 0–1 o 0–100 sin normalizar (`filter_sheet.dart:393-396`).
- **Propuesto:** `Set/SetEntry/Transition/CompatibilityEval`; 11 reglas con `reason_codes`; 5 funciones puras; 10 casos de prueba; M3U vainilla + JSON ampliado.
- **Bloqueos con humano:** fijar regla +7 y dirección de energía (análoga a D8, `PROYECTO.md:40`); normalización de energía; licencias/esquemas de formatos DJ proprietary sin fuente verificada (K-10).
- **Sin cambios de código:** único archivo escrito `docs/f0/08-sets-compat.md`.
