# F2 · Wave 1 — 06: Jobs, importación y seguridad en Rust

Autor: agente 6 (`dev2-api`) · Fecha: 2026-12-01 · Estado: **implementado, `cargo test` en verde**.
Entradas: `docs/f1/06-contrato-jobs.md`, `docs/f1/12-resolucion-vetos.md`, `docs/f1/01-arquitectura-contratos.md`.
Regla: no se levanta ningún veto humano; este entregable es **evidencia para la reauditoría del agente 12**.
Archivos propios: `src/http.rs`, `src/downloader.rs`, `src/config.rs`, `src/cli.rs`,
`src/auth.rs` (nuevo), `src/paths.rs` (nuevo), `tests/api.rs`, este documento.
**No se tocó** `src/analysis.rs` (agente 5) ni `app/**` (otros agentes). Sin commit ni push.

---

## 1. Diff resumido por archivo

| Archivo | Cambio |
|---|---|
| `src/auth.rs` (nuevo, ~230 líneas) | Token de 256 bits por arranque (`Uuid::v4` ×2 sobre RNG del SO), lectura por FD 3 → stdin, comparación en tiempo constante, `redact()` de token/Bearer/cookie/ruta/IP, `validate_listen()` (G2), allowlist exacta de `Origin`/`Host`, `allowed_origins()` desde `JUICE_CORS_ORIGINS` sin `*`. 5 tests unitarios. |
| `src/paths.rs` (nuevo, ~215 líneas) | `LibraryRoot` canonicalizado al arrancar, `safe(rel, allow_create)` con rechazo de absoluta/`..`/`Prefix`, canonicalización y `starts_with`; `revalidate()` antes de escribir; `GrantStore` de un solo uso con TTL de 120 s y extensión `.mp3`; `ensure_writable()`. 3 tests (incluye symlink que escapa). |
| `src/config.rs` | Eliminado `Config.token`: un config legacy con `token` se descarta al cargar. El token nunca se lee de TOML. |
| `src/cli.rs` | `serve` usa `--token-from-stdin` (FD 3/stdin) o genera uno nuevo y lo escribe en `<data_dir>/token` con permisos `0600` (sólo se imprime la ruta, nunca el valor); valida G2 antes de bind; `--allow-anonymous-loopback` prohibido en release; AppState recibe `library_root` + `grants`; `--cookies-from-browser` eliminado; `DownloadOptions` sin cookies; `Summary.failed` tipado. |
| `src/downloader.rs` | `TrackFailure` + `classify_failure()` (taxonomía `docs/f1/06` §8: `SOURCE_BLOCKED`, `NET_*`, `STORAGE_FULL`, `NO_MP3_PRODUCED`, `FORMAT_INVALID`, `ENGINE_UNAVAILABLE`, `CANCELLED`); `Summary.failed` pasa de contador a lista tipada y añade `cancelled`; `cancel: Option<Arc<AtomicBool>>` con puntos de control cada 50 ms en semáforo, pacing, antes de cada yt-dlp, en backoff, antes de ffmpeg y en la copia; `kill_on_drop(true)` para matar procesos al cancelar; limpieza de `.part`; `pending_tracks()` para reanudación. 5 tests. |
| `src/http.rs` | Los módulos `auth`/`paths` se declaran con `#[path]` (no se tocó `src/lib.rs`, propiedad del integrador). Máquina de estados `queued→running→partial\|done\|failed\|cancelled`; `derive_job_status()` puro; `finish_download()` deriva estado y `result` del job; SSE con `snapshot`/`progress`/`heartbeat`/`terminal`, `id: seq`, `retry: 3000`, `Last-Event-ID` y replay desde `job.events`; `GET /jobs/{id}` con backoff 2→4→8→10 s y `max_reconnect:3`; `POST /jobs/{id}/resume` y cancel idempotente 202; DTOs con `deny_unknown_fields` (sin cookies); `/library/grants` + importación por `grant_id`; `/files` y `/file` confinados; `/health` sin rutas absolutas; middleware `auth` (401 salvo health) + `verify_host_origin` (403, sin `*`); `422→400`; redacción en `ApiError`; fix del overflow `map_progress()`; 4 tests nuevos/ajustados. |
| `tests/api.rs` | Reescrito: 9 tests de integración (auth en 15 rutas, CORS/Host, cookies, confinamiento, máquina de estados, allowlist del request, SSE snapshot+replay+terminal+backoff, cancel idempotente, health sin rutas). |
| `docs/f2/wave1-06-jobs.md` | Este documento. |

**API/CLI incompatible a propósito** (contrato G1/G4/G5): `serve` exige token; `/library/import` exige `grant_id`; `ListBody`/`DownloadBody` rechazan campos de cookies; el SSE nombra `event: progress` y lleva `status` en `data`; los jobs nacen en `queued`.

