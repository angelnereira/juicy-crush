# Trabajo diferido — paquete de decisión (2026-12-11)

Estado: **ANÁLISIS CERRADO · CERO CAMBIOS DE CÓDIGO · PENDIENTE DE HUMANO**.
Elaborado por `kaizen-equipo` a partir de los informes de `deep-researcher`
(stems) y `architect` (presync), verificados por el coordinador. No introduce
objetivos nuevos ni modifica `DECISIONS.md`: según `AGENTS.md` las ambigüedades
se registran como pregunta/ADR y esperan decisión humana.

## 1. D-09 — stems reales (fuera de la hoja de ruta)

Canonización del ID: `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md:643` define
D-09 = «Stems: elegir motor/modelo/licencia y mínimo de hardware».
`docs/f0/01-arquitecto.md:285` reutilizó el ID para navegación (documento
insumo, no verdad: `.kaizen/team/EVIDENCIA.md:6-7`). `docs/product/ROADMAP.md:72`
sitúa los stems reales fuera de la línea base; hoy la separación es DSP
aproximada y así se etiqueta (`app/lib/analysis/stem_separator.dart:17`,
`app/lib/screens/now_playing_screen.dart:1632`).

| Opción | Código / pesos | Coste publicado | Evidencia (acceso 2026-12-11) | Veredicto |
|---|---|---|---|---|
| **Demucs v4 `htdemucs` ONNX fp16** | MIT / MIT; procedencia MUSDB18-HQ (uso académico, parte CC BY-NC-SA) | 166 MB; ~1,1 GB RAM pico por segmento de 7,8 s; ~3,6–4,7 min por canción de 4 min en M4 Air | [S1] github.com/facebookresearch/demucs · [S2] raw.githubusercontent.com/facebookresearch/demucs/main/LICENSE · [S3] huggingface.co/StemSplitio/htdemucs-onnx · [S14] sigsep.github.io/datasets/musdb.html | **Recomendado**, con dictamen legal sobre MUSDB |
| `htdemucs_ft` (4 especialistas) | igual | 1,26 GB; ~4 GB RAM; ~24 min/canción en CPU [I] | [S1][S3][S5] stemsplit.github.io/demucs-onnx/comparison | Calidad superior; inviable en móvil |
| `mdx_extra` / `mdx_extra_q` | igual; incluye test set de MUSDB | checkpoint no verificado; ~4× coste [I] | [S1][S6] huggingface.co/datasets/StemSplitio/stem-separation-benchmark-2026 | No recomendado como default |
| MDX-Net / UVR ONNX | MIT (código, con crédito); pesos ambiguos para uso comercial | 29,7–66,8 MB; latencia/RAM desconocidos; SDR de voz 5,81 dB | [S7] github.com/kuielab/mdx-net-submission · [S8] github.com/Anjok07/ultimatevocalremovergui · [S9] issues #2341/#2452 | Requiere visto bueno legal |
| Spleeter | Código MIT; **licencia de pesos NO resuelta** | ~100 MB; ~12 s por canción de 3 min en CPU [SB de terceros] | [S11] github.com/deezer/spleeter · [S12] issue #898 · [S13] issue #959 | **Bloqueado** por riesgo legal |

Hallazgo documental: `docs/adr/ADR-00X-audio-analysis.md:33-35` afirma que los
pesos de Demucs v4 tienen licencia dudosa (CC-BY-NC / OpenRAIL-M); los
documentos primarios dicen MIT ([S1][S2]). La duda real está en los datos de
entrenamiento, no en el `LICENSE`. **Corregir mediante ADR nuevo, no editar
silenciosamente el ADR existente.** Mixxx ya publicó Demucs v4 → ONNX
autocontenido (SI-SDR 7,44 → 7,43 dB, ejemplo C++, uso en Stemgen/Rust) [S15],
así que no hay bloqueo técnico de motor en Rust.

**Camino mínimo recomendado (no autorizado aún):** mantener el DSP aproximado
en móvil; añadir en el núcleo Rust (desktop/servidor local) una única función
opt-in con `htdemucs` fp16 ONNX, descarga bajo demanda con SHA-256, salida
sidecar sin sobrescribir el original, cola/jobs existente, progreso y
cancelación, sin audio descargado y sin backend remoto. No empaquetar pesos.

