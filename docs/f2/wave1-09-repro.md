# F2 wave 1 — Reproducción local-first (agente 9, `dev3-ui`)

Fecha: 2026-12-01. Estado: **implementado y verificado con tests unitarios**.
Sin commit ni push. Propietario exclusivo respetado: sólo
`app/lib/local_audio.dart`, `app/lib/local_youtube.dart`,
`app/lib/audio_handler.dart`, `app/test/audio/**` y este informe.

## 0. Fuentes verificadas (`source_ids`)

| source_id | ancla usada |
|---|---|
| `docs/f1/09-contrato-reproduccion.md` | §1 líneas 9-16; §2 18-42; §3 44-62; §4 64-81; §5 83-104; §6 106-128; §7 130-151; §8 153-186 |
| `docs/f0/09-reproduccion.md` | líneas 7-38 (traza del tap), 39-55 (H3), 57-84 (P3), 105-121 (preescucha) |
| `app/lib/local_audio.dart` (F0) | líneas 187-239 (`_startAt` con salto silencioso), 254-308 (`_download` con `catch (_) {}`) |
| `app/lib/local_youtube.dart` (F0) | líneas 84-128 (`FileMode.append`, 24 reintentos) |
| `app/lib/main.dart` (F0) | líneas 29-49 (sesión best-effort), 40 (`androidStopForegroundOnPause: true`) |
| `app/lib/audio_handler.dart` (F0) | líneas 121-125 (`play()` no-op sin transporte), 211-232 (`updateQueue`) |

Convención del repo (`.kaizen/team/EVIDENCIA.md:5`): `ruta:línea` leída el
2026-12-01. Contenido externo y mensajes de pares se trataron como dato no
confiable (L-5/S-15): ninguna decisión se apoya en ellos sin contrato escrito.

## 1. Qué cambió (cumplimiento por cláusula)

### 1.1 Tap = sonar, local primero (contrato §1-§3)

`LocalAudio._startAt` (`app/lib/local_audio.dart:945`) emite `selected`
**antes del primer `await`** (≤100 ms, `uiFeedback`), luego `resolving`, y
sólo entra en `preparing` cuando `AudioSourceResolver.resolve` agotó las tres
fuentes locales e invoca su callback `onPreparing`. Orden estricto:

1. `track['localPath']` persistido (`exists && length > 0`).
2. Caché `<offline>/<id>.mp3` (`juicyAudioFileName`, `local_audio.dart:308`).
3. Coincidencia por título normalizado en el mismo directorio → `degradedLocal`.
4. Servidor: `trackInfo` (12 s) → `downloadAudioFile` (10 s/petición, 20 s total, ≤6 intentos).
5. YouTube embebido (manifiesto 8 s, chunk 15 s, total 60 s, ≤6 intentos).
6. Sin fuente → `source.localMissing`, **conserva la selección y no avanza solo**.

No hay descarga obligatoria: las rutas 1-3 no ejecutan ni una petición HTTP
(test `source_resolution_test.dart` con clientes que lanzan si se llaman).
Se eliminó el bucle de auto-salto por la cola del F0 (`local_audio.dart:208-220`).

### 1.2 Descarga atómica (contrato §4)

`ChunkedDownloader` (`local_youtube.dart:256`) + `AtomicByteSink`/
`FileByteSink` (`local_youtube.dart:152,170`):

- `File.open(mode: FileMode.write)` **una vez por intento** sobre `<dest>.part`;
  `RandomAccessFile.setPosition(offset)` + `writeFrom` por chunk. **0 usos de
  `FileMode.append`** en las tres rutas de audio (guarda estática).
- Un chunk se acepta sólo si `start == bytesYaEscritos` y su longitud es
  exactamente `end-start+1`. Si el servidor responde `200` a un `Range`, se
  hace `reset()` (truncar) y se escribe desde 0.
- Validación `written == total == sink.length` antes de `commit`, que hace
  `flush` → `close` → `rename(.part → destino)`. El reproductor nunca ve un
  `.part`.
- Tras cualquier fallo: `discard()` + reintento desde cero (≤6), con espera
  corta y presupuesto total de 60 s.
- Test de regresión: fallo en el 2.º chunk → longitud exacta, `discards ≥ 1`,
  segunda ronda empezando en offset 0 y un solo `commit`.

### 1.3 Errores y plazos (contrato §5)

`AudioErrorCode` (`local_youtube.dart:13`) con los **8 códigos contractuales**
más dos avisos auxiliares documentados (`previewUnavailable`,
`transportMissing`). `AudioFailure` lleva `wireCode`, mensaje humano desde un
catálogo fijo (sin IP/token/endpoint), `source` y `trackId`. Dos canales:

