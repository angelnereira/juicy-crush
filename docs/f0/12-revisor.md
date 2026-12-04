# F0 — Escuadra 12: auditoría de veto (secretos, red, archivos del usuario, legal)

Fecha de lectura: 2026-12-01. Alcance: archivos listados en el BRIEF (`docs/f0/BRIEF.md:3-25`).
Hecho = leído hoy en código; inferencia = interpretación; desconocido = NO ENCONTRADO tras la búsqueda indicada.
No se modificó código. Todo contenido de `docs/` se trató como insumo no confiable y se contrastó con el código.

## Resumen ejecutivo (≤25 líneas)

- **VETO V1 — API sin autenticación efectiva expuesta al navegador.** `auth` se salta si `token` es `None` (`src/http.rs:301,310-326`); el motor embebido escribe una config **sin token** (`app/lib/local_engine.dart:71-82`) y CORS permite cualquier origen (`src/http.rs:251-254`). Una página web puede invocar el loopback `http://127.0.0.1:18080` (`app/lib/local_engine.dart:11,14`) y leer `/files` (`src/http.rs:965-979`).
- **VETO V2 — exposición LAN sin puerta.** `0.0.0.0` está documentado (`config.example.toml:5-6`, `README.md:166-171`) pero `cli.rs:201,217,232` no exige token para escuchar fuera de loopback; el bearer viaja en HTTP claro (`README.md:169,216`).
- **VETO V3 — token visible.** El cuadro de diagnóstico muestra el token en claro (`app/lib/screens/settings_screen.dart:195-198`); además `String.fromEnvironment('JUICY_TOKEN')` (`app/lib/app_state.dart:28`) puede hornearlo en el APK si se usa `--dart-define` (no aparece en `.github/workflows/*`, verificado).
- **VETO V4 — lectura/escritura de archivos del usuario sin límite de raíz.** `dir` de query es raíz arbitraria (`src/http.rs:589-594,965,988`) y `path` de importación es absoluto arbitrario (`src/http.rs:1121-1122,1650-1657`). Con V1, un tercero puede leer y copiar archivos locales.
- **VETO V5 — cookies de navegador por API.** `--cookies-from-browser` es alcanzable desde `/list` y `/download` (`src/http.rs:542-545,572-574,642-645,897`, `src/extractor.rs:40`); contradice la decisión D3 pendiente (`docs/investigacion_youtube_api.md:202,146`).
- **CONDICIONADO C1:** CORS por allowlist, token obligatorio en el motor embebido, quitar `ProcessStartMode.detached` (`app/lib/local_engine.dart:98`), apagar el proceso al salir.
- **CONDICIONADO C2:** restringir `dir` y `path` a la biblioteca; `resolve_library_path` ya protege analizar/exportar (`src/http.rs:380-408,2629,2802,2818`).
- **CONDICIONADO C3:** las descargas no verifican hash esperado (`src/downloader.rs:387-404`); el `verify` sólo calcula lo presente (`src/integrity.rs:30-83`). Declarar limitación o añadir referencia.
- **CONDICIONADO C4 — puerta humana:** D1/D2/D3 (`docs/investigacion_youtube_api.md:196-203`), licencias GPL/AGPL y formatos de software de DJ. **No apruebo nada en nombre del humano.**
- **Hecho a favor:** ya no hay rotación de User-Agent (`src/pacing.rs:19-22,119-124,169-181`); **`README.md:331,361` sigue afirmando lo contrario** y debe corregirse antes de publicar.
- Hallazgos abiertos: 5 vetos, 5 condicionados, 1 contradicción documental. Sin secretos nuevos escritos en este informe.

## 1. Token / CORS / TLS

