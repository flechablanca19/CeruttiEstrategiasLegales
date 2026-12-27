# Proveedores LLM y fallback

CEL V1 ya no usa modelos locales (Ollama fue eliminado). Las únicas dos fuentes de
modelos son:

| Proveedor | Endpoint | Rol |
|---|---|---|
| **OpenRouter** | `https://openrouter.ai/api/v1` | Modelo principal por defecto (`moonshotai/kimi-k3.2-flash`); catálogo remoto con tools y visión. |
| **FreeLLMAPI** | `http://freellmapi:3001/v1` | Agregador gratuito compatible con OpenAI. El modelo `auto` enruta al proveedor disponible y sirve como alternativa sin costo. |

## Configuración

- `.env`: `OPENROUTER_API_KEY`, `OPENROUTER_BASE_URL`, `DEFAULT_OPENROUTER_MODEL`,
  `FREELMAPI_API_KEY` y `FREELMAPI_BASE_URL`.
- `docker-compose.yml`: OpenWebUI recibe `OPENAI_API_BASE_URLS` y `OPENAI_API_KEYS`
  con ambos proveedores, y `ENABLE_OLLAMA_API=false`.
- FreeLLMAPI corre como servicio `freellmapi` del compose, publicado solo en
  `127.0.0.1:3001`. Sus datos y secretos viven en `./freellmapi/` (ignorado por Git).
- OpenWebUI persiste ambas conexiones en `webui.db` y muestra los modelos de los dos
  proveedores en el selector.

## Verificación

```bash
docker compose ps
curl http://127.0.0.1:3001/api/ping
docker compose logs --tail=50 openwebui freellmapi
```

Para probar una respuesta de FreeLLMAPI sin imprimir la clave:

```bash
set -a; . ./.env; set +a
curl -s -m 90 http://127.0.0.1:3001/v1/chat/completions \
  -H "Authorization: Bearer $FREELMAPI_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"auto","messages":[{"role":"user","content":"Responde solo OK."}]}'
```

## RAG

El índice SQLite existente (`basededatos/documentos.db`, 768 dim) se conserva, pero
`scripts/ingestar_docs.py` está desactivado porque no hay proveedor de embeddings
local. El RAG interno de OpenWebUI sigue funcionando con su embedding propio.
