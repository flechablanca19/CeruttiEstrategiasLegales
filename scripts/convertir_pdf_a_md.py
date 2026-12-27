#!/usr/bin/env python3
"""
Conversión automática de PDF a Markdown usando el fork:
https://github.com/flechablanca19/markitdown

Carpetas por defecto:
  pdf/       -> PDFs de entrada
  markdown/  -> archivos .md generados (misma estructura de subcarpetas)

Uso manual:
  python3 scripts/convertir_pdf_a_md.py
  ./scripts/convertir_pdf_a_md.sh

Opciones:
  --input DIR       Carpeta de entrada (por defecto: pdf/)
  --output DIR      Carpeta de salida (por defecto: markdown/)
  --force           Reconvierte aunque el .md exista y esté actualizado
  --watch           Modo automático: vigila pdf/ cada N segundos
  --interval N      Intervalo de vigilancia en segundos (por defecto: 5)

Nota: para ejecutar directamente con python3 debe estar instalado markitdown.
El wrapper scripts/convertir_pdf_a_md.sh instala el fork automáticamente en
.markitdown-deps/ (carpeta local ignorada por Git).
"""

import argparse
import sys
import time
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_INPUT = PROJECT_ROOT / "pdf"
DEFAULT_OUTPUT = PROJECT_ROOT / "markdown"

try:
    from markitdown import MarkItDown
except ImportError:  # pragma: no cover
    MarkItDown = None
    _IMPORT_ERROR = (
        "Falta el paquete markitdown. Ejecutá ./scripts/convertir_pdf_a_md.sh "
        "(instala https://github.com/flechablanca19/markitdown en .markitdown-deps)."
    )
else:
    _IMPORT_ERROR = ""


def iterar_pdfs(input_dir: Path):
    """Devuelve PDFs recursivamente, ignorando archivos/carpetas ocultos."""
    if not input_dir.exists():
        return []
    resultado = []
    for ruta in sorted(input_dir.rglob("*")):
        if not ruta.is_file() or ruta.suffix.lower() != ".pdf":
            continue
        rel_parts = ruta.relative_to(input_dir).parts
        if any(part.startswith(".") for part in rel_parts):
            continue
        resultado.append(ruta)
    return resultado


def procesar(converter, input_dir: Path, output_dir: Path, force: bool, verbose: bool):
    """Convierte PDFs nuevos o modificados. Devuelve (convertidos, omitidos, errores)."""
    convertidos = omitidos = errores = 0
    for pdf in iterar_pdfs(input_dir):
        rel = pdf.relative_to(input_dir)
        destino = output_dir / rel.with_suffix(".md")

        if destino.exists() and not force:
            if destino.stat().st_mtime >= pdf.stat().st_mtime:
                omitidos += 1
                continue

        try:
            destino.parent.mkdir(parents=True, exist_ok=True)
            result = converter.convert(str(pdf))
            contenido = getattr(result, "markdown", None)
            if contenido is None:
                contenido = getattr(result, "text_content", "")
            destino.write_text(contenido or "", encoding="utf-8")
            convertidos += 1
            try:
                destino_mostrado = destino.relative_to(PROJECT_ROOT).as_posix()
            except ValueError:
                destino_mostrado = str(destino)
            print(f"✅ {rel.as_posix()} -> {destino_mostrado}")
        except Exception as exc:  # noqa: BLE001
            errores += 1
            print(f"❌ Error convirtiendo {rel.as_posix()}: {exc}", file=sys.stderr)

    if verbose or convertidos or errores:
        print(
            f"📊 {convertidos} convertidos, {omitidos} omitidos (sin cambios), "
            f"{errores} errores."
        )
    return convertidos, omitidos, errores


def main():
    parser = argparse.ArgumentParser(
        description="Convierte PDFs de pdf/ a Markdown en markdown/ usando MarkItDown."
    )
    parser.add_argument("--input", default=str(DEFAULT_INPUT), help="Carpeta de entrada de PDFs")
    parser.add_argument("--output", default=str(DEFAULT_OUTPUT), help="Carpeta de salida Markdown")
    parser.add_argument("--force", action="store_true", help="Reconvierte archivos existentes")
    parser.add_argument("--watch", action="store_true", help="Vigila la carpeta y convierte automáticamente")
    parser.add_argument("--interval", type=int, default=5, help="Segundos entre escaneos en --watch")
    args = parser.parse_args()

    if MarkItDown is None:
        print(f"❌ {_IMPORT_ERROR}", file=sys.stderr)
        return 2

    input_dir = Path(args.input).resolve()
    output_dir = Path(args.output).resolve()
    input_dir.mkdir(parents=True, exist_ok=True)
    output_dir.mkdir(parents=True, exist_ok=True)

    converter = MarkItDown(enable_plugins=False)

    if not args.watch:
        convertidos, omitidos, errores = procesar(
            converter, input_dir, output_dir, args.force, verbose=True
        )
        if convertidos == 0 and omitidos == 0 and errores == 0:
            print(f"📂 No hay PDFs para convertir en {input_dir}")
        return 1 if errores else 0

    print(
        f"👀 Modo automático activo: vigilando {input_dir} cada {args.interval}s "
        f"-> {output_dir} (Ctrl+C para detener)"
    )
    try:
        while True:
            procesar(converter, input_dir, output_dir, args.force, verbose=False)
            time.sleep(max(1, args.interval))
    except KeyboardInterrupt:
        print("\n🛑 Vigilancia detenida.")
        return 0


if __name__ == "__main__":
    sys.exit(main())
