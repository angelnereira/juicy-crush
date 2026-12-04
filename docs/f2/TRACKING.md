# F2 — Seguimiento de implementación

Iniciado 2026-12-01 por instrucción «Continue» del usuario tras F1.
Regla: archivos disjuntos por agente; el integrador (`kaizen-equipo`) consolida.

## Wave 1 — cimientos (en curso)

| Agente | Propietario | Entregable | Estado |
|--------|-------------|------------|--------|
| 4 Datos | `app/pubspec.yaml`, `app/lib/data/**`, `app/test/data/**` | Esquema drift v1, FTS5, seed, lotes/undo | **LISTO** (13/13 tests; analyze limpio en sus archivos) |
| 6 Jobs/seguridad | `src/http.rs`, `src/downloader.rs`, `src/config.rs`, `src/cli.rs`, `src/auth.rs`, `src/paths.rs`, `tests/api.rs` | SSE+polling, parciales, cancelación, G1–G5, overflow | EN CURSO |
| 9 Audio | `app/lib/local_audio.dart`, `app/lib/local_youtube.dart`, `app/lib/audio_handler.dart` | Tap=sonar, atomic download, timeouts, preescucha | **LISTO** (37/37 tests; analyze limpio en sus archivos) |
| 3 Diseño | `app/lib/design/**`, componentes nuevos | Tokens y 10 componentes | **LISTO** (41 tests de diseño; suite completa 146/146; `flutter analyze --no-pub` limpio) |
| 8 Sets | `app/lib/domain/sets.dart`, `app/lib/screens/sets_screen.dart` | Dominio puro, 19 casos, pantalla | **LISTO** (45/45 tests; analyze limpio en sus archivos) |
| 5 Análisis | `src/analysis.rs`, `src/analysis_contract.rs`, `tests/analysis_contract.rs` | Contrato v1, Camelot, energía | **LISTO** (6/6 + 8/8 en arnés aislado; `cargo test` repo en rojo por ediciones concurrentes del agente 6 — repetir al cierre) |

### Verificación wave 1 (2026-12-01)

```
cargo test → 65 unit + 8 analysis_contract + 9 api; 0 fallos
flutter analyze --no-pub → No issues found!
flutter test → 146/146 All tests passed
```

## Wave 2 — integración (en curso)

| Agente | Propietario | Depende de | Estado |
|--------|-------------|------------|--------|
| 6 Cliente API | `app/lib/api.dart`, `app/lib/local_engine.dart`, `app/test/api_client/**` | G1–G5 servidor (wave 1) | EN CURSO |
| 10 Estado/nav | `app/lib/main.dart`, `app/lib/app_state.dart`, `app/lib/navigation/**`, `app/lib/widgets/now_playing_overlay.dart` | Audio (9), BD (4), componentes (3), API (6) | EN CURSO |
| 7 Biblioteca/búsqueda/editor | `app/lib/screens/library_screen.dart`, `search_screen.dart`, `track_editor_sheet.dart`, nuevo `track_editor_screen.dart`, `app/lib/widgets/filter_sheet.dart` | BD (4), componentes (3), API (6), audio (9) | EN CURSO |
| 9 Reproductor UI | `app/lib/screens/now_playing_screen.dart`, `app/lib/widgets/waveform_strip.dart`, `app/lib/widgets/cue_pad.dart` | Contrato análisis (5), audio (9) | EN CURSO |
| 5 Endpoint análisis | `src/http.rs`, `src/main.rs` | Contrato_analysis (5) | EN CURSO |
| 4 Exportación datos | `app/lib/data/export.dart`, `app/lib/data/analysis_feed.dart` (nuevos) | BD (4) | EN CURSO |
| 3 Tema/tokens | `app/lib/theme.dart`, `app/lib/widgets/appearance.dart` | Tokens (3) | EN CURSO |
| 8 Sets integrados | `app/lib/screens/sets_screen.dart` | BD (4), componentes (3) | EN CURSO |
| 11 QA/CI | `app/test/e2e/**`, `.github/workflows/ci.yml`, `scripts/qa-local-gates.sh` | APIs wave 2 | EN CURSO |
| 12 Reauditoría | Sólo lectura → `docs/f2/wave2-12-reauditoria.md` | Código G1–G5 | EN CURSO |
| 2 Fidelidad flujos | Sólo lectura → `docs/f2/wave2-02-fidelidad.md` | Wave 2 | EN CURSO |
| 1 Integración final | Residual → reporte en `docs/f2/CIERRE_F2.md` | Todas | PENDIENTE |

## Hallazgos del agente 5 (requieren integración/corrección)

- Ruta pública real del contrato: `juicy_crush::http::analysis::contract::*`.
- `ANALYZER_VERSION` v1→v2 para invalidar cachés por el cambio semántico de energía.
- H-1: el coeficiente 9 de `docs/f1/05:109` contradice el ancla −14→6; se implementó 5.
- H-2: tono A4 puro produce 184.6 BPM en el DSP real (desviación documentada).
- H-3: `src/analysis.rs:578` rota el perfil Krumhansl al revés (ticket separado).
- H-4: `db.rs:290-291` tiene F=11B/A#=12B invertidos; el endpoint debe usar `camelot_of`, no `parse_key`.
- H-5: sin LUFS ⇒ `energy=null` + `LUFS_UNAVAILABLE` (prevalece sobre `energy=1`).
- S-11 (agente 8): 11 filas del contrato de sets tienen listas de razones parciales (se validan con `containsAll`); +7 y energía siguen en `warn`/gate D8.
- Los errores concurrentes quedaron resueltos: el agente 4 corrigió su issue de `lib/data/models.dart` y el agente 3 estabilizó `test/design/**`. Suite completa reportada en verde (146/146) antes del cierre del agente 6; se reverificará al final.
- API de audio para wave 2 documentada en `docs/f2/wave1-09-repro.md`: `LocalAudioController`, `LocalAudioTransport`, `juicyAudioServiceConfig()`, `initJuicyAudioService()`.

## Puertas que NO se cruzan en F2

D1, D5, D6, D8 (incluye +7 y escala de energía), D9, D-F0-10,
D-F0-16 (legal/licencias), CI/facturación y QA en dispositivo. El código puede
escribirse con `gates:["D8"]`, pero no se activa sin humano.
