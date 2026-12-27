#!/usr/bin/env python3
"""
Script de ingesta multimodal (DESACTIVADO): procesaba archivos de biblioteca/,
markdown/ y expedientes/, generaba embeddings locales con Ollama y los guardaba
en SQLite.

Estado actual: CEL V1 usa solo OpenRouter y FreeLLMAPI (sin LLM locales), por lo
que no hay proveedor de embeddings para regenerar el índice. El código se conserva
para una futura adaptación a un proveedor externo de embeddings.

Uso:
  python3 scripts/ingestar_docs.py   # informa que la ingesta está desactivada
"""

import base64
import hashlib
import json
import os
import sqlite3
import sys
import urllib.error
import urllib.request
from array import array
from pathlib import Path

# Directories
PROJECT_ROOT = Path(__file__).resolve().parent.parent
BIBLIOTECA_DIR = PROJECT_ROOT / "biblioteca"
MARKDOWN_DIR = PROJECT_ROOT / "markdown"
EXPEDIENTES_DIR = PROJECT_ROOT / "expedientes"
BASE_DATOS_DIR = PROJECT_ROOT / "basededatos"
DB_PATH = BASE_DATOS_DIR / "documentos.db"

TEXT_EXTENSIONS = {".txt", ".md", ".csv", ".pdf"}
IMAGE_EXTENSIONS = {".png", ".jpg", ".jpeg", ".webp"}


def cargar_env():
    """Carga variables simples del archivo .env del proyecto si existe."""
    env_path = PROJECT_ROOT / ".env"
    if not env_path.is_file():
        return
    for line in env_path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        os.environ.setdefault(key.strip(), value.strip())


def ollama_base_url():
    return os.environ.get("OLLAMA_BASE_URL", "http://localhost:11434").rstrip("/")


def modelo_embedding():
    return os.environ.get("LOCAL_EMBEDDING_MODEL", "nomic-embed-text")


def modelo_vision():
    return os.environ.get("LOCAL_VISION_MODEL", "llava")


def _post_json(url, payload, timeout=120):
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=data,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def extraer_texto_archivo(ruta_archivo: Path) -> str:
    """Extraer texto de PDF, TXT, DOCX, MD, CSV o describir imágenes con llava."""
    extension = ruta_archivo.suffix.lower()
    try:
        if extension in {".txt", ".md"}:
            return ruta_archivo.read_text(encoding="utf-8", errors="replace")

        if extension == ".csv":
            return " ".join(
                linea.strip()
                for linea in ruta_archivo.read_text(encoding="utf-8", errors="replace").splitlines()
            )

        if extension == ".pdf":
            try:
                import fitz  # PyMuPDF
            except ImportError:
                print(f"⚠️  PyMuPDF no disponible para {ruta_archivo.name} (pip install pymupdf)")
                return ""
            with fitz.open(str(ruta_archivo)) as doc:
                return "".join(pagina.get_text() for pagina in doc)

        if extension in IMAGE_EXTENSIONS:
            try:
                b64 = base64.b64encode(ruta_archivo.read_bytes()).decode("ascii")
                response = _post_json(
                    f"{ollama_base_url()}/api/generate",
                    {
                        "model": modelo_vision(),
                        "prompt": "Describe esta imagen en detalle para búsqueda semántica.",
                        "images": [b64],
                        "stream": False,
                    },
                )
                return response.get("response", "") or f"[Imagen: {ruta_archivo.name}]"
            except Exception as exc:  # noqa: BLE001
                print(f"⚠️  No se pudo describir la imagen {ruta_archivo.name}: {exc}")
                return ""

        print(f"⚠️  Formato no soportado: {extension} ({ruta_archivo.name})")
        return ""
    except Exception as exc:  # noqa: BLE001
        print(f"❌ Error leyendo {ruta_archivo.name}: {exc}")
        return ""


