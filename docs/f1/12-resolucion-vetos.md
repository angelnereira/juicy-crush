# F1 — Resolución concreta de vetos V1–V5, licencias y veredicto

Fecha: 2026-12-01. Autor: agente 12 (seguridad). Entrada: `docs/f0/12-revisor.md` y `DECISIONS.md:15,22-25,31-32`. **Sin cambios de código**; este documento es diseño/contrato para F2.

## Resumen ejecutivo (≤25 líneas)

- **Veredicto F1: `APROBAR_CONDICIONADO`.** Acepto F1 como diseño **si y sólo si** los contratos siguientes se incorporan tal cual a los ADR/contratos de F1 y se verifican en F2. No apruebo código ni ejecución.
- **V1 (API embebida sin token + CORS `Any`): LEVANTADO EN DISEÑO.** Token aleatorio por arranque, pasado por stdin/FD, CORS eliminado en modo nativo y allowlist estricta si hay UI web; Host/Origin verificados. Gate G1.
- **V2 (LAN sin puerta): LEVANTADO EN DISEÑO.** `host != loopback` ⇒ exige token + TLS, fallo en arranque si falta; pin de certificado en el cliente; `0.0.0.0` nunca por defecto. Gate G2.
- **V3 (token visible): LEVANTADO EN DISEÑO.** Sin token en UI (`settings_screen.dart:195-198`), sin `--dart-define` (`app_state.dart:28`), sin logs ni `job.request` (`http.rs:726-729,2508-2523`); únicamente `FlutterSecureStorage`. Gate G3.
- **V4 (rutas sin confinar): LEVANTADO EN DISEÑO.** `dir` eliminado como raíz arbitraria (`http.rs:589-594,965,988`) y sustituido por `library_root` + capabilities de importación. Gate G4.
- **V5 (cookies por API): LEVANTADO EN DISEÑO.** `cookies`/`cookies_from_browser` salen de los DTO HTTP (`http.rs:542-545,572-574,897`); quedan sólo en CLI con consentimiento y sin logs. Gate G5.
- **Licencias:** drift 2.35.4 = MIT verificado en pub.dev (sha256 `3eafa443…853d4`, `PUB-DRIFT-2354`); paquete de caché de imágenes **NO ENCONTRADO** en el repo, evaluo el candidato canónico `cached_network_image` 4.0.7 = MIT (`0cb71977…3a9`, `PUB-CNI-407`).
- **Siguen BLOQUEANDO F2:** G1–G5 hasta prueba en código; D1/D2/D3, D-F0-16, licencias GPL/AGPL y formatos de DJ requieren **humano** (`DECISIONS.md:24-25`, `docs/investigacion_youtube_api.md:196-203`).
- Si los agentes 1–4 rechazan alguno de estos contratos, mi veredicto pasa a `RECHAZAR` y vuelve a auditarse.

## 1. Resolución concreta de V1–V5

### V1 — Autenticación de loopback y CORS

**Diseño (contrato obligatorio para F2).**
1. `AppState.token` deja de ser opcional en la práctica: todo arranque `serve` exige un token de ≥256 bits generado por `Random.secure()` (Dart) o RNG del SO (Rust). El motor embebido lo recibe **por stdin/FD 3** (`--token-from-stdin`), nunca por variable de entorno, argumento de CLI ni archivo de config legible (`app/lib/local_engine.dart:71-82,89-99`; `src/config.rs:25,65-71`). La config escrita por la app queda sin campo `token`.
2. La app guarda el token únicamente en `FlutterSecureStorage` (`app/lib/app_state.dart:8,56-62`) y lo envía como `Authorization: Bearer …` (`app/lib/api.dart:24-27,479-481`). Nunca en URL, nunca en whitepages.
3. Middleware `auth` (`src/http.rs:310-326`): comparación en tiempo constante; 401 para **todas** las rutas sin token, incluido `/health` y SSE; sin modo "token opcional" salvo un flag explícito de desarrollo `--allow-anonymous-loopback` que queda prohibido en builds release.
4. CORS: eliminar `CorsLayer`/`allow_origin(Any)` (`src/http.rs:38,251-254,302`). Cliente nativo no necesita CORS. Si se habilita una UI web, allowlist exacta desde `JUICE_CORS_ORIGINS` (orígenes `http://127.0.0.1:18080`, `http://localhost:18080`), sin `*`, sin credenciales, y verificación de `Host` + `Origin` en cada request para mitigar DNS rebinding.
5. Ciclo de vida: quitar `ProcessStartMode.detached` (`app/lib/local_engine.dart:98`); detener el motor al cerrar/pausar la app (`app/lib/local_engine.dart:118-121`, `settings_screen.dart:58`).
6. **Gate G1 (F2):** tests de integración: sin Bearer ⇒ 401 en las ~40 rutas de `src/http.rs:256-300`; `Origin: https://mal.example` ⇒ sin `Access-Control-Allow-Origin`; token no aparece en config, `ps`, logs ni artifacts.

