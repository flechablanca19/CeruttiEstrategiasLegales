# Integración Open WebUI + OpenRouter + Pixel Office

Estado: **funcionando** (7 de diciembre de 2026).

> ## MODO TEMPORAL: OpenRouter gratis
> Hasta nuevo aviso, **todas las consultas a las LLM salen por OpenRouter con
> modelos gratuitos** (`:free`), sin consumir crédito. El puente está en
> `LLM_MODE=cloud`: muestra solo los modelos `cerutti/cloud/*` y redirige
> cualquier consulta a la nube, incluso las conversaciones viejas que tenían un
> modelo local guardado. Si el modelo principal está saturado, prueba
> automáticamente el de respaldo. Ollama y `gemma3:4b` siguen instalados para
> volver al modo local cuando se indique.

## Qué quedó armado

```
Navegador
   │
   ├── http://localhost:8090  ── Open WebUI (chat)
   │        │
   │        └── conexión OpenAI-compatible
   │                 │
   │                 ▼
   │        http://localhost:5050/v1  ── Puente del estudio
   │                 │
   │                 ├── cerutti/local/*  → Ollama (gemma3:4b)
   │                 └── cerutti/cloud/*  → OpenRouter (nvidia/nemotron-3-ultra-550b-a55b:free)
   │                 │
   │                 └── eventos → http://localhost:5100/events
   │
   └── http://localhost:5100  ── Pixel Office (tablero del equipo)
```

El puente hace tres cosas en cada consulta:

1. Elige el modelo local o cloud según el nombre (`cerutti/local/...` o `cerutti/cloud/...`).
2. Aplica el *system prompt* del profesional elegido (área, reglas del compilado, derivaciones).
3. Emite eventos al tablero para que el avatar del profesional se ponga a trabajar en su escritorio.

## URLs

| Servicio | URL |
|---|---|
| Chat (Open WebUI) | http://localhost:8090 |
| Tablero (Pixel Office) | http://localhost:5100 |
| API del puente | http://localhost:5050/v1 |
| Ollama | http://localhost:11434 |

Open WebUI escucha solo en `127.0.0.1` (no se expone a la red local). El tablero sí escucha en la red local para poder verlo desde otro dispositivo.

## Modelos disponibles en el chat

Cada profesional tiene versión local y versión OpenRouter. En el **modo temporal
actual** (`LLM_MODE=cloud`) el chat muestra y usa solo las versiones OpenRouter,
marcadas como **“OpenRouter (gratis)”**.

| Modelo | Profesional |
|---|---|
| `cerutti/local/socio-director` · `cerutti/cloud/socio-director` | Dr. Maximiliano Manuel |
| `cerutti/local/valentina-pereyra` · `cerutti/cloud/valentina-pereyra` | Dra. Valentina Pereyra |
| `cerutti/local/martin-salgado` · `cerutti/cloud/martin-salgado` | Dr. Martín Salgado |
| `cerutti/local/lucia-ferreyra` · `cerutti/cloud/lucia-ferreyra` | Dra. Lucía Ferreyra |
| `cerutti/local/santiago-quiroga` · `cerutti/cloud/santiago-quiroga` | Dr. Santiago Quiroga |
| `cerutti/local/camila-benitez` · `cerutti/cloud/camila-benitez` | Dra. Camila Benítez |
| `cerutti/local/max-bruce` · `cerutti/cloud/max-bruce` | Max Bruce (perito) |

- **Cloud (activo ahora, sin crédito):** `nvidia/nemotron-3-ultra-550b-a55b:free` vía OpenRouter, con `nvidia/nemotron-3.5-lightning:free` como respaldo. Si un modelo `:free` está saturado (HTTP 429), el puente pasa al siguiente. Se cambia con `OPENROUTER_MODEL` y `OPENROUTER_FALLBACK_MODELS` en `.env`.
- **Local (temporalmente inactivo):** `gemma3:4b` en Ollama. Offline y sin costo; la primera respuesta puede tardar ~1 minuto en este hardware.

## Búsqueda en internet cuando falta el dato

Cuando el modelo responde **"No consta en la compilación autorizada"**, el puente hace
una segunda pasada automática, con el mismo modelo que el usuario tiene seleccionado:

1. Busca la consulta en proveedores gratuitos (DuckDuckGo, DuckDuckGo Lite, Bing y,
   como último recurso, Wikipedia). No usa el plugin web de OpenRouter, que se cobra
   por búsqueda.
2. Lee las primeras páginas encontradas, extrae el texto y descarta PDFs y binarios.
3. Vuelve a consultar al modelo con la pregunta original y los extractos.
4. Devuelve la respuesta rotulada **"No consta en la compilación autorizada. Según
   fuentes de internet:"**, con la lista **Fuentes consultadas** (URLs) al final.

La búsqueda se activa con `LLM_WEB_FALLBACK=1` y se desactiva con `0`. No se dispara
con saludos ni mensajes triviales (menos de 4 palabras o menos de 12 caracteres).
Funciona igual con modelos cloud y locales: sólo cambia quién redacta la respuesta.
El costo es cero: se usan buscadores públicos y los modelos `:free`.

> La respuesta externa es orientativa. Antes de usarla en un escrito hay que
> verificarla en la fuente oficial; el propio texto lo aclara.

## Arranque y parada

```bash
./scripts/estudio-ia.sh start     # Ollama + Pixel Office + puente + Open WebUI
./scripts/estudio-ia.sh status    # estado de los cuatro servicios
./scripts/estudio-ia.sh logs      # últimos logs
./scripts/estudio-ia.sh stop      # baja Open WebUI, puente y tablero (deja Ollama)
./scripts/estudio-ia.sh restart
```

