# F1 · Especificación de flujos y 6 pantallas — juicy-crush

Autor: agente 2 (`analista-negocios`) · Fecha: 2026-12-01 · Fase: **F1 (autorizada, sin código de producto)**.
Entradas: mi F0 (`docs/f0/02-flujos-dj.md`), matriz cerrada `docs/f0/MATRIZ_HIPOTESIS.md`,
KPI `docs/f0/PROYECTO.md:14-25`, decisiones `DECISIONS.md:12-41`, informes 1/3/4/8/10/12 de F0.
Convención: **[H]** hecho verificado en F0 · **[R]** requisito de esta especificación ·
**[?]** depende de puerta humana pendiente. Esta especificación **no implementa** nada.

---

## 0. Reglas que gobiernan la especificación

1. **Una pantalla, una intención** (BRIEF F0:39). `Ajustes` es sólo destino de nav; no
   pertenece a las 6 pantallas especificadas y no absorbe ninguna de las 5 intenciones.
2. **Tocar = sonar** (K2, `docs/f0/PROYECTO.md:17`): un toque en una fila local produce
   `playing==true`; la descarga nunca es condición previa obligatoria. Hoy falla
   (`selected_track.dart:10` → `now_playing_screen.dart:375-390`, F0 §2.5).
3. **BD local = fuente de verdad** (`DECISIONS.md:12-15`); el motor Rust es ayudante
   opcional. Escritura local primero (write-ahead) y sincronización como job
   (`docs/f0/04-datos.md:259-262`). Sin cutover del espejo sin humano (D5).
4. **Lo manual nunca se sobrescribe**; procedencia y confianza por campo
   (`docs/f0/04-datos.md:253-275`; K5/K10). Los valores perdedores se conservan como conflicto.
5. **Éxito nunca muestra error; fallo nunca expulsa** (K3): ningún `catch` con
   `Navigator.pop`/`push`; el error es inline y conserva el contenido
   (`docs/f0/10-estado-errores-nav.md:41-45`).
6. **Sin jerga técnica al DJ**: tokens `bpm:`, `Key musical`, `Origen: playlist`, `HTTP …`
   quedan prohibidos en UI (F0 §3; `search_screen.dart:600`, `track_editor_sheet.dart:368-376`).
7. **Sin IA externa, sin nube y sin credenciales en código/logs** (`DECISIONS.md:25`).
   «Sugerir valores» es siempre una función local determinista del motor o de la BD.

---

## 1. Mapa de navegación y las 6 pantallas

**Nav inferior de 4 destinos** [R]: `Biblioteca · Sets · Añadir · Ajustes` (K8,
`docs/f0/03-ui-diseno.md:47`; hoy 4 destinos con «Ahora suena» y «Buscar»,
`main.dart:250-271`). Se conserva el `IndexedStack` para no perder estado de cada
destino (`docs/f0/10-estado-errores-nav.md:35`). **No hay pestaña «Ahora suena»**: el
reproductor es una capa/contenedor modal. `NowPlayingScreen` permanece montada
(oculta con `Offstage`) porque su `dispose()` detiene el audio
(`now_playing_screen.dart:153-167`); la capa compacta se muestra sobre la barra sea
cual sea el destino (hoy se oculta en el índice 2, `main.dart:246`).

| # | Pantalla | Destino | Intención única | Entrada principal | Salida principal |
|---|---|---|---|---|---|
| P1 | **Biblioteca** | nav 0 | ORGANIZAR | estado local (BD/index) | selección → Detalle / Editor / Sets / Reproductor |
| P2 | **Editor de canción** | push/hoja desde P1,P3,P6 | ENRIQUECER | `track_id` + hechos locales | guardado local atómico + job de sync |
| P3 | **Detalle de carpeta/playlist** | push desde P1 | ORGANIZAR | `folder_id`/`playlist_id` | orden/selección persistidos → Sets / Editor |
| P4 | **Sets** | nav 1 | PREPARAR | `set_id` o set nuevo | set persistido + preescucha + exportación |
| P5 | **Añadir** | nav 2 | INGESTAR | un campo de texto | pistas/playlists en BD + cola de trabajos |
| P6 | **Reproductor/Preescucha** | capa ≤72 dp + hoja modal | ESCUCHAR | pista o entrada de set | `playing`, posición, saltos a cues |

