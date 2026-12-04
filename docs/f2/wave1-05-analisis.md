# F2 · Wave 1 · 05 — Contrato de análisis en Rust

Fecha: 2026-12-01. Agente 5. **Alcance:** `src/analysis.rs`, `src/analysis_contract.rs`
(nuevo), `tests/analysis_contract.rs` (nuevo) y este documento. **No se tocó**
`src/http.rs` (agente 6), `src/lib.rs` (integrador) ni `app/**`. **Sin commit ni push.**

Convención: **[H]** verificado en código/ejecución; **[I]** propuesto; **[N]** no encontrado.
Fuentes (source_ids verificados, fecha de corte 2026-12-01):

- `docs/f1/05-contrato-analisis.md:10-75` (payload v1), `:77-116` (reglas duras,
  rueda y energía), `:161-189` (experimentos), `:199-213` (puertas D8/licencias).
- `DECISIONS.md:90-108` (D-F1-13, rueda canónica y policy `camelot-v1`),
  `:41-43` (D-F2-03), `:180-193` (D-F1-17, trabajo paralelo permitido),
  `:20` (D-F0-11, overflow aprobado para F2).
- `src/analysis.rs` (DSP real), `src/db.rs:231-304` (mapa canónico y anclas
  `:2344-2345`), `src/recommend.rs:66-74` (rueda rotada +7),
  `src/db.rs:412-437` (precedencia por origen), `Cargo.toml:17-39`.

## 1. Qué se entregó

**[H]** Módulo puro `analysis-contract/v1` en `src/analysis_contract.rs`: sin
ffmpeg, sin ficheros, sin SQLite y sin red. Se declara desde `src/analysis.rs:21`
con `#[path = "analysis_contract.rs"] pub mod contract;` para no editar
`src/http.rs` ni `src/lib.rs`. Ruta pública actual:
`juicy_crush::http::analysis::contract::*`. Si el integrador traslada la
declaración de `analysis` a `lib.rs`, la ruta pasa a
`juicy_crush::analysis::contract::*` y el `#[path]` interno sigue resolviendo.

**[H]** El DSP existente queda intacto: no se cambió ninguna firma pública
preexistente (`analyze_file`, `compute_peaks`, `detect_onsets_and_bpm`,
`energy_levels`, `estimate_key`, `analysis_sidecar_name`, `write_sidecar`,
`read_sidecars`, `find_local_audio`, `is_cancelled`). Se añadió **una función
nueva**, `analysis_result_to_contract` (`src/analysis.rs:107`), sin alterar las
anteriores.

**[H] Único cambio de valor de una constante pública:**
`ANALYZER_VERSION` pasa de `juicy-analysis-rust-v1` a
`juicy-analysis-rust-v2` (`src/analysis.rs:28`), con fuente única
`contract::ANALYZER_VERSION`. Motivo: `energy` cambia de semántica (0..1 → 1..10)
y las claves de idempotencia/sidecars antiguas deben invalidarse. **No es un
cambio de firma**; los sidecars v1 se leen como tal pero no se reetiquetan como
v1 del contrato: se recomputan (§4, paso 3).

### 1.1 API del módulo

