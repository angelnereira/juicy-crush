# ADR-00X — Análisis de audio y separación de stems en el dispositivo

Estado: propuesto (fase inicial aprobada por delegación del equipo)

## Contexto

La app debe analizar cada canción descargada (Sólo audios <6 min) para obtener BPM y
tonalidad, mostrar un espectro real coloreado por tono y, en una fase posterior,
separar la canción en stems. Todo sin servidor central, en Android/Linux/Windows.

## Decisión

### Fase inicial (implementable ya)

1. **Entrada**: convertir MP3/WAV a WAV PCM s16le 44.1 kHz mono con
   `ffmpeg_kit_flutter_minimal` (ya presente).
2. **BPM/key**: paquete Dart puro `music_analysis` 0.1.0 (Apache-2.0) dentro de un
   `Isolate`, sobre el WAV temporal. Persistir `bpm`, key Camelot, `confidence` y
   candidatos. Mostrar siempre la confianza.
3. **Fallback DSP**: reimplementar flux + autocorrelación y cromagrama +
   Krumhansl con `fftea` (Apache-2.0) cuando el paquete falle o la confianza sea baja.
   El paquete es v0.1.0 y fuerza 90–180 BPM.
4. **Espectro RGB real**: STFT con `fftea` (FFT 2048–4096, hop 512) → dB →
   frecuencia a nota (`69 + 12·log2(f/440)`) → matiz `(nota mod 12)·30°`,
   brillo/saturación desde magnitud. Calcular una vez, cachear PNG/binario y
   dibujar con `CustomPainter`. Sin widgets de waveform simulados.
5. **Configuración**: nueva sección de Ajustes con "Analizar automáticamente al
   descargar" (activado por defecto), límite de duración (6 min) y resolución
   del espectro.

### Fase avanzada (stems)

- **No prometer 4 stems en móvil.** Demucs v4 ONNX (~150 MB, STFT/iSTFT propios)
  es inviable en móvil por RAM/latencia y sus pesos tienen licencia dudosa
  (CC-BY-NC / OpenRAIL-M).
- **Desktop**: separación 2-stem voz/resto con Spleeter fp16 (~79 MB) vía
  `flutter_onnxruntime` 1.10.0 (MIT), descarga bajo demanda y verificación de
  checksum. Nunca empaquetar los pesos en el instalador.
- **Móvil**: sólo aproximación DSP por bandas (bajo <250 Hz, voz 300–3 kHz,
  transitorios para batería) etiquetada explícitamente como "aproximación", no
  como separación real.
- **Arquitectura futura**: Rust como motor de cómputo (ya hay binarios embebidos),
  con `ort` o C-API de sherpa-onnx, STFT/iSTFT y overlap-add; Dart orquesta en
  `Isolate` y reporta progreso.

## Alternativas rechazadas

- `aubio` (GPL-3.0) y Essentia (AGPL-3.0): incompatibles con distribución cerrada.
- `sherpa_onnx` Dart: no expone `sourceSeparation`; requeriría bindings FFI propios.
- `tflite_flutter`: más fricción nativa en desktop que `flutter_litert`.
- `showspectrumpic` de ffmpeg: depende de que el flavor *min* incluya el filtro.

## Consecuencias

- BPM/key y espectro real son alcanzables en la fase inicial sin modelos grandes.
- La UI debe mostrar claramente: pendiente / descargando / analizando / listo / error,
  con confianza del análisis y acceso a editar metadata.
- La separación real se presenta como función desktop y bajo demanda; en móvil se
  deshabilita o se etiqueta como aproximación.
