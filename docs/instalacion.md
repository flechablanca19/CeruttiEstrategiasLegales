# Instalación

## Requisitos

- Git
- Docker + `docker compose` (plugin v2)
- Python 3.9+
- OpenSSL (opcional, solo si se activa TLS)
- `cron` (opcional, para backups automáticos)

## 1. Clonar e inicializar submódulos

```bash
git clone <URL-del-repo> CELV1
cd CELV1
git submodule update --init --recursive
```

Esto descarga los submódulos declarados en `.gitmodules`:
`agency-agents/` y `markitdown/` (conversor PDF → Markdown).

## 2. Configurar `.env`

```bash
cp .env.example .env
chmod 600 .env
```

Editar como mínimo:

- `OPENROUTER_API_KEY`: clave de OpenRouter.
- `DEFAULT_OPENROUTER_MODEL`: modelo por defecto (`moonshotai/kimi-k3.2-flash`).
- `TIMEZONE`: zona horaria local.
- `FREELMAPI_API_KEY`: clave unificada de FreeLLMAPI (panel local en
  `http://127.0.0.1:3001`).
- `FREELMAPI_BASE_URL`: por defecto `http://freellmapi:3001/v1` (red interna Docker).
- `LOG_LEVEL`: nivel de logs (`DEBUG`, `INFO`, `WARNING`, `ERROR`).
- Para FreeLLMAPI en Docker, preparar `./freellmapi/.env` (`ENCRYPTION_KEY`),
  `./freellmapi/freellmapi.config.json` y `./freellmapi/data/freeapi.db` (ignorados por Git).

> El archivo `.env` está en `.gitignore` y nunca debe commitearse.

## 3. Instalación automática

```bash
./scripts/setup_all.sh
```

El script es idempotente y realiza:

1. Verificación de dependencias.
2. Creación de directorios y `.env`.
3. Verificación de los submódulos `agency-agents` y `markitdown`.
4. `docker compose up -d` (Nginx en HTTP local, sin certificados).
5. Arranque de `freellmapi` (Docker) y espera de salud.
6. Inicialización de `basededatos/documentos.db` (índice RAG existente).
7. Instalación del cronjob de backup (03:00 AM).

## 4. Instalación manual (equivalente)

```bash
docker compose up -d
./scripts/backup_db.sh

# Opcional (TLS, no necesario para el modo local HTTP):
# ./scripts/generate_ssl.sh
```

## 5. Conversión PDF → Markdown (opcional)

Colocar PDFs en `pdf/` y convertirlos a `markdown/`:

```bash
./scripts/convertir_pdf_a_md.sh           # modo manual
./scripts/convertir_pdf_a_md.sh --watch   # modo automático (vigilancia)
```

La primera ejecución instala las dependencias de MarkItDown en
`.markitdown-deps/` (sin `sudo`). La ingesta (`scripts/ingestar_docs.py`) ya
incluye `markdown/` como fuente RAG, pero está **desactivada** mientras no se
configure un proveedor de embeddings (Ollama fue eliminado).

## 6. Verificación y prueba de login

```bash
docker compose ps
curl http://127.0.0.1:9080/health
curl http://127.0.0.1:9091/api/health
docker compose ps
curl -m 5 -o /dev/null -w "freellmapi: %{http_code}\n" http://127.0.0.1:3001/api/ping
docker compose logs --tail=50 openwebui freellmapi authelia nginx-proxy
```

Flujo de acceso:

1. Abrir **http://127.0.0.1:9080** (sin HTTPS ni advertencias de certificado).
2. Nginx redirige a **http://127.0.0.1:9091** (portal HTTP local de Authelia).
3. Iniciar sesión con `soporte` / `soporte` (dev) y el TOTP del QR local
   `authelia/config/totp-soporte.png`.
4. Al volver a `http://127.0.0.1:9080`, OpenWebUI recibe los headers confiables y
   entra automáticamente sin pedir otro login.

Consultar `operacion.md` para ingesta y logs, y `seguridad.md` antes de exponer
el entorno fuera de localhost.
