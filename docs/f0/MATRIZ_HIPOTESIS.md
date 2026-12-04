# Matriz de consolidación F0 — H1–H9 y P1–P7

Estado: **CERRADO** (12/12 informes recibidos; discrepancias resueltas por el
integrador el 2026-12-01). Todo lo marcado tiene evidencia `archivo:línea`
verificada por el integrador.

## Resolución de discrepancias

1. **H2**: la selección manual de fuente es real (`filter_sheet.dart:705-762`,
   `search_screen.dart:615-621`), pero «YouTube Music» **no existe como modo**:
   sólo texto de estado vacío (`search_screen.dart:672`) y textos de importación
   (`home_screen.dart:42,107`). Veredicto final: **PARCIAL** (P2 confirmada,
   H2 en su forma literal refutada).
2. **H9 / completitud**: el agente 1 citó `filter_sheet.dart:64,1018,1058`;
   verificación directa muestra `:1018 = 'Key'`, `:1058 = 'Energía mínima'`.
   **No hay filtro ni vista «Por completar»**. Veredicto final: completitud
   AUSENTE.

| ID | Hipótesis / problema | Veredicto F0 | Evidencia clave | Dueño |
|----|----------------------|--------------|-----------------|-------|
| H1 | pacing.rs aplica 1,5–4 s + jitter a búsqueda interactiva | **CONFIRMADA (sólo rama online)** | `music_source.rs:99` + `pacing.rs:44-47`; «Mi biblioteca» NO usa pacing (`search_screen.dart:143` → `api.dart:324-349`); descargas comparten la misma config (`downloader.rs:341`) | 1, 7, 11 |
| H2 | «YouTube Music» es modo opcional dentro de Buscar | **PARCIAL (literal refutada)** | Selección manual de fuente SÍ (`filter_sheet.dart:705-762`); «YouTube Music» sólo texto de estado vacío (`search_screen.dart:672`), proveedor real `ytsearch12:` (`music_source.rs:95`) | 1, 2, 7, 11 |
| H3 | Play descarga MP3 antes de sonar, sin estado visible | **CONFIRMADA** | `local_audio.dart:201` (descarga) vs `:224-235` (play); sin «preparando» en `main.dart:182-188` | 6, 9 |
| H4 | Error SSE/timeout tras guardar + pop/replace en catch | **PARCIAL** | Error tras persistir SÍ (`library_screen.dart:913-917,988-999`); **pop/replace en catch REFUTADO** (`app/lib/**` sin `pushReplacement`) | 6, 10 |
| H5 | Búsqueda de «Mi biblioteca» depende del servidor | **CONFIRMADA** (QA) | `api.dart:324-348` + `local_library.dart:7-23`, servidor-first sin índice | 7, 11 |
| H6 | Tres vías a YouTube; definir principal y respaldos | **CONFIRMADA** (QA)/PARCIAL diseño | Orden real: API local/LAN → `youtube_explode_dart` de respaldo (`local_audio.dart:264-306`); binario embebido = motor Rust (`local_engine.dart:20-22,49-99`) | 1, 6, 11 |
| H7 | Metadata editada vía PATCH; dónde se guarda realmente | **CONFIRMADA (matizada)** | PATCH `api.dart:177-181` → `state.json` `http.rs:1381-1406`; app guarda local **sólo en el catch** (`api.dart:186-189`) vía SharedPreferences; sin escritura local instantánea ni sidecar automático | 4, 11 |
| H8 | Sin BD local ni índice en la app | **CONFIRMADA (matizada)** | `pubspec.yaml:30-45` sin BD; SQLite en Rust es espejo `shadow` (`0001_init.up.sql:243-255`) no abierto en `serve`; FTS5 sin consumidor (`/search` escanea snapshot `http.rs:2247-2288`) | 4, 11 |
| H9 | Sin edición por lotes / filtros DJ / completitud | **PARCIAL (sub-claims refutados)** | Filtros BPM/key/energía/tags/presets SÍ existen (`filter_sheet.dart:993-1109,507-603`); NO: género, orden armónico, playlists inteligentes, lotes, vista «Por completar» (verificado: `:1018='Key'`, `:1058='Energía mínima'`). Filtro de energía inoperante (`track['energy']` nunca se emite, `http.rs:1144-1166`) | 1, 4, 7, 11 |
| P1 | Búsqueda lenta con errores | **CONFIRMADA** | `music_source.rs:99` + `pacing.rs:44-47`; reintento manual | 7, 11 |
| P2 | Usuario elige fuente a mano | **CONFIRMADA** | chip «Buscar en» manual | 2, 7, 11 |
| P3 | Tocar canción no reproduce | **CONFIRMADA** | `library_screen.dart:2041` → `selected_track.dart:10` → `now_playing_screen.dart:375-390` **no reproduce**; requiere 2º toque (`main.dart:202-209`) | 9 |
| P4 | Falso error al importar + expulsión | **PARCIAL** | Error tras guardar SÍ (`home_screen.dart:162-166,185`); expulsión por sustitución del cuerpo (`library_screen.dart:865-872,2253-2260`), no por navegación; ruta SSE activa huérfana (`home_screen.dart:185`) | 6, 10, 11 |

