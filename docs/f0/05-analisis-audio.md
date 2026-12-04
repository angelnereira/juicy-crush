# F0 · 05 — Análisis de audio y metadata en Rust

Fecha de verificación: 2026-12-01. Alcance: `src/analysis.rs`, `src/metrics.rs`,
`src/export.rs`, `src/http.rs`, `Cargo.toml`, `tests/api.rs`,
`docs/ADR_PROPUESTAS_2026-11-29.md` y contrastes puntuales en `src/db.rs`,
`src/recommend.rs`, `src/store.rs`, `app/lib/**`. F0: **no se modificó código**.
Convención: **[H]** hecho leído hoy, **[I]** inferencia, **[N]** NO ENCONTRADO
(con alcance de búsqueda). Fuentes externas = dato no confiable (S-15/L-5).

## 1. Qué se calcula hoy

| Magnitud | Entrada → salida | Real / sintético | Evidencia |
|---|---|---|---|
| Decodificación | MP3 local → mono f32 22 050 Hz; `ffmpeg -ac 1 -ar 22050 -f f32le`, sin remuestreo en UI | **Real** del archivo del usuario; tope 90 min (~119 MB), `truncated` | `src/analysis.rs:1-7`, `src/analysis.rs:21-22`, `src/analysis.rs:158-203` |
| Forma de onda | muestras → `Vec<Peak>` min/max por bucket (200 por defecto) | **Real** | `src/analysis.rs:20`, `src/analysis.rs:205-241`, `src/analysis.rs:459-471` |
| Onsets + BPM | energía logarítmica → envolvente suavizada → picos + autocorrelación 60–180 BPM, anti-octava | **Real**; `bpm_confidence = best_corr` | `src/analysis.rs:243-291`, `src/analysis.rs:293-339` |
| Energía | todas las muestras → RMS dBFS + normalizado 0..1; **explícitamente no LUFS** | **Real**, global (no por bloque) | `src/analysis.rs:341-352` |
| Tonalidad | cromagrama Goertzel (C2–B4, 3 octavas, ≤96 frames) → perfiles Krumhansl + Pearson; `null` si corr<0.35 o margen<0.02 | **Real**, cautelosa | `src/analysis.rs:354-421`, `src/analysis.rs:423-457` |
| Confianza global | mezcla de confianzas + penalización por `truncated`/campos ausentes | **Derivada**, no calibrada | `src/analysis.rs:132-135`, `src/analysis.rs:45-58` |

- **[H] `src/metrics.rs` no es análisis de audio**: consulta yt-dlp para vistas/likes/charts
  (`src/metrics.rs:12-18`, `src/metrics.rs:41-66`) y genera `auto:` tags desde metadata
  (`src/metrics.rs:159-243`). **[N]** DSP en este archivo.
- **[H] `src/export.rs` no analiza audio**: lee ID3 con `ffprobe` como aserciones
  (bpm/key confianza fija 0.6, `src/export.rs:180-220`) y reescribe ID3v2.3
  (`src/export.rs:267-348`); el `.info.json` exportado incluye sólo
  `analyzer_version/bpm/musical_key/scale/confidence`, **sin energía ni peaks**
  (`src/export.rs:405-412`). **[N]** sidecar de peaks separado (búsqueda `peaks.json` en `src`).
- **[N] Objetivos ausentes en el payload del analizador** (`AnalysisResult`, `src/analysis.rs:35-58`):
  Camelot (existe sólo en `src/db.rs:222-306` para ID3 y en `src/recommend.rs:41-75` para
  recomendaciones, con mapas **distintos**: `src/db.rs:268,280` da Am=1A/C=1B;
  `src/recommend.rs:68-69,406-409` da Am=8A/C=8B → **[I]** inconsistencia funcional);
  energía 1–10 y LUFS/ganancia (`src/analysis.rs:341-342`); marcadores intro/outro/cues
  automáticos (`cue_points` son sólo edición manual en `src/store.rs:46,82,324-388`).

## 2. Exposición a la app y encolado

- **[H]** Rutas: `GET /tracks/{id}/info`, `GET /tracks/{id}/analysis`,
  `POST /tracks/{id}/analyze` (`src/http.rs:274-280`). `/analysis` lee **todos** los sidecars
  del árbol y filtra por `track_id` (`src/http.rs:2717-2729`); `/info` devuelve BPM/key
  manuales **junto a** `analysis` y `metadata_assertions` (`src/http.rs:1466-1489`).
- **[H]** `AnalyzeBody {path, buckets=200, wait=false}` (`src/http.rs:1100-1110`).
  `wait=true` ejecuta inline y devuelve `AnalysisResult` (`src/http.rs:2639-2643`);
  `wait=false` crea job (`src/http.rs:2644`), `tokio::spawn` (`src/http.rs:2649-2708`),
  DSP en `spawn_blocking` (`src/http.rs:2560-2576`), progreso por broadcast
  (`src/http.rs:107-198`) con `poll`/`stream` (`src/http.rs:2709-2714`) y cancelación por
  flag (`src/http.rs:2677`, `src/http.rs:179-189`). Resultado → sidecar junto al MP3
  (`src/http.rs:2601-2603`, `src/analysis.rs:461-471`).
