# Rediseño UI propuesto — filtros, vista de canción y notificación (2026-11-29)

Consolidación del informe del agente `flutter-m3-design-specialist`. **Propuesta,
no edición de código** (la sesión concurrente sigue intacta). Fuentes: S1
`docs/UI_DECISION.md` · S2 `docs/MEJORA_UI_2026-11-29.md` · S3
`app/lib/screens/library_screen.dart` · S4 `app/lib/screens/search_screen.dart`
· S5 `app/lib/screens/now_playing_screen.dart` · S6
`app/lib/screens/settings_screen.dart` · S7 `app/lib/theme.dart` · S8
`app/lib/main.dart` · S9 grep `pref_*`/`notification` · S10 grep de literales.

## Diagnóstico (10 hallazgos)

1. Filtros duplicados en 4 sitios (S3 `:2898`, `:3252`, `:3377`; S4 `:876`) con
   dos enums paralelos (`_LibraryFilter`, `_SearchFilter`). Deriva garantizada.
2. Bloque de filtros siempre visible (~100 dp) antes de la lista; sin colapso.
3. Chips parcialmente ocultos por scroll horizontal + degradado.
4. En resultados de YouTube los chips siguen visibles pero son inertes (S4
   `:880-881`, `:911`).
5. Consulta pobre: texto + 5 booleanos, sin rangos BPM/cues ni presets.
6. «Ahora suena» es un scroll de ~9 tarjetas **más un MiniPlayer al final**
   (S5 `:816-825`): reproductor dentro del reproductor; edición en 4 hojas.
7. Dos hojas «Editar detalles»: la de biblioteca usa campo de texto para BPM y
   editor de cues propio (S3 `:1357-1414`; ya en `MEJORA_UI…:102-104`).
8. Ajustes con lógica muerta: `pref_theme`, `pref_language`,
   `pref_auto_download` se escriben pero `main.dart:68` fija tema oscuro y no
   hay `locale`; sólo `pref_quality` se consume.
9. Sin superficie de notificación/background: 0 coincidencias de
   `notification|Overlay` en `app/lib`.
10. Seis `Size(0,40)` (<48 dp) y `visualDensity.compact` en selectores;
    radios literales 8/12/14 en vez de `context.metrics.cardRadius`.

## Arquitectura de información: embudo de 4 niveles

- **N0 Contenido:** resultados (lo único que ocupa altura).
- **N1 Buscador estructurado:** campo único con tokens
  `bpm:124-128 key:8A tag:house descargada cues:>=2`, autocompletado y contador
  «24 de 312». Consulta = texto + criterios; **primero en caché local**.
- **N2 Fila de activos:** aparece **sólo si hay filtros**: chips eliminables +
  `Filtros (n)` + `Guardar filtro`. Una fila de 48 dp; desaparece si no hay filtros.
- **N3 Panel de filtros** (bottom sheet / rail en tablet), colapsado por defecto:
  **Estado** (descargado, sin analizar, con cues, rango de cues, fecha),
  **Musical** (rango BPM de dos thumbs, key + compatibilidad Camelot, duración,
  energía), **Etiquetas** (multi), **Origen** (local/playlist/YouTube).
- **N4 Presets guardados:** «Mi set 124-128 · 8A · descargadas», un toque.

**Estados vacíos, un CTA cada uno:** sin biblioteca → «Importar canciones»;
filtros sin resultados → «Quitar filtros»; sin conexión con caché → «Ver
descargadas»; búsqueda inicial → sugerencias + presets.

## Especificación por pantalla

