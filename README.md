# juicy-crush

Biblioteca musical local, portable y offline-first con preparación DJ e integración con Mixxx: importa, conserva, organiza, escucha y prepara música para sesiones de DJ a partir de archivos que el usuario puede utilizar legítimamente; buscar, reproducir, editar y preparar no dependen de Internet. Mapa de capas y contratos: [docs/architecture/SYSTEM_OVERVIEW.md](docs/architecture/SYSTEM_OVERVIEW.md). Reglas para agentes: [AGENTS.md](AGENTS.md).

## Arquitectura

```
   Archivos del usuario ─> [servicio de adquisición Rust] ─> grant + hash ─> biblioteca
   YouTube / YouTube Music ─> [adaptador de descubrimiento] ─> playlists, metadata, métricas
   Flutter (UI + reproductor local) ─> motor Rust local (SQLite, jobs, análisis)
   Biblioteca ─> M3U / carpeta vigilada ─> Mixxx en Linux
```

La descarga de audio desde YouTube fue **retirada** el 2026-12-07 (ADR-00Y):
desarrollar un servicio propio no elimina las restricciones aplicables. El
adaptador de YouTube sólo consume información y nunca produce archivos locales.

## Comandos rápidos

> El subcomando `download` está retirado y responde con un mensaje explícito.
> Para importar audio usa archivos del usuario con autorización. Los comandos
> de listado, verificación y descubrimiento siguen disponibles.

```bash
# Un solo video / cancion, maxima calidad
... download "https://www.youtube.com/watch?v=ID"

# Playlist completa de YouTube Music, maxima calidad
... download "https://music.youtube.com/playlist?list=ID"

# Playlist en /mixes/<nombre-de-la-playlist>/ con MAX + OPTIMIZED
... download "<URL_PLAYLIST>" -o /mixes --playlist-subdir --quality both

# Solo version optimizada (~192 kbps)
... download "<URL>" --quality optimized

# Varias canciones desde archivo
... download --from-file urls.txt
```

## Requisitos

```bash
# ffmpeg
sudo apt-get install -y ffmpeg          # Debian/Ubuntu
brew install ffmpeg                    # macOS

# yt-dlp (recomendado: entorno aislado)
python3 -m venv ~/.venvs/ytdlp
~/.venvs/ytdlp/bin/pip install -U yt-dlp
export YTDLP_BIN=~/.venvs/ytdlp/bin/yt-dlp
```

Comprueba la instalación:

```bash
./target/release/juicy-crush check
```

## Compilación

```bash
cargo build --release
# binario en ./target/release/juicy-crush
```

## Uso

### 1) Listar enlaces de una playlist (la de prueba)

```bash
./target/release/juicy-crush list \
  "https://music.youtube.com/playlist?list=PLVP5zzarzgLw&si=NNmgZoZwAJdEFwDt&drli=1"
```

Salida (resumen):

```
# Dancehall Planet (playlist)
# fuente: https://music.youtube.com/playlist?list=PLVP5zzarzgLw&si=NNmgZoZwAJdEFwDt&drli=1
# pistas: 29

#    ID           TITULO            CANAL              DURACION  URL
1    CoaeRQCfK2Q  Boi Listen        She Rasta - Topic    02:33  https://music.youtube.com/watch?v=CoaeRQCfK2Q
2    3rvU_DbCFbQ  BAD & BBC RICH    Mavado Gully Official 02:25  https://music.youtube.com/watch?v=3rvU_DbCFbQ
...
```

### 2) Exportar en otros formatos

```bash
# URLs crudas (ideal para pipe con curl / aria2)
... list <URL> --format txt

# CSV, M3U o JSON
... list <URL> --format csv  > canciones.csv
... list <URL> --format m3u  > playlist.m3u8
... list <URL> --format json --manifest manifest.json
```

El `--manifest` guarda toda la metadata (id, título, canal, duración, carátula, URL).

### 3) Descargar en lotes a MP3

```bash
# Toda la playlist, 4 descargas concurrentes, calidad máxima
./target/release/juicy-crush download \
  "https://music.youtube.com/playlist?list=PLVP5zzarzgLw" \
  --out-dir ./music --jobs 4
```

Opciones principales:

| Opción | Descripción | Default |
|---|---|---|
| `-o, --out-dir` | Directorio de salida | `music` |
| `-j, --jobs` | Descargas concurrentes | `4` |
| `--quality` | `max` (mejor VBR), `optimized` (~192K), `both` (ambas), o un bitrate (`320K`, `192K`…) | `max` |
| `--overwrite` | Sobrescribir MP3 existentes | off |
| `--dry-run` | Mostrar qué se descargaría sin ejecutar | off |
| `--no-thumbnail` | No incrustar carátula | off |
| `--cookies FILE` | Archivo de cookies Netscape | — |
| `--cookies-from-browser chrome` | Importar cookies del navegador | — |
| `--socket-timeout` | Timeout de red (s) | `25` |
| `-v, -vv` | Más detalle (pasa `--verbose` a yt-dlp) | — |

### Calidad máxima + calidad optimizada en un solo comando

```bash
# Genera /mixes/<Playlist>/max/*.mp3  y  /mixes/<Playlist>/optimized/*.mp3
./target/release/juicy-crush download "<URL>" -o /mixes --playlist-subdir --quality both
```

- **`max`** (default): mejor VBR disponible desde la fuente original (~260–320 kbps).
- **`optimized`**: ~192 kbps, menor tamaño, ideal para móvil o almacenamiento.
- **`both`**: descarga una sola vez en `max/` y deriva la versión optimizada en `optimized/` (no descarga dos veces).
- También puedes fijar un bitrate: `--quality 320K` o `--quality 160K`.

Nota: forzar `320K` puede aumentar el tamaño sin añadir calidad real si la fuente original tiene menor bitrate.

### 4) Lista de enlaces desde archivo (canciones individuales, carts, charts…)

```bash
cat urls.txt
# mis canciones
https://music.youtube.com/watch?v=CoaeRQCfK2Q
https://www.youtube.com/watch?v=Dd0Lcr0JcoU
https://music.youtube.com/playlist?list=PLxxxx   # también playlists mezcladas

./target/release/juicy-crush list --from-file urls.txt --format csv
./target/release/juicy-crush download --from-file urls.txt -j 6 -o ./music
```

Acepta comentarios `#` y archivos `.m3u`/`.m3u8`. También puedes mezclar varias URLs como argumentos posicionales.

### 5) Ver el plan antes de descargar

```bash
./target/release/juicy-crush download <URL> --dry-run
```

## API HTTP (para curl y la app Flutter)

```bash
# Los defaults salen de ~/.config/juicy-crush/config.toml
juicy-crush serve                       # 127.0.0.1:8080, /mixes, calidad both, 6 jobs
juicy-crush serve --host 0.0.0.0        # accesible desde la red (requiere token)
```

> Android en la misma Wi-Fi: usa la IP LAN (`http://192.168.x.y:8080`).
> Emulador: `http://10.0.2.2:8080`. Linux: `127.0.0.1:8080`.
> CORS habilitado (`*`). Si hay token configurado, envía `Authorization: Bearer <token>`.

| Método | Ruta | Descripción |
|---|---|---|
| `GET` | `/health` | Estado, versiones y defaults |
| `GET` | `/list?url=<URL>` | Lista una o varias URLs (repite `url=`), JSON |
| `POST` | `/list` | Lista con `urls`, `cookies`, `socket_timeout` |
| `POST` | `/download` | Crea un job asíncrono (default) o responde sync con `"wait": true` |
| `GET` | `/jobs` | Lista de trabajos |
| `GET` | `/jobs/{id}` | Estado, progreso y resultado de un job |
| `GET` | `/jobs/{id}/events` | SSE con eventos de progreso en vivo |
| `GET` | `/files?dir=<DIR>` | Lista MP3 generados (ruta relativa + tamaño) |
| `GET` | `/file?path=<REL>` | Descarga un MP3 (audio/mpeg, protege contra path traversal) |

### Descarga asíncrona (recomendado en Flutter)

```bash
RESP=$(curl -s -X POST http://127.0.0.1:8080/download \
  -H 'Authorization: Bearer TU_TOKEN' -H 'Content-Type: application/json' \
  -d '{"urls":["https://music.youtube.com/playlist?list=PLVP5zzarzgLw"],
       "out_dir":"/mixes","playlist_subdir":true,"quality":"both","jobs":6}')
# -> {"job_id":"...", "poll":"/jobs/...", "stream":"/jobs/.../events", "status":"running"}
```

