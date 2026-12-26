# Instalación

## Requisitos

- Git
- Docker + `docker compose` (plugin v2)
- Python 3.9+
- OpenSSL
- `cron` (opcional, para backups automáticos)

## 1. Clonar e inicializar submódulos

```bash
git clone <URL-del-repo> CELV1
cd CELV1
git submodule update --init --recursive
```

Esto descarga `agency-agents/` según `.gitmodules`.

## 2. Configurar `.env`

```bash
cp .env.example .env
chmod 600 .env
```

Editar como mínimo:

- `OPENROUTER_API_KEY`: clave de OpenRouter (si se usan modelos remotos).
- `DEFAULT_OPENROUTER_MODEL`: modelo por defecto.
- `TIMEZONE`: zona horaria local.
- `OLLAMA_BASE_URL`: por defecto `http://localhost:9143` (puerto host del compose).
- `LOG_LEVEL`: nivel de logs (`DEBUG`, `INFO`, `WARNING`, `ERROR`).

> El archivo `.env` está en `.gitignore` y nunca debe commitearse.

## 3. Instalación automática

```bash
./scripts/setup_all.sh
```

El script es idempotente y realiza:

1. Verificación de dependencias.
2. Creación de directorios y `.env`.
3. Verificación del submódulo `agency-agents`.
4. Generación de certificados SSL de desarrollo.
5. `docker compose up -d`.
6. Descarga de modelos `nomic-embed-text` y `llava`.
7. Inicialización de `basededatos/documentos.db`.
8. Instalación del cronjob de backup (03:00 AM).

## 4. Instalación manual (equivalente)

```bash
./scripts/generate_ssl.sh
docker compose up -d
docker exec ollama ollama pull nomic-embed-text
docker exec ollama ollama pull llava
python3 scripts/ingestar_docs.py
./scripts/backup_db.sh
```

## 5. Verificación y prueba de login

```bash
docker compose ps
curl -k https://127.0.0.1:9443/health
curl http://localhost:9080/health
docker exec ollama ollama list
docker compose logs --tail=50 openwebui authelia nginx-proxy
```

Flujo de acceso:

1. Abrir **https://127.0.0.1:9443** (aceptar el certificado autofirmado).
2. Nginx redirige a **http://127.0.0.1:9091** (Authelia).
3. Iniciar sesión con `soporte` / `soporte` (dev) y registrar el dispositivo TOTP.
4. Al volver a `https://127.0.0.1:9443`, OpenWebUI recibe los headers confiables y
   entra automáticamente sin pedir otro login.

Consultar `operacion.md` para ingesta y logs, y `seguridad.md` antes de exponer
el entorno fuera de localhost.
