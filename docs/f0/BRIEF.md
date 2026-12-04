# F0 — Brief compartido para las 12 escuadras

Repo: `/home/angel-nereira/Github-local-angelnereira/juicy-crush`

## Reglas de F0 (OBLIGATORIAS)

1. **NO modificar código de producto** (ni `src/*.rs`, ni `app/lib/**`, ni
   `pubspec.yaml`, ni `Cargo.toml`, ni tests existentes). F0 es diagnóstico.
2. La ÚNICA salida escrita es tu propio informe en
   `docs/f0/<tu-nombre>.md`. No escribas en los informes de otros.
3. Toda afirmación lleva evidencia `ruta:línea` verificada leyendo el archivo
   hoy (2026-12-01). Si algo no está en el código, di `NO ENCONTRADO` con el
   alcance de la búsqueda; no lo des por cierto.
4. Distingue **hecho** (leído en código) de **inferencia** (interpretación) y
   de **desconocido**. Los docs en `docs/` son trabajo previo: úsalos como
   insumo, pero contrasta siempre con el código actual.
5. No asumas que los problemas están resueltos ni que siguen presentes:
   verifícalos. El estado previo (v0.1.1) puede haber arreglado unos y no otros.
6. Estima KPI verificables del estado actual y del objetivo, con cómo medirlos.
7. Recursión: puedes delegar en **un** subagente como máximo si hace falta;
   incrementa `KAZEN_AGENT_DEPTH`. **Nunca** te lances a ti mismo, a
   `kaizen-equipo` ni a `kaizen-installer`.
8. Responde en español. Al terminar devuelve un resumen breve (≤25 líneas)
   con: hipótesis confirmadas/refutadas/desconocidas, causas raíz con
   `archivo:línea`, y bloqueos que requieren humano.

## Identidad del producto (manda)

Biblioteca de DJ, **local-first**. Funciones: INGESTAR (enlaces, playlists,
archivos), ENRIQUECER (metadata manual y automática), ORGANIZAR (carpetas,
playlists, etiquetas, filtros inteligentes), PREPARAR (sets/mixes con BPM,
tonalidad, energía, marcadores) y ESCUCHAR (reproductor y preescucha).

- La BD local es la fuente de verdad; el motor Rust es ayudante opcional.
- Archivos y metadata son del usuario: tags en archivo, sidecars, exportar/
  importar sin bloqueo propietario.
- Procedencia por dato: manual / archivo / analizado / online. **Lo manual
  nunca se sobrescribe**. Lo analizado muestra confianza y se corrige.
- Una pantalla, una intención. Tocar = sonar. Éxito nunca muestra error;
  fallo nunca expulsa de la pantalla.

## Problemas a verificar (P1–P7)

- P1 Búsqueda lenta, con errores y reintentos manuales.
- P2 El usuario elige la fuente a mano.
- P3 Tocar una canción no la reproduce.
- P4 Importar muestra error y expulsa aunque sí se importa.
- P5 El flujo buscar → ver metadata → reproducir falla.
- P6 Interfaz saturada: herramientas sobre contenido, filas con 5 controles,
  búsquedas duplicadas, mini-reproductor enorme, jerga.
- P7 La app se presenta como reproductor, no como biblioteca de DJ local-first.

## Hipótesis a verificar (H1–H9)

- H1 `pacing.rs` impone 1,5–4 s + jitter a la búsqueda interactiva.
- H2 «YouTube Music» es modo opcional dentro de Buscar (P2).
- H3 Play descarga el MP3 antes de sonar, sin estado visible (P3).
- H4 Timeout/parseo/SSE se trata como error tras guardar y hay pop/replace en
  el catch (P4).
- H5 La búsqueda en «Mi biblioteca» depende del servidor; debe ser offline.
- H6 Tres vías a YouTube (`youtube_explode_dart`, servidor LAN, binario
  embebido): definir ruta principal y respaldos.
- H7 Metadata (BPM, key, género, notas, etiquetas) se edita vía PATCH al
  servidor: verificar dónde se guarda realmente.
- H8 No hay BD local ni búsqueda indexada en la app (pubspec sin paquete de
  BD): evaluar SQLite (drift/sqflite u otra).
- H9 Edición solo por canción: sin lotes, sin filtros BPM/key/energía, sin
  completitud.

## Dirección de diseño objetivo (resumen)

Nav inferior de 4 destinos: Biblioteca · Sets · Añadir · Ajustes; mini-player
≤72 dp sobre la barra; sin pestaña «Ahora suena». Biblioteca con árbol de
carpetas, segmentos Carpetas/Canciones/Etiquetas, «Por completar», un solo
buscador offline, filtros por BPM/key/energía/género/etiqueta, filas con
carátula + título + artista + chips BPM/key(Camelot)/energía, selección múltiple
con barra de lotes. Editor de canción propio y colapsable (Identidad, DJ,
Marcadores sobre onda, Etiquetas, Notas, Archivo), Analizar con confianza,
guardar también en archivo, deshacer, nav anterior/siguiente. Sets con línea
de tiempo vertical, transiciones (delta BPM, compatibilidad Camelot, flecha de
energía), curva de energía, puntos entrada/salida, sugerencias, exportación.
Añadir con un campo, resultados locales primero y online progresivos, cola
visible, «Ver». Reproductor/preescucha con onda, cues, offline. Banners inline,
cola de trabajos, taxonomía de errores. Violeta primario / naranja acento,
M3 oscuro, grilla 8 dp, táctiles ≥48 dp, AA, números tabulares, colores Camelot
también con etiqueta textual.

## Estado previo conocido (contrastar, no copiar)

`docs/DECISIONES_INTEGRACION_2026-11-29.md` reporta local-first, SQLite shadow
mirror sin cutover, ID3 read/write, análisis real, búsqueda federada. Ver
`todos/f0`. `docs/ESTADO_QA_DISPOSITIVO.md` reporta motor ARM64 embebido, QA en
dispositivo pendiente y GitHub Actions bloqueado por facturación (requiere
humano). Pubspec actual (2026-12-01) NO incluye paquete de BD; incluye http,
secure_storage, file_picker, path_provider, share_plus, just_audio,
audio_service, youtube_explode_dart, shared_preferences.