---

## 2. Contrato implementado

### 2.1 Jobs
- `JobManager::create` → `queued`; el primer evento `downloading` o `progress` → `running`.
- `finish_download` derive el estado de `(completed, failed, total, cancelled)`:
  - `failed>0 && completed>0` → **`partial`** (`ok:false`, `partial:true`, mensaje «X de Y importadas, Z fallaron»).
  - `failed>0 && completed==0` → `failed`; `failed==0 && completed>=total>0` → `done`; cancelación → `cancelled`.
- `result` = `{ok, partial, total, completed, failed:[TrackFailure…], failed_count, target, message}`.
  `TrackFailure` = `{code, scope, index, total, id?, title?, reason, recoverable, retry_hint}`; `reason` y `retry_hint` son mensajes humanos, sin IP/token/ruta/código técnico.
- El estado final lo publica `GET /jobs/{id}` (campo `status` y `result`), no el cierre del stream.
- `POST /download` con `wait:false` → **202** `{job_id, status:"queued", poll, stream}`.
- `POST /jobs/{id}/cancel` → **202**, idempotente si el job ya es terminal; levanta la bandera compartida.
- `POST /jobs/{id}/resume` (nuevo) → reutiliza el request allowlist, filtra por eventos `ok|skipped` y por existencia/hash del MP3 destino, y lanza un job nuevo **sólo con los faltantes** (`resumed`, `kept`). `POST /jobs/{id}/retry` sigue siendo reintento explícito desde cero.

### 2.2 SSE y polling
- Primer evento `snapshot` `{job_id, seq:0, status, total, completed, failed, result?}`.
- Eventos `progress` (con `status` dentro de `data`), `heartbeat` ≤15 s y `terminal`; todos llevan `id: <seq>` y `retry: 3000`.
- `Last-Event-ID` ⇒ reenvío desde `job.events` con `seq > last`; si hay hueco (`last > max_seq`) se emite un snapshot nuevo; `seen` evita aplicar dos veces el mismo `seq`.
- `GET /jobs/{id}` añade `poll.backoff_ms = [2000,4000,8000,10000]`, `poll.max_reconnect = 3`, `poll.timeout_ms = 45000`. Tras 3 reconexiones fallidas el cliente debe hacer polling con ese backoff; `onError` must reclasificar, no mostrar error (responsabilidad Flutter, no tocada aquí).

### 2.3 Cancelación y limpieza
- Puntos de control cada **50 ms** (≤2 s) en: antes de spawn, antes de adquirir semáforo, antes de cada intento yt-dlp, durante `pacing().wait()`, durante el backoff, antes de ffmpeg y antes de copiar archivos en importación.
- Los procesos se lanzan con `kill_on_drop(true)`: al ganar la cancelación en el `select!`,yt-dlp/ffmpeg mueren en el mismo punto de control. No se inician nuevos procesos.
- `cleanup_partial(dir, stem)` borra sólo `*.part`; los MP3 ya guardados quedan intactos.
- El job termina en `cancelled`, nunca en `failed`; `CANCELLED` no cuenta como error en KPI.

### 2.4 Fix del desbordamiento
`src/http.rs` (antes `:2563`) `5 + pct*9/10` desbordaba `u8` con `pct>28` (panic en debug, wrap en release) y rompía el job `wait=false` de análisis. Ahora `map_progress(pct) = (5u16 + pct as u16 * 9 / 10).min(100) as u8`; test exhaustivo `0..=255`.

---

## 3. Controles G1–G5: evidencia en código

| Gate | Implementación | Prueba |
|---|---|---|
| **G1** token + CORS | `auth::generate_token` (256 bits), `--token-from-stdin` (FD 3/stdin), `bearer_ok` en tiempo constante, 401 en todas las rutas salvo `/health`; sin `CorsLayer` global; allowlist exacta y Host verificado. | `auth_is_required_on_every_route_except_health` (15 rutas), `external_origin_and_host_are_rejected_without_cors_header`, unitarios `token_is_256_bits_and_unique`, `constant_time_comparison…`. |
| **G2** LAN | `validate_listen(host, token, tls, anon)`: host no loopback ⇒ exige token **y** TLS; sin token no escucha; sin feature `tls` la LAN falla en arranque; `--allow-anonymous-loopback` prohibido en release. `/health` sin rutas absolutas. | `lan_requires_token_and_tls`, `health_is_public_and_reveals_no_server_paths`, `cargo check --no-default-features --all-targets`. |
| **G3** secretos | `Config` sin token; token nunca en argv/entorno/UI de este repo; `auth::redact()` aplicado en `ApiError`; `sanitize_download_request()` guarda sólo allowlist (`kind,urls,out_dir,quality,jobs,wait,…`) y descarta `cookies/token/path`; token autogenerado en archivo `0600`, valor nunca impreso. | `stored_job_request_only_has_allowlisted_fields`, `redaction_removes_sensitive_values`. |
| **G4** rutas | `LibraryRoot` canonicalizado; `safe()` rechaza absoluta/`..`/symlinks que escapan; `GrantStore` de un solo uso con TTL 120 s y `.mp3`; `/files` con `dir` como subruta; `/file` con raíz del estado; revalidación antes de copiar y antes de escribir ID3. | `file_paths_are_confined_to_library_root`, `rejects_traversal_and_absolute_paths`, `symlink_cannot_escape_library`, `grant_is_single_use_and_extension_checked`. |
| **G5** cookies | `cookies`/`cookies_from_browser` eliminados de `ListBody`/`DownloadBody` y de `build_download_options`; `deny_unknown_fields` ⇒ 400; `--cookies-from-browser` eliminado del CLI; `cookies` queda sólo en `list` CLI con aviso. | `cookies_are_rejected_in_http_dtos` (POST `/list` y `/download` ⇒ 400). |