**Regla de primariedad** [R]: en cada pantalla hay **como máximo un** `FilledButton`
(acción primaria), que puede cambiar según el estado (p. ej., «Añadir canciones» en
vacío → «Añadir al set» con contenido). La navegación, los filtros, los enlaces de
texto, la onda, los controles de transporte del mini-player y el desbordamiento
(`⋮`) son acciones secundarias; ninguna fila muestra más de 2 acciones visibles
(K8, `PROYECTO.md:23`; F0 §2.3).

---

## 2. Especificación por pantalla

Plantilla de estado obligatoria para las 6: **vacío · cargando · offline · parcial · error**.
Todo estado es inline, con `liveRegion` único, y **nunca sustituye el contenido**
(causa de P4 en `library_screen.dart:2253-2260`).

### P1 · Biblioteca — ORGANIZAR

- **Entradas** [R]: resultados del índice local (antes que cualquier red), segmento
  activo (Carpetas/Canciones/Etiquetas), filtros y búsqueda, estado de selección,
  disponibilidad de conexión. Un solo buscador (F0 §2.3: hoy hay dos,
  `library_screen.dart:2147` y `search_screen.dart:597`).
- **Salidas** [R]: navegación a P3 (carpeta/playlist), P2 (editar), P4 (añadir al set),
  P6 (escuchar con 1 toque), y cambios de organización escritos en la BD local.
- **Acción primaria**: «Añadir música» → P5 (en vacío); con contenido, «Añadir al set»
  → P4, sobre la selección. Secundarias: filtros, orden, modo lote, `⋮` de fila.
- **Textos** [R]: ver §5. Prohibido `bpm: key: tag:` como pista del buscador.

| Estado | Texto visible | Comportamiento |
|---|---|---|
| Vacío | «Tu biblioteca está vacía. Añade canciones o una playlist para empezar.» | CTA primario «Añadir música» |
| Cargando | «Abriendo tu biblioteca guardada…» | Esqueleto de filas; sin bloquear la nav |
| Offline | «Sin conexión. Estás viendo lo que guardaste en este dispositivo.» | Banner informativo; resultado local inmediato (K1/K4) |
| Parcial | «Faltan datos en 6 canciones. Puedes verlas todas.» | Enlace «Ver por completar» (secundario) |
| Error | «No pudimos cargar una parte. Lo que ya tienes sigue disponible.» | «Reintentar» secundario; se conserva la lista local |

**Criterios** [R]: 5/5 operaciones K1 sin motor; p95 ≤200 ms sobre 5.000 pistas K4;
0 filtros inertes (el filtro «Origen» hoy no se aplica, `filter_sheet.dart:406-407`);
≤2 acciones por fila y 100 % de chips de tonalidad con etiqueta textual K8;
5/5 acciones de lote con deshacer atómico K6; búsqueda, organizar, editar, armar set y
reproducir pasan en modo avión K1.

### P2 · Editor de canción — ENRIQUECER

- **Entradas** [R]: `track_id`, hechos vigentes de la BD con `source`/`confidence`,
  sección enfocada (Identidad, DJ, Marcadores sobre onda, Etiquetas, Notas, Archivo),
  y punto de origen (P1/P3/P6) para volver. Un único editor compartido (hoy dos:
  `track_editor_sheet.dart` vs `now_playing_screen.dart:615-624`; F0 §2.2).
- **Salidas** [R]: guardado atómico local `origin='user', confidence=1.0, sync_status='local'`,
  encolado del PATCH como job (no bloqueante), y retorno al origen. Si el motor gana
  con un valor manual más reciente, se baja el efectivo y se muestra la razón.