def generar_embedding(texto: str):
    """Generar embedding usando el modelo configurado de Ollama vía HTTP."""
    url = f"{ollama_base_url()}/api/embed"
    try:
        response = _post_json(url, {"model": modelo_embedding(), "input": texto})
        embeddings = response.get("embeddings")
        if embeddings:
            return embeddings[0]
    except Exception:
        pass  # Intentar endpoint legacy

    try:
        response = _post_json(
            f"{ollama_base_url()}/api/embeddings",
            {"model": modelo_embedding(), "prompt": texto},
        )
        return response.get("embedding") or None
    except Exception as exc:  # noqa: BLE001
        print(f"❌ Error generando embedding (¿Ollama activo en {ollama_base_url()}?): {exc}")
        return None


def inicializar_base_datos():
    """Inicializar SQLite y la tabla documentos (idempotente)."""
    BASE_DATOS_DIR.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(DB_PATH))
    try:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS documentos (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                filename TEXT NOT NULL,
                relative_path TEXT NOT NULL,
                file_hash TEXT NOT NULL,
                content TEXT,
                embedding_blob BLOB,
                embedding_dim INTEGER,
                filetype TEXT,
                uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                UNIQUE (relative_path, file_hash)
            )
            """
        )
        conn.commit()
    finally:
        conn.close()


def iterar_archivos(base: Path):
    """Itera recursivamente archivos soportados, ignorando ocultos."""
    if not base.exists():
        return
    for ruta in sorted(base.rglob("*")):
        if not ruta.is_file():
            continue
        if any(part.startswith(".") for part in ruta.relative_to(base).parts):
            continue
        if ruta.suffix.lower() in TEXT_EXTENSIONS | IMAGE_EXTENSIONS:
            yield ruta


def proceso_archivos():
    """Procesar todos los archivos de biblioteca/ y expedientes/."""
    print("🔍 Iniciando proceso de ingesta de documentos...")
    inicializar_base_datos()

    procesados = 0
    omitidos = 0
    errores = 0

    for base in (BIBLIOTECA_DIR, MARKDOWN_DIR, EXPEDIENTES_DIR):
        for ruta in iterar_archivos(base):
            rel = ruta.relative_to(PROJECT_ROOT).as_posix()
            try:
                contenido_bytes = ruta.read_bytes()
                file_hash = hashlib.sha256(contenido_bytes).hexdigest()
                filetype = ruta.suffix.lstrip(".").lower()

                conn = sqlite3.connect(str(DB_PATH))
                try:
                    existe = conn.execute(
                        "SELECT 1 FROM documentos WHERE relative_path = ? AND file_hash = ?",
                        (rel, file_hash),
                    ).fetchone()
                    if existe:
                        omitidos += 1
                        continue

                    texto = extraer_texto_archivo(ruta)
                    if not texto or len(texto.strip()) <= 10:
                        omitidos += 1
                        continue

                    embedding = generar_embedding(texto)
                    if not embedding:
                        errores += 1
                        print(f"⚠️  Sin embedding para: {rel}")
                        continue

                    blob = array("f", embedding).tobytes()
                    conn.execute(
                        """
                        INSERT OR REPLACE INTO documentos
                            (filename, relative_path, file_hash, content,
                             embedding_blob, embedding_dim, filetype)
                        VALUES (?, ?, ?, ?, ?, ?, ?)
                        """,
                        (ruta.name, rel, file_hash, texto, blob, len(embedding), filetype),
                    )
                    conn.commit()
                    procesados += 1
                    print(f"✅ Procesado: {rel} (dim={len(embedding)})")
                finally:
                    conn.close()
            except Exception as exc:  # noqa: BLE001
                errores += 1
                print(f"❌ Error procesando {rel}: {exc}")

    print(
        f"\n📊 Proceso completado: {procesados} procesados, "
        f"{omitidos} omitidos, {errores} errores."
    )
    print(f"📁 Base de datos ubicada en: {DB_PATH}")
    return 0


if __name__ == "__main__":
    cargar_env()
    print(
        "ℹ️  Ingesta RAG SQLite desactivada: Ollama fue eliminado y no hay "
        "proveedor de embeddings configurado.\n"
        "   El índice existente en basededatos/documentos.db se conserva; "
        "adaptar este script si se agrega un proveedor de embeddings."
    )
    sys.exit(0)