- **[H] Defecto bloqueante del modo segundo plano:** el callback calcula
  `5 + pct * 9 / 10` con `pct: u8` (`src/http.rs:2561-2565`); `pct=35` ya desborda.
  Reproducido: job `wait=false` → `failed`, error «No pudimos iniciar el análisis»
  (`src/http.rs:2593-2599`) y panic `attempt to multiply with overflow` en `src/http.rs:2563`.
  `wait=true` pasa `progress=None` (`src/http.rs:2641`) y por eso sí funciona.
- **[H] La app Flutter no consume el análisis**: **[N]** métodos `analyze`/`analysis` en
  `app/lib/api.dart` (listado de métodos, líneas 29-477); `WaveformStrip` genera alturas
  deterministas desde un `seed`, no peaks (`app/lib/widgets/waveform_strip.dart:7-11,26-35,100-107`),
  usado en `app/lib/screens/now_playing_screen.dart:765`. Sólo aparece el filtro
  «Sin analizar» (`app/lib/widgets/filter_sheet.dart:15,155-156,393-396`).

## 3. Confianza y procedencia

- **[H]** Confianza por campo y global existe en el sidecar y en la API
  (`src/analysis.rs:45-55`, `src/analysis.rs:132-155`, `src/http.rs:2724-2728`).
  **[N]** campo `origin` dentro de `AnalysisResult`: la procedencia es implícita
  (`analyzer_version`, `analyzed_at`, `source:"local"` en `src/http.rs:2726`).
- **[H]** Procedencia ID3 sí existe: `MetadataAssertion {field,value,origin,confidence,observed_at}`
  (`src/export.rs:33-42`), origen `mp3_file:id3` (`src/export.rs:24`), confidencias fijas
  (`src/export.rs:200-220,252-257`), persistida en `.juicy-crush/links.json`
  (`src/export.rs:23,59-68,89-99`) y expuesta en `/tracks/{id}/metadata`
  (`src/http.rs:2764-2776`).
- **[H]** El esquema SQLite define `Origin` y precedencia (usuario=1, análisis de baja
  confianza=7) (`src/db.rs:412-437`) y `analysis_result` (`src/migrations/0001_init.up.sql:124-141`),
  pero el único escritor es ID3 (`src/db.rs:1402-1434,1568-1594`) y **[N]** llamadas desde
  `http.rs` al módulo `db` (sólo re-export en `src/store.rs:7,9-11`). **[I]** motor de
  precedencia formal aún no conectado al pipeline de análisis.
- **[H] Si el usuario corrigió el valor:** `PATCH /tracks/{id}` → `update_track_meta`
  (`src/http.rs:1381-1395`, `src/store.rs:324-388`) guarda el valor **sin aserción de origen**.
  El analizador nunca llama a `update_track_meta`; rehydrate/import sólo rellenan campos
  vacíos (`src/http.rs:452-510`, `src/http.rs:1849-1882`); recomendaciones priorizan el
  valor del DJ (`src/recommend.rs:95-113`). Verificado en vivo: `bpm=999`, `key=8A` manuales
  permanecen idénticos tras analizar (BPM analizado 123 queda sólo en `analysis`).
  **[I]** Riesgo: sin aserción `user`, no se puede mostrar procedencia por campo ni
  auditar conflictos; borrar la corrección puede reintroducir el valor ID3/sidecar.

## 4. Bibliotecas para Rust/Android arm64

| Opción | Licencia (fuente externa, 2026-12-01) | Coste CPU/batería | Límites |
|---|---|---|---|
| DSP puro Rust actual | MIT del crate (`Cargo.toml:6`); sin crates nuevos (`Cargo.toml:17-39`) | **Medido:** 124 ms para 20 s de audio en x86_64; **[I]** bajo en arm64 | BPM por autocorrelación sin métrica musical; key frágil; energía global RMS; sin markers |
| `ffmpeg` externo | LGPL 2.1+, partes opcionales GPL (`https://ffmpeg.org/legal.html`) | **[I]** decode + copia de 22 kHz; ya desplegado (`src/http.rs:2551`) | Cumplimiento LGPL al distribuir; binario inyectado, no crate |
| `aubio` (BPM/onset) | GPLv3 (`https://raw.githubusercontent.com/aubio/aubio/master/COPYING`) | **[I]** bajo-moderado, **no medido** | **[I]** copyleft + bindings C nativos ↔ build ARM64 evita toolchains C (`Cargo.toml:9-15,20-23`) |
| Krumhansl | Sin código externo: constantes en repo (`src/analysis.rs:361-362`) | **[I]** bajo: ≤96×36 Goertzel | 12 clases, 3 octavas, sin acordes/temperamento |
| `libebur128` (LUFS) | MIT (`https://raw.githubusercontent.com/jiixyj/libebur128/master/README.md`) | **[I]** moderado: K-weighting + true-peak; **no medido** | C portable o crate equivalente; **[N]** en `Cargo.toml`; hoy no se mide LUFS (`src/analysis.rs:341-342`) |
| `rubberband` | Mencionado en `docs/ADR_PROPUESTAS_2026-11-29.md:66`; licencia **sin fuente verificada hoy** (K-10) | No medido | **[N]** implementado; no usar para decidir sin verificación |