- **Acción primaria**: «Guardar». Secundarias: «Sugerir valores» (análisis local),
  «Escribir en el archivo» (sección Archivo), «Deshacer», anterior/siguiente.
- **Reglas de campo** [R]: BPM entero; tonalidad Camelot con etiqueta; energía entera
  1–10; cues A–D sobre onda con posición mm:ss y acción «Quitar marca A»; chips de
  procedencia por campo. Ningún análisis sobrescribe un valor manual (K5/K10).

| Estado | Texto visible | Comportamiento |
|---|---|---|
| Vacío | «Esta canción aún no tiene datos DJ. Puedes escribirlos o sugerir valores.» | «Sugerir valores» secundario |
| Cargando | «Leyendo los datos guardados de esta canción…» | Secciones colapsadas, esqueleto |
| Offline | «Sin conexión. Tus cambios se guardan aquí y se enviarán después.» | Guardado local inmediato; job diferido |
| Parcial | «Faltan 3 de 7 campos para completar esta canción.» | Indicador de completitud; no bloquea |
| Error | «No pudimos guardar. Lo que escribiste sigue aquí; inténtalo de nuevo.» | Editor permanece abierto (K3) |

**Criterios** [R]: 100 % de campos del modelo objetivo con `source`+`confidence` K5;
100 % de ediciones manuales tras reiniciar app y motor K10; 1 solo editor de BPM/key
en código, 0 `BpmDial` duplicados K8; ≤2 toques desde la fila para cambiar BPM y fijar
4 cues; `flutter test` verde K9.

### P3 · Detalle de carpeta/playlist — ORGANIZAR

- **Entradas** [R]: carpeta/playlist de la BD local, lista ordenada, filtros de la P1,
  selección múltiple, estado de archivos locales.
- **Salidas** [R]: orden y etiquetas persistidos localmente (autoguardado con deshacer),
  selección → P4 (sets), pista → P2 (editar) o P6 (escuchar), exportación.
- **Acción primaria**: «Añadir al set» (sobre la selección; en vacío, «Añadir canciones»).
  Secundarias: arrastre para ordenar, `⋮` de fila, «Exportar» (M3U/JSON), sincronizar.
  Ojo: exportar **playlist** no es exportar **set** (K7).
- **Textos** [R]: «Arrastra para ordenar. El orden se guarda en tu dispositivo.»
  (sustituye «el orden se guarda solo» ambiguo, `library_screen.dart:2612`).

| Estado | Texto visible | Comportamiento |
|---|---|---|
| Vacío | «Esta carpeta está vacía. Trae canciones desde Añadir.» | CTA «Añadir canciones» |
| Cargando | «Abriendo esta carpeta…» | Esqueleto; contenido previo visible |
| Offline | «Sin conexión. El orden se guarda en este dispositivo.» | Sin espera de 12 s (`api.dart:326`) |
| Parcial | «12 de 20 canciones tienen archivo aquí.» | Enlace «Ver las que faltan» |
| Error | «No pudimos guardar el orden. Tu lista sigue como estaba.» | Reintentar inline; sin expulsión |

**Criterios** [R]: 5/5 acciones de lote (carpeta/etiqueta/género/energía/valoración)
con deshacer atómico K6; 0 falsos «Descargada» por heuristic de nombre
(`library_screen.dart:656-708`); 0 éxito+error en la misma operación K3; estado
conservado al volver desde P2/P4 K1.

### P4 · Sets — PREPARAR

- **Entradas** [R]: `set_id` o set nuevo, entradas con `track_id`, `in_sec`, `out_sec`,
  `energy_override`, notas, y `policy_version` de compatibilidad. Entidad nueva **[?]**
  (`DECISIONS.md:19`: no sustituir playlists sin humano; `docs/f0/08-sets-compat.md:20-38`).