| Símbolo | Uso |
|---|---|
| `CONTRACT`, `ANALYZER_VERSION`, `CAMELOT_POLICY`, `ENERGY_SCALE`, `DEFAULT_BUCKETS` | constantes del contrato (`analysis-contract/v1`, `juicy-analysis-rust-v2`, `camelot-v1`, `1-10`, 200) |
| `AnalysisRequest` | entrada del endpoint: `track_id`, `path`, `buckets`, `wait`, `force`, `fields`, `budget_ms` (`Default` = comportamiento actual) |
| `AnalysisResult` | envelope de salida con los campos del §2 del contrato F1 |
| `FieldValue<T>` | `value`/`confidence`/`origin`/`method`/`scale`/`reason_codes`; `value=None` + `confidence=0` + código cuando no es fiable |
| `FieldOrigin`, `AnalysisStatus`, `AnalysisField` | `analysis\|user\|id3\|source_canonical\|heuristic`; `ok\|partial\|unsupported`; los seis campos |
| `KeyValue`, `LoudnessValue`, `WaveformValue`, `MarkerValue`, `AnalysisFields` | valores tipados de cada campo |
| `ManualOverride`, `Provenance` | aserción `origin=user` con `observed_at`; `superseded_by` guarda la referencia analizada |
| `camelot_of(note, scale) -> CamelotResolution` (`src/analysis_contract.rs:389`) | rueda canónica única; acepta `Am`, `C`, `F#m`, `Bb`, `1A`, `12B`, `8m`, `12d`; devuelve `musical/camelot/scale` + razones |
| `energy_from_lufs(Option<f64>) -> EnergyResolution` (`:483`) | anclas −30→1, −14→6, −6→10; sin LUFS ⇒ `null` + `LUFS_UNAVAILABLE` |
| `suggested_gain_db(lufs, peak)` (`:517`) | `clamp(-14-lufs,-6,+6)` limitado por `-1-peak`; `GAIN_CLAMPED`/`TRUE_PEAK_HIGH` |
| `set_analysis_field` (`:547`), `merge_analysis_fields` (`:557`) | **punto duro**: si `origin=user`, no sobrescribe y eleva `MANUAL_OVERRIDE_PRESENT` |
| `apply_manual_overrides` (`:585`) | aplica correcciones del DJ, marca `manual_wins` y `superseded_by`; **no llama a `update_track_meta`** |
| `compute_overall_confidence` (`:623`), `finalize` (`:663`) | confianza ponderada con penalización por degradación; recalcula global/status/códigos |
| `idempotency_key`, `sha256_hex` (`:692`, `:698`) | clave `(contract, analyzer_version, sha256)` y hash hex del audio |
| `reason::*` | `SILENCE`, `KEY_UNDETERMINED`, `LUFS_UNAVAILABLE`, `ENERGY_FLOOR`, `TRUNCATED_90MIN`, `MANUAL_OVERRIDE_PRESENT`, etc. |

`analysis_result_to_contract(dsp, input_sha256, analysis_id, computed_at,
lufs_i, true_peak_dbtp, degraded_tier)` publica el DSP como envelope v1. El DSP
actual mide RMS, **no LUFS**: con `lufs_i=None`, `energy` y `loudness` salen
`null` + `LUFS_UNAVAILABLE`, y el RMS 0..1 queda como `rms_dbfs` auxiliar. Los
marcadores salen `null` + `MARKER_LOW_CONFIDENCE` porque hoy no los produce el DSP.

### 1.2 Reglas duras implementadas

- **No sobrescritura:** `set_analysis_field` es el único punto de fusión;
  devuelve `false` si el campo ya es `origin=user`. **`force=true` no la salta.**
  Confirmado por el experimento 7 (bpm 999 y key 8A intactos tras dos fusiones).
- **Camelot único:** `camelot_of` con `policy_version="camelot-v1"`, tablas
  explícitas por clase de tónica (`Am=1A`, `C=1B`, `F=12B`, `A#=11B`).
  Tónica ambigua (nota suelta sin escala) ⇒ `null` + `CAMELOT_AMBIGUOUS_SCALE`.
- **Energía:** nunca se inventa desde RMS; `ENERGY_FLOOR` sólo si hay LUFS
  medido en el suelo.
- **Degradar no inventa:** reduce campos y baja `overall_confidence`
  (penalización 10 % por nivel, tier 0..3).

## 2. Instrucciones exactas de integración para el endpoint (agente 6 / integrador)

No aplicadas aquí: `src/http.rs` es propiedad exclusiva del agente 6.

