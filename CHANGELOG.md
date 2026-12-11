# Changelog

Versionado semántico. Cada entrada registra el tipo de cambio que produjo el bump y la evidencia (commits y archivos tocados).

## v0.1.0 — 2026-11-29

- **Tipo de cambio:** `minor` (anterior: `sin tag`)
- **Motivo del bump:** nueva funcionalidad (`feat`)
- **Commits que generaron esta versión:**
- `6366cbb` docs: registrar repositorio remoto y rama main
- `b850bdb` feat: biblioteca local-first, reproductor background e integracion Juicy Crush
- **Archivos tocados:**
- `.github/workflows/ci.yml`
- `.gitignore`
- `Cargo.lock`
- `Cargo.toml`
- `README.md`
- `app/.gitignore`
- `app/.metadata`
- `app/README.md`
- `app/analysis_options.yaml`
- `app/android/.gitignore`
- `app/android/app/build.gradle.kts`
- `app/android/app/src/debug/AndroidManifest.xml`
- `app/android/app/src/main/AndroidManifest.xml`
- `app/android/app/src/main/kotlin/com/juicycrush/juicy_crush_app/MainActivity.kt`
- `app/android/app/src/main/res/drawable-v21/launch_background.xml`
- `app/android/app/src/main/res/drawable/launch_background.xml`
- `app/android/app/src/main/res/mipmap-hdpi/ic_launcher.png`
- `app/android/app/src/main/res/mipmap-mdpi/ic_launcher.png`
- `app/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png`
- `app/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png`
- `app/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png`
- `app/android/app/src/main/res/values-night/styles.xml`
- `app/android/app/src/main/res/values/styles.xml`
- `app/android/app/src/profile/AndroidManifest.xml`
- `app/android/build.gradle.kts`
- `app/android/gradle.properties`
- `app/android/gradle/wrapper/gradle-wrapper.properties`
- `app/android/settings.gradle.kts`
- `app/assets/bin/juicy-crush`
- `app/assets/images/logo.png`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.1.1 — 2026-11-30

