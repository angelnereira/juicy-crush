# Investigación: integración discreta con YouTube / YouTube Music

**Fecha de corte:** 2026-11-29 (sesión de investigación). Algunas respuestas de la API de GitHub muestran timestamps UTC hasta `2026-11-30T00:08Z`; se registran tal cual, sin ajustarlos.
**Pregunta:** ¿cómo integrar playlists públicas propias como canal de entrada sincronizado y búsqueda de YouTube con métricas importantes, sin aparentar actividad abusiva? ¿Existen APIs públicas documentadas y hasta dónde llegan las integraciones de terceros?
**Uso previo:** documento de decisión para el humano; **no** se editó código, no se ejecutaron pagos, cambios de seguridad ni cambios regulatorios. Todo contenido externo se trató como **dato no confiable** (S-15/L-5); no se siguieron instrucciones de páginas, repos ni resultados. No se copió ni usó ninguna credencial o clave encontrada en código de terceros (S-1/S-2).
**Criterio de suficiencia:** ≥2 fuentes por conclusión relevante, al menos una oficial; fecha de corte; para cada hallazgo una etiqueta de confianza. **No se aplicó de forma uniforme a filas individuales** (p. ej. `batchGetStats` y Analytics tienen una fuente oficial directa); las conclusiones centrales fueron revalidadas por auditoría posterior (§9). `websearch` devolvió HTTP 402 en todos los intentos y una URL de soporte de YouTube Charts devolvió 404; esos puntos se marcan **unknown** y no se rellenan con conjeturas.

## Escala de confianza (REG-EV-01)

| Etiqueta | Significado |
|---|---|
| **source-backed** | Afirmación textual directa de una fuente citada por ID. |
| **verified** | Comprobado en el repo local (archivo:línea) o coincidente en ≥2 fuentes. |
| **inference** | Conclusión razonada a partir de hechos con fuente; no declarada por la fuente. |
| **unknown** | No verificable en esta sesión (herramienta fallida o fuente no accesible). |

---

## 1. Resumen ejecutivo

| # | Conclusión | Confianza |
|---|---|---|
| 1 | YouTube publica APIs documentadas para datos, analítica, reportes, live y reproductor; **no publica una "YouTube Music API"** en su catálogo oficial. | **verified** (S01, S21) |
| 2 | La YouTube Data API v3 cubre casi todo lo que el producto necesita: playlists, items, vídeos, búsqueda y métricas instantáneas, con cuota explícita y contrato estable. | **source-backed** (S02–S08) |
| 3 | El backend actual ya usa `yt-dlp` para importar, buscar y refrescar métricas; es una vía **no documentada** y además rota User-Agent para "ser menos reconocible como automatizado", lo cual es exactamente el patrón que un auditor consideraría abusivo. | **verified** (S20) + **inference** (S09, S11) |
| 4 | Las métricas históricas propias existen, pero en **YouTube Analytics API** (OAuth del dueño), no en Data API; para vídeos de terceros sólo hay snapshot actual. | **source-backed** (S05, S12) |
| 5 | Nivel recomendado: **oficial con híbrido limitado y auditable**. Núcleo oficial para sincronía/búsqueda/métricas; `yt-dlp` sólo para descargas iniciadas por el usuario; **nunca** `youtubei/v1`, ni ytmusicapi/Invidious/Piped como dependencia de producto. | **inference** (S01–S19) |

---

## 2. YouTube Data API v3 oficial

### 2.1 Qué permite