- **Salidas** [R]: set persistido en la BD local; evaluación derivada de cada transición
  (nunca editable a mano); exportación M3U vainilla + JSON con razones y `policy_version`;
  proyección de `entries` a la cola de P6.
- **Acción primaria**: «Preescuchar» → P6 desde la entrada 1. Secundarias: «Añadir
  canciones» (desde P1/P3), «Exportar (M3U/JSON)», editar entrada/salida y transición.
- **Reglas de Visualización** [R]: línea de tiempo vertical; por par vecino se muestra
  una frase con ΔBPM, compatibilidad Camelot **con etiqueta textual y color**, y flecha
  de energía 1–10; curva de energía; `0 ≤ in < out ≤ duration` como aviso, no excepción
  (`docs/f0/08-sets-compat.md:38,92`). Regla +7 y escala 1–10 quedan **bloqueadas por D8**
  hasta decisión humana (`PROYECTO.md:40`).

| Estado | Texto visible | Comportamiento |
|---|---|---|
| Vacío | «Tu set está vacío. Elige canciones de tu biblioteca.» | CTA «Elegir canciones» → P1 |
| Cargando | «Preparando tu set…» | Esqueleto de la línea de tiempo |
| Offline | «Sin conexión. Puedes preparar y exportar con lo que tienes guardado.» | Todo funciona (K1/K7) |
| Parcial | «3 canciones sin tonalidad: su compatibilidad no se puede verificar.» | Aviso D0, no bloquea |
| Error | «No pudimos calcular una transición. El set sigue guardado.» | Reintentar cálculo inline |

**Criterios** [R]: 100 % de pares vecinos con razón audible y explicable K7; M3U y JSON
válidos con round-trip K7; 100 % de valores trazables al fixture; ≥48 dp y 1 primaria K8;
ningún formato propietario de DJ sin dictamen (`docs/f0/08-sets-compat.md:104`).

### P5 · Añadir — INGESTAR

- **Entradas** [R]: **un** campo (enlace o texto), índice local, estado de red y la cola
  de trabajos. Se elimina el chip «Buscar en: Mi biblioteca / YouTube»
  (`filter_sheet.dart:705-762`; P2 confirmada en matriz) y el diálogo de 3 fuentes
  (`library_screen.dart:1137-1186`). Los resultados locales van primero y los online
  llegan de forma progresiva; la política de degradación es **D9 [?]**.
- **Salidas** [R]: pistas/playlists escritas en la BD local, trabajos visibles con
  `preparando | descargando | listo | fallido`, y «Ver» → P3. El éxito **no cambia de
  pantalla**; el fallo **no borra el texto pegado**.
- **Acción primaria**: «Añadir» junto al campo. Secundarias: pegar, limpiar, «Ver»,
  «Reintentar n».
- **Textos** [R]: «Primero miramos en tu biblioteca. Si no está, buscamos online.»
  (sustituye `bpm: key: tag: descargada cues:` de `search_screen.dart:600`).

| Estado | Texto visible | Comportamiento |
|---|---|---|
| Vacío | «Pega un enlace o escribe lo que buscas.» | CTA «Añadir» deshabilitado hasta texto |
| Cargando | «Buscando en tu biblioteca…» → «Buscando online…» | Resultados progresivos; sin reintento manual |
| Offline | «Sin conexión. Puedes añadir archivos de este dispositivo; los enlaces esperarán.» | Archivos locales sí; enlaces diferidos |
| Parcial | «18 de 20 canciones listas. 2 fallaron.» | «Reintentar 2»; clasificación por `job.failed` (`DECISIONS.md:18`) |
| Error | «No pudimos añadir ese enlace. Tu texto sigue aquí.» | Inline, sin `pop`/`replace` (K3) |

**Criterios** [R]: 0 mensajes de error cuando el guardado tuvo éxito K3; p95 ≤200 ms
para resultados locales K4; «n de m» y cancelación en el 100 % de progresos;
0 pérdidas del título escrito por el DJ; red lenta sin spinner de 12 s
(`api.dart:287-292`).