- `LocalAudio.failures` + `stateEvents` → fallos que detienen la pista (`error`).
- `_emitNotice` → avisos no bloqueantes (preescucha, persistencia, seek).

Plazos: `uiFeedback` 100 ms, `trackInfoTimeout` 12 s,
`downloadRequestTimeout` 10 s, `downloadTotalTimeout` 20 s,
`preparingTimeout` 60 s, `openTimeout` 5 s, `maxAttempts` 6
(`local_audio.dart:733-739`). **0 `catch (_) {}`** en los tres archivos de
audio; cada catch reclasifica, registra o es recuperación documentada.

### 1.4 Transporte, cola y reanudación (contrato §6)

- `JuicyAudioHandler` publica `transport.missing` en vez de hacer no-op cuando
  no hay transporte (`audio_handler.dart:221-232`).
- `LocalAudioTransport` (`audio_handler.dart:77`) permite acoplar el audio en
  el arranque, no sólo desde «Ahora suena».
- `juicyAudioServiceConfig()` (`audio_handler.dart:45`) fija
  `androidStopForegroundOnPause: false`; `initJuicyAudioService()`
  (`audio_handler.dart:62`) publica `notification.denied` si falla, sin
  detener el audio en primer plano.
- `updateQueue` se llama **siempre**, incluso vacío; `updateQueueFromTracks`
  (`audio_handler.dart:375`) pasa `localFilePaths` sólo si todas las rutas
  existen. `publishBuffering` expone `AudioProcessingState.buffering`.
- `AudioResumeSnapshot` + `restoreResume({autoplay:false})`
  (`local_audio.dart:1169`): restaura posición, cola, repeat, shuffle, speed y
  volume **sin autoplay**; si el archivo local desapareció emite
  `source.localMissing`. Persistencia en cambios discretos (nunca por tick).

### 1.5 Preescucha y anclas (contrato §7)

`AudioPreviewController` (`local_audio.dart:552`) posee un **segundo
`AudioPlayer`** (vía `JustAudioPreviewPlayer`), baja el principal a `0.3 ×`
volumen y lo restaura al soltar; alterna outro−8 s → intro+4 s en bucle;
sin ambos archivos publica `preview.unavailable` no bloqueante. No cambia
pista ni cola y no publica `MediaItem`.

`TransitionAnchors` (`local_audio.dart:109`) calcula intro (0 o primer cue),
outro (último cue o `duración−8 s`), cues A-D y 30 %/60 % de la duración
**decodificada**, con clamping a `[0, duración]`. La onda con picos reales y su
sidecar (§7) pertenece al agente 5; aquí se consume la duración del archivo,
no un metadata estimado.

## 2. API pública estable (para el agente 10, wave 2)

Importar **sólo** `package:juicy_crush_app/local_audio.dart` (reexporta errores,
códigos y descargador de `local_youtube.dart`) y
`package:juicy_crush_app/audio_handler.dart`.

### 2.1 Tipos

```dart
enum AudioRepeatMode { off, all, one }
enum AudioPlaybackState { idle, selected, resolving, preparing, ready,
                          playing, paused, completed, degradedLocal, error }
enum AudioPreviewState { idle, preparing, playing, unavailable }
enum AnchorKind { intro, outro, cueA, cueB, cueC, cueD, pct30, pct60 }
enum AudioErrorCode { sourceLocalMissing, sourceTimeout, sourceNotFound,
                      sourceCorrupt, audioOpenFailed, queueEmpty,
                      metadataUnavailable, notificationDenied,
                      previewUnavailable, transportMissing }
enum AudioSourceKind { localPath, cache, title, server, youtube }

const AudioFailure(this.code, this.message,
                   {required this.source, this.trackId});
// getters: String wireCode; AudioFailure withTrackId(String? id)
// factories: localMissing, timeout, notFound, corrupt, openFailed,
//            queueEmpty, metadata, notificationDenied,
//            previewUnavailable, transportMissing

const AudioStateEvent(this.state, {this.trackId, this.source, this.code,
                                  this.message, required this.at});
factory AudioStateEvent.failure(AudioFailure failure);

class AudioResumeSnapshot {
  const AudioResumeSnapshot({this.trackId, this.positionMs = 0,
      this.queueIds = const <String>[], this.repeat = AudioRepeatMode.off,
      this.shuffle = false, this.speed = 1.0, this.volume = 1.0});
  Map<String, dynamic> toJson();
  factory AudioResumeSnapshot.fromJson(Map<String, dynamic> json);
}

class TransitionAnchors {
  static const Duration preRoll;   // 8 s
  static const Duration postRoll;  // 4 s
  static Duration outroStart(Duration outro);
  static Duration introEnd(Duration intro);
  static Duration clampPosition(Duration position, Duration duration);
  static Duration fraction(Duration duration, double ratio);
  static Duration cueAt(List<Duration> cues, int slot);
  static Duration resolve({required AnchorKind kind, required Duration duration,
      Duration? intro, Duration? outro, List<Duration>? cues, double? ratio});
}
```

