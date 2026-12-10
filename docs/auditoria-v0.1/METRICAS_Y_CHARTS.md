# Métricas públicas vs señales de charts — especificación

Fecha: 2026-12-09 · Fuente: investigación del usuario sobre YouTube/YouTube Music
y YouTube Charts · Estado: **diseño aprobado para implementar tras la compilación en curso**

## 1. Principio

`view_count` **no** es una posición en un chart. Son dos familias distintas:

- **Métricas públicas**: lo que cualquier persona ve en un vídeo/canal.
- **Señales de chart**: la entrada concreta que un ranking utiliza, con su
  propia frecuencia y definición. Un ranking nunca se deriva de las vistas
  públicas que un cliente pueda leer.

Reglas duras (heredadas, no se relajan):

- Sin serie histórica ni tendencia derivada propia (H-2): `trend_score` sigue
  `None` y no se acumula `metrics_history`. La velocidad de crecimiento sólo
  puede venir **declarada por la fuente del chart**, nunca calculada aquí.
- Sin «tiempo real»: toda cifra lleva `fetched_at` y procedencia.
- El conteo público de «No me gusta» no existe: **nunca** se muestra un
  dislike_count inventado.
- Las vistas por anuncios pagados no cuentan en ningún ranking; tampoco
  contarán en nuestras señales de chart.

## 2. Métricas públicas visibles

| Métrica | Qué es | Ámbito | En Juicy Crush |
|---|---|---|---|
| Vistas/reproducciones | Reproducciones desde que empieza el vídeo (largos, Shorts, directos), con estimación de co-visionado en TV y filtrado continuo de reproducciones automatizadas/de baja calidad | Vídeo | `view_count` de la pista en el snapshot público |
| Me gusta | Interacción pública | Vídeo | `like_count` |
| Comentarios | Interacción pública | Vídeo | `comment_count` (sólo si la fuente lo declara) |
| Suscriptores del canal | Audiencia del canal | Canal/artista | Aún no modelado: campo de **artista**, no de pista |
| Vistas de playlist pública | Reproducciones generadas desde esa lista | Playlist | Aún no modelado: campo de **playlist**, nunca sumado a pistas |
| Monthly Audience (YouTube Music) | Total diario estimado de usuarios únicos globales de los últimos 28 días (YouTube + YTM + Kids; incluye oficiales, Shorts, colaboraciones, contenido de fans y subidas no musicales) en Canales Oficiales de Artista elegibles | Artista | Aún no modelado: campo de **artista**, ventana 28 días, actualización diaria declarada |

## 3. Señales que alimentan YouTube Charts (desde julio de 2025, por categoría)

| Ranking | Frecuencia | Señal principal | Qué NO es |
|---|---|---|---|
| Tendencias (Música) | Varias veces/día | **Velocidad** de crecimiento de vistas recientes tras el lanzamiento | No es el total acumulado de vistas |
| Avances de películas en tendencia | Varias veces/día | Vistas recientes y ritmo tras el estreno del tráiler | No es el total del canal |
| Vídeos musicales más populares | Diaria/semanal | Total de vistas de los vídeos musicales **oficiales** | No suma versiones de fans |
| Top Songs | Semanal | **Suma** de vistas de todas las versiones oficiales (oficial, usuarios con la canción oficial, letras) | No es la vista de un único vídeo |
| Top Songs en Shorts | Diaria/semanal | **Cantidad de Shorts creados** con la canción | No mide reproducciones |
| Top Artists (Top 100) | Semanal | **Suma** de vistas de todo el contenido atribuido al artista (oficiales, directos, remixes, letras, álbum, colaboraciones, fans) | No es la vista de una canción |
| Top Podcast Shows | Semanal | **Tiempo total de reproducción** en episodios completos de podcast (sin clips ni Shorts) | No es nº de episodios ni vistas |

Señales extra de tendencias: ritmo de crecimiento, origen del tráfico
(incluido externo), antigüedad de la publicación y rendimiento frente al
historial del propio canal. Contenidos que infringen políticas pueden quedar
excluidos de los rankings.

## 4. Estado actual en el repo (verificado 2026-12-09)

| Pieza | Hoy | Brecha |
|---|---|---|
| `src/store.rs:139` `Metrics` | Un solo struct mezcla `view_count`, `like_count` (públicas) con `chart_title`/`chart_rank` (chart) y `trend_score: None` | Separar en `PublicMetrics` y `ChartSignal` |
| `src/metrics.rs` `frozen_metrics` | Snapshot puntual honesto, sin historial (H-2) | Añadir `comments`, `source`, tipo de ranking; jamás derivar rank desde vistas |
| `src/http.rs:2452` `/charts` | Etiqueta honesta «Posición en lista configurada», nunca «YouTube Charts» | Mantener; enriquecer con `ranking`/`frequency`/`metric_kind` declarados |
| UI (`now_playing_screen.dart`) | Chips Me gusta/Visualizaciones/Lyrics/comentarios/Save + caption de procedencia | Etiquetar cada grupo: «Métricas públicas» vs «Posición en lista» con su frecuencia |
| Importar/sincronizar playlist | `/playlists/import` crea referencias; `/watch/check` reporta `new_tracks`/`removed`/`reordered`; el refresco es **append-only** y aún invoca el `download_all` retirado (error ignorado) | Quitar la llamada muerta, aplicar bajas/reorden respetando ediciones locales, y publicar el diff de sync |
| Dot de estado | Gris/ámbar/violeta por pista | Sin cambios: el estado de archivo es ortogonal a las métricas |

