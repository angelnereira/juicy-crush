# Guía de flujo de trabajo del DJ con juicy-crush

Esta guía describe el flujo completo para llevar una playlist de **YouTube Music** a tu biblioteca local de audio con **juicy-crush**, mantener sus metadatos y conservarla sincronizada con la fuente remota. Está pensada para uso diario desde la app Flutter (Linux / Android) y, cuando hace falta, desde `curl`.

> Aviso importante: usa esta herramienta solo con contenido propio, de dominio público o con autorización expresa. Respeta los términos del servicio de YouTube / YouTube Music y la legislación de derechos de autor de tu país.

---

## 1. Caso de uso: de YouTube Music a tu biblioteca local

**Objetivo.** Tener una playlist (por ejemplo, tu *mix del viernes*) en MP3, con orden propio, metadatos enriquecidos (BPM, tonalidad, género, notas, etiquetas) y la capacidad de añadir automáticamente las canciones nuevas que aparezcan en la playlist remota.

El flujo recomendado es:

1. **Crear y organizar la playlist en YouTube Music.** Crea la playlist desde la web o la app de YouTube Music y añade las canciones en el orden que quieras importar. Copia la URL de la playlist:
   ```text
   https://music.youtube.com/playlist?list=PLVP5zzarzgLw
   ```
   La URL también puede ser de un vídeo suelto (`https://www.youtube.com/watch?v=ID`) o de un álbum / chart.
2. **Importarla a juicy-crush con metadata.** Al listar, descargar o importar la URL, juicy-crush guarda la playlist y, para cada pista, **ID, título, canal, duración y URL** usando `yt-dlp --flat-playlist` (solo metadata, sin vídeo). Esa información queda en el estado local de la API (`GET /playlists`, `GET /playlists/{id}`).
3. **Descargar el audio.** Se genera MP3 con tags ID3 y carátula incrustada. Puedes elegir **Máxima** (mejor VBR disponible, ~260–320 kbps), **Ligera** (~192 kbps) o **Ambas** (una sola descarga, dos versiones en carpetas `max/` y `optimized/`).
4. **Organizar y enriquecer en local.** Reordena con flechas, edita BPM / key / género / notas y añade etiquetas. Estos datos son **locales**: no modifies la playlist de YouTube Music.
5. **Mantenerla sincronizada.**
   - **Actualizar / sincronizar** (`refresh` / `sync`): vuelve a leer la remota, descarga **solo las canciones nuevas** y las añade al final, sin repetir las que ya conoces.
   - **Vigilar** (`watch`): registra la playlist y un bucle en el servidor comprueba periódicamente si hay novedades (cada **900 s = 15 min** por defecto) y descarga las nuevas automáticamente.

**Limitaciones que conviene conocer desde el principio:** la sincronización actual es *aditiva*. Añade canciones nuevas, pero **no reordena ni elimina** canciones que hayas borrado en la remota. El orden que fijes en local es propio de juicy-crush.

---

## 2. Flujo paso a paso en la app Flutter

La app tiene tres pestañas: **Descargar**, **Mi música** y **Ajustes**.

### 2.1 Preparación (Ajustes)

1. Abre **Ajustes** → **URL del servidor**:
   - Linux con la API en local: `http://127.0.0.1:8080`
   - Android en la misma Wi-Fi: `http://192.168.1.10:8080` (o `https://192.168.1.10:8443` si usas el proxy TLS)
   - Emulador Android: `http://10.0.2.2:8080`
2. **Token de acceso**: pega el mismo valor de `token` en `~/.config/juicy-crush/config.toml`. Si no hay token configurado en el servidor, deja el campo vacío.
3. **Carpeta de salida**: por defecto `/mixes` (es una ruta **del servidor**, no del teléfono).
4. Pulsa **Guardar y probar**. Debe aparecer `Conectado a juicy-crush vX.Y.Z · auth=true/false`.

### 2.2 Pestaña Descargar