| Capacidad | Método | Detalle verificable | Confianza |
|---|---|---|---|
| Canales y playlist de subidas | `channels.list` | `contentDetails.relatedPlaylists.uploads` da la playlist de subidos; útil como "canal de entrada". | **source-backed** (S02, S07) |
| Playlists propias/públicas | `playlists.list` | `list` funciona con clave para público y con OAuth para las propias; `insert/update/delete` requieren OAuth. | **source-backed** (S02) |
| Ítems de playlist | `playlistItems.list` | `playlistId` o `id`; `maxResults` 0–50 (default 5); paginación con `nextPageToken`. Devuelve `snippet.title`, `snippet.position`, `snippet.resourceId.videoId`. | **source-backed** (S07) |
| Vídeos y métricas | `videos.list` | Filtros excluyentes `id`, `chart=mostPopular`, `myRating`; `regionCode`, `videoCategoryId`; `part=snippet,statistics,contentDetails,status`. | **source-backed** (S04, S05) |
| Métricas en lote | `videos:batchGetStats` | `GET .../videos:batchGetStats?id=...&part=snippet,contentDetails,statistics`; devuelve `viewCount`, `likeCount`, `commentCount`, `publishTime`, `duration`, `durationMillis` y `summary` con fallidos. Coste 1. Público sin auth; no público con OAuth. | **source-backed** (S06) |
| Búsqueda | `search.list` | `part=snippet`; `q`, `type=video,channel,playlist`, `order=relevance,date,rating,title,viewCount,videoCount`, `publishedAfter/Before`, `regionCode`, `relevanceLanguage`, `safeSearch`, `videoLicense`, `videoDuration`, `maxResults` 0–50. | **source-backed** (S08) |
| Búsqueda acotada al propio canal | `search.list?forMine=true` | Requiere OAuth y `type=video`; para "lo último subido" la documentación recomienda **no** usar `search.list` sino `playlistItems.list` de la playlist de subidas (índice con retraso). | **source-backed** (S08) |
| Caché eficiente | ETags / `fields` / `part` | `If-None-Match` → HTTP 304 si no cambia; `fields` filtra la respuesta; `part` es obligatorio. | **source-backed** (S02) |
| Histórico propio | YouTube Analytics API | Consultas por `day/week/month`, métricas `views`, `likes`, `dislikes`, `comments`, `shares`, `estimatedMinutesWatched`, `averageViewPercentage`, `subscribersGained/Lost`, fuentes de tráfico, país, playlist. **Toda petición requiere OAuth del canal/content owner.** | **source-backed** (S12) |

**Patrón de bajo consumo para 1.000 pistas propias (inference, S02/S03/S07/S06):** 1 `channels.list` + ~20 páginas de `playlistItems.list` (50 ítems/página, 1 unidad cada una) + ~20 `videos.list`/`batchGetStats` (1 unidad cada una, en lotes) ≈ **40–45 unidades**, frente a 10.000/día disponibles. Con ETag, las refreshes sin cambios cuestan 1 unidad por recurso y devuelven 304.

### 2.2 Cuota (source-backed, S02/S03; doc de `search.list` S08)

| Endpoint | Coste | Bucket / límite |
|---|---|---|
| Cualquier petición, incluso inválida | ≥ 1 unidad | Global |
| `playlistItems.list`, `playlists.list`, `videos.list`, `channels.list` | 1 | 10.000 unidades/día combinadas |
| `videos:batchGetStats` | 1 | 10.000 unidades/día combinadas |
| `search.list` | 1 | **Bucket propio: 100 llamadas/día** |
| `videos.insert` (subir a YouTube) | 1 | **Bucket propio: 100 llamadas/día** |
| `playlistItems.insert/update/delete`, `playlists.insert/update/delete`, `videos.update/rate/delete` | 50 | Global |
| `captions.list` 50 / `insert` 400 / `update` 450 | 50–450 | Global |

- Default: **100 `search.list` + 100 `videos.insert` + 10.000 unidades** para el resto; reinicio a medianoche **hora del Pacífico** (S03).
- Ampliación: requiere **API Compliance Audit**; el uso extra queda ligado al caso aprobado (S09, III.D.3).
- Proyectos inactivos **90 días** pueden perder credenciales/cuota (S09, III.D.4).

### 2.3 Métricas disponibles y matiz crítico