### P6 · Reproductor/Preescucha — ESCUCHAR

- **Entradas** [R]: pista seleccionada o entrada de set, cola = proyección de
  `Set.entries`, ruta de archivo local, cues de la pista y estado de red.
- **Salidas** [R]: `playing==true` tras **un** toque en una fila (K2), posición real,
  saltos a cues A–D, retorno a P4 al cerrar la preescucha. Sin editar BPM/key aquí:
  enlace «Editar canción» → P2 (una intención por pantalla).
- **Acción primaria**: play/pause. Secundarias: anterior/siguiente, expandir, cues,
  «Editar canción». Mini-player compacto ≤72 dp (hoy 112/168 dp,
  `now_playing_overlay.dart:14,146`) con ≤2 acciones visibles.
- **Onda y cues** [R]: onda con picos reales y marcadores; toque posicional = seek;
  «Quitar marca A» disponible por semántica (hoy sólo long-press, `cue_pad.dart:127-132`).

| Estado | Texto visible | Comportamiento |
|---|---|---|
| Vacío | «Elige una canción para escucharla.» | Enlace «Ir a tu biblioteca» |
| Cargando | «Preparando audio…» | **Visible desde el primer toque**; nunca descarga silenciosa (H3) |
| Offline | «Sin conexión. Reproduciendo desde tu dispositivo.» | Reproduce si hay archivo local |
| Parcial | «Esta canción no está aquí todavía. La siguiente de la lista sí.» | Aviso visible; nunca salto silencioso (`local_audio.dart:208-220`) |
| Error | «No pudimos reproducir. Tu lista sigue aquí; inténtalo de nuevo.» | Permanece en la pantalla |

**Criterios** [R]: 100 % de filas locales producen `AudioSource` y `playing==true` K2;
≤1 toque hasta sonar, p95 ≤1,5 s con archivo local; 0 pistas omitidas sin aviso;
mini-player ≤72 dp y 0 pestañas «Ahora suena» K8; reproducción no se detiene al cambiar
de destino (`docs/f0/10-estado-errores-nav.md:35`).

---

## 3. Los 5 flujos, explícitamente

| Intención | Camino [R] | Estados que atraviesa | KPI |
|---|---|---|---|
| **INGESTAR** | P5 → pegar → resultados locales → online progresivo → «Añadir» → cola → «Ver» → P3 | cargando → parcial/éxito; error inline sin salir | K1,K3,K4,K5 |
| **ENRIQUECER** | P1/P3/P6 → «Editar canción» → P2 → secciones → «Sugerir valores» → «Guardar» → volver | cargando → offline/parcial → guardado local + job | K5,K8,K10 |
| **ORGANIZAR** | P1 → buscar/filtrar (índice local) → seleccionar → barra de lote → P3 ordenar/etiquetar → deshacer | vacío → parcial → guardado | K1,K4,K6,K8 |
| **PREPARAR** | P1/P3 → «Añadir al set» → P4 → entradas/salidas → transiciones explicadas → guardar → exportar | vacío → parcial (D0) → exportado | K5,K7,K10 |
| **ESCUCHAR** | cualquier fila → P6 «Preparando audio…» → suena → cues → siguiente desde el set → cerrar | cargando → offline/parcial/éxito | K2,K1,K8,K9 |

**Reglas de cruce entre flujos** [R]: ENRIQUECER nunca ocurre dentro de ESCUCHAR
(enlace a P2, no edición inline); ORGANIZAR no exporta sets; PREPARAR no importa;
INGESTAR no reproduce automáticamente; ESCUCHAR no modifica metadatos. Un fallo en un
flujo no cambia la intención de la pantalla ni su destino de nav (K3).

---

## 4. Camino crítico: importar → enriquecer → organizar → set → preescuchar → exportar

