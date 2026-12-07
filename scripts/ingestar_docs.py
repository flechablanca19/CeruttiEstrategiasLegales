#!/usr/bin/env python3
"""
Script de ingesta multimodal: procesa archivos de biblioteca/ y expedientes/
Genera embeddings locales con Ollama y los guarda en SQLite con sqlite-vec.
"""

import os
import sys
import json
import hashlib
from pathlib import Path
from datetime import datetime

# Directories
PROJECT_ROOT = Path(__file__).parent.parent
BIBLIOTECA_DIR = PROJECT_ROOT / "biblioteca"
EXPEDIENTES_DIR = PROJECT_ROOT / "expedientes"
BASE_DATOS_DIR = PROJECT_ROOT / "basededatos"
DB_PATH = BASE_DATOS_DIR / "documentos.db"

# Ensure directories exist
BIBLIOTECA_DIR.mkdir(parents=True, exist_ok=True)
EXPEDIENTES_DIR.mkdir(parents=True, exist_ok=True)
BASE_DATOS_DIR.mkdir(parents=True, exist_ok=True)

def instalar_sqlite_vec():
    """Intentar importar sqlite-vec o crear alternativa estructurada."""
    try:
        import sqlite_vec
        return sqlite_vec
    except ImportError:
        pass
    
    try:
        # Fallback: usar extensión cargada si está disponible
        import sqlite3
        conn = sqlite3.connect(str(DB_PATH))
        conn.execute("CREATE VIRTUAL TABLE IF NOT EXISTS documentos USING vec0(embedding FLOAT[768])")
        conn.close()
        return None
    except ImportError:
        pass
    
    # Fallback puro: tabla estructurada sin índice vectorial nativo
    return "structured"

def obtener_modelo_embedding():
    """Obtener el modelo de embedding de Ollama (nomic-embed-text)."""
    try:
        import ollama
        return ollama
    except ImportError:
        print("⚠️  Ollama Python client no instalado. Instalando...")
        import subprocess
        subprocess.run([sys.executable, "-m", "pip", "install", "ollama"], check=True)
        import ollama
        return ollama

def extraer_texto_archivo(ruta_archivo):
    """Extraer texto de varios formatos: PDF, TXT, DOCX, MD, CSV."""
    texto = ""
    extension = ruta_archivo.suffix.lower()
    
    try:
        if extension == ".txt":
            with open(ruta_archivo, "r", encoding="utf-8", errors="replace") as f:
                texto = f.read()
                
        elif extension == ".md":
            with open(ruta_archivo, "r", encoding="utf-8", errors="replace") as f:
                texto = f.read()
                
        elif extension == ".csv":
            with open(ruta_archivo, "r", encoding="utf-8", errors="replace") as f:
                lineas = f.readlines()
                for linea in lineas:
                    texto += linea.strip() + " "
                    
        elif extension == ".pdf":
            # Usar PyMuPDF si está disponible
            try:
                import fitz
                doc = fitz.open(str(ruta_archivo))
                for pagina in doc:
                    texto += pagina.get_text()
                doc.close()
            except ImportError:
                print(f"⚠️  PyMuPDF no disponible para {ruta_archivo.name}")
                
        elif extension in [".png", ".jpg", ".jpeg"]:
            # Imágenes: usar modelo multimodal Ollama para descripción
            try:
                import ollama
                with open(ruta_archivo, "rb") as f:
                    response = ollama.generate(
                        model="llava",
                        prompt="Describe este objeto, escena o texto importante en esta imagen en detalle para fines de búsqueda semántica:",
                        images=[f.read()]
                    )
                texto = response.get("response", "") or f"[Imagen: {ruta_archivo.name}]"
            except ImportError:
                print(f"⚠️  No se puede procesar imagen {ruta_archivo.name} sin Ollama")
                texto = f"[Imagen: {ruta_archivo.name}]"
            except Exception as e:
                print(f"⚠️  Error procesando imagen: {e}")
                texto = f"[Imagen: {ruta_archivo.name}]"
                
        else:
            print(f"⚠️  Formato no soportado: {extension}")
            texto = f"[Archivo: {ruta_archivo.name}]"
            
    except Exception as e:
        print(f"❌ Error leyendo {ruta_archivo.name}: {e}")
        texto = f"[Error: {ruta_archivo.name}]"
    
    return texto

def generar_embedding(ollama_client, texto):
    """Generar embedding usando el modelo nomic-embed-text de Ollama."""
    try:
        response = ollama_client.embed(
            model="nomic-embed-text",
            input=texto
        )
        return response.get("embedding", [])
    except Exception as e:
        print(f"❌ Error generando embedding: {e}")
        return None