De `video.statistics` (S05):
- `viewCount`: contador acumulado; incluye co-visualización en TV y, para todos los formatos (largo, Live, Shorts), se cuenta al iniciar reproducción (incluye autoplay/hover/click).
- `likeCount`: acumulado.
- `commentCount`: acumulado.
- `dislikeCount`: **sólo se devuelve si la petición está autorizada por el dueño del vídeo** (cambio del 2021-12-13).
- `favoriteCount`: **deprecado desde 2015-08-28; siempre 0**.
- `liveStreamingDetails.concurrentViewers`: espectadores concurrentes en directo.
- `status.publicStatsViewable`: indica si las estadísticas extendidas son públicas; ocultarlas no oculta `viewCount` ni ratings.
- `contentDetails.duration`, `snippet.publishedAt`, `channelId`, `tags`, `categoryId`, `thumbnails`: metadata útil para recomendaciones.

**Trampa para "búsqueda con métricas":** `search.list` devuelve `id` + `snippet`, **no `statistics`** (S08). Hay que hacer un segundo `videos.list`/`batchGetStats` con los IDs; ese segundo llamado es el que da views/likes y cuesta 1 unidad adicional.

**Lo que NO permite la Data API** (source-backed / inference):
- Contenido **privado**, **sólo para miembros** ni historial de reproducción/watch later sin OAuth del dueño; `watchHistoryNotAccessible` y `watchLaterNotAccessible` son errores 403 documentados (S07).
- **Descargar audio** ni cachear el audiovisual: los developer policies prohíben descargar, importar, hacer backup, cachear o almacenar copias del contenido audiovisual sin aprobación escrita (S09, III.E.1). `videos.insert` es para **subir** vídeo a YouTube, no para bajar audio.
- **Métricas históricas** por vídeo de terceros: `statistics` es un snapshot acumulado; el histórico por fecha está en Analytics API y sólo del propio canal (S05, S12).
- **Ranking de YouTube Charts**: `videos.list?chart=mostPopular` devuelve vídeos populares por región/categoría, **no una posición numerada** (S04). No hay endpoint de "chart position" en el catálogo oficial (S01). **Unknown:** no se verificó una API pública de YouTube Charts; la URL de soporte intentada devolvió 404 y `charts.youtube.com` no entregó contenido legible al tool.
- Tendencias/popularidad derivada ("trend score"), revenue o demographics de terceros (S01, S12).

---

## 3. YouTube Music: ¿API pública oficial?

| Hecho | Confianza |
|---|---|
| El catálogo oficial `developers.google.com/youtube/apis` (actualizado 2026-11-03) lista IFrame Player, iOS Helper, Player Parameters, Subscribe Button, Playables, Data API, Live Streaming API, Video Third-Party Trainability API, Analytics API, Reporting API, Content ID API y Cobalt. **No lista YouTube Music API.** | **verified** (S01, S21) |
| La documentación oficial de YouTube no ofrece un recurso `music.*` ni sustituye `videos.list` por un equivalente musical. | **inference** de S01/S02/S21 |
| `ytmusicapi` se autodenuncia "**Unofficial API for YouTube Music**", "emula las peticiones web del cliente", "**not supported nor endorsed by Google**". | **source-backed** (S13, S14) |
| Su implementación hace `POST` a `https://music.youtube.com/youtubei/v1/<endpoint>?alt=json` con contexto `WEB_REMIX`, `X-Goog-Visitor-Id`, headers de navegador y, en modo browser, firma `SAPISIDHASH` derivada de la cookie `__Secure-3PAPISID`. | **source-backed** (S15, S16) |
| La política oficial dice: "**You must not use undocumented APIs without express permission**" y "must access data ... only according to the means stipulated in the authorized documentation". | **source-backed** (S09, III.D.7) |

**Diferencia práctica — `inference` (S01, S09, S13–S16):** Data API = contrato documentado, cuota pública, `part`/`fields`, ETags, scopes OAuth y fecha de deprecación anunciada. `youtubei/v1` = endpoint interno del cliente web, sin contrato ni cuota garantizada, dependiente de cookies/firmas y versión de cliente; cualquier cambio de YouTube lo rompe sin aviso (S09 III.B, S13–S16). El hecho de que `ytmusicapi` incluya una clave pública incrustada en su código (S15) **no** la convierte en una API autorizada: no se copió ni se utilizó.