1. Pega la URL de la playlist en el campo de texto (botón de pegar) o escribe varias URLs separadas por espacios / saltos de línea.
2. Pulsa **Ver lista** para previsualizar la metadata: título de la playlist, número de pistas, canal y duración. No descarga nada todavía: solo lista.
3. Elige la calidad con el selector segmentado:
   - **Máxima** → `max`
   - **Ligera** → `optimized`
   - **Ambas** → `both` (recomendado para tener copia de calidad y copia móvil)
4. Pulsa **Descargar MP3**. Se crea un job en segundo plano y verás el progreso en vivo (`1 de 29 completadas`, línea de progreso y últimos eventos: `descargando`, `correcto`, `omitido`, `fallido`).
5. En **Opciones avanzadas** puedes ajustar:
   - carpeta de salida;
   - **Carpeta con nombre de la playlist** (crea `/mixes/<Nombre de la playlist>/...`);
   - **Descargas simultáneas** (slider de 1 a 12; para uso poco invasivo, 2–6 es suficiente).

Cuando la descarga termina, la playlist queda registrada en la biblioteca.

### 2.3 Mi música → Playlists

- La pestaña **Playlists** muestra las playlists y mixes conocidos, con número de canciones y fecha de actualización. Las que contienen “mix” en el título o ID se marcan como `MIX`.
- **Importar:** en **Mi música → Playlists** pulsa **Importar playlist**, pega la URL de YouTube Music y opcionalmente un título. También puedes pegar la URL en **Descargar** y pulsar **Ver lista**: la playlist queda registrada igualmente. Equivalente API: `POST /playlists/import` con `url` y `title` opcional.
- Toca una playlist para abrir su detalle con la lista de canciones.

**En el detalle de la playlist:**

| Acción en la app | Qué hace | Llamada equivalente |
|---|---|---|
| Flechas arriba / abajo de una canción | Reordena localmente; envía la lista completa de IDs en el orden nuevo | `POST /playlists/{id}/reorder` |
| Icono de etiqueta en una canción | Abre el diálogo de etiquetas; se guardan en minúsculas | `PUT /tracks/{id}/tags` |
| Editar BPM / key / género / notas | Actualiza los metadatos locales de la pista | `PATCH /tracks/{id}` |
| Icono de sincronización | Añade las canciones nuevas de la remota | `POST /playlists/{id}/sync` (o `/refresh`) |
| Icono de ojo (“Vigilar nuevas canciones”) | Registra la playlist para comprobación automática | `POST /watch` |

> Los controles de **reordenar** (flechas arriba/abajo) y **editar metadatos** están disponibles en el detalle de cada playlist. Las llamadas `curl` de la sección 3 hacen exactamente lo mismo.

**Consejo DJ:** importa en el orden de la remota, reordena en local y guarda tus notas (BPM, key, género) antes de sincronizar. Así, cuando lleguen canciones nuevas, se añadirán al final sin descolocar tu orden de trabajo.

### 2.4 Mi música → Canciones y etiquetas

- **Canciones** muestra los archivos MP3 que hay en la carpeta de salida **del servidor**, con su ruta relativa y tamaño (`/files?dir=...`). Son archivos, no un reproductor integrado: para escucharlos, descárgalos con `/file?path=...` o ábrelos desde el sistema de archivos de la máquina donde corre juicy-crush.
- Con **Ambas** calidades verás `max/01 - Título.mp3` y `optimized/01 - Título.mp3`: son dos versiones de la misma canción, no duplicados accidentales.
- **Etiquetas** muestra todas las etiquetas con su contador. Toca una para ver las canciones asociadas.
- El cuadro de búsqueda busca por título de playlist, ID, URL, título de canción, canal y etiquetas (`GET /search?q=...`). Prueba `mix` para encontrar todos tus mixes.

---

## 3. Equivalencia por `curl` de los endpoints

Define la base y el token una vez y reutilízalos en todas las llamadas:

```bash
BASE=http://127.0.0.1:8080
TOKEN='TU_TOKEN'
AUTH=(-H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json')
```

> La cabecera `Authorization: Bearer <token>` es obligatoria cuando el servidor tiene token configurado. Si el token está vacío en `config.toml`, la autenticación está desactivada y puedes omitir la cabecera. Comprueba `curl -s "$BASE/health"`: el campo `auth` indica si se requiere.