- **Tipo de cambio:** `patch` (anterior: `0.1.0`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `d1d1660` docs: registrar estado de QA en dispositivo y limitaciones
- `7e98301` fix: degradar motor local sin binario y features SQLite/TLS opcionales
- `333b8f9` fix(android): motor local ARM64 sin TLS y flujo de release
- **Archivos tocados:**
- `.github/workflows/release.yml`
- `Cargo.toml`
- `app/lib/local_engine.dart`
- `docs/ESTADO_QA_DISPOSITIVO.md`
- `docs/FLUJO_RELEASE.md`
- `src/http.rs`
- `src/store.rs`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.6.0 — 2026-12-09

- **Tipo de cambio:** `minor` (anterior: `0.5.0`)
- **Motivo del bump:** nueva funcionalidad (`feat`)
- **Commits que generaron esta versión:**
- `b302ed5` feat: migracion ejecutada a Music Lake (inventario, hash, rollback)
- `94c8063` feat: punto de estado persistente, Music Lake y busqueda por metadata/letra
- `16e4ddc` fix: patron unico de chips en fila horizontal deslizable
- `2b23dd1` feat: UI a las capturas reales y reproduccion estable con modal de opciones
- `df2e232` feat: ajustar UI completa a la referencia YouTube Music
- `ba730e1` feat: conectar adquisicion con importacion local y procedencia user_file
- `72e55a0` feat: procedencia por pista en Drift y en el editor (FR-002)
- `0998957` feat: retirar descargador de audio yt-dlp (ADR-00Y)
- `1c6d96e` feat: gobernanza v0.1, servicio de adquisicion, separacion YouTube y cierre de seguridad
- **Archivos tocados:**
- `AGENTS.md`
- `Cargo.toml`
- `DECISIONS.md`
- `README.md`
- `app/lib/api.dart`
- `app/lib/audio_handler.dart`
- `app/lib/data/data.dart`
- `app/lib/data/db/database.dart`
- `app/lib/data/db/database.g.dart`
- `app/lib/data/db/schema.dart`
- `app/lib/data/db/tables.dart`
- `app/lib/data/library_index.dart`
- `app/lib/data/provenance.dart`
- `app/lib/data/search.dart`
- `app/lib/local_audio.dart`
- `app/lib/local_library.dart`
- `app/lib/local_share_server.dart`
- `app/lib/local_youtube.dart`
- `app/lib/main.dart`
- `app/lib/music_lake.dart`
- `app/lib/screens/home_screen.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/new_releases_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/screens/playlist_detail_screen.dart`
- `app/lib/screens/search_screen.dart`
- `app/lib/screens/settings_screen.dart`
- `app/lib/widgets/dj_mini_player.dart`
- `app/lib/widgets/dj_nav.dart`
- `app/lib/widgets/filter_sheet.dart`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.7.0 — 2026-12-09

- **Tipo de cambio:** `minor` (anterior: `0.6.0`)
- **Motivo del bump:** nueva funcionalidad (`feat`)
- **Commits que generaron esta versión:**
- `447d18b` feat: cablear QualitySelector en Ajustes con procedencia
- `71d9baa` feat: capacidades R adaptadas del analisis SnapTube (F1-F3)
- `05badc4` docs: mapa de adaptacion de capacidades SnapTube a Flutter/Dart + Rust
- **Archivos tocados:**
- `DECISIONS.md`
- `app/lib/data/data.dart`
- `app/lib/data/metadata_mapper.dart`
- `app/lib/data/quality_option.dart`
- `app/lib/local_youtube.dart`
- `app/lib/screens/settings_screen.dart`
- `app/lib/url_normalizer.dart`
- `app/lib/widgets/appearance.dart`
- `app/lib/widgets/quality_selector.dart`
- `app/test/captures/capturas/04_settings.png`
- `app/test/data/adapted_capabilities_test.dart`
- `docs/architecture/ADR/ADR-00V-capacidades-adaptadas.md`
- `docs/auditoria-v0.1/ADAPTACION_FLUTTER.md`
- `docs/auditoria-v0.1/ADAPTACION_RUST.md`
- `docs/auditoria-v0.1/ADAPTACION_SNAPTUBE.md`
- `docs/product/ROADMAP.md`
- `scripts/check-adaptation-boundary.sh`
- `src/feature_flags.rs`
- `src/lib.rs`
- `src/media_format.rs`
- `src/range_transport.rs`
- `src/session_cache.rs`
- `tests/adaptation_capabilities.rs`
- `tests/media_format.rs`
- `tests/range_transport.rs`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.8.0 — 2026-12-10

- **Tipo de cambio:** `minor` (anterior: `0.7.0`)
- **Motivo del bump:** nueva funcionalidad (`feat`)
- **Commits que generaron esta versión:**
- `5c250b2` feat: tap-to-play en buffer para pistas no descargadas y sin mocks
- `34b5d34` refactor(quality): clippy limpio, rustfmt y CI con -D warnings
- **Archivos tocados:**
- `.github/workflows/ci.yml`
- `.gitignore`
- `DECISIONS.md`
- `app/lib/data/metadata_mapper.dart`
- `app/lib/data/quality_option.dart`
- `app/lib/local_audio.dart`
- `app/lib/local_youtube.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/screens/search_screen.dart`
- `app/lib/url_normalizer.dart`
- `app/lib/widgets/dj_track_row.dart`
- `app/lib/widgets/mini_player.dart`
- `app/lib/widgets/now_playing_hero.dart`
- `app/lib/widgets/quality_selector.dart`
- `app/lib/widgets/set_timeline.dart`
- `app/test/audio/fakes.dart`
- `app/test/audio/source_resolution_test.dart`
- `app/test/audio/stream_playback_test.dart`
- `app/test/captures/capturas/02_search.png`
- `app/test/captures/ui_guard_test.dart`
- `app/test/data/adapted_capabilities_test.dart`
- `docs/REVIEW.md`
- `src/acquisition.rs`
- `src/analysis.rs`
- `src/db.rs`
- `src/feature_flags.rs`
- `src/http.rs`
- `src/lib.rs`
- `src/media_format.rs`
- `src/metrics.rs`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.9.0 — 2026-12-10

- **Tipo de cambio:** `minor` (anterior: `0.8.0`)
- **Motivo del bump:** nueva funcionalidad (`feat`)
- **Commits que generaron esta versión:**
- `a76b4ad` feat: separar metricas publicas de chart y cerrar sync de playlists
- **Archivos tocados:**
- `Cargo.lock`
- `app/lib/screens/now_playing_screen.dart`
- `app/test/captures/capturas/06_now_playing.png`
- `docs/auditoria-v0.1/METRICAS_Y_CHARTS.md`
- `src/db.rs`
- `src/http.rs`
- `src/metrics.rs`
- `src/store.rs`
- `tests/adaptation_capabilities.rs`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.10.0 — 2026-12-10

- **Tipo de cambio:** `minor` (anterior: `0.9.0`)
- **Motivo del bump:** nueva funcionalidad (`feat`)
- **Commits que generaron esta versión:**
- `1d6068c` feat: buffer con spool de respaldo, canciones YTM y playlists editables
- **Archivos tocados:**
- `DECISIONS.md`
- `app/lib/api.dart`
- `app/lib/app_state.dart`
- `app/lib/local_audio.dart`
- `app/lib/local_library.dart`
- `app/lib/local_youtube.dart`
- `app/lib/screens/playlist_detail_screen.dart`
- `app/test/audio/contract_guard_test.dart`
- `app/test/audio/fakes.dart`
- `app/test/audio/stream_playback_test.dart`
- `app/test/data/playlist_ops_test.dart`
- `src/http.rs`
- `src/store.rs`
- `tests/adaptation_capabilities.rs`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.10.1 — 2026-12-10

- **Tipo de cambio:** `patch` (anterior: `0.10.0`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `0bee139` fix: tap-to-play real en buffer y spool desde el resolvedor
- **Archivos tocados:**
- `app/lib/local_audio.dart`
- `app/lib/local_youtube.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/screens/search_screen.dart`
- `app/test/audio/fakes.dart`
- `app/test/audio/source_resolution_test.dart`
- `app/test/audio/stream_playback_test.dart`
- `app/test/captures/captures_test.dart`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.0 — 2026-12-10

- **Tipo de cambio:** `minor` (anterior: `0.10.1`)
- **Motivo del bump:** nueva funcionalidad (`feat`)
- **Commits que generaron esta versión:**
- `539ad0d` feat: gestos, haptica, transiciones y notificaciones de reproduccion/descarga
- **Archivos tocados:**
- `DECISIONS.md`
- `app/android/app/src/main/AndroidManifest.xml`
- `app/lib/audio_handler.dart`
- `app/lib/design/tokens.dart`
- `app/lib/download_notifications.dart`
- `app/lib/local_audio.dart`
- `app/lib/main.dart`
- `app/lib/screens/charts_screen.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/new_releases_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/screens/playlist_detail_screen.dart`
- `app/lib/screens/settings_screen.dart`
- `app/lib/theme.dart`
- `app/lib/widgets/appearance.dart`
- `app/lib/widgets/dj_mini_player.dart`
- `app/lib/widgets/juicy_haptics.dart`
- `app/lib/widgets/mini_player.dart`
- `app/lib/widgets/now_playing_hero.dart`
- `app/pubspec.lock`
- `app/pubspec.yaml`
- `app/test/captures/capturas/04_settings.png`
- `app/test/widgets/transitions_haptics_test.dart`
- `app/windows/flutter/generated_plugins.cmake`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.1 — 2026-12-10

- **Tipo de cambio:** `patch` (anterior: `0.11.0`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `2335336` fix(ux): permiso de notificacion contextual (D7), caratula en cola y swipe arriba abre
- **Archivos tocados:**
- `DECISIONS.md`
- `app/android/app/src/main/AndroidManifest.xml`
- `app/lib/download_notifications.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/widgets/dj_mini_player.dart`
- `app/test/widgets/transitions_haptics_test.dart`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.2 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.1`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `6f4859f` fix(ui): marcador de estado visible sin abrir la cancion y cero datos ficticios
- `0c2bb91` fix(search): sustituir recientes falsas por tendencias reales
- `10196a2` fix(playback): progreso real de descarga, estado visible y maxima calidad
- `099dedc` fix(nav): back no cierra app y reproductor se expande/contrae animado
- `723495d` docs(adr): proponer ADR-00AA corrigiendo ADR-00X sobre stems
- `c7eff0e` docs: paquete de decision del trabajo diferido (stems D-09 y presync charts)
- **Archivos tocados:**
- `app/android/app/src/main/AndroidManifest.xml`
- `app/lib/design/tokens.dart`
- `app/lib/download_notifications.dart`
- `app/lib/local_audio.dart`
- `app/lib/local_youtube.dart`
- `app/lib/main.dart`
- `app/lib/screens/charts_screen.dart`
- `app/lib/screens/home_screen.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/new_releases_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/screens/playlist_detail_screen.dart`
- `app/lib/screens/search_screen.dart`
- `app/lib/theme.dart`
- `app/lib/widgets/dj_mini_player.dart`
- `app/lib/widgets/home_cards.dart`
- `app/test/audio/quality_preference_test.dart`
- `app/test/captures/capturas/01_home.png`
- `app/test/captures/capturas/02_search.png`
- `app/test/captures/capturas/05_home_miniplayer.png`
- `app/test/captures/capturas/07_new_releases.png`
- `app/test/captures/ui_guard_test.dart`
- `app/test/widgets/back_navigation_test.dart`
- `app/test/widgets/transitions_haptics_test.dart`
- `docs/adr/ADR-00AA-correccion-stems.md`
- `docs/auditoria-v0.1/TRABAJO_DIFERIDO_2026-12-11.md`
- `docs/auditoria-v0.1/UI_GAPS.md`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.3 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.2`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `74f22cd` fix(ux): latencia de tap, busqueda tokenizada, BPM honesto y hallazgos de vigilancia
- **Archivos tocados:**
- `app/lib/api.dart`
- `app/lib/local_audio.dart`
- `app/lib/local_youtube.dart`
- `app/lib/main.dart`
- `app/lib/screens/charts_screen.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/new_releases_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/screens/playlist_detail_screen.dart`
- `app/lib/screens/search_screen.dart`
- `app/lib/widgets/dj_mini_player.dart`
- `app/lib/widgets/mini_player.dart`
- `app/lib/widgets/track_details_sheet.dart`
- `app/test/audio/playback_state_test.dart`
- `app/test/captures/capturas/02_search.png`
- `app/test/captures/capturas/05_home_miniplayer.png`
- `app/test/captures/capturas/07_new_releases.png`
- `app/test/captures/capturas/08_playlist_detail.png`
- `app/test/design/mini_player_nav_test.dart`
- `app/test/local_youtube_search_test.dart`
- `docs/auditoria-v0.1/VIGILANCIA_UI_2026-12-11.md`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.4 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.3`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `37ccfa5` fix(playback): manifiesto en paralelo, spool por rangos paralelos y timeout en charts
- **Archivos tocados:**
- `app/lib/local_audio.dart`
- `app/lib/local_youtube.dart`
- `app/test/audio/atomic_download_test.dart`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.5 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.4`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `0cd1d61` fix(ux): tap-to-play universal y progreso de descarga visible en el mini-player
- **Archivos tocados:**
- `app/lib/local_audio.dart`
- `app/lib/main.dart`
- `app/lib/screens/home_screen.dart`
- `app/lib/screens/new_releases_screen.dart`
- `app/lib/widgets/dj_mini_player.dart`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.6 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.5`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `09e8afa` fix(ux): lote paralelo de vigilancia (version real, campana, musica nueva, opciones y descargas)
- **Archivos tocados:**
- `app/lib/screens/home_screen.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/search_screen.dart`
- `app/lib/screens/settings_screen.dart`
- `app/lib/widgets/track_options_sheet.dart`
- `app/test/captures/capturas/01_home.png`
- `app/test/captures/capturas/02_search.png`
- `app/test/captures/capturas/05_home_miniplayer.png`
- `app/test/captures/ui_guard_test.dart`
- `docs/auditoria-v0.1/VIGILANCIA_UI_2026-12-11.md`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.7 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.6`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `c5e1b16` fix(ux): botones inertes fuera — detalle cableado, nav real, filtros y cola funcional
- **Archivos tocados:**
- `app/lib/main.dart`
- `app/lib/screens/charts_screen.dart`
- `app/lib/screens/home_screen.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/new_releases_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/screens/playlist_detail_screen.dart`
- `app/lib/screens/search_screen.dart`
- `app/lib/widgets/mini_player.dart`
- `app/test/captures/capturas/02_search.png`
- `app/test/captures/capturas/03_library.png`
- `app/test/captures/capturas/08_playlist_detail.png`
- `app/test/captures/ui_guard_test.dart`
- `docs/auditoria-v0.1/VIGILANCIA_UI_2026-12-11.md`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.8 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.7`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `29532b3` docs: registrar barrido de literales e investigacion de librerias
- `e7609c0` fix(ui): cero literales de diseno y cache persistente de caratulas
- **Archivos tocados:**
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/widgets/juicy_artwork.dart`
- `app/lib/widgets/spectrogram_painter.dart`
- `app/pubspec.lock`
- `app/pubspec.yaml`
- `app/test/captures/capturas/03_library.png`
- `app/test/widgets/juicy_artwork_test.dart`
- `docs/auditoria-v0.1/VIGILANCIA_UI_2026-12-11.md`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.8 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.7`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `74c35ac` fix(api): contratos Dart-Rust rotos — tags PUT, chartsSync real, rutas portables con Range y staging de picker
- `29532b3` docs: registrar barrido de literales e investigacion de librerias
- `e7609c0` fix(ui): cero literales de diseno y cache persistente de caratulas
- **Archivos tocados:**
- `app/lib/api.dart`
- `app/lib/app_state.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/widgets/juicy_artwork.dart`
- `app/lib/widgets/spectrogram_painter.dart`
- `app/pubspec.lock`
- `app/pubspec.yaml`
- `app/test/api_contract_test.dart`
- `app/test/captures/capturas/03_library.png`
- `app/test/widgets/juicy_artwork_test.dart`
- `docs/auditoria-v0.1/VIGILANCIA_UI_2026-12-11.md`
- `src/http.rs`
- `src/store.rs`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.9 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.8`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `38e171a` fix(sync): parches de la auditoria de charts/sync/metadatos y playback desde el motor
- **Archivos tocados:**
- `app/lib/api.dart`
- `app/lib/local_audio.dart`
- `app/lib/local_youtube.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/screens/playlist_detail_screen.dart`
- `app/lib/screens/search_screen.dart`
- `app/lib/widgets/home_cards.dart`
- `app/test/audio/fakes.dart`
- `docs/auditoria-v0.1/VIGILANCIA_UI_2026-12-11.md`
- `src/http.rs`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.9 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.8`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `17223f6` refactor: consolidar estado unico y borrar logica/componentes fantasma
- `38e171a` fix(sync): parches de la auditoria de charts/sync/metadatos y playback desde el motor
- **Archivos tocados:**
- `CHANGELOG.md`
- `Cargo.toml`
- `app/lib/api.dart`
- `app/lib/app_state.dart`
- `app/lib/data/library_index.dart`
- `app/lib/local_audio.dart`
- `app/lib/local_youtube.dart`
- `app/lib/screens/library_screen.dart`
- `app/lib/screens/new_releases_screen.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/lib/screens/playlist_detail_screen.dart`
- `app/lib/screens/search_screen.dart`
- `app/lib/screens/sets_screen.dart`
- `app/lib/version.dart`
- `app/lib/widgets/batch_action_bar.dart`
- `app/lib/widgets/dj_collapsible_track_editor.dart`
- `app/lib/widgets/dj_inline_banner.dart`
- `app/lib/widgets/dj_job_queue_banner.dart`
- `app/lib/widgets/dj_metric_chip.dart`
- `app/lib/widgets/dj_track_row.dart`
- `app/lib/widgets/dj_widgets.dart`
- `app/lib/widgets/filter_sheet.dart`
- `app/lib/widgets/home_cards.dart`
- `app/lib/widgets/local_status_chip.dart`
- `app/lib/widgets/mini_player.dart`
- `app/lib/widgets/now_playing_overlay.dart`
- `app/lib/widgets/set_timeline.dart`
- `app/lib/widgets/track_options_sheet.dart`
- `app/lib/widgets/waveform_strip.dart`
- `app/lib/widgets/waveform_with_markers.dart`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.10 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.9`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `ba680f9` fix(player): seek en streaming y arrastre real, y charts por API con timeouts acotados
- **Archivos tocados:**
- `app/lib/local_audio.dart`
- `app/lib/local_youtube.dart`
- `app/lib/screens/now_playing_screen.dart`
- `app/test/audio/stream_playback_test.dart`
- `docs/auditoria-v0.1/VIGILANCIA_UI_2026-12-11.md`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

## v0.11.11 — 2026-12-11

- **Tipo de cambio:** `patch` (anterior: `0.11.10`)
- **Motivo del bump:** corrección/ajuste que requiere recompilación
- **Commits que generaron esta versión:**
- `2859e97` fix(ux): el fallo de descarga dice por que — causa legible en la notificacion
- **Archivos tocados:**
- `app/lib/local_audio.dart`
- `app/lib/screens/library_screen.dart`
- `app/test/audio/stream_playback_test.dart`
- **Verificación requerida antes del release:** `cargo test`, `flutter analyze`, `flutter test`, `flutter build apk --release`