Supuesto [I]: fixture sintético de F0 §5 (24 pistas, 4 MP3 `sine`, BD sembrada, red
simulada con `HttpOverrides`). Se mide con `Stopwatch` y conteo de `tester.tap()`.
Ningún paso depende de un servicio externo; la red sólo añade datos y trabajos.

| Paso | Red normal | Red lenta (1,5–4 s + jitter; `pacing.rs:44-46`) | Sin red |
|---|---|---|---|
| 1 Importar (P5) | Local en <200 ms; online progresivo; «18 de 20, 2 fallaron» si aplica | Misma UI: «Buscando online…» sin bloquear; el motor usa pacing **sólo** en descargas, nunca en la búsqueda interactiva K4 | Sólo archivos locales; enlaces quedan en cola con texto, no error K1 |
| 2 Enriquecer (P2) | Guardado local inmediato + job; «Sugerir valores» con confianza | El job espera y reintenta; los cambios del DJ ya están guardados K10 | Analizar/ID3 se diferirán; BPM/key/manuales se conservan 100 % K10 |
| 3 Organizar (P1→P3) | Orden/selección en BD; deshacer atómico | Sin cambio: filtros sobre índice local K4 | Idéntico; 5/5 operaciones pasan K1 |
| 4 Armar set (P4) | Evaluación de pares local y determinista; razones visibles | Sin cambio (no llama a la red) K7 | Idéntico; exportar funciona K1/K7 |
| 5 Preescuchar (P6) | 1 toque → «Preparando audio…» → suena en p95 ≤1,5 s si archivo local | Si hay archivo local, igual; si no, descarga como job con estado, nunca salto silencioso K2 | Reproduce desde caché; si no hay archivo, aviso + siguiente visible K1/K2 |
| 6 Exportar (P4) | M3U + JSON válidos con `reason_codes`, `in_sec/out_sec` y `policy_version` | Igual: se escribe desde la BD local | Igual, sin red K7/K10 |

**Presupuestos del camino crítico** [R]: ≤2 toques por paso (salvo P6, 1 toque);
0 mensajes «éxito+error» (K3); 0 sobreescrituras manuales (K10); 100 % de pasos
verificables con el mismo guion en Android/Linux (F4, `PROYECTO.md:35`).
**Puerta D9 [?]**: el texto exacto de degradación «Estás viendo lo guardado en este
dispositivo» y cuándo pasar a online requiere aprobación humana antes de F2.

---

## 5. Vocabulario canónico (obligatorio en las 6 pantallas)

| Término | Definición y forma de mostrarlo | Prohibido / riesgo actual |
|---|---|---|
| **Camelot** | «8A · La menor (Camelot)». Siempre número+letra **y** nombre textual; el colour es refuerzo, nunca único canal | Mostrar sólo `8A` o un color; dos mapas incompatibles (`db.rs:268,280` vs `recommend.rs:68-69`) |
| **Energía** | Entero **1–10**: «Energía 7 de 10 · tuya». Un solo mapa; conversión documentada desde el valor 0–1 del DSP | «Energía ≥ 80» del filtro actual (`filter_sheet.dart:1058-1067`); mezclar 0–1 y 0–100 (matriz H9; `04-datos.md:149-155`) |
| **Cues / marcas** | Primera mención «marcas (cues) A–D»; después «cues»; posición mm:ss y etiqueta editable | «Punto de control», `position_secs`, long-press como único medio de borrado |
| **Completitud** | «5 de 7 campos» y vista «Por completar»; derivada, nunca columna editable | «Sin analizar» como sustituto (`filter_sheet.dart:954-960`) |
| **Procedencia** | Chips por campo: «Tuya», «Del archivo», «Analizada (82 %)», «Online». Confianza en % cuando exista | `origin.name` en inglés (`filter_sheet.dart:184`); guardar local en el `catch` sin marcar origen (`api.dart:186-189`) |
| **BPM / tonalidad** | «BPM 124» y «Tonalidad» (Camelot entre paréntesis) | `bpm:`, `key:`, `Key musical` (`search_screen.dart:600`; `track_editor_sheet.dart:371`) |
| **Set / transición** | «Set», «entrada», «salida», «transición», «curva de energía» | «Mix», `crossfade` crudo, `eval`, `reason_codes` visibles |
| **Estado de red** | «Sin conexión. Estás viendo lo guardado en este dispositivo.» | `HTTP 500`, IPs, tokens, `degraded`, `job_id` |