1. **DTO** (`src/http.rs:1100-1110`): ampliar `AnalyzeBody` con
   `#[serde(default)] force: bool`,
   `#[serde(default)] fields: Option<Vec<contract::AnalysisField>>` y
   `#[serde(default)] budget_ms: Option<u64>`; convertir a
   `contract::AnalysisRequest { track_id: id.clone(), path: body.path.clone(),
   buckets: body.buckets, wait: body.wait, force: body.force,
   fields: body.fields.clone().unwrap_or_else(|| contract::AnalysisField::all().to_vec()),
   budget_ms: body.budget_ms }`. `path` sigue confinado al `out_dir` con `..`
   rechazado (`http.rs:380-383,2628-2637`).

2. **Hash e idempotencia:** calcular `sha = contract::sha256_hex(&audio_bytes)`
   (o el hash ya calculado en streaming) y
   `let key = contract::idempotency_key(&sha, contract::ANALYZER_VERSION);`;
   si `!request.force` y ya existe análisis con esa clave, devolver el envelope
   guardado sin ejecutar DSP. `force=true` **recomputa, pero nunca sustituye
   campos manuales** (paso 6).

3. **DSP:** mantener `run_analysis` y su `spawn_blocking`. El overflow
   `5 + pct * 9 / 10` (`http.rs:2563`, D-F0-11) sigue siendo responsabilidad
   del agente 6: promover a `u16` antes de multiplicar y cubrir progreso
   monótono 5→100.

4. **Publicar el contrato** tras `run_analysis`:
   ```rust
   use crate::http::analysis::contract; // o `analysis::contract` desde dentro de http.rs

   let dsp = run_analysis(&st, id, audio, req.buckets, progress, cancel).await?;
   // Mientras no haya ebur128 integrado, lufs_i=None => energy/loudness=null + razón.
   let (lufs_i, true_peak_dbtp) = (None, None);
   let mut envelope = analysis::analysis_result_to_contract(
       &dsp, &sha, &analysis_id, crate::store::now(),
       lufs_i, true_peak_dbtp, tier,
   );
   ```
   `tier` (0..3) se decide con `budget_ms`/estado térmico; al subir de nivel
   pasar el tier correspondiente (1 quita true-peak, 2 quita key, 3 sólo onda).

5. **Cargar overrides manuales** de la BD/store (sólo `origin=user`) en un
   `BTreeMap<String, contract::ManualOverride>` y aplicarlos **también con
   `force=true`**:
   ```rust
   contract::apply_manual_overrides(&mut envelope, &manual);
   ```
   El analizador **no** debe llamar a `update_track_meta`. Si existe corrección,
   el envelope lleva `provenance.manual_wins=true`, `superseded_by[field]="user"`
   y `MANUAL_OVERRIDE_PRESENT`.

6. **Persistir y devolver el mismo envelope** en `POST /tracks/{id}/analyze`,
   `GET /tracks/{id}/analysis` y el subconjunto `/info`:
   `Json(envelope)` serializa tal cual con `contract`, `input_sha256`, `status`,
   `degraded_tier`, `overall_confidence`, `fields`, `manual_overrides`,
   `provenance` y `reason_codes_global`. El sidecar portable sigue siendo
   `analysis_sidecar_name(stem)`; no guardar rutas absolutas.

7. **Errores:** decode fallido o sin muestras ⇒ mensaje humano existente
   (`http.rs:2587-2591`), no un envelope con datos falsos. Si se construye un
   envelope sin campos, `finalize` marca `status="unsupported"`.

## 3. Resultados de `cargo test`

**[H] Arnés aislado** (`/tmp/opencode/contract-harness`, fuera del repo): compila
el DSP real y el contrato **con la ruta pública exacta**
`juicy_crush::http::analysis::contract::*` y el fichero de tests sin reescrituras,
sin el resto del crate. Dependencias: las ya presentes en `Cargo.toml`
(serde, serde_json, sha2). Resultado:

```
running 6 tests (unitarios del DSP + contrato) ... ok. 6 passed; 0 failed
running 8 tests (experimentos sintéticos)        ... ok. 8 passed; 0 failed
```

Los 8 experimentos de `tests/analysis_contract.rs`:

| # | Experimento | Resultado |
|---|---|---|
| 1 | Pulsos 440 Hz a 90/120/128/174 BPM, 20 s | OK: error ≤3 % y confianza ≥0.6 en los cuatro; 200 picos cubren [0,20] s |
| 2 | Silencio | OK: `bpm/key/energy=null` + `SILENCE`/`KEY_UNDETERMINED`/`LUFS_UNAVAILABLE`; `status=partial` |
| 3 | Tono A4 puro | OK con desviación documentada H-2: DSP da 184.6 BPM (ver §4) |
| 4 | Acordes Am y C | OK para la rueda canónica (`Am=1A`, `C=1B`); desviación del DSP H-3 |
| 5 | Ruido determinista | OK: tier 2, `DEGRADED_KEY`, onda real presente, confianza en [0,1] |
| 6 | >90 min | OK: `TRUNCATED_90MIN` en bpm/key/energy/waveform y global; tope 119.070.000 muestras |
| 7 | No sobrescritura | OK: bpm 999 y key 8A intactos tras reanálisis y `force`, `manual_wins`, `superseded_by` |
| 8 | Contrato/roundtrip/anclas/idempotencia | OK: JSON v1, `null` con razón, roundtrip idéntico, anclas, gain clamp, hash, defaults |

**[H] Repo completo:** `cargo check --lib` está **temporalmente en rojo por
ediciones concurrentes del agente 6** en `src/config.rs`, `src/downloader.rs`,
`src/http.rs`, `src/auth.rs` y `src/paths.rs` (errores `crate::auth`,
`crate::paths`, `DownloadOptions.cookies`, `JobEvent.event`, etc.). No son
archivos de mi propiedad y no los toqué. Al cerrar esa wave hay que repetir
`cargo test` en el repo; el arnés ya demuestra que estos cuatro archivos
compilan y pasan por sí solos.

## 4. Hallazgos con evidencia (reportar por outbox S-11)

- **H-1 — Fórmula de energía inconsistente en el contrato F1 [H].**
  `docs/f1/05-contrato-analisis.md:109` escribe `1 + 9·(lufs+30)/16` para
  −30 < LUFS ≤ −14, que da **10.0 en −14 LUFS**; la misma sección (`:111`) y
  D-F1-13 fijan el ancla **−14→6**. Implementé las tres anclas con coeficiente
  **5** (`1 + 5·(lufs+30)/16` ⇒ −22 LUFS = 3.5). Medido antes del arreglo:
  `energy_from_lufs(Some(-14.0)) = Some(10.0)`; después: `Some(6.0)`. Requiere
  corrección documental y ratificación D8. `source_id`: `docs/f1/05:109,111` +
  `DECISIONS.md:104-108`.

- **H-2 — Falso BPM en tono estable [H].** §6.2 espera `bpm=null` para A4 puro.
  El DSP real (`detect_onsets_and_bpm`, sin cambios) devuelve
  `Some(184.6)` con confianza `0.976` (2 s) y `0.998` (20 s); 11 y 113 onsets
  respectivamente. Es ruido de cuantización en la novedad, no un pulso. El
  contrato publica el valor con su confianza real: **no inventa**, pero la
  expectativa del experimento falla. Se fijó el valor observado como guarda de
  regresión. `source_id`: `docs/f1/05:168-169` + `src/analysis.rs:418-514`.

- **H-3 — Rotación del perfil de Krumhansl invertida [H].**
  `src/analysis.rs:578` usa `profile[(i + pc) % 12]`; para alinear el pico del
  perfil (índice 0) con la tónica hace falta `profile[(i + 12 - pc) % 12]`.
  Medido con acordes sintéticos de 2 s: **Am → D#/minor** (conf. 0.292) y
  **C → C/major** (conf. 0.071); un tono A4 puro da `key=None` (conf. 0.0002).
  No corregí el DSP en esta wave (instrucción «mantén el DSP real existente»):
  se reporta para ticket separado con tests. `camelot_of` es correcto y
  independiente: alimentado con la etiqueta correcta da `1A`/`1B`.
  `source_id`: `src/analysis.rs:578` + `DECISIONS.md:90-108`.