| Pantalla | Jerarquía | Acción primaria | Se elimina |
|---|---|---|---|
| **Biblioteca** | Header (título + `Importar`) → buscador → tabs (sólo sin query) → fila N2 → lista reordenable | Importar / aplicar preset | 6 `OutlinedButton` de 40 dp → menú de desbordamiento; hoja de edición duplicada |
| **Buscar** | `SegmentedButton Local \| YouTube` → buscador estructurado → fila N2 → resultados máx. 3 secciones (Canciones, Etiquetas/Playlists, YouTube) | Buscar / Importar resultado | Chips inertes en YouTube (desactivar con motivo visible); selector de key → panel N3 |
| **Ahora suena (vista canción)** | Arte 144 dp + título/artista + chips → onda con marcadores A-D → transporte → segmentos **`Reproductor · Detalles · Edición`**. Detalles = letra, etiquetas, métricas, cola. Edición = dial BPM + key + posiciones de cue + etiquetas, **widget compartido** con Biblioteca | Play/Pause, fijar cue, autoguardado con «Guardado» | MiniPlayer interno, 4 botones + 4 hojas, segunda hoja de BPM |
| **Ajustes** | 6 secciones: **Reproducción** (calidad, auto-descarga, sólo Wi‑Fi), **Apariencia** (tema, escala de texto, reducir movimiento), **Idioma**, **Offline y almacenamiento** (modo local, carpeta, espacio, limpiar caché con confirmación), **Notificaciones** (control, arte, acciones), **Acerca de → 5 toques → Diagnóstico** | Guardar/autoguardar con revert en error | Controles muertos: cablear tema en `main.dart:68`, `locale` y auto-descarga; SnackBar → estado inline |

## Widget de notificación / capa de reproducción

`JuicyNowPlayingOverlay`: tarjeta anclada a `SafeArea`, ancho
`min(400, ancho−2·m.margin)`, **112 dp compacta / 168 dp expandida**.

- Compacta: arte 48×48, título y artista (1 línea), indicador lineal 3 dp, 5
  botones de 48 dp: anterior, play/pause, siguiente, abrir, cerrar (swipe
  arriba = cerrar).
- Expandida: mini-onda de 32 dp + fila de cues A-D.
- Cuerpo → abre la vista canción. Estado **100 % local** (sin fetch de arte
  remoto; placeholder del tema). `Semantics(button:true,label:...)` por botón,
  progreso con valor, `MediaQuery.textScaler` respetado, `context.motion`.

**Reconciliación con ADR-004:** esta capa es la UI elaborada *dentro* de la app;
la **notificación nativa del sistema sigue siendo necesaria** para background
real (MediaSession/`audio_service`). No se propone sustituir una por la otra.
Los permisos de notificación (Android 13+/iOS) requieren decisión humana de
cómo pedirlos en onboarding.

## Reglas M3

Cero colores/radios literales fuera de `theme.dart`; usar `context.colors`,
`context.type`, `context.metrics`, `m.cardRadius`, `m.touchTarget`. Objetivos
≥48 dp; AA (4.5:1 texto, 3:1 gráficos) verificable por test de tokens.
`Semantics` en onda, dial, cues y notificación; extender `FocusTraversalGroup`
al panel de filtros. Sin clamp forzado de `textScaler`; `Wrap`/`Expanded`, nunca
alturas fijas de texto.

*Nota de fuente:* la regla AA/48 dp está verificada como norma **interna**
(S1:35-36); la referencia externa m3.material.io no se pudo consultar (web
402) → sin fuente externa verificada, sin decisión regulatoria.

## Criterio de aceptación medible

5 participantes sin instrucciones: **mediana ≤120 s, 0 peticiones de ayuda**
para pegar enlace → ver canciones en orden → vista canción → fijar 4 cues →
cambiar BPM y key → aplicar preset → descargar. Comprobadores: ≤8 toques;
0 pantallas de configuración; `grep` → 0 literales de color/radio fuera de
`theme.dart` y 0 `Size(*,40)`; 100 % de objetivos ≥48 dp; ≤1 CTA por estado
vacío; filtros colapsados en ≤48 dp y panel abierto en 1 toque;
`flutter analyze` + `flutter test` en verde.