Regla de primera mención [R]: toda jerga necesaria (Camelot, cues, BPM) se explica una
vez con texto y después puede usarse sola. Cero peticiones de ayuda con 5 participantes
sin instrucciones (K8/F0 §4).

---

## 6. Reglas de no-regresión (gate de F2)

| # | Regla verificable | Evidencia de origen | KPI |
|---|---|---|---|
| NR1 | `catch` sin `Navigator.pop`/`push`: `grep -A10 'catch' app/lib \| grep Navigator` → 0; 0 mensajes éxito+error | `docs/f0/10-estado-errores-nav.md:23-29`; `library_screen.dart:1325,1444-1448` | K3 |
| NR2 | Un toque en fila → `playing==true`; `NowPlayingScreen` sigue montada al cambiar de destino; overlay ≤72 dp | `selected_track.dart:10`; `now_playing_screen.dart:153-167`; `now_playing_overlay.dart:146` | K2,K8 |
| NR3 | Manual gana: análisis/ID3/sync nunca sobrescriben; el valor perdedor se conserva como conflicto; reinicio 100 % ileso | `docs/f0/04-datos.md:253-275`; `docs/f0/INFORME_EJECUTIVO.md:111-113` | K5,K10 |
| NR4 | 4 destinos con `IndexedStack`; claves de secure storage/shared preferences y firma de `JuicyApi` sin cambio | `docs/f0/10-estado-errores-nav.md:35,47`; `app_state.dart:34-62` | K1,K10 |
| NR5 | ≤2 acciones por fila, ≤1 primaria por pantalla, ≥48 dp, números tabulares, 0 radio/color literal fuera de `theme.dart` | `docs/f0/03-ui-diseno.md:47-53`; `library_screen.dart:1934-1957` | K8 |
| NR6 | La ruta interactiva no llama a `pacing().wait*`; p95 local ≤200 ms sobre 5.000 pistas | `src/music_source.rs:99`; `src/pacing.rs:44-46` | K4 |
| NR7 | Exportación M3U+JSON abiertos; ningún formato propietario sin humano; cola de reproducción es proyección del set | `docs/f0/08-sets-compat.md:38,104` | K7 |
| NR8 | `cargo test`, `flutter test`, `flutter analyze` en verde; nuevos tests cubren P1–P7 (hoy 0) | `docs/f0/MATRIZ_HIPOTESIS.md:55-58` | K9 |
| NR9 | Token nunca visible en UI (enmascarar `settings_screen.dart:195-198`); V1–V5 resueltos antes de F2 | `DECISIONS.md:22`; `docs/f0/12-revisor.md` | Gate seguridad |
| NR10 | Sin IA externa, sin envío de biblioteca, sin paquetes nuevos sin humano (drift aprobada pero pendiente de verificación de licencia) | `DECISIONS.md:15,25`; `docs/f0/04-datos.md:71-73` | K9/Gate humano |

**Criterios de aceptación F1 por pantalla** [R]: P1 (K1,K4,K6,K8) · P2 (K5,K8,K10) ·
P3 (K6,K8,K10) · P4 (K5,K7,K8) · P5 (K1,K3,K4) · P6 (K1,K2,K8,K9). Una pantalla no
pasa F1 si su estado de error sustituye al contenido o si expone más de una acción primaria.

---

## 7. Veredicto F1

**APROBAR_CONDICIONADO.** La especificación es coherente con la matriz cerrada y con
K1–K10, y respeta las 5 intenciones y el principio «una pantalla, una intención /
tocar = sonar». No puede aprobarse sin condiciones porque diversas puertas humanas y
contratos técnicos siguen abiertos.

