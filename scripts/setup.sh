#!/usr/bin/env bash
# Instalación idempotente de juicy-crush: dependencias, binario y configuración.
# Este script NO imprime secretos; el token se genera y se guarda aparte.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

log() { printf '[juicy-crush] %s\n' "$*"; }

# ---------------------------------------------------------------------------
# 1) ffmpeg (apt-get, con sudo cuando no somos root)
# ---------------------------------------------------------------------------
if command -v ffmpeg >/dev/null 2>&1; then
    log "ffmpeg ya instalado: $(command -v ffmpeg)"
else
    log "ffmpeg no encontrado; instalando con apt-get..."
    if [ "$(id -u)" -eq 0 ]; then
        as_root() { "$@"; }
    elif command -v sudo >/dev/null 2>&1; then
        as_root() { sudo "$@"; }
    else
        log "ERROR: se necesita root o sudo para instalar ffmpeg." >&2
        exit 1
    fi
    as_root apt-get update
    as_root apt-get install -y ffmpeg
fi

# ---------------------------------------------------------------------------
# 2) pipx + yt-dlp (instalación permanente, sin tocar el sistema)
# ---------------------------------------------------------------------------
if python3 -m pipx --version >/dev/null 2>&1; then
    log "pipx ya instalado"
else
    log "pipx no encontrado; instalando con apt-get..."
    if [ "$(id -u)" -eq 0 ]; then
        as_root() { "$@"; }
    elif command -v sudo >/dev/null 2>&1; then
        as_root() { sudo "$@"; }
    else
        log "ERROR: se necesita root o sudo para instalar pipx." >&2
        exit 1
    fi
    as_root apt-get install -y pipx
    python3 -m pipx ensurepath
fi
python3 -m pipx ensurepath

if python3 -m pipx list 2>/dev/null | grep -Eq '^[[:space:]]*package yt-dlp([[:space:]]|$)'; then
    log "yt-dlp ya instalado con pipx; actualizando..."
    python3 -m pipx upgrade yt-dlp
else
    log "Instalando yt-dlp con pipx..."
    python3 -m pipx install yt-dlp
fi

# ---------------------------------------------------------------------------
# 3) Compilar e instalar el binario en ~/.local/bin
# ---------------------------------------------------------------------------
log "Compilando juicy-crush en modo release..."
(cd "${REPO_ROOT}" && cargo build --release)

mkdir -p "${HOME}/.local/bin"
cp "${REPO_ROOT}/target/release/juicy-crush" "${HOME}/.local/bin/juicy-crush"
chmod +x "${HOME}/.local/bin/juicy-crush"
log "Binario instalado en ~/.local/bin/juicy-crush"

# ---------------------------------------------------------------------------
# 4) Configuración inicial (solo si no existe, para no sobrescribir secretos)
# ---------------------------------------------------------------------------
mkdir -p "${HOME}/.config/juicy-crush"
if [ -f "${HOME}/.config/juicy-crush/config.toml" ]; then
    log "~/.config/juicy-crush/config.toml ya existe; no se modifica"
else
    cp "${REPO_ROOT}/config.example.toml" "${HOME}/.config/juicy-crush/config.toml"
    log "Creada ~/.config/juicy-crush/config.toml desde config.example.toml"
fi

# ---------------------------------------------------------------------------
# 5) Instrucciones finales (sin mostrar ni generar secretos)
# ---------------------------------------------------------------------------
cat <<EOF

[juicy-crush] Instalación completada. Pasos restantes:

1) Añade ~/.local/bin al PATH si aún no está:

     export PATH="\$HOME/.local/bin:\$PATH"

   Para hacerlo permanente, añade esa línea a ~/.bashrc (o ~/.profile) y
   abre una terminal nueva.

2) Genera el token de la API y guárdalo en la configuración:

     openssl rand -hex 32

   Copia el resultado en ~/.config/juicy-crush/config.toml como:
     token = "<valor-generado>"
   No compartas ni imprimas el token.

3) Instala y arranca el servicio systemd de usuario:

     mkdir -p ~/.config/systemd/user
     cp "${REPO_ROOT}/deploy/juicy-crush.service" ~/.config/systemd/user/juicy-crush.service
     systemctl --user daemon-reload
     systemctl --user enable --now juicy-crush
     systemctl --user status juicy-crush

   Para ver los logs: journalctl --user -u juicy-crush -f
EOF
