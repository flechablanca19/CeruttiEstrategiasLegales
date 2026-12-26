#!/bin/bash
#
# scripts/generate_ssl.sh
# Genera un certificado autofirmado para desarrollo en ssl/ (ignorado por Git).
# Para producción, reemplazar por certificados de una CA real (Let's Encrypt, etc.).

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SSL_DIR="${PROJECT_ROOT}/ssl"
CERT_FILE="${SSL_DIR}/fullchain.pem"
KEY_FILE="${SSL_DIR}/privkey.pem"
DAYS="${SSL_DAYS:-365}"

mkdir -p "$SSL_DIR"

if [ -f "$CERT_FILE" ] && [ -f "$KEY_FILE" ]; then
    echo "✓ Certificados SSL ya existen en $SSL_DIR"
    exit 0
fi

if ! command -v openssl >/dev/null 2>&1; then
    echo "✗ openssl no está instalado" >&2
    exit 1
fi

echo "Generando certificado autofirmado para localhost (${DAYS} días)..."
openssl req -x509 -nodes -newkey rsa:2048 \
    -days "$DAYS" \
    -keyout "$KEY_FILE" \
    -out "$CERT_FILE" \
    -subj "/CN=localhost/O=CEL V1 AI Env" \
    -addext "subjectAltName=DNS:localhost,IP:127.0.0.1" \
    >/dev/null 2>&1

chmod 600 "$KEY_FILE"
chmod 644 "$CERT_FILE"
echo "✓ Certificado generado: $CERT_FILE"
echo "✓ Clave privada generada: $KEY_FILE"
