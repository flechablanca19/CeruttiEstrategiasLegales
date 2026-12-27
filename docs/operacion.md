# Operación y mantenimiento

## Conversión PDF → Markdown

Las carpetas de trabajo son:

- `pdf/` — dejar aquí los PDFs de entrada (ignorada por Git, admite subcarpetas).
- `markdown/` — salida `.md` generada (ignorada por Git, replica las subcarpetas).

El conversor usa el submódulo [`markitdown/`](../markitdown) (fork
`flechablanca19/markitdown`). El wrapper instala las dependencias de forma
local en `.markitdown-deps/` (ignorada por Git) la primera vez que se ejecuta.

**Modo manual** (convierte lo pendiente y termina):

```bash
./scripts/convertir_pdf_a_md.sh
# o forzar reconversión de todo:
./scripts/convertir_pdf_a_md.sh --force
```

**Modo automático** (vigila `pdf/` cada 5 segundos hasta `Ctrl+C`):

```bash
./scripts/convertir_pdf_a_md.sh --watch
# intervalo personalizado:
./scripts/convertir_pdf_a_md.sh --watch --interval 10
```

- Solo convierte PDFs nuevos o modificados respecto a su `.md`.
- Se puede lanzar desde el agente o dejarlo en segundo plano:
  `nohup ./scripts/convertir_pdf_a_md.sh --watch >/dev/null 2>&1 &`.
- Los `.md` generados en `markdown/` se incorporan a la base RAG cuando se ejecuta
  `scripts/ingestar_docs.py` (ver siguiente sección).

## Ingesta de documentos (RAG) — desactivada

Los LLM locales (Ollama) fueron eliminados; los proveedores activos son solo
**OpenRouter** y **FreeLLMAPI**. El índice SQLite existente en
`basededatos/documentos.db` (embeddings float32 de 768 dimensiones) se conserva
para consultas sobre el corpus ya indexado, pero **no se puede regenerar** sin un
proveedor de embeddings. `scripts/ingestar_docs.py` queda desactivado con un
mensaje explícito.

- El RAG de archivos dentro de OpenWebUI sigue usando su embedding interno
  (`sentence-transformers`, sin Ollama).
- Formatos del corpus: `.txt`, `.md`, `.csv`, `.pdf`, `.png`, `.jpg`, `.jpeg`, `.webp`.
- Duplicados históricos: por `(relative_path, file_hash)`.
- Si en el futuro se configura un proveedor de embeddings, adaptar
  `scripts/ingestar_docs.py` al endpoint correspondiente.

## Backups

```bash
./scripts/backup_db.sh
```

- Genera `backups/backup_db_YYYYMMDD_HHMMSS.tar.gz` con `documentos.db` y `metadata.txt`.
- Verifica integridad con `PRAGMA integrity_check`.
- Retención: 14 días.
- Cron instalado por `setup_all.sh`:

```cron
0 3 * * * /ruta/a/CELV1/scripts/backup_db.sh
```

- Log: `scripts/backup.log`.

Restaurar un backup:

```bash
tar -xzf backups/backup_db_YYYYMMDD_HHMMSS.tar.gz -C /tmp/restore
cp /tmp/restore/documentos.db basededatos/documentos.db
```

## Modo HTTP local y TLS opcional

- El entorno local funciona **sin HTTPS** en `http://127.0.0.1:9080` (OpenWebUI) y
  `http://127.0.0.1:9091` (portal Authelia).
- Authelia v4.39 exige URLs `https` en su configuración; `nginx/default.conf` lo
  adapta internamente (cabeceras `X-Forwarded-Proto https`, reescritura de la URL
  de redirección a `http` y `proxy_cookie_flags ~ nosecure`).
- `./scripts/generate_ssl.sh` sigue disponible para generar certificados
  autofirmados (`ssl/fullchain.pem`, `ssl/privkey.pem`) si se desea activar TLS en
  producción. En ese caso, reemplazar por certificados de una CA confiable.

## Login y sesiones (Authelia + OpenWebUI)

- Acceso normal: **http://127.0.0.1:9080**.
- Portal de Authelia: **http://127.0.0.1:9091** (HTTP vía Nginx; Authelia escucha interno en `9091`).
- Usar `127.0.0.1` (no `localhost`) para que coincida la cookie y la política de Authelia.
- Primer login de desarrollo: usuario `soporte` / contraseña `soporte` + TOTP.
  Escanear el QR local `authelia/config/totp-soporte.png` (o usar el URI de
  `authelia/config/totp-soporte.txt`). Ambos están ignorados por Git.
- El login es único: Authelia valida usuario + TOTP y Nginx pasa los headers
  `Remote-User`, `Remote-Email`, `Remote-Name`, `Remote-Groups` a OpenWebUI.
- OpenWebUI tiene `ENABLE_LOGIN_FORM=false`; el puerto directo `127.0.0.1:9300`
  queda solo para depuración local.