## 5. Modelo destino

```text
PublicMetrics { views?, likes?, comments?, fetched_at, source }
ArtistPublicMetrics { subscribers?, monthly_audience_28d?, fetched_at, source }
PlaylistPublicMetrics { views_from_playlist?, fetched_at, source }
ChartSignal {
  ranking: TrendingMusic | TopMusicVideos | TopSongs | TopSongsShorts
         | TopArtists | TopPodcasts | TrailerTrending | CustomList,
  frequency: SeveralTimesDaily | Daily | Weekly,
  metric_kind: RecentVelocity | TotalOfficialViews | SummedVersionViews
             | ShortsCreated | AttributedViewsSum | WatchTime,
  value: Option<f64>, rank: Option<u64>,
  fetched_at, source, paid_views_excluded: true,
}
```

Migración de datos: `Metrics` actual se mapea 1→1 (`view_count`/`like_count`
a públicas; `chart_title`/`chart_rank` a `ChartSignal{CustomList, …}` con
`value: None`); `trend_score` permanece `None` y los estados antiguos cargan
con `#[serde(default)]`, igual que la procedencia (ADR-00Z).

## 6. Plan de implementación (tras la compilación en curso)

1. **Rust**: separar `PublicMetrics`/`ChartSignal` en `store.rs`, adaptar
   `frozen_metrics` y `/charts`, `cargo test`.
2. **Sync de playlists**: retirar la llamada muerta a `download_all`,
   aplicar bajas/reorden del watcher sin pisar tags/cues/procedencia locales,
   y responder un diff explícito (`added`, `removed`, `reordered`, `kept`).
3. **Flutter**: caption con dos grupos etiquetados («Métricas públicas …
   consultado el …» y «Posición en <lista> (<frecuencia>)»), sin dislike_count,
   sin rank derivado de vistas. Captura regenerada.
4. **Guardas**: test estático que falle si la UI presenta `view_count` como
   posición de chart o muestra dislikes.

## 7. Arquitectura de sincronización (backend intermediario + deltas)

Investigación del usuario (2026-12-09): sin webhooks ni streams oficiales de
Charts; la Data API v3 expone `videos.list?chart=mostPopular` por
`regionCode` + `videoCategoryId` y `videos.batchGetStats` (1 unidad, bucket
propio de 10.000/día). No existe endpoint público oficial en Data API v3 para
los rankings exclusivos de YouTube Music ni para Monthly Audience: ésos
requerirían proveedor de datos musicales o conector propio en servidor.

### 7.1 Principio adaptado a Juicy Crush

- **Nunca API key en Flutter.** La llave, si se usa Data API v3, vive en el
  intermediario (configuración del motor/servidor, patrón de secretos ya
  existente: token por FD 3, nunca en el binario ni en la UI).
- El intermediario es el **motor Rust**: en escritorio escucha en loopback y
  la app Flutter le habla por HTTP local; en móvil va embebido. Así el núcleo
  sigue funcionando sin servidor central ni cuenta (misión vigente) y la
  cuota se comparte en vez de multiplicarse por cliente.
- Un backend remoto opcional futuro reutilizaría el mismo contrato
  (`/charts/sync`), sin cambiar la app: hoy ese endpoint lo sirve el motor
  local desde el estado (`/charts` actual + snapshots nuevos).

### 7.2 Cadencias y presupuesto de cuota (defecto 10.000 uds/día)

| Fuente | Cadencia | Coste orientativo | Presupuesto |
|---|---|---|---|
| Tendencias (15–30 min) | cada 15 min por región/categoría | `videos.list` ≈ 1 ud/llamada | ~96 uds/día por región/categoría |
| Charts semanales/diarios | cada 6–24 h | ídem | ≤ 4 uds/día por ranking |
| Stats de ítems guardados | al sincronizar la biblioteca | `videos.batchGetStats` 1 ud por lote en su bucket | acotado por el nº de lote, no por usuario |

Con una sola región (PA) y categoría Música el total queda en ~100 uds/día:
1 % de la cuota. El intermediario además **cachea un único snapshot para
todos los clientes** y aplica backoff si la cuota se acerca al límite,
degradando a «sin sincronizar» (etiqueta honesta ya existente en la UI).

### 7.3 Retención y purga

Las políticas de YouTube API Services exigen refrescar o purgar los
metadatos almacenados en un máximo de **30 días calendario**. Regla local:
todo `PublicMetrics`/`ChartSignal` con `fetched_at` más antiguo que el TTL
de su tipo se marca caducado y se purga en la sincronización siguiente;
nunca se sirven como actuales. Esto sustituye a cualquier historial largo:
el snapshot anterior se conserva sólo para calcular `rank_delta` entre dos
ciclos consecutivos.

