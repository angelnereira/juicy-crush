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