El contenedor de Open WebUI se crea la primera vez y queda con `--restart unless-stopped`.

## Configuración

`.env` (raíz del estudio) es la fuente de configuración. **Modo temporal actual:**

```bash
# TEMPORAL: las consultas salen por OpenRouter
LLM_MODE=cloud
LLM_PROVIDER=openrouter
LLM_MODEL=nvidia/nemotron-3-ultra-550b-a55b:free
OPENROUTER_MODEL=nvidia/nemotron-3-ultra-550b-a55b:free
OPENROUTER_FALLBACK_MODELS=nvidia/nemotron-3.5-lightning:free
OPENROUTER_API_KEY=sk-or-v1-...

# Búsqueda en internet si el dato no figura en la compilación
LLM_WEB_FALLBACK=1

# Local, listo para volver
OLLAMA_URL=http://localhost:11434
OLLAMA_MODEL=gemma3:4b
```

El puente lee la key de `.env` o de `.api-openrouter-env`. **No** se pasa al contenedor de Open WebUI: la nube sale por el puente, así la key queda en un solo lugar.

### Volver al modelo local

1. En `.env`: `LLM_MODE=local` y `LLM_PROVIDER=local`.
2. `./scripts/estudio-ia.sh restart`.
3. En Open WebUI elegir un modelo **“Local · …”**.

Variables opcionales:

| Variable | Default | Uso |
|---|---|---|
| `LLM_MODE` | `hybrid` | `cloud` (temporal actual), `local` o `hybrid` |
| `BRIDGE_PORT` | `5050` | Puerto del puente |
| `PIXEL_OFFICE_EVENTS` | `http://localhost:5100/events` | Destino de eventos |
| `PIXEL_OFFICE_ENABLED` | `true` | `false` desactiva la animación |
| `OLLAMA_MODEL` | `gemma3:4b` | Modelo local |
| `OPENROUTER_MODEL` | `nvidia/nemotron-3-ultra-550b-a55b:free` | Modelo cloud gratuito |
| `OPENROUTER_FALLBACK_MODELS` | `nvidia/nemotron-3.5-lightning:free` | Respaldo si el principal está saturado |
| `LLM_WEB_FALLBACK` | `1` | `0` desactiva la búsqueda en internet cuando falta el dato |
| `LLM_WEB_TIMEOUT_MS` | `15000` | Tiempo máximo por pedido de búsqueda o página |
| `LLM_WEB_MAX_PAGES` | `3` | Páginas que se leen además de los resultados (máx. 5) |

## Notas de seguridad

- Open WebUI quedó **sin login** (`WEBUI_AUTH=false`) y escuchando solo en `127.0.0.1`. Es cómodo para uso personal en esta máquina. Para exigir cuenta, recrear el contenedor con `-e WEBUI_AUTH=true` y el primer usuario registrado queda como administrador.
- La API key de OpenRouter está en archivos locales (`.env`, `.api-openrouter-env`). No se imprime en logs ni se envía al contenedor.
- El puente escucha en `0.0.0.0:5050` porque el contenedor lo alcanza por la red del host. En esta máquina el contenedor usa `--network=host`; si se cambia a red bridge hay que ajustar la URL a `host.docker.internal`.
- Con `LLM_WEB_FALLBACK=1`, la pregunta que no figura en la compilación se envía a buscadores públicos (DuckDuckGo, Bing, Wikipedia). No incluyas datos de clientes en esas consultas; si necesitás confidencialidad total, poné `LLM_WEB_FALLBACK=0` y volvé a `LLM_MODE=local`.

## Datos y respaldo

- Los chats de Open WebUI viven en el volumen Docker `cerutti-openwebui-data` (`/app/backend/data/webui.db`).
- Respaldo puntual:
  ```bash
  docker run --rm -v cerutti-openwebui-data:/data -v "$PWD/base-datos":/backup \
    alpine tar czf /backup/openwebui-$(date +%F).tar.gz -C /data .
  ```
- El tablero no guarda historial propio: se reconstruye con los eventos de cada sesión.
- La base del estudio sigue en `base-datos/estudio.db` (ver `scripts/base-datos-llm.sh`).

## Solución de problemas

| Síntoma | Causa / solución |
|---|---|
| "No hay modelos disponibles" | El contenedor no llega al puente. Verificar `./scripts/estudio-ia.sh status` y que el puente esté en `5050`. |
| Respuesta local muy lenta | `gemma3:4b` cargando en CPU/GPU integrada. La primera consulta tarda; luego queda en memoria unos minutos. |
| El avatar no se mueve | Pixel Office apagado o `PIXEL_OFFICE_ENABLED=false`. Abrir http://localhost:5100 y revisar `./scripts/estudio-ia.sh logs`. |
| Open WebUI no arranca | `docker logs cerutti-openwebui`. La primera ejecución descarga el modelo de embeddings y tarda varios minutos. |
| Error 502 en el chat | Revisar `./scripts/estudio-ia.sh logs`: puede ser la key de OpenRouter o que Ollama no tenga el modelo. |
| Cambié el modelo y no se usa | Editar `.env` y reiniciar el puente: `./scripts/estudio-ia.sh restart`. |

## Archivos involucrados

| Archivo | Función |
|---|---|
| `scripts/openwebui-bridge.mjs` | Puente OpenAI-compatible + personas + eventos al tablero |
| `scripts/estudio-ia.sh` | Arranque/parada/estado de todo el stack |
| `.env` | Configuración de modelos y key |
| `opencode-pixel-office/server/index.ts` | Recibe `POST /events` y anima el tablero |
| `opencode-pixel-office/plugin/pixel-office/index.js` | Plugin de OpenCode que también alimenta el tablero |