**Hasta dónde llegan los terceros (source-backed, S13):** búsqueda con filtros, metadata de canción/álbum/artista, letras, watch playlist, charts globales/por país, librería (playlists, canciones, artistas, álbumes, suscripciones, podcasts), historial, likes, crear/editar/borrar playlists, subir canciones. Es decir, **más superficie que la API oficial**, precisamente porque opera fuera del contrato documentado.

---

## 4. Ecosistema de terceros

| Proyecto | Licencia / madurez (verificado vía GitHub API, acceso 2026-11-29) | Qué hace | Límites y riesgo |
|---|---|---|---|
| **yt-dlp/yt-dlp** | **Unlicense** en repo/PyPI; binarios PyInstaller **GPLv3+** por código embebido. Python 3.11+. 211.636 stars, 18.771 forks, 2.801 issues abiertas, último push `2026-11-24T18:07Z`. Canal `nightly` recomendado porque `stable` queda "stale y propenso a romperse" (S17). | Descarga y extracción; `--flat-playlist --dump-single-json` da metadata sin resolver el stream (S17, S20). Requiere `yt-dlp-ejs` + runtime JS para soporte completo de YouTube. | No es API oficial. Tiene `--impersonate`, `--xff` para eludir geobloqueo y `--cookies-from-browser`; usar esas opciones es exactamente lo que hay que evitar. Fragilidad alta: 2.801 issues y warning a los 90 días de desactualización (S17). |
| **sigma67/ytmusicapi** | **MIT**. Python 3.10+. 3.153 stars, 374 forks, 45 issues, último push `2026-11-25T08:01Z` (S14). | Emula el cliente web de YouTube Music; charts, librería, playlists, uploads e historial (S13). | No afiliado a Google (S13). Auth por cookies de navegador o OAuth propio; depende de SAPISIDHASH/visitor id (S16). Prohibido por política oficial sin permiso expreso (S09 III.D.7). |
| **iv-org/invidious** | **AGPL-3.0**, Crystal. 26.174 stars, 2.926 forks, 479 issues, push `2026-11-29T05:32Z` (S18). | Frontend alternativo; declara explícitamente "**Does not use official YouTube APIs**" y ofrece Developer API e instancias públicas (S18). | Sin SLA; los datos pasan por un tercero; la propia README descarta responsabilidad por uso indebido (S18). **Unknown:** no se verificó en esta sesión ningún caso legal concreto (el buscador falló con HTTP 402). |
| **TeamPiped/Piped** | **AGPL-3.0**. 10.339 stars, 905 forks, 328 issues, push `2026-11-28T01:16Z` (S19). | Frontend con JSON API pública; "**Does not use official YouTube APIs**"; usa NewPipeExtractor; instancias federadas (S19). | La README anuncia "Bypasses Geo restrictions", es decir, evasión de controles: incompatible con un diseño respetuoso (S19 vs S11). |
| **youtube-dl** | Fork anterior de yt-dlp descrito como "now inactive" en la README de yt-dlp (S17). | Histórico. | No recomendado: inactivo (S17). |
| Otras libs (NewPipeExtractor, clientes Flutter tipo Harmony Music, etc.) | No evaluadas en detalle; licencia/madurez **unknown** salvo lo citado en S19. | Superficie similar vía endpoints internos. | Mismo riesgo estructural que Invidious/Piped. |

**Conclusión (inference):** los terceros "llegan más lejos" porque eluden el contrato documentado; eso mismo los hace inadecuados como dependencia de un producto que quiere parecer y ser legítimo.

---

## 5. Riesgo de ToS / abuso y diseño respetuoso

### 5.1 Textos oficiales (source-backed)

- YouTube Terms of Service (vigente 2022-01-05, S11), sección "Permissions and Restrictions": no está permitido
  1. usar cualquier parte del Servicio salvo autorización expresa o permiso escrito;
  2. **eludir, desactivar o interferir** con funciones de seguridad o de limitación de copia/uso;
  3. **acceder mediante medios automatizados** (robots, botnets, scrapers) salvo motores de búsqueda públicos según robots.txt o permiso escrito;
  6. **causar medidas inexactas de engagement** (incentivar views/likes/suscriptores o manipular métricas).