- Si se cambia el dominio o se accede desde otra máquina, actualizar:
  `authelia/config/configuration.yml` (`cookies`, `authelia_url`, `rules`),
  `nginx/default.conf` (`server_name`, `location @error401`, `sub_filter` y
  puertos `9080`/`9091`).

## Logs y diagnóstico

```bash
docker compose ps
docker compose logs -f --tail=100 openwebui
docker compose logs -f --tail=100 authelia
docker compose logs -f --tail=100 nginx-proxy
docker compose logs -f --tail=100 freellmapi
tail -f scripts/setup_all.log
tail -f scripts/backup.log
```

- Todos los contenedores usan rotación `json-file` (`10m` × 3 archivos).
- OpenWebUI emite logs en nivel `INFO` (`GLOBAL_LOG_LEVEL`, `LOG_LEVEL`).
- Para más detalle temporalmente: cambiar `GLOBAL_LOG_LEVEL=DEBUG` en
  `docker-compose.yml` y reiniciar `openwebui`.

Puntos de control:

- `curl http://127.0.0.1:9080/health`
- `curl http://127.0.0.1:9091/api/health`
- `curl http://127.0.0.1:3001/api/ping`
- `curl http://127.0.0.1:3001/v1/models` (requiere `Authorization: Bearer <clave unificada>`)

## Solución de problemas de login

| Síntoma | Causa probable | Acción |
|---|---|---|
| Bucle de redirección a 9091 o error 500 en `/auth` | Cookie/dominio o `authelia_url` no coincide, o endpoint equivocado | Verificar `session.cookies`, `authelia_url=https://127.0.0.1:9091`, `sub_filter`/`proxy_cookie_flags` en Nginx y `/api/authz/auth-request` |
| OpenWebUI pide login o muestra error | Header `Remote-Email` no llega | Revisar `docker compose logs nginx-proxy` y bloque `location /auth` |
| 401 tras login | Usuario sin grupo `admins` o política incorrecta | Revisar `users.yml` y `access_control` |
| TOTP rechazado | Reloj desincronizado | Verificar hora del host/contenedor (`TZ`) y código de 6 dígitos |
| Redirección final a `https://127.0.0.1:9080` | `sub_filter` de Nginx no reescribió el JSON de Authelia | Revisar `proxy_set_header Accept-Encoding ""` y `sub_filter` en el portal `8080` |

## Proveedores de modelos (OpenRouter + FreeLLMAPI)

No hay LLM locales instalados. OpenWebUI usa dos conexiones OpenAI-compatibles:

| Proveedor | URL base | Uso |
|---|---|---|
| **OpenRouter** | `https://openrouter.ai/api/v1` | Remoto. Modelo por defecto `moonshotai/kimi-k3.2-flash`; catálogo de pago/gratuito con tools y visión. |
| **FreeLLMAPI** | `http://freellmapi:3001/v1` (host `127.0.0.1:3001`) | Agregador gratuito. Modelo `auto` enruta al proveedor disponible; catálogo amplio en `/v1/models`. |

- `docker-compose.yml` define `OPENAI_API_BASE_URLS` y `OPENAI_API_KEYS` con ambos
  proveedores y fija `ENABLE_OLLAMA_API=false`.
- OpenWebUI persiste la configuración en la tabla `config` de `webui.db`
  (`openai.api_base_urls`, `openai.api_keys`, `ollama.enable=false`). Si se pierde
  el volumen `openwebui_data`, las variables del compose recrean ambos proveedores.
- FreeLLMAPI vive en `./freellmapi/` (ignorado por Git): `.env` con
  `ENCRYPTION_KEY`, `freellmapi.config.json` y `data/freeapi.db`. Su clave unificada
  se expone como `FREELMAPI_API_KEY` en `.env`.

Verificar conexiones:

```bash
docker compose ps
curl http://127.0.0.1:9080/health
curl http://127.0.0.1:3001/api/ping
docker compose logs --tail=50 openwebui freellmapi
```

Prueba rápida de FreeLLMAPI (sin imprimir la clave):

```bash
set -a; . ./.env; set +a
curl -s -m 90 http://127.0.0.1:3001/v1/chat/completions \
  -H "Authorization: Bearer $FREELMAPI_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"auto","messages":[{"role":"user","content":"Responde solo OK."}]}'
```

## Mantenimiento habitual

| Tarea | Frecuencia | Comando |
|---|---|---|
| Backups | Diario (cron) | `scripts/backup_db.sh` |
| Ingesta de nuevos documentos | Desactivada sin proveedor de embeddings | `python3 scripts/ingestar_docs.py` (informa error) |
| Revisar logs | Semanal | `docker compose logs --tail=200` |
| Actualizar submódulo | Mensual/revisado | `git submodule update --remote` |
| Renovar certificado (solo si se activa TLS) | Anual | `rm ssl/*.pem && ./scripts/generate_ssl.sh` |
| Probar restore | Trimestral | Ver sección Restaurar un backup |