### 7.4 Patrón en la app (Stale-While-Revalidate + delta)

1. La UI lee **sólo Drift** (ya es el patrón de `LocalLibraryIndex`): abre
   al instante, funciona offline, y muestra la edad del dato.
2. Al abrir una vista de charts/métricas se compara `sync_state.last_synced_at`
   con el TTL (15 min tendencias, 6–24 h semanal): si caducó —o llegó señal
   de cambio— se pide `GET /charts/sync?region=PA&since=<cursor>` al motor.
3. La respuesta trae **sólo diferencias**: snapshots nuevos, entradas con
   `rank_delta` y métricas actualizadas; Flutter las aplica en una transacción
   Drift y los streams reactivos repintan solos.
4. Si el motor no responde, se conserva lo local con la etiqueta
   «sin sincronizar» (sin spinner infinito ni error técnico).

### 7.5 Refresco en segundo plano

- Android: `workmanager` con tarea periódica para pre-sincronizar la región
  del usuario antes de abrir la app (red permitida, sin AudioService).
- iOS: `BGTaskScheduler` equivalente, mismos TTL.
- El refresco **nunca** descarga audio: sólo metadatos y posiciones.

### 7.6 Esquema Drift propuesto (v3, requiere migración versionada)

| Tabla | Campos | Relación con lo existente |
|---|---|---|
| `chart_snapshots` | `id`, `chart_type`, `region_code`, `category_id`, `fetched_at`, `etag` | Nuevo; `/charts` actual pasa a servir desde aquí |
| `chart_entries` | `snapshot_id`, `rank`, `rank_delta`, `entity_id`, `title`, `artist_or_channel`, `thumbnail_url` | Nuevo; `rank_delta` = contra el snapshot anterior del mismo chart |
| `media_metrics` | `entity_id`, `view_count`, `like_count`, `comment_count`, `monthly_audience`, `metrics_updated_at` | Generaliza `Metrics`/`DownloadedFile` públicos de §5 |
| `sync_state` | `sync_key` (`PA:most_popular`), `last_cursor`, `last_synced_at`, `ttl_seconds` | Nuevo; gobierna SWR y la purga de 30 días |

Las manifiestos de playlist siguen siendo referencias por Track ID; las
vistas *desde* una playlist se guardan como `PlaylistPublicMetrics` aparte.

## Ejecución parcial (2026-12-10)

Hecho: `Metrics` separa los campos públicos (`comment_count`, `source`) de
los de chart (`chart_frequency`, `chart_metric_kind` declarados o `None`),
con caducidad de retención de 30 días (`is_expired`); la caption del
reproductor muestra dos grupos etiquetados. El refresco/watcher fusiona con
`merge_fresh_playlist` (orden remoto, altas/bajas/reorden, ediciones locales
intactas) y ya no invoca el downloader retirado.

Pendiente (siguiente lote): esquema Drift v3 (`chart_snapshots`,
`chart_entries` con `rank_delta`, `media_metrics`, `sync_state`), endpoint
`/charts/sync?since=` con deltas y purga efectiva, SWR en Flutter y refresco
con workmanager/BGTaskScheduler. Nada de eso se da por hecho.

## Ejecución del lote de sincronización (2026-12-10)

Hecho y verificado:

- **Rust**: `ChartSnapshot`/`ChartEntry` en el store con `rank_delta`
  calculado contra el ciclo anterior, purga de 30 días al registrar,
  retención acotada e idempotencia por `id`; `GET /charts/sync?region=&since=`
  devuelve sólo el delta posterior al cursor. Tras cada
  `POST /metrics/refresh` se registran snapshots desde las posiciones ya
  refrescadas (sin derivar ranks de vistas).
- **Sync de playlists**: merge con orden remoto y ediciones locales
  intactas en refresco y watcher; fuera la llamada muerta al downloader.
- **Drift v3**: `chart_snapshots`, `chart_entries`, `media_metrics` y
  `sync_state`, con migración 2→3 y rollback en `kDropAll`.
- **Flutter**: `ChartSyncService` (SWR por TTL, aplicación transaccional del
  delta, fallo de red conserva lo local) cableado al arranque de Inicio sólo
  si hay motor configurado (`baseUrl` no vacía). `LocalFallbackApi` devuelve
  delta vacío sin red.

Diferido con motivo: el refresco periódico con `workmanager`/
`BGTaskScheduler` —no está en la caché de paquetes del entorno y, sin backend
remoto configurado, la tarea en segundo plano no tendría a quién pedir el
delta (el motor embebido sólo vive con la app abierta). Se activa cuando
exista URL de sincronización remota; el contrato ya es el mismo.

Validación: 148 tests Rust y 263 Flutter en verde, clippy `-D warnings`
limpio, `cargo fmt --check` limpio, `flutter analyze` limpio.
