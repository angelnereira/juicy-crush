#!/usr/bin/env bash
# Compila los artefactos release disponibles en este host y los empaqueta en dist/.
# Windows requiere un host Windows: se compila en .github/workflows/releases.yml.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/app"
DIST="$ROOT/dist"
mkdir -p "$DIST"

log() { printf '[juicy-release] %s\n' "$*"; }

log "Android (APK release)..."
(cd "$APP" && flutter build apk --release)
cp "$APP/build/app/outputs/flutter-apk/app-release.apk" "$DIST/juicy-crush-android.apk"

log "Linux (bundle release)..."
(cd "$APP" && flutter build linux --release)
(cd "$APP/build/linux/x64/release/bundle" && zip -qr "$DIST/juicy-crush-linux.zip" .)

log "Artefactos en $DIST:"
ls -lh "$DIST"

cat <<EOF

Windows: compilar en un host Windows (o en GitHub Actions):

  flutter build windows --release

El workflow .github/workflows/releases.yml compila Android, Linux y Windows
y publica los tres artefactos cuando se sube un tag v*.
EOF
