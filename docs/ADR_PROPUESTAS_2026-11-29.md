# ADR propuestos — integración local-first (2026-11-29)

Consolidación del dictamen del agente `architect`. **Propuestas, no autorización
de implementación.** Las decisiones marcadas como «pendiente» requieren humano.
Fuentes verificadas en el repo: `src/store.rs`, `src/model.rs`, `src/export.rs`,
`src/http.rs`, `src/extractor.rs`, `app/pubspec.yaml`, `app/lib/local_audio.dart`,
`docs/UI_DECISION.md`, `docs/MEJORA_UI_2026-11-29.md`. El detalle de APIs de
YouTube se difiere al informe de `deep-researcher` (dato no confiable hasta
verificación).

## ADR-001 — Modelo de datos y almacenamiento/indexación local

- **Decisión:** un único **SQLite** canónico propiedad del backend Rust (`sqlx`,
  WAL, `foreign_keys=ON`) con **FTS5** (tokenizer `trigram`) para
  título/artista/álbum/tags. Tablas: `tracks`, `playlists`,
  `playlist_tracks` (`position`, `origin_index`), `cues`
  (`UNIQUE(track_id,slot)`), `analysis`, `play_events`, `source_links`
  (id local ↔ id de proveedor, `fetched_at`). Migraciones versionadas.
  Flutter **no replica metadatos**: `drift` sólo para outbox y estado efímero.
- **Descartado:** seguir con JSON (sin índices/transacciones); `drift` como
  segunda verdad; índice en memoria.
- **Consecuencia:** migración JSON→SQLite reversible con verificación de
  conteo; backup con `.backup`, no copiar archivo en caliente.

## ADR-002 — Sincronización de playlists (conflictos y precedencia)

- **Decisión:** sync por **lista de cambios con marca de agua**
  (`source_revision`/`fetched_at`). Precedencia por campo: orden local gana si
  hay `reorder` posterior al último sync; metadata local (BPM/key/cues/tags)
  **siempre gana**; membership remoto gana salvo `local_deleted` pendiente.
  Conflicto → fila en `sync_conflicts` y UI «elegir versión», nunca overwrite
  silencioso. Idempotente por `(source_id, revision)` con outbox y backoff.
  **Bidireccionalidad sólo en P2 y con aprobación humana.**
- **Descartado:** last-write-wins global; reemplazo completo de la lista;
  polling agresivo.

## ADR-003 — Descarga, almacenamiento y exportación

- **Decisión:** `yt-dlp`/`ffmpeg` como **adaptadores inyectados** (ruta
  configurable, sin credenciales en args/log). Ruta de biblioteca vía
  `path_provider`: `getApplicationDocumentsDirectory()/juicy-crush/library`,
  layout `<playlist>/{max,optimized}/<stem>.mp3`. **Mover** = transacción
  (escribir destino → actualizar DB → borrar origen) con rollback;
  **importar** = copiar + SHA-256, nunca referencias a rutas externas.
  Exportar reusa `src/export.rs`: M3U8 relativo, sidecars y sidecar de peaks.
- **Principio:** el archivo es la unidad de verdad; la DB es el índice.

## ADR-004 — Reproductor background + notificación interactiva

- **Decisión:** añadir **`audio_service ^0.18`** con `AudioHandler` que envuelve
  `JustAudioPlayer`: `play/pause/skipNext/skipPrevious/seek/setRating`.
  MediaSession en Android (botones + artwork) y `MPNowPlayingInfoCenter` en
  iOS. Solicitar `POST_NOTIFICATIONS` (Android 13+) en onboarding; iOS requiere
  background mode `audio`. Cola con `ConcatenatingAudioSource` (gapless). El
  handler no hace red ni DB pesada.
- **Descartado:** notificación propia con `flutter_local_notifications`
  (no integra auriculares/Bluetooth); reposición en primer plano.
- **Límite:** just_audio no hace beatmatching de dos decks: los cues son
  marcadores, no mezcla.

## ADR-005 — Pipeline de análisis de audio offline