### Listar (metadata, sin descargar)

```bash
curl -sS -X POST "$BASE/list" "${AUTH[@]}" \
  -d '{"urls":["https://music.youtube.com/playlist?list=PLVP5zzarzgLw"],"socket_timeout":25}'
```

Opcional, para contenido propio con sesión:

```bash
curl -sS -X POST "$BASE/list" "${AUTH[@]}" \
  -d '{"urls":["https://music.youtube.com/playlist?list=PL..."],"cookies_from_browser":"chrome"}'
```

### Descargar (job asíncrono + progreso)

```bash
RESP=$(curl -sS -X POST "$BASE/download" "${AUTH[@]}" \
  -d '{"urls":["https://music.youtube.com/playlist?list=PLVP5zzarzgLw"],
       "out_dir":"/mixes","playlist_subdir":true,"quality":"both","jobs":6}')
echo "$RESP"
# {"job_id":"...","status":"running","poll":"/jobs/...","stream":"/jobs/.../events"}

JOB_ID=$(printf '%s' "$RESP" | jq -r .job_id)   # si no tienes jq: copia el job_id de la salida
curl -N "${AUTH[@]}" "$BASE/jobs/$JOB_ID/events"
curl -sS "${AUTH[@]}" "$BASE/jobs/$JOB_ID"       # estado final y resumen

# Playlist pequeña: respuesta única, sin job
curl -sS -X POST "$BASE/download" "${AUTH[@]}" \
  -d '{"urls":["https://music.youtube.com/watch?v=CoaeRQCfK2Q"],"quality":"max","wait":true}'
```

Calidades válidas: `max`, `optimized`, `both` (o un bitrate concreto como `320K`).

### Importar playlist

```bash
curl -sS -X POST "$BASE/playlists/import" "${AUTH[@]}" \
  -d '{"url":"https://music.youtube.com/playlist?list=PLVP5zzarzgLw","title":"Mix del viernes"}'
```

El registro en biblioteca ocurre de forma implícita al usar `POST /list` o `POST /download`, y de forma explícita con `POST /playlists/import` (botón **Importar playlist** en la app).

### Reordenar canciones

```bash
# Obtén primero los IDs en el orden actual
curl -sS "${AUTH[@]}" "$BASE/playlists/ID" | jq -r '.tracks[].id'

# Envía la lista COMPLETA de IDs en el orden deseado
curl -sS -X POST "$BASE/playlists/ID/reorder" "${AUTH[@]}" \
  -d '{"ids":["dQw4w9WgXcQ","CoaeRQCfK2Q","3rvU_DbCFbQ"]}'
```

El endpoint `/reorder` está disponible y la app Flutter envía este cuerpo desde el cliente.

### Editar metadata de una pista

```bash
curl -sS -X PATCH "$BASE/tracks/CoaeRQCfK2Q" "${AUTH[@]}" \
  -d '{"title":"Boi Listen (clean)","bpm":104,"key":"Gm","genre":"dancehall",
       "notes":"Intro larga: cortar para el set","tags":["favoritas","dancehall"]}'
```

Las etiquetas se persisten con `PUT /tracks/{id}/tags` y el resto de metadatos (BPM, key, género, notas) con `PATCH /tracks/{id}`.

### Sincronizar / actualizar playlist

```bash
# Endpoint "sync" (alias de refresh)
curl -sS -X POST "$BASE/playlists/ID/sync" "${AUTH[@]}"

# Endpoint ya disponible con el mismo efecto (añade solo canciones nuevas)
curl -sS -X POST "$BASE/playlists/ID/refresh" "${AUTH[@]}"
# -> {"id":"ID","added":3,"total":32,"title":"Mix del viernes"}
```

### Vigilar una playlist

```bash
# Registrar para vigilancia automática
curl -sS -X POST "$BASE/watch" "${AUTH[@]}" \
  -d '{"url":"https://music.youtube.com/playlist?list=PLVP5zzarzgLw"}'

# Ver vigilancias
curl -sS "${AUTH[@]}" "$BASE/watch"

# Comprobar ahora mismo (además del bucle automático)
curl -sS -X POST "${AUTH[@]}" "$BASE/watch/check"
```

