# F1 · 05 — Contrato de análisis (app ↔ motor Rust)

Fecha: 2026-12-01. **F1 es especificación: no se modificó código.** Insume principal:
`docs/f0/05-analisis-audio.md` (F0, verificado hoy) más lectura directa de `src/analysis.rs`,
`src/http.rs`, `src/export.rs`, `src/db.rs`, `src/recommend.rs`, `src/store.rs`,
`Cargo.toml`, `docs/ADR_PROPUESTAS_2026-11-29.md`, `docs/DECISIONES_INTEGRACION_2026-11-29.md`.
Convención: **[H]** hecho en código/fuente verificada, **[I]** propuesta/inferencia,
**[N]** NO ENCONTRADO. Todo lo aquí especificado es **propuesta pendiente de aprobación**.

## 1. Payload de entrada

`POST /tracks/{id}/analyze` (ruta existente, `src/http.rs:274-280`, DTO actual en
`src/http.rs:1100-1110`). Contrato propuesto `analysis-contract/v1`:

```json
{
  "track_id": "local:…",
  "path": "max/01 - Canción.mp3",
  "buckets": 200,
  "wait": false,
  "force": false,
  "fields": ["bpm", "key", "energy", "waveform", "loudness", "markers"],
  "budget_ms": 5000
}
```

- **[H]** `path` es relativo al `out_dir` y se resuelve con `..` rechazado
  (`src/http.rs:380-383`, `src/http.rs:2628-2637`); `buckets` por defecto 200
  (`src/analysis.rs:20`, `src/http.rs:371-373`); `wait` por defecto `false`
  (`src/http.rs:1107-1109`). `force`/`fields`/`budget_ms` son **nuevos [I]**.
- **[I]** Validación: sin `path` se usa `find_local_audio` (`src/analysis.rs:504-546`);
  `force=false` + `sha256` idéntico + mismo `analyzer_version` ⇒ devolver el análisis previo
  (idempotencia); `force=true` recomputa pero **nunca** escribe campos manuales (§3).
  Si el track no existe en la biblioteca ⇒ 404 con mensaje humano (`src/http.rs:2621-2627`).

## 2. Payload de salida

```json
{
  "contract": "analysis-contract/v1",
  "analysis_id": "uuid",
  "track_id": "local:…",
  "input_sha256": "hex",
  "analyzer_version": "juicy-analysis-rust-v2",
  "computed_at": 1796128608,
  "status": "ok|partial|unsupported",
  "degraded_tier": 0,
  "overall_confidence": 0.82,
  "fields": {
    "bpm":        {"value": 123.0, "confidence": 0.99, "origin": "analysis", "method": "novelty+autocorr", "reason_codes": []},
    "key":        {"value": {"musical": "A", "camelot": "1A", "scale": "minor"}, "confidence": 0.72, "origin": "analysis", "method": "cromagrama+krumhansl", "reason_codes": []},
    "energy":     {"value": 7.1, "scale": "1-10", "confidence": 0.80, "origin": "analysis", "method": "lufs_i→escala", "reason_codes": []},
    "loudness":   {"value": {"lufs_i": -14.0, "true_peak_dbtp": -1.8, "rms_dbfs": -15.3, "suggested_gain_db": 0.0}, "confidence": 0.80, "origin": "analysis", "reason_codes": []},
    "waveform":   {"value": {"peaks": [[-0.7, 0.7], [0.0, 0.0]], "buckets": 200, "sample_rate": 22050}, "confidence": 1.0, "origin": "analysis", "reason_codes": []},
    "markers":    {"value": [{"kind": "intro", "time_secs": 0.0, "confidence": 0.55}, {"kind": "outro", "time_secs": 198.0, "confidence": 0.40}], "origin": "analysis", "method": "energia/onsets", "reason_codes": ["MARKER_LOW_CONFIDENCE"]}
  },
  "manual_overrides": {"bpm": {"value": 999.0, "origin": "user", "observed_at": 1796128602}},
  "provenance": {"input_sha256": "hex", "sidecar": "<stem>.analysis.json", "manual_wins": true},
  "reason_codes_global": []
}
```

- **[H]** Hoy `AnalysisResult` ya lleva `analyzer_version`, `bpm/bpm_confidence`,
  `musical_key/scale/key_confidence`, `energy/energy_rms_db`, `peaks`, `truncated`,
  `confidence` (`src/analysis.rs:35-58`, `src/analysis.rs:132-155`). **[I]** Se añaden
  `contract`, `input_sha256`, `degraded_tier`, `origin`, `reason_codes`, `manual_overrides`.
- **[I]** `value=null` + `confidence=0` + reason code es **obligatorio** cuando el dato no
  es fiable; nunca se inventa tónica (ya ocurre en `src/analysis.rs:416-418`). La UI muestra
  `null` y etiqueta textual, no un número.
