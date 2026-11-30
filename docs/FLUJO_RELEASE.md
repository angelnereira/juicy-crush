# Flujo de release y versionado (2026-11-29)

## Objetivo

Cada cambio que afecte a la aplicación o requiera recompilación debe, al
llegar a `main`, **recompilarse automáticamente** y publicar una versión
trazable con la última compilación disponible.

## Nomenclatura de versión

`MAJOR.MINOR.PATCH` (semver), con número de build `+N` en Flutter:

| Tipo de cambio (commit) | Bump | Ejemplo |
|---|---|---|
| `feat!:` o `BREAKING CHANGE` | **major** | `1.0.0` |
| `feat:` | **minor** | `0.2.0` |
| `fix:`, `perf:`, `refactor:`, `build:`, `ci:` que afecten código compilado | **patch** | `0.1.1` |
| Sólo `docs:` / `chore:` sin tocar código | **sin versión nueva** | — |

**Fuente de verdad:** tags `vX.Y.Z`, `Cargo.toml`, `app/pubspec.yaml` y
`app/lib/version.dart` (generado). Todos quedan sincronizados por
`scripts/version_release.py`.

## Evidencia

`CHANGELOG.md` se genera automáticamente con:

- tipo de bump y motivo (regla aplicada),
- versión anterior,
- commits que generaron el cambio (hash + mensaje),
- archivos tocados,
- verificaciones exigidas antes del release (`cargo test`, `flutter analyze`,
  `flutter test`, `flutter build apk --release`).

El `GitHub Release` incluye el APK compilado y un resumen con `bump`,
`reason` y `build`.

## Flujo automático (`.github/workflows/release.yml`)

Se dispara en `push` a `main`, salvo que el commit lleve `[skip ci]` (el propio
flujo lo usa para no re-dispararse):

1. Checkout con historial completo + Flutter 3.47.6 + Rust + NDK 27.
2. Verificación: `cargo test --all-targets`, `flutter analyze`, `flutter test`.
3. Compilación cruzada del motor Rust a `aarch64-linux-android` con
   `--no-default-features` (sin TLS: el motor Android escucha sólo en
   loopback) → asset `app/assets/bin/juicy-crush-android-arm64`.
4. `scripts/version_release.py --apply` calcula versión, actualiza archivos y
   escribe el CHANGELOG.
5. Si hay bump: commitea `chore(release): vX.Y.Z [skip ci]`, empuja a `main`,
   crea y empuja el tag `vX.Y.Z`.
6. Si el cambio requería recompilación: `flutter build apk --release` y
   publica GitHub Release con el APK.

Si las verificaciones fallan, **no se publica nada**.

## Uso local

```bash
python3 scripts/version_release.py            # dry-run: muestra version/bump/reason
python3 scripts/version_release.py --apply    # aplica versión y CHANGELOG
```

## Estado actual

Versión inicial `v0.1.0` (`minor`, originada por el commit `feat` inicial),
build `2`. El repositorio remoto es
`https://github.com/angelnereira/juicy-crush`, rama `main`.