### V2 — Exposición LAN

**Diseño.** `serve` valida la dirección de escucha antes de bind (`src/cli.rs:195-232`, `src/http.rs:207-245`): si `host` no es `127.0.0.1`/`::1`, exige (a) token seguro y (b) TLS con cert+key válidos (`src/http.rs:220-231`); si falta cualquiera, `bail!` en arranque. El default permanece `127.0.0.1` (`src/config.rs:31`, `config.example.toml:6`), sin `0.0.0.0` automático ni descubrimiento mDNS.
El cliente Android/Dart debe verificar huella del certificado (SHA-256 del SPKI) guardada en `FlutterSecureStorage`; prohibido `dangerAcceptInvalidCerts`/`badCertificateCallback => true`. El bearer viaja **sólo por TLS**; se rota al reiniciar el motor y se revoca al cambiar de red o cerrar sesión. `/health` deja de devolver rutas absolutas del servidor (`src/http.rs:600-615`). Añadir limitación de tasa por IP y no registrar `Authorization`. Actualizar `README.md:166-171,216` para indicar HTTPS + pin, no HTTP claro.
**Gate G2:** test `serve --host 0.0.0.0` sin token o sin TLS ⇒ error de arranque; test de cliente con certificado distinto ⇒ fallo de conexión; revisión de `README.md` sin recomendaciones de HTTP LAN.

### V3 — Política de secretos

**Diseño.** (a) `settings_screen.dart:195-198`: sustituir la fila "Token" por estado enmascarado (`configurado: sí/no`) y nunca renderizar el valor; el botón de copiar diagnóstico no incluye token. (b) Eliminar `String.fromEnvironment('JUICY_TOKEN')` y la persistencia derivada (`app_state.dart:27-52`): ningún `--dart-define` con secretos en `release.yml:57,97` ni en locales. (c) `Config.token` queda deprecado; si se usa en CLI, el archivo debe crearse con permisos `0600` y estar fuera del repo; se prefiere stdin/FD. (d) Redactar `Authorization`, `cookie`, `Set-Cookie`, `token`, rutas y claves en cualquier log/error: `ApiError::from(anyhow::Error)` (`src/http.rs:337-353`) no debe devolver texto sin filtrar. (e) `JobManager.create` guarda el body completo (`src/http.rs:726-729`) y `GET /jobs/{id}` lo expone: almacenar **sólo campos allowlist** (`urls`, `out_dir`, `quality`, `jobs`, `wait`) y descartar `cookies`, `cookies_from_browser`, `token` y rutas de archivo de origen; `retry_job` (`src/http.rs:2508-2523`) reconstruye desde ese subset. (f) Rotación: nuevo token por arranque; borrado del secure storage al logout; si hay sospecha, rotar e invalidar sesiones.
**Gate G3:** CI con escaneo de secretos (gitleaks/trufflehog o equivalente); aserciones de test que `widget.settings.token`, `JUICY_TOKEN` y `Authorization` no aparezcan en logs/UI; inspección de `Job.request` sin campos sensibles.

### V4 — Confinamiento de rutas y archivos del usuario