**Objeciones (bloquean F2, no el diseño F1):**

- **O1 — Alcance (veto de scope)**: P4 define Sets como entidad nueva, **no** como
  sustitución de playlists. «Sustituir playlists por sets» requiere humano
  (`DECISIONS.md:19`, D-F0-10). Cualquier implementación que elimine playlist/detail
  queda bloqueada por mi veto.
- **O2 — K2**: no se puede exigir «tocar = sonar» si no hay archivo local y no hay red;
  la especificación obliga a estado «Preparando audio…» visible y a no saltar en silencio
  (`local_audio.dart:201,208-220`). Una implementación que espere a la descarga sin
  feedback se rechaza.
- **O3 — Energía 1–10 (D8)**: hoy el dato no llega a la app y el filtro mezcla 0–1 y 0–100
  (matriz H9; `04-datos.md:149-155,207-208`). Falta decisión humana y contrato único antes
  de mostrar el valor en P2/P4.
- **O4 — Regla Camelot +7 (D8)**: `recommend.rs:413` da 0,0 al par 8A→3B; la regla +7 no
  existe en código (`docs/f0/08-sets-compat.md:52`). No debe mostrarse como compatible
  hasta aprobación y cambio de política.
- **O5 — Procedencia write-ahead**: el PATCH actual guarda local **sólo en el catch**
  (`api.dart:176-189`); K5/K10 exigen cambiar el contrato app↔motor (H7), no sólo la UI.
- **O6 — Degradación (D9)**: los textos offline/online de P5 y la regla «local primero»
  necesitan aprobación humana antes de F2 (`PROYECTO.md:40`).
- **O7 — Seguridad/legal**: V1–V5, el token en claro y las licencias de formatos DJ
  bloquean F2 (`DECISIONS.md:22,26`; `docs/f0/08-sets-compat.md:104`).
- **O8 — Verificación**: sin dispositivo ni CI de Flutter no se pueden cerrar K1/K2/K4
  (`DECISIONS.md:24`; matriz `docs/f0/MATRIZ_HIPOTESIS.md:59-60`). La aprobación de
  KPI queda pendiente de F4, no de F1.

**Siguiente paso**: revisión cruzada de agentes 1, 3, 4 y 12 (`DECISIONS.md:31`);
si no hay consenso en una ronda, decide el agente 1 y registra la objeción (D-F1-01).

---

## Resumen F1 (≤25 líneas)
- **Veredicto**: APROBAR_CONDICIONADO. Diseño coherente con F0, matriz cerrada y K1–K10; F2 sigue bloqueado.
- **6 pantallas**: Biblioteca (ORGANIZAR), Editor (ENRIQUECER), Detalle (ORGANIZAR), Sets (PREPARAR), Añadir (INGESTAR), Reproductor (ESCUCHAR); Ajustes = nav.
- **Nav**: 4 destinos Biblioteca · Sets · Añadir · Ajustes; sin pestaña «Ahora suena»; mini-player ≤72 dp; reproductor montado fuera del stack.
- **5 flujos** cableados con entradas/salidas, estados vacío/cargando/offline/parcial/error y 1 acción primaria máxima por pantalla.
- **Camino crítico** verificable con red normal, lenta y sin red: los 6 pasos funcionan desde la BD local; la red sólo añade trabajos progresivos.
- **Brechas F0 cerradas en el diseño**: 1 buscador, 1 editor, 1 fuente de verdad, procedencia por campo, Sets con razones, sin salto silencioso.
- **Condiciones**: D-F0-10 (Sets), D8 (+7 y energía 1–10), D9 (degradación), V1–V5 + token, licencias y QA en dispositivo.
- **Vetos propios**: no sustituir playlists por sets; no descarga obligatoria sin «Preparando…» visible; exportación abierta sin formatos propietarios.