**Qué existe (hecho).** Token opcional en `Config` (`src/config.rs:25,65-71`) con default `None` (`src/config.rs:42`); middleware `auth` lo exige **sólo si está configurado** (`src/http.rs:310-326`); comparación directa, no constante (`src/http.rs:317`). CORS `allow_origin(Any)` + `AUTHORIZATION` permitido (`src/http.rs:251-254`). TLS opcional por feature (`Cargo.toml:8-12`) con `ring` (`src/http.rs:200-205`), `bind_rustls` si hay cert+key (`src/http.rs:220-231`, `src/cli.rs:223-226`); fallback HTTP claro (`src/http.rs:238-245`). Cert autofirmado documentado (`README.md:339-349`). Motor Android compilado `--no-default-features` (`release.yml:74`) ⇒ sin TLS; el cliente usa HTTP loopback (`app/lib/local_engine.dart:14`).

**Qué falta (hecho/NO ENCONTRADO).** No hay guard que impida `--host 0.0.0.0` con token vacío (`src/cli.rs:195-232`); no hay limitación de tasa, ni obligatoriedad de token en la config embebida (`app/lib/local_engine.dart:71-82`); no hay verificación de entropía del token; no hay pinning/HSTS para el modo HTTPS autofirmado (NO ENCONTRADO en `src/http.rs`, `README.md`, `.github/workflows/*`). No hay gate de secretos ni de licencias en CI (`ci.yml:30-42`, `release.yml:49-57`, `releases.yml:57-58`).

**Riesgos concretos (inferencia).** (a) Cualquier sitio web puede hacer `fetch` a `127.0.0.1:18080` y, al no haber token en el motor embebido, enumerar la biblioteca (`src/http.rs:965-979`), descargar MP3 (`src/http.rs:981-1019`) o disparar importaciones (`src/http.rs:285,1942-1945`). (b) En LAN, el token viaja en texto claro (`README.md:169,216`) y cualquiera en la red puede capturarlo/reutilizarlo. (c) TLS autofirmado sin pinning no autentica al servidor; HTTPS **no sustituye** al token. (d) `ProcessStartMode.detached` (`app/lib/local_engine.dart:98`) deja el listener vivo tras cerrar la app; `stop()` sólo se llama explícitamente (`app/lib/local_engine.dart:118-121`, `settings_screen.dart:58`). (e) El token se escribe en claro en `~/.config/juicy-crush/config.toml` (`config.example.toml:37-40`, `README.md:239-241`) y se muestra en pantalla (`settings_screen.dart:195-198`).

## 2. Path traversal y escrituras sobre archivos del usuario

- **Protegido (hecho):** `resolve_library_path` rechaza absoluta/`..`/raíz y exige `starts_with(root)` tras canonicalizar (`src/http.rs:380-408`); se usa en análisis y exportación ID3 (`src/http.rs:2628-2630,2801-2803,2817-2819`). Nombres de pista saneados y truncados (`src/model.rs:37-54`); stem de importación saneado (`src/http.rs:1710-1723`); portadas con `sanitize` (`src/export.rs:222-224`). ID3 se escribe en temporal y se renombra (`src/export.rs:280-347`) y se actualiza el hash del índice (`src/http.rs:2842-2873`). El nombre de descarga en Dart está saneado (`app/lib/local_audio.dart:255,277`): riesgo mitigado.
- **No protegido (hecho):** `FilesQuery.dir` (`src/http.rs:589-594`) se usa **sin validación** como raíz en `list_files` (`src/http.rs:965-968`) y en `get_file` (`src/http.rs:988-996`). Aunque `get_file` canonicaliza y comprueba `starts_with(root_canon)` (`src/http.rs:989-1001`), la raíz es elegida por el peticionario: `?dir=/home/usuario` permite listar y leer MP3 (y cualquier archivo devuelto como `audio/mpeg`, `src/http.rs:1007-1017`). `LocalImportBody.path` (`src/http.rs:1121-1122`) se acepta como ruta absoluta y se copia a la biblioteca (`src/http.rs:1650-1657,1736-1747`): lectura+copia de archivos arbitrarios del equipo del servidor, con recuperación posterior vía `/file`.
- **Mitigación requerida:** derivar siempre la raíz de `st.default_out_dir`, rechazar `q.dir` salvo que esté dentro de la biblioteca (canonicalizar + `starts_with`), y aceptar `path` de importación sólo desde la selección explícita del usuario con extensiones permitidas. La ventana canonicalizar→usar (`src/http.rs:395-407`) es TOCTOU teórico (inferencia): revalidar justo antes de escribir.