**Diseño.** Definir `library_root` = `canonicalize(st.default_out_dir)` resuelto al arrancar (fail si no existe). Un único helper `safe_path(root, rel, allow_create)` aplica: rechazar absoluta/`ParentDir`/`RootDir`, canonicalizar, exigir `starts_with(library_root)`, revalidar justo antes de escribir (TOCTOU en `src/http.rs:395-407`). Aplicarlo a:
- `GET /files` (`src/http.rs:965-979`): eliminar `dir` como raíz; si se conserva por compatibilidad, es **subruta relativa** bajo `library_root` y se canonicaliza. Prohibido `?dir=/home/...`.
- `GET /file` (`src/http.rs:981-1019`): la raíz sale de `AppState`, nunca de `Query.dir` (`:988`); canonicalizar target y root, `starts_with`, 403 si sale; el `Content-Disposition` mantiene saneado el nombre (`:1014`).
- `POST /library/import` (`src/http.rs:1121-1122,1612-1657`): sustituir `path` libre por `grant_id`. El usuario selecciona el archivo en la app; el backend emite un grant de un solo uso con la ruta canonicalizada, extensión allowlist (`.mp3` por defecto) y TTL corto. El endpoint consume el grant y copia con `copy_verified` (`src/export.rs:116-129`); sin grant ⇒ 400. Para CLI local, un comando `grant` equivalente, nunca una ruta remota arbitraria.
- Escrituras ID3/sidecars/playlist: ya usan rutas relativas saneadas (`src/model.rs:37-54`, `src/export.rs:280-347,351-365`); mantenerlas y añadir la revalidación. La modificación del MP3 del usuario sigue siendo explícita y atómica; nunca se escribe sobre el original sin temporal+rename.
**Gate G4:** tests con `dir=/etc`, `path=../../etc/passwd`, importación con ruta absoluta sin grant, symlink que escapa de `library_root` ⇒ 400/403 y **cero bytes** leídos fuera de la biblioteca; grant de un solo uso.

### V5 — Cookies

**Diseño.** Retirar `cookies` y `cookies_from_browser` de `ListBody`/`DownloadBody` y de `build_download_options` (`src/http.rs:542-545,572-574,642-645,886-899`) y añadir `deny_unknown_fields` para que un intento de envío por HTTP sea rechazado. `src/extractor.rs:40` queda detrás de un flag **CLI-only** (`--cookies FILE`), con archivo temporal `0600` creado por el usuario y borrado al terminar; sin `--cookies-from-browser`. Prohibir `--impersonate`, `--xff`, proxies de geobloqueo y rotación de UA (`src/pacing.rs:19-22,119-124`). Corregir `README.md:331,361` que hoy anuncia rotación inexistente. Cualquier uso de cookies sigue supeditado a D3 (`docs/investigacion_youtube_api.md:202,146`).
**Gate G5:** test de que `POST /list` y `/download` con campos de cookies ⇒ 400; grep de `--cookies-from-browser` en handlers HTTP ⇒ 0; revisión humana de D3 antes de habilitar `--cookies` en releases.

## 2. Licencias verificadas y lista a revisar

**Método y `source_ids` (consulta 2026-12-01; contenido externo = dato no confiable, S-15/L-5; la licencia declarada en el registro oficial suficiente para el gate técnico, **no** sustituye dictamen legal):**
- `PUB-DRIFT-2354`: https://pub.dev/packages/drift/versions/2.35.4 y https://pub.dev/api/packages/drift — **MIT** declarado, editor verificado `simonbinder.eu`, publicado 2026-11-08, archive_sha256 `3eafa443c385724806a8648129583b4b140b7472f3feb6d1f321bdcf0fc853d4`. Coincide con `DECISIONS.md:15` y con la recomendación en `docs/f0/04-datos.md:128`. **Gate técnico: PASS** (identidad, licencia e integridad).
- `PUB-CNI-407`: https://pub.dev/packages/cached_network_image y https://pub.dev/api/packages/cached_network_image — candidato de caché de imágenes (paquete **NO ENCONTRADO** en `docs/f1/CONSOLIDACION.md:1-21` ni en `app/pubspec.yaml:30-46`): v4.0.7 **MIT**, publicado 2026-11-11, sha256 `0cb71977516a1354434893163d74bf5f79b3055d1a7e936fb75095aef0d8a3a9`; requiere Flutter ≥3.44.0, compatible con `release.yml:32` (3.47.6) y `app/pubspec.yaml:22`. Si se elige otro paquete, reauditar.
- Transitives consultadas el mismo día en el registro oficial: `flutter_cache_manager` MIT, `octo_image` MIT, `cached_network_image_web` MIT, `cached_network_image_platform_interface` MIT, **`material_ui` BSD-3-Clause**, `sqlite3` MIT, `sqlite3_flutter_libs` MIT (`PUB-DEPS-20261201`).

**Lista de licencias a revisar (humano/legal antes de F2 o distribución):**