**Nota 6/10 (colas):** hay progreso (`downloader.rs:77-86,166-220`) y dedupe
(`extractor.rs:221-231`), pero cancelación parcial (endpoint `http.rs:2527-2540`
no consultado por `download_all`) y sin reanudación (`retry` recrea el job,
`http.rs:2508-2524`). Aplicar a F2-(b).

## Vetos del revisor (agente 12) — bloquean F2 hasta resolución

- **V1** API embebida sin token (`local_engine.dart:71-82`, `http.rs:301,310-326`) + CORS `Any` (`http.rs:251-254`) ⇒ cualquier web puede llamar al loopback.
- **V2** LAN `0.0.0.0` documentada sin puerta de token (`config.example.toml:5-6`, `cli.rs:201,217,232`).
- **V3** token visible en UI (`settings_screen.dart:195-198`) y horneable (`app_state.dart:28,50-52`).
- **V4** `dir`/`path` sin confinar (`http.rs:589-594,965,988,1121-1122,1650-1657`).
- **V5** cookies de navegador por API (`http.rs:542-545,572-574,897`).
- **Condicionados:** descargas sin hash esperado (`downloader.rs:387-404`, `integrity.rs:30-83`), licencias GPL/AGPL, formatos DJ y aviso legal (`README.md:19,364`); README desactualizado sobre rotación de UA (`README.md:331,361` vs `pacing.rs:19-22`).
- **Refutado:** ya no hay rotación de User-Agent. **Desconocido:** licencia de `youtube_explode_dart`, caché de imágenes, frase literal de no evasión.
| P5 | Buscar → metadata → reproducir falla | **CONFIRMADA** | `api.dart:351` (`tags()` sin fallback) dentro de `search_screen.dart:143-155`; play de 2º toque `search_screen.dart:521-525` | 9, 2 |
| P6 | UI saturada | **CONFIRMADA** | filas hasta 5 controles (`library_screen.dart:1927-1957,2038-2059`), mini-player 112/168 dp (`now_playing_overlay.dart:14,146`), doble editor BPM/key (`library_screen.dart:1481` + `now_playing_screen.dart:619`), jerga `bpm: key:` (`search_screen.dart:600`) | 3, 11 |
| P7 | App se presenta como reproductor, no biblioteca DJ | **CONFIRMADA** | tab «Ahora suena» (`main.dart:250-271`), sin Sets/Añadir | 2, 3, 11 |

## Verificación de línea base (QA, ejecutado 2026-12-01)

- `cargo check`: OK · `cargo test`: 51 + 4 OK, 0 fallos.
- `flutter analyze`: «No issues found!» · `flutter test`: 10/10 OK.
- **Ningún test cubre P1–P7.** CI (`ci.yml:30-42`) sólo ejecuta Rust en PR;
  Flutter se verifica tarde en `release.yml:49-57`.
- Bloqueos humanos: facturación GitHub Actions, `gh auth login` + push del tag,
  y conectar el Pixel (`adb devices` vacío) para QA en dispositivo/modo avión.

## Adelanto del agente 8 (sets, no cubre hipótesis)

- NO ENCONTRADA entidad «Set» (`app/lib/models.dart`, `app/lib/app_state.dart`,
  `src/model.rs`, `src/store.rs`, rutas `/sets`).
- La app **no consume** las recomendaciones del motor (`api.dart` sin método
  `recommend`); `src/recommend.rs:197-387` existe pero está desconectado.
- Cola de reproducción efímera (`now_playing_screen.dart:180-183,290-311`).
- Humano: fijar regla Camelot +7 y escala de energía (ver `PROYECTO.md:40`).