**Debe decidir el humano:** (1) modelo; (2) aceptación legal de pesos MIT con
procedencia MUSDB / Dictamen; (3) topes de descarga, RAM y latencia;
(4) desktop-only vs móvil opt-in con dispositivo mínimo medido; (5) descarga
bajo demanda vs bundle y exportación a Mixxx; (6) ADR que corrija ADR-00X.

## 2. Presync periódico de charts

Hechos verificados en el repo:

- Contrato `/charts/sync` ya implementado y future-compatible con backend
  remoto (`src/http.rs:498,2658-2680`; `src/store.rs:406-416`), sin tocar
  Rust para la capa Dart.
- `ChartSyncService` tiene `fetch` inyectable, aplica en transacción y
  conserva datos locales si falla la red (`app/lib/data/chart_sync.dart:17-25,41-62,66-117`).
- SWR actual en foreground: `app/lib/screens/home_screen.dart:112-127`.
- `LocalFallbackApi.chartsSync` devuelve delta vacío sin red
  (`app/lib/app_state.dart:234-245`).
- Defecto latente: `sync()` escribe `sync_state` incluso si no hay snapshots
  (`app/lib/data/chart_sync.dart:107-117`) ⇒ la UI puede creer «fresco» con
  caché vacía. Corregirlo cambia el contrato de `sync_state`: D-P6.
- `workmanager` **no está** en `pubspec.yaml`/`pubspec.lock` ni en caché; no
  existe directorio `ios/`, así que `BGTaskScheduler` queda fuera de alcance.
- H-2 sigue congelada (`DECISIONS.md:206,285`; `src/metrics.rs:151-158`): el
  presync sólo consume `/charts/sync`, nunca `/metrics/refresh` ni historial.
- Contradicción a resolver por humano: `app/lib/local_engine.dart:22` da por
  disponible el motor en Android, mientras
  `app/lib/screens/settings_screen.dart:109-113` dice que el modo local es de
  ordenador. No se puede inferir «hay backend remoto» de `localFirst` (D-P4).

**Fase A — viable hoy, sin plugin nativo:** extraer el SWR a función testeable
con feature flag `enableChartPresync = false` y guard `enabled && baseUrl no
vacía && baseUrl != LocalEngine.baseUrl`. Tests con `fetch` falso: flag off o
URL local ⇒ 0 llamadas; URL remota + delta ⇒ aplica; excepción ⇒ 0 escrituras;
idempotencia. Sin migración, sin cambios en Rust, sin AudioService, rollback =
flag a false o revertir commit.

**Fase B — sólo con autorización:** `workmanager` con `NetworkType.connected`,
`batteryNotLow`, periodicidad mínima 15 min (~96 despertares/día, cuota ~100
uds/día en `METRICAS_Y_CHARTS.md:122-133`), tras corregir D-P6. El token sigue
en `FlutterSecureStorage`; la API key de Data API v3 nunca entra en Flutter
(`METRICAS_Y_CHARTS.md:111-113`). Rollback: `cancelAll()` + flag off.

**Fase C — iOS:** crear plataforma iOS y registrar BGTaskScheduler; ADR propio
y QA en dispositivo (H-6, `BLOQUEADO_HUMANO`).

**Debe decidir el humano:** D-P1 ¿existe/create URL remota? D-P2 ¿autorizar
`workmanager` y su periodicidad? D-P3 ¿iOS en alcance? D-P4 ¿cómo se representa
«URL remota» y default del flag? D-P5 ¿quién paga la cuota y dónde vive la key?
D-P6 ¿corregir el falso «fresco» de `sync_state` antes de activar el job?

## Registro Kaizen

`scripts/kaizen-team` registró el proyecto, las dos asignaciones, la verificación
de hallazgos y `D-P6` como `PENDIENTE_HUMANO`. Ningún agente aprobó en nombre
del humano; no se ejecutó gasto, instalación de dependencias, cambio de
contrato ni modificación de `DECISIONS.md` en este lote.