Luego hace polling de `/jobs/{id}` o abre el stream SSE:

```bash
curl -N -H 'Authorization: Bearer TU_TOKEN' http://127.0.0.1:8080/jobs/ID/events
# event: downloading | retrying | ok | skipped | failed
# data: {"index":1,"total":29,"id":"...","title":"...","status":"ok",...}
```

Cuando termina, `/jobs/{id}` incluye `result` con `{ok, tracks, target, summary, elapsed_ms}`.

Si necesitas la respuesta de una sola vez (playlists pequeñas): añade `"wait": true`.

### Archivos

```bash
curl -s -H 'Authorization: Bearer TU_TOKEN' 'http://127.0.0.1:8080/files?dir=/mixes/Dancehall%20Planet'
curl -s -H 'Authorization: Bearer TU_TOKEN' -G http://127.0.0.1:8080/file \
  --data-urlencode 'dir=/mixes/Dancehall Planet' \
  --data-urlencode 'path=max/01 - Boi Listen.mp3' -o cancion.mp3
```

En Flutter (Dart): `http.post(Uri.parse('http://IP:8080/download'), headers: {'Content-Type':'application/json','Authorization':'Bearer <token>'}, body: jsonEncode({...}))`. Para SSE usa `http.Client().send()` y lee `response.stream`. Agrega permiso `INTERNET` en Android.

## Variables de entorno

| Variable | Equivale a |
|---|---|
| `YTDLP_BIN` | `--yt-dlp PATH` |
| `FFMPEG_BIN` | `--ffmpeg PATH` |

## Comportamiento

- Los archivos se nombran `NN - Título.mp3`, saneados y reindexados al combinar fuentes.
- Si un MP3 ya existe se omite (usa `--overwrite` para forzar).
- Las pistas no disponibles se descartan al listar.
- Los fallos parciales se resumen al final; el proceso termina con error si alguna pista falló.
- La carátula y los tags ID3 se incrustan por defecto.

## Instalación permanente y servicio (P0)

```bash
./scripts/setup.sh     # ffmpeg + yt-dlp (pipx) + binario en ~/.local/bin + config
export PATH="$HOME/.local/bin:$PATH"

# Token de la API (no lo compartas):
# genera uno con: openssl rand -hex 32
# y pegalo como token = "..." en ~/.config/juicy-crush/config.toml

mkdir -p ~/.config/systemd/user
cp deploy/juicy-crush.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now juicy-crush
systemctl --user status juicy-crush
journalctl --user -u juicy-crush -f
```

## Configuración (P2)

`~/.config/juicy-crush/config.toml` (plantilla en `config.example.toml`):

```toml
host = "127.0.0.1"
port = 8080
out_dir = "/mixes"
quality = "both"
jobs = 6
playlist_subdir = true
socket_timeout = 25
max_retries = 3
# token = "<genera con openssl rand -hex 32>"
```

Cualquier flag de CLI sobrescribe el valor del archivo. `JUICE_CONFIG` permite usar otra ruta.

## Confiabilidad (P2)

- **Reintentos**: `--max-retries N` (default 3) con backoff 500ms, 1s, 2s…
- **Deduplicación**: se eliminan vídeos repetidos por ID al combinar fuentes.
- **Integridad**: `juicy-crush verify --manifest <manifest.json> --dir <DIR>` calcula SHA-256 de cada MP3 y escribe `<DIR>/integrity.json`.

```bash
juicy-crush verify \
  --manifest "/mixes/Dancehall Planet/manifest.json" \
  --dir "/mixes/Dancehall Planet"
# verificadas=29 faltantes=0  (hash de cada archivo en integrity.json)
```

## Tests y CI (P2)

```bash
cargo fmt --all -- --check
cargo test --all --locked     # 7 unitarios + 4 de integración HTTP
cargo build --release
```

El workflow `.github/workflows/ci.yml` ejecuta esos mismos pasos en cada push/PR.

## Modo DJ: playlists, orden, metadata y sincronía

La app Flutter (en `app/`, Android + Linux) incluye:

- **Importar** playlists de YouTube Music con toda la metadata.
- **Reordenar** canciones con flechas arriba/abajo dentro de un mix.
- **Editar** título, BPM, key musical, género y notas; y añadir **etiquetas**.
- **Buscar** por playlist, mix, canción o etiqueta.
- **Sincronizar** con la playlist remota (`/playlists/{id}/sync`) y **vigilar** novedades automáticamente (`/watch`).
- Logotipo propio (fruta exprimida + nota) en `app/assets/images/`.

Endpoints nuevos:

| Método | Ruta | Descripción |
|---|---|---|
| `POST` | `/playlists/import` | Importa una playlist con metadata |
| `POST` | `/playlists/{id}/reorder` | Reordena por lista de IDs |
| `PATCH` | `/tracks/{id}` | Edita BPM, key, género, notas, título |
| `POST` | `/playlists/{id}/sync` | Descarga sólo lo nuevo de la remota |
| `GET` | `/playlists?q=mix` | Lista playlists / mixes |
| `GET` | `/search?q=...` | Busca playlists y canciones |
| `GET` | `/tags`, `/tags/{tag}/tracks` | Explora etiquetas |

Guía completa: `docs/DJ_WORKFLOW.md`.

## Métricas, fecha original y auto-etiquetas

- `POST /metrics/refresh` consulta visualizaciones, likes, **fecha original de publicación**
  (inmutable, `YYYY-MM-DD`) y posición en las playlists de chart configuradas en `config.toml`.
- `GET /tracks/{id}/metrics` devuelve métrica actual, historial y tendencia
  (variación porcentual de visualizaciones entre lecturas).
- `POST /tags/auto` genera etiquetas semánticas prefijadas con `auto:` a partir de
  año/década, BPM, key, género, duración, viralidad, posición en chart y tendencia.
- La fecha de publicación se preserva y se exporta en `playlist.json` y en los sidecars.
- Con `charts = ["https://music.youtube.com/playlist?list=..."]` se calculan
  `chart_title` y `chart_rank`; sin charts configurados esos campos quedan vacíos.

## Búsqueda online discreta y reproducción local

- `GET /online/search?q=...` consulta YouTube Music **sólo metadata** (sin descargar vídeo),
  con ritmo pausado y User-Agent rotativo. En la app vive en la pestaña **Buscar**
  como un modo opcional "YouTube Music", sin mostrar detalle técnico.
- `POST /tracks/import-url` añade un tema encontrado a la biblioteca local.
- La reproducción es **100% local**: al pulsar play se descarga el MP3 una sola vez
  al almacenamiento de la app y `just_audio` lo reproduce desde disco. Después funciona
  aunque no haya conexión.

## HTTPS integrado y modo sin servidor

```bash
# Certificado autofirmado
./scripts/gen-tls.sh

# API sobre HTTPS (sin nginx)
juicy-crush serve --host 0.0.0.0 --tls-port 8443 \
  --tls-cert ~/.local/share/juicy-crush/tls/cert.pem \
  --tls-key  ~/.local/share/juicy-crush/tls/key.pem
```

`scripts/setup-tls.sh` intenta además instalar nginx como reverse proxy si está disponible.

**Sin servidor central:** en Linux/Desktop la app Flutter incluye el binario Rust en
`app/assets/bin/` y lo arranca en `127.0.0.1:18080` desde **Ajustes → Modo local**.
En Android se conecta a un servidor en la LAN o por HTTPS.

## Uso poco invasivo

- Listado con `yt-dlp --flat-playlist` (sin descargar vídeo).
- Concurrencia moderada (`--jobs`), pausas con jitter (1,5–4 s + 500 ms),
  backoff exponencial y rotación de User-Agent (`src/pacing.rs`).
- Configurable con `JUICE_MIN_DELAY_MS`, `JUICE_MAX_DELAY_MS`, `JUICE_JITTER_MS`.
- Cookies opcionales para contenido propio con sesión.
- Respeta los términos del servicio; ningún cliente garantiza inmunidad a bloqueos.

## Estructura

```
src/
  main.rs        punto de entrada (tokio)
  cli.rs         argumentos, comandos y orquestación
  extractor.rs   llama a yt-dlp --flat-playlist y parsea el JSON
  downloader.rs  descarga concurrente + transcode MP3
  model.rs       Track / Playlist
  output.rs      tabla, JSON, CSV, M3U, manifiesto
  util.rs        resolución de binarios, lectura de archivos, helpers
```