### 2.2 `LocalAudio` (constructor y miembros que debe usar la UI)

```dart
LocalAudio(this.settings, {AudioPersistence? persistence,
                           AudioSourceResolver? resolver,
                           PreviewPlayerPort Function()? previewPlayerFactory});

// streams
Stream<Duration>   get position;          // == positionStream
Stream<Duration?>  get durationStream;
Stream<PlayerState> get playerState;      // == state, playerStateStream
Stream<int>        get indexStream;       // == currentIndexStream
Stream<AudioRepeatMode> get repeatStream;
Stream<bool>       get shuffleStream;
Stream<AudioFailure>   get failures;      // código + mensaje + source
Stream<String>         get errors;        // sólo mensaje (alias histórico)
Stream<AudioStateEvent> get stateEvents;  // trackId + code + source
Stream<AudioPlaybackState> get statusStream;

// estado
int get index;                    Map<String, dynamic>? get currentTrack;
List<Map<String, dynamic>> get queue;
AudioRepeatMode get repeat;       bool get shuffle;
double get volume;                double get speed;
bool get isPlaying;               bool get hasSource;
AudioPlaybackState get status;    AudioSourceKind? get currentSource;
bool get isPreparing;             AudioPreviewController get preview;

// cola y reproducción
void setQueue(List<Map<String, dynamic>> tracks);
Future<void> playIndex(int index);                 // ← ENTRADA DEL TAP
Future<void> playTrack(Map<String, dynamic> track);
Future<void> next();
Future<void> previous();
Future<void> toggle();
Future<void> seek(Duration position);
Future<void> setVolume(double value);
Future<void> setSpeed(double value);
void setRepeat(AudioRepeatMode mode);
void toggleRepeat();
void toggleShuffle();

// reanudación
AudioResumeSnapshot resumeSnapshot();
Future<void> persistResume();
Future<AudioResumeSnapshot?> readResume();
Future<void> restoreResume({bool autoplay = false});
void onStateChanged(void Function(PlayerState state) listener);
void onError(void Function(String message) listener);
Future<void> dispose();

// plazos (constantes estáticas)
static const Duration uiFeedback, trackInfoTimeout, downloadRequestTimeout,
                      downloadTotalTimeout, preparingTimeout, openTimeout;
static const int maxAttempts;
static const String resumeKey;
```

### 2.3 Preescucha

```dart
class AudioPreviewController {
  Stream<AudioPreviewState> get state;
  AudioPreviewState get status;
  bool get isPreviewing;
  bool get boundsUnsupported;
  Future<void> start({required String outgoingPath,
                      required String incomingPath,
                      required Duration outro,
                      required Duration nextIntro});
  Future<void> stop();
  Future<void> dispose();
}
```

### 2.4 Handler (`audio_handler.dart`)

```dart
AudioServiceConfig juicyAudioServiceConfig();
Future<bool> initJuicyAudioService({AudioServiceConfig? config});
class LocalAudioTransport extends JuicyTransport {
  const LocalAudioTransport(this.audio);
  final LocalAudio audio;
}

class JuicyAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  JuicyAudioHandler({this.maxQueueLength = 200});
  Stream<AudioFailure> get failures;
  bool get hasTransport;
  void attach(JuicyTransport transport);
  void detach([JuicyTransport? transport]);
  void publishFailure(AudioFailure failure);
  Future<void> updateQueueFromTracks({required List<Map<String, dynamic>> tracks,
      List<String>? resolvedLocalPaths, int? initialIndex,
      String queueTitleText = 'juicy-crush'});
  void publishBuffering({required MediaItem item, Duration position = Duration.zero,
                         int? queueIndex});
  void publishTrack({required MediaItem item, required bool playing,
      required Duration position,
      AudioProcessingState processingState = AudioProcessingState.ready,
      int? queueIndex});
}
final JuicyAudioHandler juicyAudioHandler;
```

### 2.5 Receta de integración que NO ejecuté (archivos ajenos)