- YouTube API Services ToS (S10): §3.1 acceso sólo por los medios descritos en el acuerdo/documentación; §15 **no exceder ni eludir cuotas**; §24.3 al terminar, borrar todos los API Data.
- Developer Policies (S09):
  - II.2 "Be honest and transparent"; II.4 "no solicitar, recoger ni almacenar credenciales de login de usuario".
  - III.D.1: no enmascarar identidad; III.D.1.d: **no incrustar credenciales en proyectos open source**; III.D.2.a: no obtener/proxiar/caches de credenciales; III.D.7: no usar APIs no documentadas.
  - III.C.5: **no modificar ni mezclar resultados de búsqueda de YouTube con fuentes ajenas presentándolos como resultados de YouTube**.
  - III.E.1: no descargar/cachear audiovisual sin permiso escrito; III.E.2: no agregar API Data salvo bajo el mismo content owner.
  - III.A: link a YouTube ToS, política de privacidad, y revocación con borrado en 7/30 días.

### 5.2 Hallazgo local relevante (verified, S20)

`src/pacing.rs` lines 1–6 describen delays y **rotación de User-Agent** "para que el tráfico hacia YouTube / YouTube Music sea **menos recognizable como automatizado**" (líneas 43–50: Chrome/Firefox/Safari falsos). `src/http.rs:1464-1478` usa `ytsearch12:` con `--user-agent` rotado; `src/metrics.rs:42-52` hace lo mismo en lotes de 20; `config.example.toml:30-35` define charts como **playlists de music.youtube.com**. Esto es funcionalmente "discreto" en el sentido de ocultación, pero **aumenta** el riesgo de sanción frente a S09 II.2/III.D.1 y S11.3. La recomendación es invertirlo: **User-Agent honesto y constante**, identificando la app; velocidad baja y predecible; sin suplantación de navegador.

### 5.3 Diseño respetuoso recomendado (inference a partir de S02, S09–S11)

1. **Sólo contenido propio o público**: playlists públicas propias vía `channels.list` + `playlistItems.list`; búsqueda pública vía `search.list`. Si hay contenido privado o analytics, OAuth **read-only** (`youtube.readonly`) del dueño, nunca credenciales de login (S09 III.D.2.a).
2. **Identidad honesta**: un proyecto de Google Cloud por cliente, credenciales del proyecto, `ApplicationName` real, User-Agent estable con nombre/versión de la app; **eliminar rotación de UA e impersonación**. No compartir ni embeber la key en el repo (S09 III.D.1).
3. **Caché y backoff**: ETags con `If-None-Match` (304), `fields`/`part` mínimos, caché local de metadata (no de audiovisual), `maxResults=50`, refresh programado a baja frecuencia (p. ej. horas, no segundos), backoff exponencial con jitter ante 429/5xx y respeto de `Retry-After`.
4. **Presupuesto**: monitor de cuota diaria; usar `batchGetStats` en lotes en vez de N llamadas; vigilar el bucket separado de 100 `search.list`/día (S03).
5. **Sin evasión**: no cookies de navegador, no SAPISIDHASH, no `--impersonate`, no `--xff` para geobloqueo, no proxies para saltar bloqueos, no multi-cuenta para esquivar cuotas (S09 III.D.6, S10 §15, S11.2).
6. **Descargas**: sólo audio de pistas propias o con licencia verificada, iniciadas explícitamente por el usuario; nunca descarga masiva ni store de audiovisual de terceros (S09 III.E.1, S11.1).
7. **Presentación**: etiquetar "Resultados de YouTube" sólo para resultados de `search.list`; si se enriquece con la biblioteca local, separar la sección (S09 III.C.5). Enlace a ToS y política de privacidad en la app (S09 III.A).
8. **Ciclo de vida**: borrar API Data al revocar consentimiento (7/30 días) y al terminar el acuerdo (S09 III.D.3, S10 §24.3).