- **Decisión:** job en Rust (`/jobs` existente): `ffmpeg -ac 1 -ar 22050 -f f32le`
  en `spawn_blocking`; escribe `analysis` + peaks min/max por bucket.
  DSP: `aubio` (BPM/onset), cromagrama + Krumhansl (key/escala), `ebur128`/RMS
  (energía/LUFS). `rubberband` opcional para tempo sin alterar key. En Flutter,
  los `Isolate`s sólo calculan picos de visualización, nunca DSP de producción
  (evita dos implementaciones). Progreso determinado y cancelable.
- **Consecuencia:** resultados versionados por `analyzer_version`; key es
  probabilística → guardar `confidence`.

## ADR-006 — Capa de IA / recomendación con métricas

- **Decisión:** IA **local y explicable**: signals = similitud de features
  (BPM, key-compatible, energía, `play_events`, tags, charts) con scoring
  determinista ponderado; tabla `recommendations(track_id, score, reason_codes,
  model_version)`. Sin modelos remotos. Charts/tendencias con `fetched_at` y
  caducidad; visualizaciones derivadas de SQL, no de un LLM.
- **Consecuencia:** ranking reproducible; `reason_codes` obligatorios en UI.

## ADR-007 — Búsqueda federada (local + proveedor) con chips

- **Decisión:** un solo cuadro de texto con modo federado: FTS5 local responde
  primero y el adaptador remoto añade resultados con badge `source` y
  lazy-load. Chips (BPM, key, tag, descargada) se compilan a WHERE sobre
  SQLite; el proveedor remoto recibe sólo texto, nunca filtros locales.
  Debounce 250 ms, cancelación y caché por `(query, fetched_at, TTL)`.
- **Consecuencia:** normalizar títulos para dedupe local+remoto; métricas
  remotas se muestran con fecha de corte, no como verdad local.

## ADR-008 — Integración discreta con YouTube (puerto `MusicSource`)

- **Decisión:** puerto `MusicSource` (`search(q)`, `listPlaylist(id)`,
  `resolveTrack(id)`, `watch()`) con `YtDlpAdapter` por defecto. El informe
  externo sólo sustituye/añade implementaciones (`OfficialApiAdapter`).
  Credenciales, si algún día se usan, van a `flutter_secure_storage`/keychain;
  **nunca** a logs, query strings ni repo. Sin scraping de páginas ni cookies
  de usuario. Sync bidireccional bloqueado hasta decisión humana.
- **Descartado:** acoplar UI a yt-dlp; guardar tokens; promover informe externo
  a fuente verificada sin `cite-check`.

## Roadmap propuesto

| Fase | Entregable | Criterio de salida | KPI |
|---|---|---|---|
| **P0** | ADR-001 + migración JSON→SQLite; ADR-003; ADR-004 | `sqlx migrate info` limpio; migración conserva 100% de tracks/cues; `flutter test` ≥10/10; `flutter analyze` sin issues; notificación con 4 botones en dispositivo | 0 pérdida de datos; ≥48 dp y AA; ≤2 min link→cue→descarga |
| **P1** | ADR-005 + ADR-006 + ADR-007 | `analysis` con `analyzer_version` para 100% de tracks descargados; FTS <100 ms en 10k filas; recomendaciones con `reason_codes` | ≥95% tracks con BPM/key; 0 afirmaciones sin fuente; waveform real |
| **P2** | ADR-002 bidireccional + ADR-008 adapter oficial | colisiones sin overwrite silencioso; sync idempotente | 0 duplicados; 0 credenciales en logs/diffs |

## Requiere aprobación humana

1. Sync **bidireccional** hacia YouTube Music (escribe fuera del dispositivo).
2. Uso de credenciales/cuenta de usuario.
3. Llamadas a servicio de pago o LLM remoto.
4. Adoptar el informe externo de APIs como fuente verificada (tras `cite-check`).
5. Borrado/movimiento masivo de la biblioteca del usuario.

## Anti-patrones

No scraping abusivo ni evasión de rate limits; no credenciales en código/DB/logs/chat;
no exponer IPs/puertos en UI; no presentar la forma de onda sintética como
análisis real; no automatizar aprobaciones humanas; no escribir `.kaizen/`, no
push a `main`.