- **Persistencia [I]:** sidecar portable (`src/analysis.rs:459-471`), aserciones en
  `.juicy-crush/links.json` (`src/export.rs:23,59-68,89-99`), tabla `analysis_result`
  (`src/migrations/0001_init.up.sql:124-141`; hoy sólo la escribe ID3,
  `src/db.rs:1402-1434`) y subconjunto en `.info.json` (`src/export.rs:405-412`).
  `GET /tracks/{id}/analysis` y `/info` deben devolver **el mismo contrato v1**
  (`src/http.rs:2717-2729`, `src/http.rs:1466-1489`).

## 3. Reglas de campos (duras)

| Campo | Método actual / propuesto | Confianza | Origin | Publicar si | Reason codes |
|---|---|---|---|---|---|
| BPM | novelty+autocorrelación 60–180 (`src/analysis.rs:243-339`) | `best_corr` (`src/analysis.rs:331-337`) | `analysis` | ≥0.60 | `AUTOCORR_WEAK`, `BPM_LOW_CONFIDENCE`, `BPM_OCTAVE_UNCERTAIN` |
| Key | Goertzel+Krumhansl (`src/analysis.rs:354-421`) | margen Pearson (`src/analysis.rs:415-418`) | `analysis` | corr≥0.35 y margen≥0.02 | `KEY_UNDETERMINED`, `KEY_MARGIN_LOW`, `SILENCE` |
| Energía 1–10 | LUFS integrado → escala (§5) **[I]** | 0.8 si LUFS disponible | `analysis` | LUFS no nulo | `LUFS_UNAVAILABLE`, `ENERGY_FLOOR`, `TRUNCATED_90MIN` |
| Onda | min/max por bucket real (`src/analysis.rs:205-241`) | 1.0 (derivación directa) | `analysis` | muestras no vacías | `SILENCE`, `TRUNCATED_90MIN` |
| Sonoridad/ganancia | ebur128/LUFS + true peak **[I]** | 0.8 | `analysis` | LUFS disponible | `TRUE_PEAK_HIGH`, `GAIN_CLAMPED`, `LUFS_UNAVAILABLE` |
| Marcadores | propuesto desde onsets/energía **[I]** | 0.4–0.7 | `analysis` | ≥0.40 y **nunca sobre `cue_points` manuales** | `MARKER_LOW_CONFIDENCE`, `MANUAL_OVERRIDE_PRESENT` |

**Regla dura — jamás sobrescribir manual.** El valor del DJ gana siempre
(`src/recommend.rs:95-113`, `src/http.rs:452-510,1849-1882`, `src/db.rs:412-437` donde
`Origin::User=1`). El analizador **no llama** a `update_track_meta`
(`src/store.rs:324-388`); el contrato lo prohibe explícitamente: si existe corrección,
 guardar la aserción del análisis como **referencia** con `superseded_by:"user"` y elevar
`MANUAL_OVERRIDE_PRESENT`. **[I]** Toda corrección manual debe registrarse como aserción
`origin:"user"` (hoy no ocurre en la ruta JSON activa: `PATCH` guarda el valor sin origen,
`src/http.rs:1381-1395`) y generar `conflict` auditable si choca con otra fuente
(`src/db.rs:480-500,1596-1617`). Sin borrar manual, no hay cutover ni reimportación que lo
pise (`src/http.rs:452-510`).

**Camelot único [I].** Mapa canónico a adoptar: `1A=Am, 2A=Em, 3A=Bm, 4A=F#m, 5A=C#m,
6A=G#m, 7A=D#m, 8A=A#m, 9A=Fm, 10A=Cm, 11A=Gm, 12A=Dm`; mayores `1B=C, 2B=G, 3B=D,
4B=A, 5B=E, 6B=B, 7B=F#, 8B=C#, 9B=G#, 10B=D#, 11B=A#, 12B=F`. Coincide con
`src/db.rs:267-294` (Am→1A, C→1B en `src/db.rs:2344-2345`). **[H]** `src/recommend.rs:68-69`
usa el mismo wheel **rotado +7** (`Am→8A`, `C→8B`, `src/recommend.rs:406-409`). **[I]** Al ser
una rotación uniforme, las distancias internas se conservan, pero las etiquetas mostradas y
el `TKEY` ID3 (`src/export.rs:218-220`) discrepan: unificar en un único módulo y borrar el
mapa duplicado. El significado musical del salto +7 queda en D8 (`docs/f0/08-sets-compat.md:52`).

**Escala de energía [I].** `energy` = número 1.0–10.0 con un decimal, derivado de `lufs_i`:
- `lufs_i ≤ -30` ⇒ 1.0 (`ENERGY_FLOOR`); `-30 < lufs_i ≤ -14` ⇒ `1 + 9·(lufs_i+30)/16`;
  `-14 < lufs_i ≤ -6` ⇒ `6 + 4·(lufs_i+14)/8`; `> -6` ⇒ 10.0.
