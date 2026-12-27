#!/bin/bash
#
# scripts/convertir_pdf_a_md.sh
# Convierte PDFs de pdf/ a Markdown en markdown/ usando el fork
# flechablanca19/markitdown. Instala automáticamente las dependencias locales
# en .markitdown-deps/ (ignorada por Git) si hace falta.
#
# Uso manual:
#   ./scripts/convertir_pdf_a_md.sh
#   ./scripts/convertir_pdf_a_md.sh --force
#
# Modo automático (vigila pdf/ y convierte lo que aparezca):
#   ./scripts/convertir_pdf_a_md.sh --watch
#
# Extras para pasar al script Python:
#   --input DIR --output DIR --interval SEGUNDOS

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEPS_DIR="${PROJECT_ROOT}/.markitdown-deps"
MARKITDOWN_SRC="${PROJECT_ROOT}/markitdown/packages/markitdown"

if [ ! -d "$MARKITDOWN_SRC" ]; then
    echo "❌ Falta el submódulo markitdown. Ejecutá:" >&2
    echo "   git submodule update --init --recursive" >&2
    exit 1
fi

if [ ! -f "${DEPS_DIR}/markitdown/__init__.py" ]; then
    echo "⚙️  Instalando markitdown (fork flechablanca19) en .markitdown-deps/..."
    mkdir -p "$DEPS_DIR"
    python3 -m pip install --quiet --no-warn-conflicts --target "$DEPS_DIR" "${MARKITDOWN_SRC}[pdf]"
fi

export PYTHONPATH="${DEPS_DIR}${PYTHONPATH:+:${PYTHONPATH}}"
export PYTHONUNBUFFERED=1
exec python3 "${PROJECT_ROOT}/scripts/convertir_pdf_a_md.py" "$@"