def inicializar_base_datos(sqlite_vec):
    """Inicializar la base de datos SQLite con tabla de documentos."""
    conn = sqlite3.connect(str(DB_PATH))
    
    if sqlite_vec:
        # Usar sqlite-vec para índice vectorial
        try:
            conn.load_extension(sqlite_vec.__file__)
        except Exception as e:
            print(f"⚠️  No se pudo cargar sqlite-vec: {e}")
            sqlite_vec = None
    
    if sqlite_vec:
        conn.execute("""
            CREATE VIRTUAL TABLE IF NOT EXISTS documentos_idx 
            USING vec0(embedding FLOAT[768])
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS documentos_meta (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                filename TEXT NOT NULL,
                file_hash TEXT NOT NULL,
                filetype TEXT,
                uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                chunk_size INTEGER
            )
        """)
    else:
        # Tabla estructurada como fallback
        conn.execute("""
            CREATE TABLE IF NOT EXISTS documentos (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                filename TEXT NOT NULL,
                file_hash TEXT NOT NULL,
                content TEXT,
                embedding_blob BLOB,
                filetype TEXT,
                uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)
    
    conn.commit()
    conn.close()

def procesar_archivos():
    """Procesar todos los archivos de biblioteca/ y expedientes/."""
    print("🔍 Iniciando proceso de ingesta de documentos...")
    
    # Instalar sqlite-vec si está disponible
    sqlite_vec = instalar_sqlite_vec()
    
    # Inicializar base de datos
    inicializar_base_datos(sqlite_vec)
    
    # Obtener modelo embedding
    ollama = obtener_modelo_embedding()
    
    # Colectar todos los archivos
    archivos_procesados = []
    
    # Procesar biblioteca/
    if BIBLIOTECA_DIR.exists():
        for ruta in sorted(BIBLIOTECA_DIR.iterdir()):
            if ruta.is_file():
                hash_file = hashlib.sha256(ruta.read_bytes()).hexdigest()[:16]
                texto = extraer_texto_archivo(ruta)
                
                if texto and not texto.startswith("[") and len(texto.strip()) > 10:
                    embedding = generar_embedding(ollama, texto)
                    
                    if embedding:
                        conn = sqlite3.connect(str(DB_PATH))
                        filetype = ruta.suffix.lstrip('.')
                        
                        if sqlite_vec:
                            try:
                                conn.execute(
                                    "INSERT INTO documentos_idx (embedding, filename, file_hash, filetype, chunk_size) VALUES (?, ?, ?, ?, ?)",
                                    [embedding, ruta.name, hash_file, filetype, len(texto)]
                                )
                                conn.execute(
                                    "INSERT INTO documentos_meta (filename, file_hash, filetype, chunk_size) VALUES (?, ?, ?, ?)",
                                    [ruta.name, hash_file, filetype, len(texto)]
                                )
                            except Exception as e:
                                print(f"⚠️  Error insertando con vec: {e}")
                                # Fallback a tabla estructurada
                                embedding_blob = bytes(array('f', embedding))
                                conn.execute(
                                    "INSERT INTO documentos (filename, file_hash, content, embedding_blob, filetype) VALUES (?, ?, ?, ?, ?)",
                                    [ruta.name, hash_file, texto, embedding_blob, filetype]
                                )
                        else:
                            embedding_blob = bytes(array('f', embedding))
                            conn.execute(
                                "INSERT INTO documentos (filename, file_hash, content, embedding_blob, filetype) VALUES (?, ?, ?, ?, ?)",
                                [ruta.name, hash_file, texto, embedding_blob, filetype]
                            )
                        
                        conn.commit()
                        conn.close()
                        
                        archivos_procesados.append({
                            "nombre": ruta.name,
                            "tipo": filetype,
                            "texto_len": len(texto),
                            "embedding_dim": len(embedding) if embedding else 0
                        })
                        print(f"✅ Procesado: {ruta.name}")
                    else:
                        print(f"⚠️  No se pudo generar embedding para: {ruta.name}")
    
    # Procesar expedientes/
    if EXPEDIENTES_DIR.exists():
        for ruta in sorted(EXPEDIENTES_DIR.iterdir()):
            if ruta.is_file():
                hash_file = hashlib.sha256(ruta.read_bytes()).hexdigest()[:16]
                texto = extraer_texto_archivo(ruta)
                
                if texto and not texto.startswith("[") and len(texto.strip()) > 10:
                    embedding = generar_embedding(ollama, texto)
                    
                    if embedding:
                        conn = sqlite3.connect(str(DB_PATH))
                        filetype = ruta.suffix.lstrip('.')
                        
                        if sqlite_vec:
                            try:
                                conn.execute(
                                    "INSERT INTO documentos_idx (embedding, filename, file_hash, filetype, chunk_size) VALUES (?, ?, ?, ?, ?)",
                                    [embedding, ruta.name, hash_file, filetype, len(texto)]
                                )
                                conn.execute(
                                    "INSERT INTO documentos_meta (filename, file_hash, filetype, chunk_size) VALUES (?, ?, ?, ?)",
                                    [ruta.name, hash_file, filetype, len(texto)]
                                )
                            except Exception as e:
                                print(f"⚠️  Error insertando con vec: {e}")
                                embedding_blob = bytes(array('f', embedding))
                                conn.execute(
                                    "INSERT INTO documentos (filename, file_hash, content, embedding_blob, filetype) VALUES (?, ?, ?, ?, ?)",
                                    [ruta.name, hash_file, texto, embedding_blob, filetype]
                                )
                        else:
                            embedding_blob = bytes(array('f', embedding))
                            conn.execute(
                                "INSERT INTO documentos (filename, file_hash, content, embedding_blob, filetype) VALUES (?, ?, ?, ?, ?)",
                                [ruta.name, hash_file, texto, embedding_blob, filetype]
                            )
                        
                        conn.commit()
                        conn.close()
                        
                        archivos_procesados.append({
                            "nombre": ruta.name,
                            "tipo": filetype,
                            "texto_len": len(texto),
                            "embedding_dim": len(embedding) if embedding else 0
                        })
                        print(f"✅ Procesado: {ruta.name}")
                    else:
                        print(f"⚠️  No se pudo generar embedding para: {ruta.name}")
    
    print(f"\n📊 Proceso completado. {len(archivos_procesados)} archivos procesados.")
    print(f"📁 Base de datos ubicada en: {DB_PATH}")
    
    return 0

if __name__ == "__main__":
    import sqlite3
    from array import array
    
    sys.exit(procesar_archivos())