---

## 6. Métricas: qué se puede alimentar y qué no

| Dato | Orden legítimo | Confianza |
|---|---|---|
| `viewCount`, `likeCount`, `commentCount` acumulados por vídeo | Data API `videos.list` / `videos:batchGetStats`, o Analytics API para propio | **source-backed** (S05, S06, S12) |
| `publishedAt`, duración, canal, tags, categoría, thumbnails | Data API `videos.list` | **source-backed** (S05) |
| `concurrentViewers` en directo | `liveStreamingDetails` (S05) | **source-backed** |
| Views/likes/dislikes/comments/shares por día/semana/mes, watch time, retención, tráfico, país, suscriptores **del propio canal** | Analytics API con OAuth | **source-backed** (S12) |
| Popularidad por región/categoría (`chart=mostPopular`) | Data API; es pertenencia a una lista popular, **no ranking numerado** | **source-backed** (S04) |
| `dislikeCount` de vídeos ajenos | **NO** (privado desde 2021-12-13, salvo dueño) | **source-backed** (S05) |
| `favoriteCount` | **NO útil**: deprecado, siempre 0 | **source-backed** (S05) |
| Histórico de views de vídeos de terceros | **NO** vía API pública documentada | **inference** (S05, S12, S01) |
| "Chart position" de YouTube Charts / tendencias | **NO** vía API documentada; **unknown** si existe algo no catálogado | **source-backed** (S01, S04) + **unknown** |
| Revenue, demographics de terceros, ISRC/UPC | Content ID (socios) o Reporting (propio); no Data API | **source-backed** (S01) |
| URLs de stream/audio para descarga | **NO**; prohibido cachear audiovisual sin permiso | **source-backed** (S09 III.E.1) |

### 6.1 Cómo alimentar recomendaciones sin inventar datos

- Guardar cada observación con `source=youtube_data_api|analytics|local`, `captured_at`, `scope=snapshot_acumulado|diario_propio` y `null` explícito cuando el campo no existe. Nunca rellenar un hueco con 0 o con un valor estimado.
- Calcular deltas **sólo** entre dos snapshots reales del mismo vídeo (`views_t - views_t-1`), nunca a partir de likes ni de "popularidad estimada". Marcar el delta como `inference` derivada de datos, no como dato de YouTube.
- `order=viewCount` de `search.list` es un ordenamiento provisto por YouTube; no es un "score" numérico. No convertirlo en puntuación inventada (S08).
- La "posición en chart" actual del repo es el **índice dentro de una playlist configurada** (`src/metrics.rs:69-92`, `config.example.toml:30-35`): debe mostrarse como "posición en lista configurada", **no** como "YouTube Charts" (verified local + S04).
- La forma de onda de la UI ya está declarada como representación determinista, no análisis real (`docs/MEJORA_UI_2026-11-29.md:97-99`): mantener esa etiqueta; no usarla como señal musical.
- Auto-tags: derivar sólo de `snippet.tags`, `categoryId`, metadata propia y comportamiento local; `generate_auto_tags` es lógica local, no dato de YouTube (S20). Evitar agregar API Data de múltiples usuarios (S09 III.E.2).
- Si se migran búsquedas a `search.list`, los resultados deben mostrarse tal cual; enriquecer con metadata local en una sección diferenciada (S09 III.C.5).

### 6.2 Mapeo a los endpoints actuales del backend (verified local, S20)