**[I]** Recomendación: mantener DSP puro Rust + ffmpeg sólo como decoder; añadir ebur128
(MIT) para energía 1–10/LUFS y canonicalizar Camelot en un único módulo; **no incorporar
aubio/rubberband** sin dictamen legal por GPL. Toda estimación de CPU/batería es inferencia
hasta medirla en dispositivo con `dumpsys batterystats`.

## 5. Contrato propuesto y pruebas

**Payload (propuesta, no implementada):** `analysis_id, track_id, sha256, schema_version,
analyzer_version, computed_at, status:"ok|partial|unsupported", overall_confidence`,
y por campo `{value, unit, method, confidence, reason_codes, superseded_by}`:
`bpm`, `key{musical,camelot,scale}`, `energy{value_1_10,lufs_i,peak_dbfs}`,
`waveform{peaks,min,max,buckets}`, `gain{suggested_db}`,
`markers[{kind:"intro|outro|cue",time_secs,confidence}]`, `provenance{origin:"analysis",manual_override,input_sha256}`.
**Reason codes:** `BPM_LOW_CONFIDENCE`, `AUTOCORR_WEAK`, `KEY_UNDETERMINED`, `KEY_MARGIN_LOW`,
`SILENCE`, `TRUNCATED_90MIN`, `DECODE_FAILED`, `LUFS_UNAVAILABLE`, `MANUAL_OVERRIDE_PRESENT`,
`STALE_SHA`, `CPU_BUDGET_EXCEEDED`.
**Reglas:** escribir sólo campos con confianza ≥ umbral; `sha256`/versión changed ⇒ recomputar;
corrección manual ⇒ `superseded_by:"user"`, nunca borrar el valor analizado; job idempotente,
sin red, sin tocar ID3 salvo exportación explícita.

**Experimento ejecutado (sintético, en `/tmp`, sin cambios en el repo):** ffmpeg `aevalsrc`
de pulsos 440 Hz cada 0.5 s, 20 s → MP3 56 KB; `POST /library/import` con `bpm=999,key=8A`;
`POST /tracks/{id}/analyze` con `wait=true` en el body: **124 ms**, `bpm=123` (+2.5% vs 120), `bpm_confidence=0.991`,
`musical_key=null`, `key_confidence=0.015`, `energy=0.745`, `energy_rms_db=-15.31`,
`confidence=0.521`, 200 buckets, `truncated=false`. Manual `999/8A` intacto.
`wait=false`: **job `failed` por el overflow de `u8` en `src/http.rs:2563`**.
Binary usado: `target/debug/juicy-crush` (2026-11-30), fuente `src/analysis.rs` (2026-11-29).

**Plan de pruebas reproducibles:** generar con ffmpeg (misma receta, semilla fija)
pulsos a 90/120/128/174 BPM, silencio, tono A4 puro, acordes Am/C, ruido rosa, y un archivo
>90 min para `TRUNCATED`; aserciones: error BPM ≤3%, Am→1A y C→1B idénticos en ambos mapas,
silencio/tono puro ⇒ `null` + reason codes, picos cubren `[0,duration]`, `sha256` estable.
Regresiones: (a) manual `bpm=999` sobrevive al análisis **y queda como aserción `user`**
(hoy falla la segunda parte), (b) job `wait=false` termina `done` con progreso 5→100 monótono
(hoy falla), (c) export `.info.json` incluye el contrato completo sin rutas absolutas
(`tests/api.rs:588-621` ya verifica rutas relativas).

**KPI:** cobertura objetivo hoy **4/7** atributos en `AnalysisResult` (BPM, key musical,
energía 0–1, peaks; ausentes Camelot en análisis, energía 1–10/LUFS, markers) → objetivo 7/7;
éxito de job en segundo plano **0/1** observado → objetivo ≥99%; precisión BPM +2.5% en pulso
sintético → objetivo ≤3%; **0 afirmaciones sin `source_ids`**; latencia y batería a medir en
arm64 con los mismos archivos (objetivo: análisis en segundo plano <1× duración del track).

**Bloqueos que requieren humano:** decisión legal sobre GPLv3/GPL de aubio/rubberband;
aprobación del contrato y de ADR-001/ADR-005 (el ADR-005 propone aubio y ebur128,
`docs/ADR_PROPUESTAS_2026-11-29.md:61-70`, hoy sólo parcialmente implementado);
corrección del overflow de `u8` y del doble mapa Camelot (cambios de código fuera de F0).