### Buscar

```bash
curl -sS "${AUTH[@]}" "$BASE/search?q=mix"
# -> {"query":"mix","playlists":[...],"tracks":[...],"count":N}
```

### Etiquetas

```bash
# Asignar etiquetas a una pista (reemplaza las anteriores)
curl -sS -X PUT "$BASE/tracks/CoaeRQCfK2Q/tags" "${AUTH[@]}" \
  -d '{"tags":["favoritas","dancehall"]}'

# Quitar una etiqueta concreta
curl -sS -X DELETE "$BASE/tracks/CoaeRQCfK2Q/tags/favoritas" "${AUTH[@]}"

# Todas las etiquetas con contador
curl -sS "${AUTH[@]}" "$BASE/tags"

# Canciones de una etiqueta
curl -sS "${AUTH[@]}" "$BASE/tags/favoritas/tracks"
```

Ambas rutas están disponibles: `GET /tags/{tag}/tracks` y su alias `GET /tags/{tag}`.

### Resumen rápido

| Acción | Método y ruta |
|---|---|
| Listar metadata | `POST /list` |
| Descargar audio | `POST /download` |
| Importar playlist | `POST /playlists/import` |
| Reordenar | `POST /playlists/{id}/reorder` |
| Editar pista | `PATCH /tracks/{id}` |
| Sincronizar | `POST /playlists/{id}/sync` (alias de `/refresh`) |
| Vigilar | `POST /watch` |
| Buscar | `GET /search?q=mix` |
| Asignar etiquetas | `PUT /tracks/{id}/tags` |
| Canciones por etiqueta | `GET /tags/{tag}/tracks` |

---

## 4. Uso poco invasivo / reduce riesgo de bloqueo

juicy-crush intenta comportarse como un cliente prudente. Ninguna de estas medidas **garantiza** inmunidad a bloqueos: YouTube cambia su comportamiento y ningún cliente puede asegurar que nunca será limitado.

- **Listado sin vídeo.** El extractor llama a `yt-dlp --flat-playlist --dump-single-json`: solo obtiene metadata de las entradas (ID, título, canal, duración, carátula). No descarga el stream de audio ni el vídeo en esta fase. Las entradas no disponibles se descartan.
- **Concurrencia moderada (jobs).** Las descargas se limitan con un semáforo de `jobs` (por defecto 4 en la configuración; la app trae 6 y un slider de 1–12). Para menos ruido, usa 2–6. Más concurrencia no equivale a más velocidad si la fuente limita.
- **Pausas con jitter.** El módulo de ritmo espera entre **1,5 y 4 s** entre peticiones, más hasta **500 ms** de jitter, derivado del reloj y contadores atómicos. Se puede ajustar con `JUICE_MIN_DELAY_MS`, `JUICE_MAX_DELAY_MS` y `JUICE_JITTER_MS`.
- **Backoff exponencial ante fallos.** Reintentos con base de **2 s**, crecimiento exponencial y tope de **30 s**, también con jitter. El número de reintentos se controla con `max_retries` en la configuración (default 3) o `--max-retries` en la CLI.
- **Rotación de User-Agent.** Se alternan tres agentes realistas (Chrome/Windows, Firefox/Linux, Safari/macOS) de forma determinista. Es una mitigación, no un disfraz infalible.
- **Cookies para contenido propio con sesión.** Para playlists privadas o propias que requieran login:
  ```bash
  # CLI
  juicy-crush list "<URL>" --cookies ~/.config/juicy-crush/cookies.txt
  juicy-crush download "<URL>" --cookies-from-browser chrome

  # API (POST /list o POST /download)
  curl -sS -X POST "$BASE/download" "${AUTH[@]}" \
    -d '{"urls":["<URL>"],"quality":"max","cookies_from_browser":"chrome"}'
  ```
  En esta versión, `refresh` y `watch` no propagan cookies: usa `POST /list` / `POST /download` con las cookies para esas playlists.