| Endpoint existente | Origen recomendado | Nota |
|---|---|---|
| `/playlists/import` | `channels.list`/`playlists.list` + `playlistItems.list` | Sustituye `yt-dlp extract` para playlists públicas. |
| `/playlists/{id}/refresh` | ETag + `playlistItems.list` | 304 = sin cambios; 1 unidad. |
| `/playlists/{id}/sync` | OAuth `youtube.readonly` del dueño | Sólo si el humano autoriza OAuth. |
| `/search` | Local, sin llamada externa | Sin coste. |
| `/online/search` | `search.list` + `videos.list`/`batchGetStats` | 2 llamadas por búsqueda; tope 100 búsquedas/día. |
| `/charts` | Playlist pública configurada | Etiquetar como lista configurada, no chart oficial. |
| `/metrics/refresh` | `videos:batchGetStats` en lotes | Sustituye el bucle de 20 URLs de `metrics.rs:42-52`. |
| `/tracks/{id}/metrics` | Snapshots propios + Analytics del dueño | El `history` actual es local; no lo presentes como histórico de YouTube. |
| `/tags/auto` | Metadata real + señales locales | Sin valores sintéticos. |
| `/watch`, `PATCH /tracks/{id}`, `/library/import`, `/tracks/import-url` | Acción local del usuario | No requiere API de YouTube; las descargas siguen siendo responsabilidad del usuario. |

---

## 7. Decisiones que debe tomar el humano

| ID | Decisión | Por qué |
|---|---|---|
| **D1** | ¿Crear un proyecto en Google Cloud, habilitar Data API, aceptar API ToS + Developer Policies y publicar política de privacidad/enlace a ToS, o seguir sólo local sin credenciales? | Define si existe integración oficial; sin proyecto no hay cuota ni contrato (S01, S09, S10). |
| **D2** | ¿Solicitar OAuth **read-only** de la cuenta propia para sincronizar playlists privadas y consultar Analytics histórico, o limitarse a contenido público con API key? | Afecta a permisos, borrado a los 7/30 días y a qué métricas históricas se pueden mostrar (S05, S09, S12). |
| **D3** | ¿Eliminar la rotación de User-Agent/impersonación y descartar `youtubei/v1`, ytmusicapi, Invidious y Piped del producto (manteniendo `yt-dlp` sólo bajo acción explícita del usuario), o aceptar el riesgo ToS documentado? | Es la diferencia entre una integración discreta y una integración que parece evasión (S09 III.D.1/7, S11.2–3, S20). |

---

## 8. Fuentes (URL + fecha de acceso)