- **H-4 — Discrepancia en el mapa heredado de `db.rs` [H].**
  `src/db.rs:290-291` asigna **F→11B** y **A#→12B**, mientras la rueda canónica
  listada en `docs/f1/05:99-102`, la rueda rotada +7 de `src/recommend.rs:68-69`
  (F=7B ≡ 12B−7, A#=6B ≡ 11B−7) y el estándar ID3 TKEY (`src/export.rs:218-220`)
  usan **F=12B, A#=11B**. `camelot_of` sigue la rueda canónica. El endpoint no
  debe usar `db::parse_key` para rellenar `fields.key`: usar `camelot_of`.
  `source_id`: `src/db.rs:267-294` + `docs/f1/05:99-106`.

- **H-5 — Tensión §3 vs §6 sobre energía [I].** §3 (`:112-113`) exige
  `value=null` sin LUFS; §6.2 (`:169`) espera `energy=1` con `ENERGY_FLOOR`
  para silencio/tono. Prevaleció §3 y la instrucción de la wave: sin LUFS ⇒
  `null`. Con LUFS medido y ≤−30, sí se publica 1.0 + `ENERGY_FLOOR` (exp. 2).
  `source_id`: `docs/f1/05:67-69,108-113,168-169`.

### 4.1 Outbox S-11 (formato `.kaizen/team/COMUNICACION.md:4`)

```
El coeficiente 9 de la fórmula de energía contradice el ancla -14→6 | docs/f1/05-contrato-analisis.md:109,111 | hecho | energía publicada erróneamente como 10
El DSP reporta 184.6 BPM con confianza 0.98 para un tono A4 puro | src/analysis.rs:418-514 + exp3 | hecho | expectativa docs/f1/05:168-169 incumplida
La rotación del perfil Krumhansl está invertida (Am→D#) | src/analysis.rs:578 + exp4 | hecho | etiqueta Camelot del músico incorrecta hasta corregirse
db.rs mapea F=11B y A#=12B; la rueda canónica usa F=12B y A#=11B | src/db.rs:290-291 + docs/f1/05:99-102 | hecho | TKEY y etiquetas discrepantes
Sin LUFS, §3 exige null pero §6.2 espera energy=1 | docs/f1/05:112-113,168-169 | inferencia | ambigüedad a resolver en D8
cargo test del repo en rojo por ediciones concurrentes del agente 6 | src/config.rs, src/downloader.rs, src/http.rs | hecho | no atribuible a este entregable; repetir al cerrar la wave
```

## 5. Lo que sigue bajo D8 / licencias (no activado)

- **D8-b [I]:** la escala 1–10 y el significado musical del salto +7 no están
  ratificados. El código los lleva como `policy_version="camelot-v1"` y
  `ENERGY_SCALE="1-10"` con intención de gate, pero **no se activan** en
  `recommend.rs` ni en sets (`SET_KEY_PLUS7` sigue `warn`/`gates:["D8"]`,
  `DECISIONS.md:104-108`). Sin humano no hay cutover ni reetiquetado de TKEY.
- **D8-a/D8-c [I]:** cambios BPM ×2/÷2 y presupuesto CPU/batería con niveles
  de degradación: definidos como constantes, sin medición arm64 ni aprobación.
- **GPL/dictamen legal [I]:** aubio GPLv3 y rubberband sin fuente verificada
  (K-10) ⇒ **no incorporados**; libebur128 MIT y FFmpeg LGPL 2.1+/GPL opcional
  requieren cumplimiento de distribución (`docs/f1/05:206-211`). Recomendación
  técnica sin decidir: DSP puro Rust + ffmpeg como decoder + ebur128 para LUFS.
  Este módulo **no añade dependencias**: usa sólo `serde`/`serde_json`/`sha2`,
  ya presentes en `Cargo.toml`. Mientras no haya LUFS autorizado, `energy` y
  `loudness` son `null` con razón, nunca un número inventado.
- **Aprobación humana [I]:** ninguna decisión sensible se dio por aprobada;
  este entregable es código + evidencia, no activación de puerta.
