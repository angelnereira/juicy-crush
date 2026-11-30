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

## Limitación del entorno actual

El cross-compile a `aarch64-linux-android` **no termina en este equipo**:

- `libsqlite3-sys` tarda >3 min sólo en compilar el amalgamado C con el NDK;
- el enlazado final del binario consumió >60 min de CPU sin completarse;
- se probaron perfiles debug/release, con/sin TLS y con/sin SQLite; el cuello
  está en la toolchain nativa del NDK sobre este filesystem, no en el código.

Por eso **no hay aún binario ARM64 embebido** y el modo offline real en Android
queda pendiente de compilarse en una máquina/CI con mejor I/O.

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
2. Ejecutar el workaround y capturar evidencia de los 6 pasos de QA.
3. Compilar el motor ARM64 en CI/máquina rápida y repetir el paso 4 (modo avión).
