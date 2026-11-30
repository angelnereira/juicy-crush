#!/usr/bin/env bash
# Habilita HTTPS en el puerto 8443 usando nginx como reverse proxy del API local.
# Genera un certificado autofirmado (aceptar el aviso en el cliente la primera vez).
set -euo pipefail

log() { printf '[juicy-tls] %s\n' "$*"; }

if [ "$(id -u)" -eq 0 ]; then
    as_root() { "$@"; }
elif command -v sudo >/dev/null 2>&1; then
    as_root() { sudo "$@"; }
else
    log "ERROR: se necesita root o sudo." >&2
    exit 1
fi

if ! command -v nginx >/dev/null 2>&1; then
    log "Instalando nginx..."
    as_root apt-get update
    as_root apt-get install -y nginx
fi

CERT_DIR=/etc/nginx/juicy-crush
as_root mkdir -p "$CERT_DIR"
if [ ! -f "$CERT_DIR/cert.pem" ] || [ ! -f "$CERT_DIR/key.pem" ]; then
    log "Generando certificado autofirmado..."
    IP=$(hostname -I | awk '{print $1}')
    as_root openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
        -keyout "$CERT_DIR/key.pem" -out "$CERT_DIR/cert.pem" \
        -subj "/CN=$IP" \
        -addext "subjectAltName=IP:$IP,DNS:localhost" >/dev/null 2>&1
fi

CONF=/etc/nginx/sites-available/juicy-crush
log "Escribiendo $CONF..."
as_root tee "$CONF" >/dev/null <<'EOF'
server {
    listen 8443 ssl;
    server_name _;

    ssl_certificate     /etc/nginx/juicy-crush/cert.pem;
    ssl_certificate_key /etc/nginx/juicy-crush/key.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    client_max_body_size 8m;

    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_buffering off;
    }
}
EOF
as_root ln -sf "$CONF" /etc/nginx/sites-enabled/juicy-crush
as_root nginx -t
as_root systemctl restart nginx

IP=$(hostname -I | awk '{print $1}')
cat <<EOF

[juicy-tls] Listo.
  API local:  http://127.0.0.1:8080
  HTTPS LAN:  https://$IP:8443
  Copia el certificado $CERT_DIR/cert.pem al cliente o acepta el aviso
  de certificado autofirmado la primera vez.
EOF