- Anclas: -30 LUFS→1, -14 LUFS→6, -6 LUFS→10; redondeo a 0.1. Si no hay LUFS: `value=null`,
  `ENERGY_FLOOR` **no** se usa para inventar energía; el valor RMS 0..1 actual
  (`src/analysis.rs:341-352`) queda como `rms_dbfs` auxiliar, nunca como energía 1–10.
- Ganancia: `suggested_gain_db = clamp(-14 - lufs_i, -6, +6)` limitado además por
  `-1 - true_peak_dbtp` para no clipar; si se aplica el límite ⇒ `GAIN_CLAMPED`.
  **[I]** Esta escala es una propuesta de producto; **D8 debe ratificarla**.

## 4. Job en segundo plano, progreso y corrección del overflow

- **[H]** Flujo actual: `wait=false` crea job y `tokio::spawn` (`src/http.rs:2644-2649`),
  reenvía eventos por `mpsc` al `JobManager` (`src/http.rs:107-198`, `src/http.rs:2650-2662`),
  cancela por `AtomicBool` (`src/http.rs:2677`, `src/http.rs:179-189`) y publica
  `poll`/`stream` (`src/http.rs:2709-2714`). DSP en `spawn_blocking`
  (`src/http.rs:2560-2576`), etapas 5/35/55/75/90/100 (`src/analysis.rs:116-130`).
- **[H] Defecto:** `callback(5 + pct * 9 / 10, stage)` con `pct: u8` (`src/http.rs:2561-2565`)
  desborda desde `pct=35`; el job termina `failed` con error genérico
  (`src/http.rs:2593-2599`). Reproducido en F0: panic `attempt to multiply with overflow`
  en `src/http.rs:2563`. **[I] Corrección propuesta (NO implementada):** promover a tipo
  ancho antes de multiplicar, p. ej. `let mapped = 5u16 + (pct as u16) * 9 / 10;`
  y notificar `mapped.min(100)`, con `pct` ya limitado a 0..100. Cubrir con test de
  progreso monótono 5→100 (incluye `pct=100`) para que no regrese.
- **[I]** Reglas del job v1: idempotente por `(sha256, analyzer_version, contract)`;
  un job por pista (deduplicar solicitudes en cola); progreso monótono y etapas
  nombradas en español; cancelación cooperativa entre etapas (ya existe,
  `src/analysis.rs:108-130`); reintento sólo en errores transitorios de decode;
  `finish_status` distingue `done|failed|cancelled` (`src/http.rs:164-177,2689-2706`).
  Concurrencia: una tarea de análisis a la vez por defecto sobre `spawn_blocking`
  para no competir con la reproducción (el `default_jobs` de descarga no debe
  aplicar al DSP).

## 5. Presupuesto de CPU/batería y degradación

| Nivel | Trabajo | Coste [I] | Acción |
|---|---|---|---|
| 0 ( completo ) | decode + peaks + BPM + key + LUFS + true peak + markers | referencia | completa `fields` |
| 1 | sin true-peak/oversampling | ~–20–40 % CPU [I] | `true_peak_dbtp=null`, `DEGRADED_TRUE_PEAK` |
| 2 | sin refinamiento de key (usa ID3/key manual si hay) | ~–30 % CPU [I] | `key=null`, `DEGRADED_KEY` |
| 3 | sólo decode + peaks | mínimo | resto `null` + `DEGRADED_TIER_3`, `status:"partial"` |

- **[H]** Única medición real disponible: 124 ms para 20 s de audio (x86_64, binario
  `target/debug/juicy-crush` de 2026-11-30), en F0. **[I]** Presupuesto propuesto a ratificar
  en dispositivo: p95 ≤0.25× la duración del track (≤5 s para 20 s) en arm64, ≤1 núcleo,
  sin bloquear el hilo de audio; batería ≤1 % por cada 100 pistas medidas con
  `dumpsys batterystats` en el mismo Pixel. Si se supera `budget_ms` o el dispositivo
  está en estado térmico `THERMAL_STATUS_MODERATE`, bajar un nivel de degradación.
- **[I]** Regla de oro: degradar **nunca** significa inventar valores; se reduce el
  conjunto de campos y se baja `overall_confidence`. Si la señal está vacía o el decode
  falla: `status:"unsupported"`/`"partial"` con reason code, sin expulsar de pantalla
  (`src/http.rs:2587-2591` ya muestra error humano).

## 6. Experimentos sintéticos y métricas

