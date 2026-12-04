# F1 · 06 — Contrato de importación, descargas y jobs

Estado: **propuesta de contrato** (F1 no modifica código). Insumo: `docs/f0/06-import-jobs.md`.
Convención: **HOY** = hecho leído en código el 2026-12-01; **DEBE** = requisito del contrato.
Fuentes: `src/{http,downloader,extractor,export,store}.rs`, `app/lib/{api,local_audio,local_engine,local_library}.dart`, screens.

## 0. Principio rector

**DEBE**: si la persistencia de la pista/playlist/vínculo tuvo éxito, la UI **no muestra error** y **no cambia de pantalla** (sin `Navigator.pop`/`pushReplacement` ni auto-apertura no pedida). El resultado se informa con un banner inline y, si el usuario quiere, una acción «Ver».
- HOY: `/list` persiste antes que `/download` (`http.rs:678` vs `http.rs:726-805`); el catch genérico `home_screen.dart:162-166` muestra error aunque ya se guardó; la Biblioteca auto-abre el detalle `library_screen.dart:1318-1325` (inferencia: rompería la regla si no fue pedido). No hay pop/replace en catches (F0 §1).
- Orden obligado: **validar → persistir → confirmar guardado → descargar → informar**. Un fallo posterior nunca deshace ni oculta el guardado.

## 1. Modelo y estados del job

HOY: `Job{id,status,total,completed,failed,target,created_at,request,events,result}` (`store.rs:203-215`); estados `"running"`, `"done"`, `"failed"`, `"cancelled"` (`http.rs:123,164-177,185`); eventos `ProgressEvent{index,total,id,title,status,message}` (`downloader.rs:77-86`); `Summary{downloaded,optimized,skipped,failed}` (`downloader.rs:113-119`).

DEBE (máquina de estados, monótona):

| Estado | Entrada | Salidas | Terminal |
|---|---|---|---|
| `queued` | `POST /download` o `/library/import` con `wait=false` | `running`, `cancelled` | no |
| `running` | primer evento `downloading` | `partial`, `done`, `failed`, `cancelled` | no |
| `partial` | `failed>0 && completed>0` al terminar | `done` (tras reanudación) | **sí** (informativo, no error) |
| `done` | `failed==0 && completed==total>0` | — | sí |
| `failed` | `completed==0 && failed>0` | `queued` (reintento explícito) | sí |
| `cancelled` | `POST /jobs/{id}/cancel` | — | sí |

- `status` en la respuesta y en el evento terminal DEBE coincidir; `result` DEBE traer `{ok,partial,total,completed,failed:[…],target,message}`.
- `ok = failed==0`; `partial = failed>0 && completed>0`. Un job `partial` **nunca** se reporta como «completada» plana ni como error genérico (HOY: `home_screen.dart:179-183,186,200` hace ambas cosas mal).

## 2. Progreso determinado

DEBE:
- `total` se fija en cuanto se conoce la lista (`http.rs:137-139,757-758`); antes, el cliente muestra «Preparando…» con indicador indeterminado (`home_screen.dart:469`).
- Cada pista emite `downloading → (ok|skipped|retrying|failed)` con `index` 1..`total`, `id`, `title`, `message` humano (`downloader.rs:166-220`). `completed` cuenta `ok|skipped`; `failed` cuenta `failed` (`http.rs:145-162`).
- Eventos con `seq` monotonón y `job_id`; el cliente aplica cada `(job_id,seq)` una sola vez.
- Latencia: primer evento ≤2 s tras `running`; si no hay eventos, heartbeat ≤15 s. Importaciones >500 ms muestran progreso (criterio `docs/REQUISITO_IMPORTACION_2026-11-29.md:31`).

## 3. Cancelación REAL

HOY: `cancel_flag` se levanta (`http.rs:79-85,179-189,2527-2540`) pero `download_all` **no la consulta** (`downloader.rs:122-244`); el botón de la app sólo cancela la suscripción SSE (`home_screen.dart:215-226`) y `api.dart` no expone cancel (F0 §4).

DEBE:
1. `POST /jobs/{id}/cancel` → `202 {id,status:"cancelled"}`; idempotente si ya es terminal.
2. Puntos de control (≤2 s entre ellos): antes de lanzar cada pista (`downloader.rs:163-164`), antes de cada intento yt-dlp (`downloader.rs:340-346`), entre fragmentos de descarga local (`local_youtube.dart:97-122`), antes de ffmpeg (`downloader.rs:407-431`) y antes de cada copia de archivo (`http.rs:1729-1735`).
3. Al cancelar: no iniciar nuevos procesos, borrar `.part` incompletos (`downloader.rs:264,399-401`), conservar lo ya guardado y publicar evento `cancelled` con `{completed,failed}`; status final `cancelled`, **no** `failed`.
4. La UI DEBE llamar al endpoint y sólo entonces ocultar el banner; cancelar la suscripción local sin más está prohibido.