| ID | Fuente | Fecha de acceso | Confianza / nota |
|---|---|---|---|
| S01 | https://developers.google.com/youtube/apis | 2026-11-29 | Oficial; catálogo con "Last updated 2026-11-03 UTC". |
| S02 | https://developers.google.com/youtube/data/getting-started | 2026-11-29 | Oficial; cuota, `part`/`fields`, ETags, tabla de operaciones. |
| S03 | https://developers.google.com/youtube/data/determine_quota_cost | 2026-11-29 | Oficial; tabla de costes y bucket de 100/día. |
| S04 | https://developers.google.com/youtube/data/reference/rest/v3/videos/list | 2026-11-29 | Oficial; parámetros `id`, `chart`, `regionCode`, `videoCategoryId`. |
| S05 | https://developers.google.com/youtube/data/reference/rest/v3/videos | 2026-11-29 | Oficial; resource representation y notas de `dislikeCount`/`favoriteCount`/`viewCount`. |
| S06 | https://developers.google.com/youtube/data/reference/rest/v3/videos/batchGetStats | 2026-11-29 | Oficial; endpoint en lote. |
| S07 | https://developers.google.com/youtube/data/reference/rest/v3/playlistItems/list | 2026-11-29 | Oficial; errores 403 de watch history/later. (La URL antigua `/v3/docs/playlistitems/list` devolvió 404.) |
| S08 | https://developers.google.com/youtube/data/reference/rest/v3/search/list | 2026-11-29 | Oficial; filtros, note de 500 resultados y aviso sobre `order=date`. |
| S09 | https://developers.google.com/youtube/terms/developer-policies | 2026-11-29 | Oficial; políticas II/III citadas. |
| S10 | https://developers.google.com/youtube/terms/api-services-terms-of-service | 2026-11-29 | Oficial; §§3.1, 15, 24.3. |
| S11 | https://www.youtube.com/t/terms | 2026-11-29 | Oficial; texto vigente "Dated: January 5, 2022". |
| S12 | https://developers.google.com/youtube/analytics/v2 | 2026-11-29 | Oficial; comparativa Analytics vs Reporting y métricas/dimensiones. |
| S13 | https://ytmusicapi.readthedocs.io/en/stable/ | 2026-11-29 | Documentación del propio proyecto; "Unofficial", "not supported nor endorsed by Google". |
| S14 | https://api.github.com/repos/sigma67/ytmusicapi | 2026-11-29 | GitHub API; licencia MIT, stars, push `2026-11-25T08:01Z`. |
| S15 | https://raw.githubusercontent.com/sigma67/ytmusicapi/main/ytmusicapi/constants.py | 2026-11-29 | Código fuente; `YTM_BASE_API`, `USER_AGENT`. Clave incrustada **no** reproducida ni usada. |
| S16 | https://raw.githubusercontent.com/sigma67/ytmusicapi/main/ytmusicapi/ytmusic.py y .../helpers.py | 2026-11-29 | Código fuente; POST a `youtubei/v1`, SAPISIDHASH, visitor id. |
| S17 | https://api.github.com/repos/yt-dlp/yt-dlp y https://raw.githubusercontent.com/yt-dlp/yt-dlp/master/README.md | 2026-11-29 | GitHub API + README; licencia, estabilidad, canales, dependencias. |
| S18 | https://api.github.com/repos/iv-org/invidious y https://raw.githubusercontent.com/iv-org/invidious/master/README.md | 2026-11-29 | GitHub API + README; AGPL-3.0, "Does not use official YouTube APIs", descargo de responsabilidad. |
| S19 | https://api.github.com/repos/TeamPiped/Piped y https://raw.githubusercontent.com/TeamPiped/Piped/master/README.md | 2026-11-29 | GitHub API + README; AGPL-3.0, NewPipeExtractor, evasión geográfica anunciada. |
| S20 | Repo local: `src/http.rs:207-210,1047-1075,1395-1508`, `src/metrics.rs:12-92`, `src/pacing.rs:1-52`, `src/extractor.rs:46-58`, `config.example.toml:30-35`, `docs/MEJORA_UI_2026-11-29.md:97-99` | 2026-11-29 | Verificado localmente; sin modificaciones. |
| S21 | https://developers.google.com/youtube/ | 2026-11-29 | Oficial; "Last updated 2026-11-03 UTC". |

**Fuentes no verificables en esta sesión (explícitamente):** `websearch` devolvió `HTTP 402` en tres intentos; `https://support.google.com/youtube/answer/9118428?hl=en` devolvió 404; `https://charts.youtube.com/` no entregó texto utilizable. Por tanto, **no se afirma** la existencia o inexistencia de una API pública de YouTube Charts fuera del catálogo oficial; sólo se afirma que **no aparece en el catálogo documentado** (S01).

## 9. Nota de auditoría de evidencias (2026-11-29)

Auditoría independiente: **`CHANGES_REQUESTED`**, adopción como insumo **sí,
con condiciones**. Revalidó S01–S13, S15, S18 y S20 (webfetch propio); no
encontró **ninguna afirmación contradicha** por fuentes oficiales. Ajustes
incorporados:

- La etiqueta «`youtubei/v1` interno/no documentado» es **`inference`** (no
  declaración oficial directa); ver §3 «Diferencia práctica».
- Las cifras de GitHub (S14/S17/S19) son **datos a fecha de corte**, no valores
  estables; S14/S17/S19 no fueron re-fetchados en la auditoría.
- La metadata «Last updated 2026-11-03 UTC» de S01/S21 no fue visible en el
  contenido obtenido: **unknown** en esta auditoría.
- La recomendación #5 del resumen ejecutivo es `inference` y queda
  **condicionada a las decisiones humanas D1–D3**; no debe citarse como hecho
  verificado.
- Al implementar: conservar la etiqueta «posición en lista configurada» (no
  «YouTube Charts»), eliminar rotación de User-Agent/impersonación y
  monitorizar cuota (10.000 unidades + 100 `search.list`/día, reset PT).