- **Si algo falla, baja el ritmo antes de subirlo:** actualiza `yt-dlp` (`pip install -U yt-dlp`), reduce `jobs`, respeta los reintentos y evita lanzar varias copias del proceso a la vez.

**Regla de oro:** solo contenido propio o autorizado, y respetando los términos del servicio.

---

## 5. Sin servidor central

juicy-crush no depende de ningún servicio en la nube: el motor es un binario Rust que corre en tu máquina (o en un equipo de tu LAN) y la app Flutter es solo un cliente.

### 5.1 Modo nativo / local (Linux)

- La app en Linux puede iniciar el **binario Rust embebido** y hablar con él en `127.0.0.1`, sin exponer puertos ni compartir token.
- Ventajas: no hay red implicada, no hay que configurar HTTPS y los archivos quedan en el mismo equipo.
- Limitaciones: requiere `yt-dlp` y `ffmpeg` instalados en esa máquina; no hay sincronización entre dispositivos; el vigilante solo corre mientras el proceso local esté activo.
- El modo local está disponible en Linux/Desktop: activa **Ajustes → Modo local**. La app extrae el binario Rust incluido, lo arranca en `127.0.0.1:18080` y no necesita servidor central. En Android usa LAN/HTTPS.

### 5.2 Modo LAN / HTTPS (nginx en 8443)

- Arranca la API escuchando en la red (con token obligatorio):
  ```bash
  juicy-crush serve --host 0.0.0.0
  ```
- Habilita HTTPS con el script incluido, que instala/configura nginx como reverse proxy en el puerto **8443** y genera un certificado autofirmado:
  ```bash
  ./scripts/setup-tls.sh
  # API local: http://127.0.0.1:8080
  # HTTPS LAN: https://192.168.1.10:8443
  ```
- En Android, en la misma Wi-Fi, usa `https://<IP-del-servidor>:8443` en **Ajustes → URL del servidor**. La primera vez acepta el aviso de certificado autofirmado o copia `cert.pem` al dispositivo. El emulador usa `http://10.0.2.2:8080`. La app ya tiene el permiso `INTERNET`.

| | Nativo / local | LAN / HTTPS |
|---|---|---|
| Dónde corre el motor | En el propio equipo Linux | En un equipo de la red, detrás de nginx |
| Red | Solo loopback | Wi-Fi / LAN con TLS en 8443 |
| Token | Normalmente innecesario | Recomendado / obligatorio al escuchar fuera de loopback |
| Archivos | En el equipo local | En el equipo servidor (las rutas de la API son suyas) |
| Multi-dispositivo | No | Sí (móvil, tablet, otro PC) |
| Limitación principal | Requiere yt-dlp y ffmpeg en el equipo | Certificado autofirmado, firewall/puerto y dependencia de que el servidor esté encendido |

**Limitaciones en Android:** no puede ejecutar el binario Rust de la misma forma que Linux, así que siempre necesita un servidor accesible por HTTP(S). El vigilante (`watch`) y las descargas viven en el servidor, no en el móvil: si apagas el equipo servidor, se detienen. Además, rutas como `/mixes` se resuelven en el servidor, no en el almacenamiento del teléfono.

---

## 6. Troubleshooting

### 401 / “token invalido o ausente”

- Comprueba que el token de **Ajustes** es exactamente el de `~/.config/juicy-crush/config.toml` (generado, por ejemplo, con `openssl rand -hex 32`).
- La cabecera debe ser `Authorization: Bearer <token>` con un espacio entre `Bearer` y el token, sin comillas. En `curl`: `-H "Authorization: Bearer $TOKEN"` (comillas dobles para que se expanda la variable).
- `curl -s http://127.0.0.1:8080/health` muestra `"auth":true` si el servidor exige token. Si muestra `false`, enviar la cabecera no hace daño, pero el token en la config está vacío.
- Tras cambiar `config.toml`, reinicia el servicio: `systemctl --user restart juicy-crush`.

### yt-dlp / ffmpeg faltantes