## 4. Reanudación y deduplicación

- DEBE: `POST /jobs/{id}/resume` reutiliza `job.request` (`store.rs:212`) y **sólo procesa** los ítems sin resultado `ok|skipped`, verificando por `id` y por `sha256` del MP3 destino (`downloader.rs:263-272`, `http.rs:1724-1728`). `POST /jobs/{id}/retry` (HOY recrea el job desde cero, `http.rs:2508-2524`) queda como reintento explícito, no como reanudación.
- DEBE: reanudar por rangos `Range` donde exista manifest (`local_youtube.dart:102-116`), sin reescribir lo ya completo.
- Clave de dedupe: `(kind, source_id|sha256)`; por ID de pista en `dedupe`/`merge` (`extractor.rs:221-231,240-249`), por hash en destino (`http.rs:1724-1728`, `export.rs:118`), por `kind|file|url` en `source_refs` (`http.rs:1776-1783`) y por id en el fallback local (`api.dart:438-448`). Un reimport NO duplica pista ni referencia; eventos duplicados por `seq` no suman progreso.

## 5. Fallos parciales tipados

DEBE: `result.failed` es una lista, no un contador:

```
{ code, scope:"track"|"file", index, total, id?, title?, reason, recoverable, retry_hint }
```

- Texto UI obligatorio: **`$completed de $total importadas, $failed fallaron`** (p. ej. «18 de 20 importadas, 2 fallaron») + botón «Reintentar faltantes». `home_screen.dart:179-183` cuenta `failed` como terminado y `:186,200` dice «Importación completada»: corregir.
- Un fallo parcial es un **aviso**, nunca el error genérico `_importError` (`home_screen.dart:40-42,203-212`) y nunca expulsa de la pantalla.

## 6. Importación de archivos locales y procedencia

DEBE (contrato actual usable, `api.dart:248-279`; `http.rs:1120-1142,1612-1938`):
- Request: `{path, track_id?, title?, bpm?, musical_key?, genre?, notes?, tags?, wait?}`; `wait=true` responde inline, `wait=false` job (HOY default `true`, `http.rs:1128-1129`).
- Response: `{ok,id,linked,title,path,sha256,size,source_refs,metadata_assertions,cover_file,cover_is_placeholder,message}` (`http.rs:1919-1937`).
- Archivo **copiado** a la biblioteca con SHA-256 verificado (`http.rs:1737-1750`; `export.rs:102,118`); nunca ruta externa como referencia permanente. Si `track_id`, vincula sin duplicar (`http.rs:1668-1686,1776-1783`).
- Metadata de fuente como aserción, nunca como verdad: `MetadataAssertion{field,value,origin,confidence,observed_at}` (`export.rs:33-42`), `SourceRef{kind,file,sha256,size,url,added_at}` (`export.rs:44-56`), `TrackLink` persistente (`export.rs:58-68`). Orígenes: `manual`, `id3`, `youtube`, `analizado` (`docs/f0/BRIEF.md:37-38`).
- Precedencia: lo manual gana siempre; la fuente sólo rellena campos vacíos y jamás toca cues (`http.rs:1849-1882`). `GET /tracks/{id}/info` ya expone `source_refs` y `metadata_assertions` (`http.rs:1469-1488`). Carátula derivada local o placeholder (`export.rs:141-148,232-263`), sin fetch remoto.

## 7. Contrato SSE + respaldo a polling

- Endpoint `GET /jobs/{id}/events` (`http.rs:917-943`); HOY eventos nombrados por `status` con `json_data`, sin `id`, sin `retry`, sin snapshot inicial.
- DEBE: primer evento `snapshot` con `{job_id,status,total,completed,failed,result?}`; luego `progress`, `heartbeat` (≤15 s) y `terminal`. Cada evento lleva `id: <seq>` y `retry: 3000`.
- Reconexión: el cliente guarda `Last-Event-ID` y lo envía en la cabecera; el servidor reenvía desde `job.events` (`http.rs:154-158`, 200 eventos) o, si hay hueco, un `snapshot` nuevo. Nunca se aplica dos veces el mismo `seq` (importa para `X de Y`).
- Respaldo: si fallan 3 reconexiones o pasan 45 s sin evento, el cliente hace polling `GET /jobs/{id}` (`api.dart:84`, `http.rs:906-915`) con backoff 2→10 s hasta estado terminal. **El estado final se toma del job, no de `onDone`** (`home_screen.dart:186`). `onError` DEBE reclasificar, no mostrar error (`:185`).

## 8. Taxonomía de errores

`{code, category, message, action, retryable, persisted_effect}`. Mensajes problema+acción, sin IP/token/ruta/código técnico en UI (`home_screen.dart:163-164`, `http.rs:375-378`, `docs/REQUISITO_IMPORTACION_2026-11-29.md:29-30`).

