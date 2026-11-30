# Adaptación visual Juicy Crush desde la referencia de YouTube Music (2026-11-29)

Consolidación del follow-up del especialista UI. Fuentes: `REFERENCIA_VISUAL_YTMUSIC_2026-11-29.md` (R), `REDISENO_UI_PROPUESTO_2026-11-29.md` (P), `DECISIONES_INTEGRACION_2026-11-29.md` (D), `UI_DECISION.md` (U), `app/lib/theme.dart` (T). **Propuesta, no código.**

## 1. Reproductor a pantalla completa

1. **Fondo:** arte local a sangre con scrim degradado derivado de la portada, usando `scheme.surface` + opacidad; nunca color literal.
2. **AppBar transparente:** chevron abajo, título de la lista, `⋮` → *Compartir/Detalles*. **Sin cast** (fuera de contrato; escalar a humano).
3. **Cabecera:** arte 144 dp (o portada local del álbum), título grande con chevron → *Detalles*, artista, chips `BPM · key · duración`.
4. **Reproducción:** progreso fino `0:04 / 2:43`, transporte con botón central grande ≥48 dp.
5. **Cues A-D:** `CuePad` integrado en la onda con marcadores y acciones ±5 s; conservar `onTap`/long-press/Deshacer.
6. **Segmentos `Reproductor · Detalles · Edición`:** *Detalles* = letra (sólo si hay transcripción con fuente; si no, «Sin letra guardada»), etiquetas, métricas, cola reordenable con mini-portada; *Edición* = **un único editor compartido** BPM/key/cues/tags.
7. **Chips de métricas:** `▶ 447 K · ♥ 12 K` con línea secundaria obligatoria `YouTube · 29 nov 2026`; toque → hoja *Procedencia* (`source`, `fetched_at`, TTL). **Sin badges «en vivo»**.

## 2. Buscar y Descubre

- **4 pestañas, no 5.** U:22-27 es decisión canónica; el «Home» de la referencia se resuelve como **estado inicial de Buscar** («Descubre»). Una quinta pestaña exigiría ADR y humano.
- **Buscar:** buscador estructurado N1 → fila N2 → panel N3 → presets N4; máx. 3 secciones; cada resultado online con badge `YouTube · guardado 29 nov` y **sin entrar a la biblioteca hasta Importar**.
- **Descubre (dentro de Buscar):** tarjeta «Novedades de tus listas», carrusel «Álbumes y sencillos» con etiqueta `Explícito` cuando aplique, y chips de ánimo **reinterpretados como presets locales del DJ** (no se infiere emoción: D §4 lo prohíbe). «Novedades» sale de listas propias con `fetched_at`, no de Charts (`unknown` en D §0.3).
- **Se omite el micrófono**: implicaría servicio remoto/IA externa (gate D6). Sin publicidad.

## 3. Sabor frutal sólo con tokens

- Acento mango/coral como **ThemeExtension local** con variantes `container/onContainer`, conviviendo con `cueA-D` de T:9-12. Widgets leen `context.colors`/`context.type`/`context.metrics`; cero `Color(0x…)` fuera del tema.
- **Color dominante derivado, no copiado:** contrato `CoverPalette { seed, dark, light, onDark, onLight, source:'derived', algorithm_version }`. Proceso local sobre bytes ya descargados: reducir a ~64×64, median-cut k≈5, descartar casi negros/blancos y baja saturación, elegir el de mayor croma con contraste AA contra `surface`; alimentar `ColorScheme.fromSeed`. Si falla o no llega a AA → fallback al seed del tema. Sin red, sin modelo remoto, sin copiar marca/arte y sin sobrescribir colores de cues.

## 4. Offline-first visible

Tres etiquetas, nunca ambiguas: **«Descargada · 29 nov»**, **«Sólo local»**, **«Sin sincronizar · valor guardado del 29 nov»**. Métricas **sólo bajo demanda** (D1 diferido, D2 sin OAuth, D4 remoto→local, cero escrituras a YouTube). Caché con TTL y fecha visible; si expira, mostrar último valor etiquetado, nunca spinner perpetuo ni «tiempo real». Progreso determinado «12 de 24» y cancelable >500 ms. Conflicto local vs importación: gana el usuario y se explica, sin overwrite silencioso. Sin cifras fabricadas ni «calidad = visualizaciones».

## 5. QA manual — Pixel 8 Pro (`41191FDJG002UT`, Android 17 / API 37)

| Paso (usuario normal) | Observar | Fallo si… |
|---|---|---|
| 1. Buscar pista → máxima calidad → Descargar | «1 de 1», cancelable, sin IP/token/códigos; archivo en carpeta de biblioteca | Indeterminado >500 ms, error técnico, escritura remota |
| 2. Cerrar y reabrir → Biblioteca | Pista con «Descargada», portada y tamaño >0 | Desaparece o metadata se reinicia |
| 3. Vista canción → Edición: BPM, key, cues A-D | Indicador «Guardado»; teclado no tapa el dial; **un solo editor** | Vuelve al valor anterior; hay dos editores; se pierde un cue |
| 4. **Modo avión** → reproducir desde Biblioteca y desde la capa de reproducción; seek, cues, letra | Suena, onda/cues responden; letra ausente = mensaje, no spinner; métricas «Sin sincronizar · 29 nov» | Carga infinita, métrica «en vivo», crash, petición remota |
| 5. Buscar sin red | «Sin conexión — Ver descargadas» + caché con fecha | Vacíos sin explicación o errores crudos |
| 6. Accesibilidad (escala 200 %, movimiento reducido, 48 dp) | Objetivos ≥48 dp, AA, scrim legible | Texto cortado, botón pequeño, color literal en tarjeta |

No conceder permisos de notificación en este QA: **D7 sigue pendiente de humano**.

## 6. Conflictos referencia ↔ `UI_DECISION.md`

1. 5 pestañas vs 4 → «Descubre» dentro de Buscar; cambiar a 5 requiere humano.
2. Métricas «tiempo real» vs D1/D2 → refresco bajo demanda con fecha.
3. Chips de ánimo vs no inferir emoción → presets locales explícitos.
4. «New music videos»/Charts → no afirmar ranking; listas locales con `fetched_at`.
5. Micrófono y cast → fuera de offline-first/contrato; omitir o escalar.
6. Banner publicitario → excluido. Compatibles: arte dominante, chevron a detalles, cola, mini-player y chips de métricas con procedencia.
