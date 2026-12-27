# Arquitectura

![Arquitectura de servicios](assets/arquitectura.svg)

## Componentes

### `nginx-proxy`

- Expone en HTTP local: `127.0.0.1:9080` (OpenWebUI) y `127.0.0.1:9091` (portal Authelia).
- No usa TLS en desarrollo local; Nginx simula `https` hacia Authelia (que exige URLs
  seguras), reescribe la URL de redirección por defecto a HTTP y elimina el flag
  `Secure` de las cookies para que funcionen en `http://127.0.0.1`.
- Usa `auth_request` contra Authelia (`/api/authz/auth-request`, `AuthRequest`) antes de
  enviar el tráfico a OpenWebUI; sin sesión redirige al portal HTTP
  `http://127.0.0.1:9091/`.
- Inyecta los headers de identidad que devuelve Authelia:
  `Remote-User`, `Remote-Email`, `Remote-Name`, `Remote-Groups`.

### `authelia`

- Portal y proveedor de autenticación con 2FA TOTP, servido por HTTP local a través de
  Nginx en `http://127.0.0.1:9091` (Authelia escucha interno en `9091`).
- Configuración en `authelia/config/configuration.yml` y usuarios en
  `authelia/config/users.yml`.
- Política `two_factor` para `127.0.0.1` (grupo `admins`).
- Protección contra fuerza bruta (`regulation`: 5 intentos / 2 min, ban 5 min).
- Su almacenamiento local (`db.sqlite3`, usuario y TOTP de desarrollo) se guarda en
  `authelia/config/` (ignorado por Git). El contenedor corre como uid/gid `1000:1000`
  para mantener los archivos de configuración propiedad del usuario local.

### `openwebui`

- Interfaz web principal, protegida por Nginx/Authelia en `http://127.0.0.1:9080`.
- Puerto directo `127.0.0.1:9300` solo para depuración local en el host.
- Se conecta a **OpenRouter** (`https://openrouter.ai/api/v1`) y **FreeLLMAPI**
  (`http://freellmapi:3001/v1`) por la red interna, ambos compatibles con OpenAI.
  Sin Ollama ni modelos locales (`ENABLE_OLLAMA_API=false`).
- Las conexiones y claves se configuran en `OPENAI_API_BASE_URLS`/`OPENAI_API_KEYS`
  (desde `.env`) y quedan persistidas en `openai.api_base_urls`/`openai.api_keys`
  de `webui.db`.
- **Login delegado**: `ENABLE_LOGIN_FORM=false` y headers confiables
  (`WEBUI_AUTH_TRUSTED_EMAIL_HEADER=Remote-Email`,
  `WEBUI_AUTH_TRUSTED_NAME_HEADER=Remote-Name`,
  `WEBUI_AUTH_TRUSTED_GROUPS_HEADER=Remote-Groups`). El usuario autenticado en Authelia
  entra directo a OpenWebUI sin segundo formulario.
- Persistencia en el volumen Docker `openwebui_data` montado en `/app/backend/data`.

### `freellmapi`

- Agregador de modelos gratuitos compatible con OpenAI. Publicado solo en localhost:
  `127.0.0.1:3001 → 3001`; OpenWebUI lo consume por `http://freellmapi:3001/v1`.
- Configuración en `./freellmapi/.env` y `./freellmapi/freellmapi.config.json`; base
  SQLite en `./freellmapi/data/freeapi.db`. Todo `./freellmapi/` está ignorado por Git
  porque contiene claves cifradas y la clave unificada.
- Modelos principales: `auto` (enrutado automático) y el catálogo gratuito expuesto
  en `/v1/models`.

## Flujo de login

```text
Navegador → http://127.0.0.1:9080 (Nginx)
                │
                ├─ auth_request /auth ──▶ Authelia :9091 /api/authz/auth-request
                │                              │
                │                        sin sesión → 401
                │                              ▼
                │                    302 a http://127.0.0.1:9091/
                │                    (portal HTTP: usuario/clave + TOTP)
                │                              │
                ▼                        sesión válida
        proxy_pass a openwebui:8080 ◀── headers Remote-User/Email/Name/Groups
                │
                ▼
        OpenWebUI auto-login (trusted headers)
```

## Red y volúmenes

- Red bridge: `celv1_net`.
- Volúmenes Docker: `openwebui_data`.
- Directorio local ignorado: `./freellmapi/` (datos, config y secretos de FreeLLMAPI).
- Bind mounts: `./nginx/default.conf`, `./authelia/config` (`./ssl` solo si se activa TLS).

## Logging

- Driver `json-file` con rotación (`max-size: 10m`, `max-file: 3`) en todos los servicios.
- Nivel de OpenWebUI: `GLOBAL_LOG_LEVEL=INFO` y `LOG_LEVEL=INFO`.
- Consulta centralizada con `docker compose logs -f <servicio>`.
- Logs de scripts: `scripts/setup_all.log`, `scripts/backup.log`.

## Flujo de datos

```text
pdf/ ──scripts/convertir_pdf_a_md.sh (MarkItDown)──▶ markdown/
biblioteca/ + markdown/ + expedientes/
        │
        ▼
scripts/ingestar_docs.py (DESACTIVADO: sin proveedor de embeddings local)
        │
        ▼
basededatos/documentos.db (índice SQLite existente: texto + embedding float32 768 dim)
        │
        ▼
Agentes de investigación / expedientes (consulta sobre índice existente)
```

## Respaldos

```text
basededatos/documentos.db
        │  scripts/backup_db.sh (snapshot SQLite API + integrity_check)
        ▼
backups/backup_db_YYYYMMDD_HHMMSS.tar.gz  (documentos.db + metadata.txt)
        │  retención 14 días, cron diario 03:00
        ▼
purga automática de respaldos antiguos
```
