# Integración OpenWebUI + OpenRouter + FreeLLMAPI

Estado: **operativo** (HTTP local en `http://127.0.0.1:9080`, protegido por
Authelia 2FA/TOTP).

## Arquitectura

```text
Navegador
   │
   ├── http://127.0.0.1:9080 ── Nginx ── Authelia (2FA) ──▶ OpenWebUI
   │                                                        │
   │                           ┌────────────────────────────┴──────────────────┐
   │                           ▼                                               ▼
   │                 OpenRouter (https://openrouter.ai/api/v1)      FreeLLMAPI (http://freellmapi:3001/v1)
   │                 modelo por defecto: kimi-k3.2-flash            modelo `auto` + catálogo gratuito
   │
   └── http://127.0.0.1:3001 ── panel/API de FreeLLMAPI (solo localhost)
```

No hay modelos locales ni servicio Ollama en el entorno.

## Componentes

| Componente | Acceso | Notas |
|---|---|---|
| OpenWebUI | `http://127.0.0.1:9080` (vía Nginx/Authelia) | Login delegado por headers `Remote-*`; volumen `openwebui_data` en `/app/backend/data`. |
| OpenRouter | API remota | `OPENROUTER_API_KEY` en `.env`; `moonshotai/kimi-k3.2-flash` como default. |
| FreeLLMAPI | `127.0.0.1:3001` (host) / `freellmapi:3001` (red Docker) | Servicio del compose; config en `./freellmapi/` (ignorado por Git). |
| Authelia | `http://127.0.0.1:9091` | 2FA TOTP; usuario de desarrollo `soporte`. |
| Nginx | `127.0.0.1:9080` / `9091` | Proxy HTTP local + `auth_request`. |

## Configuración de proveedores en OpenWebUI

- Variables del compose: `OPENAI_API_BASE_URLS` (`https://openrouter.ai/api/v1;http://freellmapi:3001/v1`),
  `OPENAI_API_KEYS` (`${OPENROUTER_API_KEY};${FREELMAPI_API_KEY}`) y
  `ENABLE_OLLAMA_API=false`.
- En `webui.db`: `openai.api_base_urls` y `openai.api_keys` contienen ambos endpoints;
  `ollama.enable=false`.
- El selector de OpenWebUI muestra los modelos de OpenRouter y de FreeLLMAPI (más de
  800 entradas combinadas). Para enrutado automático gratuito usar `auto`.

## Operación

```bash
docker compose ps
docker compose logs -f --tail=100 openwebui
docker compose logs -f --tail=100 freellmapi
curl http://127.0.0.1:9080/health
curl http://127.0.0.1:3001/api/ping
```