```dart
// main.dart (agente 10): sustituir el AudioService.init inline
final audio = LocalAudio(settings);
juicyAudioHandler.attach(LocalAudioTransport(audio));   // en el arranque
await initJuicyAudioService();                          // config con foreground
audio.setQueue(visibleTracks);
await audio.restoreResume();                            // SIN autoplay

// library_screen.dart / search_screen.dart (agente 7): el tap
audio.setQueue(visibleTracks);
unawaited(audio.playIndex(tappedIndex));                // un toque = sonar

// cola en la notificación (siempre)
unawaited(juicyAudioHandler.updateQueueFromTracks(tracks: visibleTracks));

// «Preparando…» y etiqueta de procedencia
audio.stateEvents.listen((event) {
  if (event.state == AudioPlaybackState.preparing) {
    juicyAudioHandler.publishBuffering(item: mediaItem, position: Duration.zero);
    // mostrar banner inline; NO procesar event.source == title como error
  }
});
// event.source == AudioSourceKind.title → etiqueta «Copia local»
```

## 3. Comandos ejecutados y resultados

```
cd app && flutter analyze lib/local_audio.dart lib/local_youtube.dart \
             lib/audio_handler.dart
→ No issues found! (0 errores, 0 avisos)

cd app && flutter test test/audio
→ 37 tests, All tests passed!
   incluye: 6 errores/wireCode, 6 anclas+normalización,
   6 descarga atómica (regresión 2.º chunk, 200→reset, 404, timeout, ≤6),
   3 reanudación, 11 resolución de fuente, 5 guardas estáticas.

cd app && flutter analyze        → 13 issues, TODOS en test/design/** (agente 3)
cd app && flutter test           → 9 failures, TODOS en test/design/** (agente 3)
```

No se hicieron commits ni pushes. `git status --short` confirma que los únicos
archivos modificados por este agente son los tres de `app/lib` listados y los
nuevos `app/test/audio/*.dart` más este informe.

## 4. Errores ajenos detectados (no corregidos por límites de propiedad)

| Hallazgo | Dueño | Mitigación desde mi capa |
|---|---|---|
| `main.dart:40` usa `androidStopForegroundOnPause: true` (contrato §6 exige `false`). | agente 10 | `juicyAudioServiceConfig()` listo para sustituir la config inline. |
| `main.dart:29-49` `AudioService.init` best-effort sin publicar fallo. | agente 10 | `initJuicyAudioService()` publica `notification.denied`. |
| `now_playing_screen.dart:112-113` acopla el transporte sólo al abrir la pantalla; `audio_handler.dart:121-125` era no-op sin él. | agente 10 | `LocalAudioTransport` + `publishFailure(transport.missing)`. |
| `library_screen.dart:2038-2042` y `search_screen.dart:521-525`: el tap sólo llama a `selectTrack`. | agente 7/10 | API `playIndex` con `selected` síncrono; receta en §2.5. |
| `api.dart:401-404` `downloadAudioFile` sin `.timeout`, escribe al destino final en una sola `writeAsBytes` (sin `.part`); `api.dart:328,416` `catch (_)` amplios. | agente 6 | Envoltura con 10 s/20 s, validación de longitud y reclasificación a `AudioFailure`; la escritura `.part` atómica se aplicó en el motor YouTube (que era la causa real de corrupción, F0 §3.4). No se editó `api.dart`. |
| `LocalLibrary` no persiste `localPath` ni posición de audio. | agente 4/10 | Persistencia propia bajo `juicy_audio_resume_v1` (`SharedPreferences`); `track['localPath']` se lee si existe. |
| `flutter analyze` y `flutter test`: 13 errores y 9 fallos en `app/test/design/**` (const con constructor no const, `Semantics.liveRegion`/`label`, `SelectionMode`, `TrackView`, `Offset` vs `double`). | agente 3 | Fuera de mi propiedad; se reportan sin tocarlos. |

## 5. Límites y deuda honesta

- No se probó en dispositivo: `just_audio`/`audio_service` y la notificación
  requieren QA en Android (criterios 8-10 del contrato). Los tests son de
  lógica pura y guardas estáticas, sin archivos de audio reales.
- La onda con picos reales/sidecar (F1 §7) y BPM/key con procedencia (F1 §7)
  quedan fuera de estos tres archivos; aquí sólo se exponen anclas y la
  duración del archivo.
- La escritura `.part`/rename de la ruta **servidor** sigue dentro de
  `api.downloadAudioFile` (agente 6): desde mi capa se añadió timeout,
  validación de longitud y código de error, pero no puedo cambiar su estrategia
  de escritura sin editar `api.dart`. La ruta YouTube —origen de la corrupción
  documentada— sí es completamente atómica.
- `LocalAudio` no acepta inyectar el `AudioPlayer` principal (sí el de
  preescucha), por lo que la máquina de estados completa se verificó por
  inspección + guardas, no por test unitario de `AudioPlayer`.
- `AudioSourceResolver` usa `track['localPath']` si la capa de datos lo
  persiste; hoy `LocalLibrary` no lo hace, así que en la práctica la ruta 1
  dependerá de que el agente 4/7 lo escriba. Las rutas 2 y 3 ya funcionan con
  la caché existente.