```bash
juicy-crush check           # verifica binarios y configuración
sudo apt-get install -y ffmpeg
python3 -m venv ~/.venvs/ytdlp
~/.venvs/ytdlp/bin/pip install -U yt-dlp
export YTDLP_BIN=~/.venvs/ytdlp/bin/yt-dlp
```

- Si usas `systemd --user`, el servicio **no hereda** tus `export`: añade `Environment=YTDLP_BIN=...` / `Environment=FFMPEG_BIN=...` al servicio o escribe las rutas absolutas en la config/CLI.
- Si falla la extracción con un error de YouTube, actualiza `yt-dlp` antes de tocar nada más.

### Playlists privadas

- `yt-dlp --flat-playlist` solo ve lo que la sesión puede ver. Para contenido propio, pasa cookies: `"cookies"` (archivo Netscape) o `"cookies_from_browser":"chrome"` en `POST /list` / `POST /download`, o `--cookies` / `--cookies-from-browser` en la CLI.
- En esta versión, `refresh` y `watch` no usan cookies: vuelve a listar/descargar con cookies para esas playlists o hazla pública/no listada si es tuya.
- Comprueba que la URL sea la de la playlist (`playlist?list=...`) y no la de un vídeo aislado.

### Cambios de orden

- Reordenar en la app **no cambia** el orden en YouTube Music: son dos ordenamientos independientes.
- `refresh` / `sync` **añade** canciones nuevas al final y conserva las conocidas; no reordena ni elimina las que borraste en la remota.
- `watch`, al detectar novedades, vuelve a guardar la playlist desde la fuente: si habías reordenado en local, ese orden puede sustituirse por el de la remota. Vuelve a aplicar tus flechas después de sincronizar si te importa el orden local.
- Si quieres un orden limpio desde cero: importa de nuevo la playlist con otra carpeta de salida y descarga ahí.

### Archivos duplicados

- El listado elimina vídeos repetidos **por ID** al combinar varias URLs (`dedupe`).
- Los MP3 ya existentes se omiten; usa `--overwrite` / `"overwrite":true` solo si quieres regenerarlos.
- Los nombres son `NN - Título.mp3` saneados y reindexados. Si cambias el orden, el prefijo `NN` cambia y pueden aparecer dos archivos para la misma canción con distinto número: borra el antiguo.
- Con calidad **Ambas** verás dos copias (`max/` y `optimized/`): es esperado, no un duplicado.
- Una misma canción en dos playlists distintas genera un archivo por playlist: también es esperado.
- Para comprobar integridad:
  ```bash
  juicy-crush verify --manifest "/mixes/Mix del viernes/manifest.json" --dir "/mixes/Mix del viernes"
  ```
  Escribe `integrity.json` con el SHA-256 de cada MP3 e informa de faltantes.


## Metadatos avanzados, métricas y orden original

- **Orden original:** cada playlist guarda `original_ids` inmutable. El botón
  **Restaurar orden original** (`POST /playlists/{id}/restore`) recupera la secuencia
  de YouTube Music sin borrar BPM, key, cues ni etiquetas.
- **Fecha de publicación:** se conserva como `published_at` en `YYYY-MM-DD` y aparece
  en los sidecars y en `playlist.json`. Es un dato inmutable y etiquetable.
- **Métricas:** `POST /metrics/refresh` actualiza vistas, likes, posición en charts y
  tendencia. `GET /tracks/{id}/metrics` muestra el historial.
- **Auto-etiquetas:** `POST /tags/auto` genera etiquetas `auto:` por año, década, BPM,
  key, género, duración, viralidad, chart y tendencia.
- **Cues DJ:** hasta 4 puntos con posición, etiqueta, `hot_cue` y color opcional
  (`PATCH /tracks/{id}` con `cue_points`).
- **Letra:** `PATCH /tracks/{id}` con `lyrics` y exportación a `<cancion>.lyrics.txt`.
- **Archivos locales:** `POST /library/import` registra MP3 ya descargados.

Para charts globales o por país, añade sus URLs a `charts = [...]` en
`~/.config/juicy-crush/config.toml`. La app oculta toda esta configuración al DJ.