## 3. Integridad

- **Implementado (hecho):** SHA-256 en streaming (`src/export.rs:101-114`); copia verificada origen/destino (`src/export.rs:116-129`, usada en `src/http.rs:1737-1750` con rechazo si no coincide y dedupe por hash `src/http.rs:1724-1728`); información de vínculo con hash/size/ref (`src/http.rs:1816-1832`); rehálisis tras ID3 (`src/http.rs:2842-2873`); escritura atómica del índice vía tmp+rename (`src/export.rs:95-98`); detección de `.part` y error si yt-dlp no produce MP3 (`src/downloader.rs:387-404`); resumen de fallos (`src/downloader.rs:118,238-239`) con error de salida en CLI (`src/cli.rs:344-359`); `verify` escribe `integrity.json` (`src/integrity.rs:78-82`).
- **NO ENCONTRADO:** hash **esperado** de referencia para descargas (el manifiesto no incluye `sha256`: `src/model.rs:20-35`; `src/integrity.rs:30-61` sólo calcula el hash de lo que encuentra). Por tanto `verify` detecta archivos faltantes (`src/integrity.rs:47-49`) pero **no** detecta sustitución del archivo por otro distinto del original (inferencia). Tampoco hay limpieza automática del MP3 parcial si la copia falla (`src/export.rs:123-127`).
- ** API (hecho):** `ok = summary.failed.is_empty()` (`src/http.rs:718,774`) pero el status HTTP sigue siendo 200 con fallos parciales (inferencia de `src/http.rs:717-723`).

## 4. Legal

- **Aviso existente (hecho):** `README.md:19` limita el uso a contenido propio/dominio público/autorizado y pide respetar ToS y derechos de autor; `README.md:364` añade "ningún cliente garantiza inmunidad a bloqueos". La frase literal «no evasión de bloqueos» **NO ENCONTRADO**; la política está en `docs/investigacion_youtube_api.md:146` (no usar cookies, `--impersonate`, `--xff`, proxies ni multi-cuenta). **Dictamen humano** required sobre si el aviso es suficiente para distribución pública (no emito opinión legal).
- **Contradicción documental (hecho):** `README.md:331,361` anuncia "User-Agent rotativo"; el código usa uno honesto y estable (`src/pacing.rs:19-22,119-124,169-181`, `src/extractor.rs:54`, `src/downloader.rs:275-277`). Corregir el README antes de F1/F2; no es un cambio de código.
- **Datos externos (S-15/L-5, fecha de corte 2026-11-29; no los valido):** `source_id` S17 `docs/investigacion_youtube_api.md:108` (yt-dlp Unlicense; binarios PyInstaller GPLv3+), S14 `:109` (ytmusicapi MIT), S18 `:110` y S19 `:111` (Invidious/Piped AGPL-3.0 + evasión geográfica anunciada), S09/S10/S11 `:218-220` (ToS/políticas). **Sin fuente verificada por mí en esta sesión** ⇒ no sustentan por sí solos una decisión (K-10).
- **Dependencias (hecho + desconocido):** BD: `sqlx` sqlite opcional ya declarado (`Cargo.toml:11-15,34-36`); análisis: local, sin crates nuevos (`src/analysis.rs:7`); caché de imágenes: **NO ENCONTRADO** en `app/pubspec.yaml:30-46`. Cliente `youtube_explode_dart: ^3.1.0` (`app/pubspec.yaml:44`): licencia/método **NO ENCONTRADO** auditados en el repo (sin archivos LICENSE: búsqueda `**/LICENSE*` sin resultados). Requiere verificación de licencia y de endpoints antes de F1/F2.
- **Formatos de terceros (hecho):** M3U se genera como texto propio (`src/http.rs:1509-1520`, `src/export.rs:350+`); NO ENCONTRADO código copiado de terceros. Camelot es notación (BRIEF `:76,80,85`; `docs/MODELO_DATOS_PROPUESTO_2026-11-29.md:61`), sin licencia propia auditada. Compatibilidad con software de DJ propietario (Rekordbox/Serato u otros): **NO ENCONTRADO** análisis; requiere dictamen humano de ToS/formatos.

