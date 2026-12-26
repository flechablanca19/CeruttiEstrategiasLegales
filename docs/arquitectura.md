# Arquitectura

![Arquitectura de servicios](assets/arquitectura.svg)

## Componentes

### `nginx-proxy`

- Expone `9080` (HTTP) y `9443` (HTTPS).
- Redirige todo el tráfico HTTP hacia HTTPS en el puerto `9443`.
- Termina TLS con los certificados de `ssl/` montados en `/etc/nginx/ssl`.
- Usa `auth_request` contra Authelia (`/api/authz/forward-auth`) antes de enviar
  el tráfico a OpenWebUI.
- Inyecta los headers de identidad que devuelve Authelia:
  `Remote-User`, `Remote-Email`, `Remote-Name`, `Remote-Groups`.

### `authelia`

- Portal y proveedor de autenticación con 2FA TOTP.
- Configuración en `authelia/config/configuration.yml` y usuarios en
  `authelia/config/users.yml`.
- Política `two_factor` para `localhost` (grupo `admins`).
- Protección contra fuerza bruta (`regulation`: 5 intentos / 2 min, ban 5 min).
- Su almacenamiento local (`db.sqlite3`) se crea en `authelia/config/` (ignorado por Git).

### `openwebui`

- Interfaz web principal, protegida por Nginx/Authelia en `9443`.
- Puerto directo `127.0.0.1:9300` solo para depuración local en el host.
- Se conecta a Ollama por la red interna (`http://ollama:11434`).
- Usa OpenRouter como backend compatible con OpenAI (`OPENAI_API_BASE_URL`,
  `OPENAI_API_KEY` desde `.env`).
- **Login delegado**: `ENABLE_LOGIN_FORM=false` y headers confiables
  (`WEBUI_AUTH_TRUSTED_EMAIL_HEADER=Remote-Email`,
  `WEBUI_AUTH_TRUSTED_NAME_HEADER=Remote-Name`,
  `WEBUI_AUTH_TRUSTED_GROUPS_HEADER=Remote-Groups`). El usuario autenticado en Authelia
  entra directo a OpenWebUI sin segundo formulario.
- Persistencia en el volumen Docker `openwebui_data`.

### `ollama`

- Motor de modelos locales. Publicado en `9143 → 11434`.
- Modelos esperados: `nomic-embed-text` (embeddings) y `llava` (visión).
- Persistencia en el volumen Docker `ollama_models`.

## Flujo de login

```text
Navegador → https://127.0.0.1:9443 (Nginx)
                │
                ├─ auth_request /auth ──▶ Authelia :9091 /api/authz/forward-auth
                │                              │
                │                        sin sesión → 401
                │                              ▼
                │                    302 a http://127.0.0.1:9091/?rd=...
                │                    (login usuario/clave + TOTP)
                │                              │
                ▼                        sesión válida
        proxy_pass a openwebui:8080 ◀── headers Remote-User/Email/Name/Groups
                │
                ▼
        OpenWebUI auto-login (trusted headers)
```

## Red y volúmenes

- Red bridge: `celv1_net`.
- Volúmenes Docker: `ollama_models`, `openwebui_data`.
- Bind mounts: `./nginx/default.conf`, `./ssl`, `./authelia/config`.

## Logging

- Driver `json-file` con rotación (`max-size: 10m`, `max-file: 3`) en todos los servicios.
- Nivel de OpenWebUI: `GLOBAL_LOG_LEVEL=INFO` y `LOG_LEVEL=INFO`.
- Consulta centralizada con `docker compose logs -f <servicio>`.
- Logs de scripts: `scripts/setup_all.log`, `scripts/backup.log`.

## Flujo de datos

```text
biblioteca/ + expedientes/
        │
        ▼
scripts/ingestar_docs.py ──POST /api/embed──▶ ollama (nomic-embed-text)
        │                                      └─ llava (descripción de imágenes)
        ▼
basededatos/documentos.db (SQLite: texto + embedding float32)
        │
        ▼
Agentes de investigación / expedientes (consulta semántica)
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