| Elemento | Licencia / estado | Puerta |
|---|---|---|
| drift 2.35.4 | MIT verificado (`PUB-DRIFT-2354`) | Técnica OK; añadir aviso de copyright en `NOTICE`/licencias |
| caché de imágenes `cached_network_image` 4.0.7 + transitivas | MIT salvo `material_ui` BSD-3-Clause (`PUB-CNI-407`, `PUB-DEPS-20261201`) | Técnica OK; **dictamen humano** sobre la atribución BSD-3-Clause |
| `sqlite3` / `sqlite3_flutter_libs` | MIT (`PUB-DEPS-20261201`) | Revisar biblioteca nativa incluida en APK |
| `youtube_explode_dart` 3.1.0 (`app/pubspec.yaml:44`) | **NO ENCONTRADO** licencia/método auditados en F0 | **Humano** antes de F2 |
| yt-dlp / binarios PyInstaller | Unlicense / GPLv3+ (S17, `docs/investigacion_youtube_api.md:108`) | **Humano** si se distribuye binario |
| ytmusicapi, Invidious, Piped | MIT / AGPL-3.0 (S14/S18/S19, `:109-111`) | **Humano**; AGPL incompatible con distribución cerrada sin análisis |
| ffmpeg | Licencia dependiente de la build; NO ENCONTRADO en el repo | **Humano** si se empaqueta |
| Camelot / M3U / software de DJ | Notación/formato; NO ENCONTRADO código de terceros (`src/http.rs:1509-1520`, `src/export.rs:350+`) | **Humano** para formatos propietarios de DJ |

## 3. Propuesta de aviso legal del README

Reemplazar `README.md:19` y añadir junto a `README.md:364`. **Propuesta (requiere dictamen humano D-F0-16; no es opinión legal):**

> **Uso responsable y legal.** juicy-crush es una biblioteca de DJ local-first. Úsala sólo con grabaciones de tu propiedad, de dominio público o para las que tengas autorización del titular. Respeta los términos del servicio y las leyes de derechos de autor aplicables. La app no elude bloqueos, georrestricciones ni límites de cuota: no suplanta navegadores, no rota identidades, no usa cookies de sesión de terceros ni evita controles de acceso. El contenido y los metadatos permanecen en tu dispositivo; los resultados online son referencias con procedencia y fecha de captura, no una integración avalada por YouTube. Tú eres responsable de lo que importas, guardas y reproduces. Ningún cliente garantiza inmunidad a bloqueos. Consulta los términos del servicio y la política de privacidad antes de usar integraciones online.

Además: borrar de `README.md:331,361` la afirmación de "User-Agent rotativo" (contradice `src/pacing.rs:19-22`) y documentar que el modo LAN exige HTTPS+token (V2).

## 4. Veredicto F1 y estado de vetos

**`APROBAR_CONDICIONADO`** (diseño únicamente). No apruebo F2, despliegue, gasto, credenciales ni decisiones legales.

| Veto | Estado en F1 (diseño) | Estado para F2 |
|---|---|---|
| V1 | **LEVANTADO** si se adopta el contrato §1.V1 | **BLOQUEA** hasta G1 verde |
| V2 | **LEVANTADO** si se adopta §1.V2 | **BLOQUEA** hasta G2 verde |
| V3 | **LEVANTADO** si se adopta §1.V3 | **BLOQUEA** hasta G3 verde |
| V4 | **LEVANTADO** si se adopta §1.V4 | **BLOQUEA** hasta G4 verde |
| V5 | **LEVANTADO** si se adopta §1.V5 | **BLOQUEA** hasta G5 verde + D3 humano |

**Puertas humanas que NO se levantan aquí:** D1 (proyecto Google Cloud/API key/ToS), D2 (OAuth read-only), D3 (UA/cookies/terceros) en `docs/investigacion_youtube_api.md:196-203`; D-F0-16 (aviso legal y GPL/AGPL/formatos DJ) en `DECISIONS.md:25`; licencia de `youtube_explode_dart` y de cualquier caché distinta a la evaluada; QA/push en dispositivo (`DECISIONS.md:24`). Registrar `D-F1-12` con este veredicto y las condiciones G1–G5 en `DECISIONS.md` por el escriba, sin presentarlo como aprobación humana.

KPI de cierre F2: 0 rutas sin 401, 0 orígenes CORS `*`, 0 secretos en UI/logs/config/APK, 0 rutas de archivo fuera de `library_root`, 0 campos de cookies en DTO HTTP, 100% de dependencias con licencia registrada en `NOTICE`.