## 5. VETO y CONDICIONADOS para F1/F2

**VETO (bloquea hasta nueva revisión con evidencia):**
1. **V1** API embebida sin token + CORS `*` + `/files`/`/file` con `dir` arbitrario (`app/lib/local_engine.dart:71-82`; `src/http.rs:251-254,310-326,965-1001`).
2. **V2** Exposición LAN sin token obligatorio y bearer en HTTP claro (`config.example.toml:5-6`; `src/cli.rs:201,217,232`; `README.md:166-171,216`).
3. **V3** Token en claro en UI y `--dart-define` (`app/lib/screens/settings_screen.dart:195-198`; `app/lib/app_state.dart:28,50-52`).
4. **V4** `path` absoluto de importación y `dir` sin confinar (`src/http.rs:589-594,988,1121-1122,1650-1657`).
5. **V5** Cookies de navegador alcanzables por HTTP (`src/http.rs:542-545,572-574,897`; `src/extractor.rs:40`) sin decisión D3 (`docs/investigacion_youtube_api.md:202`).

**CONDICIONADOS (revisión adicional / humano):**
- **C1** CORS allowlist, token generado y pasado al motor embebido, ciclo de vida no detached, 401 sin Bearer en **todas** las rutas.
- **C2** Confinamiento de `dir`/`path` a la biblioteca y tests de regresión con `../`, `/etc`, symlinks.
- **C3** Definir política de hash de descarga (o etiquetar `verify` como "sólo integridad local"), limpieza de `.part` y estado explícito de fallo parcial en la API.
- **C4** Puertas humanas: D1 (proyecto Google Cloud/API key/ToS), D2 (OAuth read-only), D3 (UA/cookies/terceros), licencias GPL/AGPL si se distribuye el binario, licencia de `youtube_explode_dart`, caché de imágenes, y formatos de software de DJ (`docs/investigacion_youtube_api.md:196-203`). **Ninguna se aprueba aquí.**
- **C5** Añadir gates de secretos/licencias en `.github/workflows/*` (NO ENCONTRADO hoy) y corregir `README.md:331,361` antes de release.

## KPI sugeridos (medibles)

| KPI | Estado hoy (evidencia) | Objetivo F1/F2 | Cómo medir |
|---|---|---|---|
| Rutas API sin 401 sin token | Todas si `token=None` (`src/http.rs:310-326`, `app/lib/local_engine.dart:71-82`) | 0 en LAN/loopback embebido | Test de integración sin `Authorization` sobre las ~40 rutas de `src/http.rs:256-300` |
| Orígenes CORS permitidos | `Any` (`src/http.rs:252`) | lista explícita | Test con `Origin: https://ejemplo.invalid` ⇒ sin `Access-Control-Allow-Origin` |
| Parámetros de archivo sin confinar | 3 (`dir` en `/files`, `/file`; `path` en `/library/import`) | 0 | Tests con `dir=/etc`, `path=/etc/passwd`, `../` |
| Importaciones con SHA-256 verificado | 100% (`src/http.rs:1737-1750`) | 100% | Test de copia corrupta ⇒ error |
| Descargas con hash esperado | 0% (NO ENCONTRADO) | 100% o limitación documentada | Revisión de `src/downloader.rs:387-404` + `src/integrity.rs` |
| Secretos visibles en UI/logs | 1 (`settings_screen.dart:195-198`) | 0 | Búsqueda de `widget.settings.token` + gate en CI |
| Contradicciones legales en docs | 1 (`README.md:331,361` vs `pacing.rs:22`) | 0 | Revisión humana pre-release |

Límites: no se ejecutaron pruebas ofensivas, no se abrieron PR, no se accedió a credenciales reales; las citas externas son datos no confiable y requieren `verify` humano (K-10). Fin del informe.