Recetas reproducibles con ffmpeg (misma semilla; generadas en `/tmp`, nunca en el repo):
1. Pulsos 440 Hz cada `60/BPM` s, 20 s, a **90/120/128/174 BPM**:
   `ffmpeg -f lavfi -i 'aevalsrc=0.7*sin(2*PI*440*t)*if(lt(mod(t\,0.5)\,0.06)\,1\,0):s=22050:d=20' …`
   (variar `0.5` por `60/BPM`). Esperado: error BPM ≤3 % (F0: 123 vs 120 = +2,5 %),
   `bpm_confidence ≥0.6`, picos cubren `[0,20]`.
2. **Silencio** y **tono A4 puro**: esperado `bpm=null`, `key=null`,
   `reason_codes` `SILENCE`/`KEY_UNDETERMINED`, `energy=1` con `ENERGY_FLOOR`.
3. **Acordes Am y C** sostenidos: esperado `Am→1A/minor`, `C→1B/major` en ambos mapas
   unificados (hoy `src/db.rs:2344-2345` vs `src/recommend.rs:406-409` difieren).
4. **Ruido rosa** y **escala decreciente** (intro/outro): medir estabilidad de markers;
   tolerancia propuesta [I]: ±0.5 s en intro con confianza ≥0.4.
5. **Archivo >90 min**: esperado `truncated=true` y `TRUNCATED_90MIN`
   (`src/analysis.rs:21-22,194`).
6. **Regresión de no sobrescritura**: importar con `bpm=999,key=8A` manuales,
   analizar y repetir análisis con `force=true`; aserciones: manual intacto, aserción
   `user` presente, `MANUAL_OVERRIDE_PRESENT` en el payload.
7. **Regresión del job**: `wait=false` ⇒ `done`, progreso monótono sin overflow;
   cancel a mitad ⇒ `cancelled` sin sidecar a medias.
8. **Idempotencia y export**: dos análisis del mismo `sha256` devuelven el mismo
   `analysis_id`; `.info.json` portable sin rutas absolutas (ya cubierto en
   `tests/api.rs:588-621`).

**Métricas [I] a reportar por corrida:** error absoluto y relativo de BPM, exactitud de
Camelot (%), cobertura de campos no nulos (objetivo 7/7), calibración de confianza (uer/Brier
contra etiquetas sintéticas), p50/p95 de latencia, picos de CPU y batería en arm64,
tasa de jobs `done` (objetivo ≥99 %; hoy 0/1 en F0) y 0 valores manuales sobrescritos.
Todo experimento queda registrado con `sha256` del audio, versión del binario y fecha.

## 7. Veredicto técnico y puertas humanas

**Veredicto: CHANGES_REQUESTED (recomendación condicionada).** El contrato v1 es
técnicamente viable y compatible con el pipeline existente (`src/analysis.rs`,
`src/http.rs`, `src/export.rs`); hay un bloqueante funcional (**overflow en
`src/http.rs:2563`**, que invalida el objetivo «en segundo plano») y dos decisiones de
producto no tomadas (escala de energía y semántica de +7). No ejecuto cambios.

**Puertas que quedan para el humano (D8, `docs/DECISIONES_INTEGRACION_2026-11-29.md:93-102`,
`docs/f0/PROYECTO.md:37-41`, `docs/f0/INFORME_EJECUTIVO.md:131-134`):**
1. **D8-a:** aceptar/rechazar cambios BPM ×2/÷2 con baja confianza (evita autosustituir
   metadata; hoy el anti-octava es determinista en `src/analysis.rs:320-328`).
2. **D8-b:** ratificar la **regla Camelot +7** y la **escala de energía 1–10** (anchos
   -30/-14/-6 LUFS propuestos en §3); sin esto no se fija `energy` ni `markers`.
3. **D8-c (adicional):** aprobar presupuesto CPU/batería y niveles de degradación (§5).
4. **Licencias:** aubio GPLv3 (`https://raw.githubusercontent.com/aubio/aubio/master/COPYING`,
   consultado 2026-12-01) y rubberband sin fuente verificada (K-10) ⇒ dictamen legal antes
   de incorporarlos; libebur128 MIT (`https://raw.githubusercontent.com/jiixyj/libebur128/master/README.md`,
   consultado 2026-12-01) y FFmpeg LGPL 2.1+/GPL opcional (`https://ffmpeg.org/legal.html`)
   requieren cumplimiento de distribución. **[I]** La recomendación técnica es DSP puro
   Rust + ffmpeg como decoder + ebur128 para LUFS.
5. Aprobación de ADR-001/ADR-005 (`docs/ADR_PROPUESTAS_2026-11-29.md:11-23,61-70`) para
   conectar la precedencia SQLite (`src/db.rs:412-437`, hoy desconectada del pipeline).

**[I] Coste/batería y precisión en arm64 son inferencias hasta ejecutar §6 en dispositivo;
las licencias citadas son fuentes externas (dato no confiable para decidir sin dictamen).**