**Vetos cubiertos en código (para que el agente 12 reaudite): V1 (G1), V2 (G2), V3 (G3), V4 (G4), V5 (G5).**
No se interpretan como «levantados»: el veredicto humano y la reauditoría siguen en manos del agente 12 (`docs/f1/12-resolucion-vetos.md` §4). Siguen en puerta humana D1/D2/D3, D-F0-16 y licencias.

---

## 4. Comandos y resultados

```
cargo check --all-targets
  Finished `dev` profile

cargo test
  lib:       65 passed; 0 failed
  analysis_contract (tests/analysis_contract.rs, agente 5): 8 passed; 0 failed
  tests/api.rs: 9 passed; 0 failed

cargo check --no-default-features --all-targets
  Finished `dev` profile   # compilación Android sin TLS: la LAN queda prohibida
```

Sin warnings propios. No se ejecutó `cargo fmt` sobre archivos de otros agentes; `cargo fmt --check` no se usó como gate.

---

## 5. Regresiones conocidas / notas de integración

1. **Flutter (fuera de propiedad)**: `app/lib/api.dart` debe enviar `Authorization: Bearer <token>` desde `FlutterSecureStorage`; sin él, todas las rutas salvo `/health` devuelven 401. La app debe prover el token por stdin/FD 3 al motor embebido (`serve --token-from-stdin`).
2. **Importación local**: el selector debe llamar primero a `POST /library/grants` y enviar `{grant_id}` a `/library/import`; enviar `path` directo devuelve 400. Grant caduca en 120 s y es de un solo uso.
3. **SSE**: los eventos de progreso se llaman `progress` y el estado (`ok|skipped|failed|retrying|cancelled`) viaja en `data.status`. El cliente debe aplicar cada `(job_id, seq)` una sola vez y leer el estado final de `GET /jobs/{id}`.
4. **Reanudación**: `resume` vuelve a extraer la playlist (para mapear IDs), pero **no vuelve a descargar** los ítems completados. Es una limitación conocida: hay metadata refetch, no descarga duplicada.
5. **Análisis/cookies**: `src/analysis.rs` y `app/**` quedan intactos. El agente 5 cambió `src/analysis.rs` en paralelo; la suite pasó con ese cambio incluido.
6. **Cancelación de celdas locales**: los puntos de control dentro de la descarga por fragmentos y del ffmpeg de la app son responsabilidad de `app/lib/local_youtube.dart` (agente 9); este entrega cubre el lado Rust.
7. **LAN con TLS**: se valida la combinación en arranque, pero el pin de certificado en Flutter y la documentation de README son puertas de otros agentes/humanos.
8. Sin commit ni push, según instrucción de la wave.

---

## 6. Criterios F1 §9 cubiertos en este entregable

| Criterio | Cobertura |
|---|---|
| T2 · job con fallos ⇒ `partial` con lista tipada | `derive_job_status`, `finish_download`, `job_state_machine_is_monotonic_and_partial_is_explicit`, SSE terminal |
| T3 · 3 reconexiones ⇒ polling con backoff | `get_job` (`poll.backoff_ms`, `max_reconnect`), `job_snapshot_replay_terminal_and_polling_backoff` |
| T4 · cancelación ≤2 s, `.part` limpio, `cancelled` | checkpoints 50 ms + `kill_on_drop` + `cleanup_partial` + cancel idempotente |
| T5 · reanudar sólo faltantes | `pending_tracks`, `resume_job`, `resume_only_returns_missing_tracks` |
| T8 · códigos tipados sin secretos en UI | `classify_failure`, `auth::redact`, `human_error` |
| G1–G5 | §3 de este documento |