| Categoría | Código | Origen / evidencia | Mensaje al DJ | Acción | Reintentable |
|---|---|---|---|---|---|
| Red | `NET_TIMEOUT`, `NET_HTTP_5XX`, `NET_DNS` | `api.dart:45,72-82`; `http.rs:337-341` | «El servicio no responde ahora» | «Inténtalo en unos minutos» | sí (backoff) |
| Motor no disponible | `ENGINE_UNAVAILABLE` | `local_engine.dart:18,47-55,100-115` | «Tu biblioteca sigue aquí, pero el motor no está listo» | «Usa la búsqueda local o reinicia la app» | sí (fallback `youtube_explode_dart`, `local_audio.dart:285-306`) |
| Fuente no soportada | `SOURCE_UNSUPPORTED` | `extractor.rs:64-75`; `local_youtube.dart:27,70` | «Ese enlace no es de YouTube/Music» | «Pega un enlace válido o importa un archivo» | no |
| Bloqueo de fuente | `SOURCE_BLOCKED`, `SOURCE_AUTH` | `extractor.rs:64-75`; `downloader.rs:353-384` (403/429, cookies) | «La fuente bloqueó la descarga» | «Inténtalo más tarde; si es privada, usa un archivo local» | sí diferido |
| Permisos | `PERMISSION_DENIED` | `local_engine.dart:57-63`; `http.rs:1651-1657,382-393` | «No pudimos acceder al archivo/motor» | «Revisa los permisos de la app» | tras permiso |
| Almacenamiento | `STORAGE_FULL`, `STORAGE_VERIFY` | `downloader.rs:137-139`; `http.rs:1737-1750` | «No hay espacio o la copia no coincide» | «Libera espacio y vuelve a importar» | sí |
| Formato | `FORMAT_INVALID`, `NO_MP3_PRODUCED` | `extractor.rs:83-84`; `downloader.rs:387-404`; `http.rs:2849-2857` | «El archivo no se pudo leer/convertir» | «Comprueba el archivo y vuelve a intentarlo» | no / tras otro archivo |
| Parcial | `PARTIAL` | `downloader.rs:113-119,227-243` | «18 de 20 importadas, 2 fallaron» | «Reintentar faltantes» | sí (resume) |
| Cancelado | `CANCELLED` (no error) | `http.rs:179-189,2527-2540` | «Importación cancelada» | — | nuevo inicio |

Nota: `CANCELLED` y `partial` no se cuentan como error en KPI; `saved=true` con red caída se informa como éxito guardado, no como `NET_*`.

## 9. Criterios de prueba (acotados, sin CI nuevo)

| # | Escenario | Resultado esperado |
|---|---|---|
| T1 | `/list` 200 guarda + `/download` 500 | Sin error en UI, sin navegación; playlist presente tras reinicio (`http.rs:678`). |
| T2 | Job 20 pistas, SSE emite 2 `failed` y cierra | `status=partial`, banner «18 de 20 importadas, 2 fallaron», sin «completada» plana. |
| T3 | SSE cortado a mitad; 3 reintentos fallidos | Reconexión con `Last-Event-ID`; luego polling; estado final leído de `GET /jobs/{id}`; progreso no duplicado. |
| T4 | Cancelar con 6/20 descargadas | Flag observado ≤2 s, sin nuevos yt-dlp, `.part` limpio, `status=cancelled`, MP3 ya guardados intactos. |
| T5 | Reanudar job con 2 fallidos | Sólo 2 se reintentan; los 18 ok conservan hash y mtime; `status=done`. |
| T6 | Importar MP3 con `track_id` y BPM manual previo | Misma pista, sha256 igual, BPM manual intacto, aserción con `origin/confidence` y `cover_is_placeholder` presente. |
| T7 | Servidor caído, `api.list` usa fallback local | Guardado local, aviso de éxito, **0** mensajes de error y 0 cambios de ruta. |
| T8 | Cada código de la tabla inyectado en un stub | Mensaje humano, sin IP/token/ruta; categoría y `retryable` correctos. |
| T9 | Playlist con IDs repetidos + reimport + SSE duplicado | 1 pista por ID, 1 `SourceRef` por `(kind,file,url)`, contador `X de Y` avanza una sola vez. |
| T10 | `LocalEngine.start()` devuelve null (iOS / asset ausente) | `ENGINE_UNAVAILABLE`, respaldo `youtube_explode_dart` y nunca pantalla en blanco. |

KPI verificables: **0** errores mostrados tras guardado con éxito; **100 %** de parciales con lista tipada; cancelación efectiva **≤2 s**; reanudación con **0** refetch de completados; **0** `pop/replace` en flujos de importación. Medición: tests de widget + stubs HTTP/SSE, diff de hashes/mtime y grep de rutas de navegación.

Bloqueo humano: la «expulsión de pantalla» de P4 no existe en el código actual (`docs/f0/06-import-jobs.md` §2,§5); requiere reproducción en dispositivo antes de darla por cerrada.
