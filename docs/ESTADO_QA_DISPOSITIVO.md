# Estado del QA en dispositivo (2026-11-30)

## Hallazgo bloqueante

Las capturas del Pixel 8 Pro mostraron:

- Biblioteca: «No se pudo completar la acción. Inténtalo de nuevo.»
- Buscar en YouTube: «No pudimos buscar en ese momento.»

Causa raíz: `LocalEngine.isAvailable` deshabilitaba Android, por lo que la app
arrancaba sin servidor local en `127.0.0.1:18080`. Además el binario embebido
(`app/assets/bin/juicy-crush`) es **ELF x86-64 de Linux**, no ARM64.

## Cambios aplicados

- `LocalEngine` acepta Android, elige el asset por plataforma, usa un directorio
  escribible de la app y degrada a `null` **sin crash** si no hay binario o no
  puede ejecutarse.
- Motor compilable sin TLS ni SQLite (`--no-default-features`): en Android el
  API escucha en loopback y el espejo SQLite aún no hace cutover (índice sidecar
  `.juicy-crush/links.json`).
- `MainActivity` extiende `AudioServiceActivity` para notificación multimedia.
- `.github/workflows/release.yml` compila el motor ARM64 y publica APK + Release.

## Resolución del cross-compile (2026-11-30)

La causa de los timeouts **no fue el código ni la lentitud del filesystem**:
el wrapper `aarch64-linux-android35-clang` de la instalación local del NDK
estaba corrupto y se ejecutaba a sí mismo (bucle infinito). Al crear wrappers
que invocan `clang` real con `--target=aarch64-linux-android35` (y `llvm-ar`),
el motor compiló con todos los features en **44,81 s**:

```
target/aarch64-linux-android/debug/juicy-crush
ELF 64-bit ARM aarch64, Android 35, NDK r27c
```

Se strippeó a 16 MB y se embebió como
`app/assets/bin/juicy-crush-android-arm64`. El APK de release se construyó
localmente con ese asset.

## Release local

`releases/v0.1.1/` contiene el APK, el motor ARM64, `SHA256SUMS.txt` y
`RELEASE_NOTES.md`. Publicado sin GitHub Actions (bloqueo de facturación de la
cuenta). El push a `origin/main` y del tag `v0.1.1` quedó pendiente porque el
token de GitHub caducó (`no oauth token found`).

## Workaround para QA funcional ya disponible

Con el Pixel conectado por USB:

```bash
# backend en el host (puede estar ya en 18080)
./target/debug/juicy-crush serve

# redirigir el puerto del dispositivo al host
adb reverse tcp:18080 tcp:18080

# reinstalar/reabrir el APK y repetir los pasos de
# docs/ADAPTACION_VISUAL_JUICY_2026-11-29.md (sección QA)
```

Esto valida UI, importación, edición y reproducción con el motor en el host.
**No** valida ejecución del motor dentro del dispositivo ni offline verdadero.

## Otro bloqueo externo

GitHub Actions está bloqueado por facturación de la cuenta: *“The job was not
started because your account is locked due to a billing issue.”* No se hicieron
cambios de facturación (requiere humano). El workflow queda listo.

## Pendiente para cerrar QA

1. Reconectar el Pixel USB (actualmente `adb devices` está vacío).
2. Instalar `releases/v0.1.1/juicy-crush-v0.1.1.apk` y repetir los 6 pasos de QA,
   incluido el paso 4 (modo avión) con el motor ARM64 ya embebido.
3. Re-autenticar GitHub (`gh auth login`) para empujar el commit/tag `v0.1.1`.
