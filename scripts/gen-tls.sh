#!/usr/bin/env bash
# Genera un certificado autofirmado para el HTTPS integrado en juicy-crush.
set -euo pipefail

log() { printf '[juicy-tls] %s\n' "$*"; }
DIR="${HOME}/.local/share/juicy-crush/tls"
mkdir -p "$DIR"
IP=$(hostname -I | awk '{print $1}')

if [ -f "$DIR/cert.pem" ] && [ -f "$DIR/key.pem" ]; then
    log "Los certificados ya existen en $DIR"
else
    openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
        -keyout "$DIR/key.pem" -out "$DIR/cert.pem" \
        -subj "/CN=$IP" \
        -addext "subjectAltName=IP:$IP,DNS:localhost" >/dev/null 2>&1
    chmod 600 "$DIR/key.pem"
    log "Certificado generado en $DIR (CN=$IP)"
fi

cat <<EOF

Arranca el API con HTTPS integrado:

  juicy-crush serve --host 0.0.0.0 --tls-port 8443 \\
    --tls-cert "$DIR/cert.pem" --tls-key "$DIR/key.pem"

URL: https://$IP:8443
Copia "$DIR/cert.pem" al cliente o acepta el aviso de certificado autofirmado.
EOF
