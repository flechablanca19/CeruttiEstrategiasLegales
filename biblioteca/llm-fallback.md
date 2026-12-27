# Biblioteca LLM fallback — Estudio Jurídico Cerutti Estrategias Legales

Cuando se agoten los tokens de OpenCode / FreeLLMAPI, este repositorio provee un modelo LLM local con **Ollama**, más el stack completo de chat **Open WebUI** y el tablero **Pixel Office**.

> **Modo temporal actual:** las consultas del chat salen por **OpenRouter con
> modelos gratuitos** (`nvidia/nemotron-3-ultra-550b-a55b:free` y, de respaldo,
> `nvidia/nemotron-3.5-lightning:free`), sin consumir crédito. El modelo local
> sigue instalado y se puede reactivar cambiando `LLM_MODE=local` y
> `LLM_PROVIDER=local` en `.env`.
> Ver `docs/integracion-openwebui.md`.

## Estado actual (7 de diciembre de 2026)

| Componente | Especificación |
|---|---|
| **Ollama** | Versión 0.40.21 en `/usr/local/bin/ollama` |
| **Modelo principal** | `gemma3:4b` (3.9B, Q4_K_M, 3.4 GB) |
| **Modelo fallback** | `phi3:latest` (3.8B, Q4_0, 2.2 GB) |
| **Servidor** | `http://localhost:11434` |
| **Open WebUI** | `http://localhost:8090` (contenedor Docker) |
| **Puente del estudio** | `http://localhost:5050/v1` |
| **Pixel Office** | `http://localhost:5100` |
| **Hardware** | AMD Ryzen 7 5700U (16 hilos), 17 GB RAM, GPU AMD integrada |

## Modelo local gemma3:4b — ficha técnica

| Característica | Valor |
|---|---|
| **Parámetros** | 3.9B |
| **Cuantización** | Q4_K_M |
| **Tamaño** | 3.4 GB |
| **Contexto** | 131072 tokens |
| **Capacidades** | completion y visión |
| **Caso de uso** | Chat general, redacción y consultas normativas |
| **Ventaja** | Mejor calidad en español que phi3, entra en el hardware |
| **Desventaja** | La primera respuesta tarda ~1 minuto mientras carga el modelo |

## Stack de chat

| Servicio | Comando | URL |
|---|---|---|
| Todo el stack | `./scripts/estudio-ia.sh start` | — |
| Solo menú Ollama | `./scripts/llm-fallback.sh` | — |
| Estado | `./scripts/estudio-ia.sh status` | — |
| Logs | `./scripts/estudio-ia.sh logs` | — |

### Script `scripts/llm-fallback.sh`

Menú interactivo con Ollama:

1. **Charlar con el modelo recomendado** (`gemma3:4b`).
2. **Probar distintos modelos** instalados.
3. **Levantar interfaz web de chat** simple en `http://localhost:3000` (HTML/JS).
4. **Salir**.

Para el chat completo con los siete profesionales y el tablero, usar
`./scripts/estudio-ia.sh start` y abrir `http://localhost:8090`.

### Parámetros de entorno

| Variable | Valor por defecto | Descripción |
|---|---|---|
| `OLLAMA_URL` | `http://localhost:11434` | URL del servidor Ollama |
| `OLLAMA_MODEL` | `gemma3:4b` | Modelo local |
| `OPENROUTER_MODEL` | `nvidia/nemotron-3-ultra-550b-a55b:free` | Modelo cloud gratuito (modo temporal) |
| `OPENROUTER_FALLBACK_MODELS` | `nvidia/nemotron-3.5-lightning:free` | Respaldo si el principal está saturado |
| `LLM_MODE` | `hybrid` | `cloud` (actual), `local` o `hybrid` |
| `LLM_PROVIDER` | `local` | `openrouter` para los scripts en la nube |

### Solución de problemas

| Problema | Solución |
|---|---|
| `curl: (7) Failed to connect to localhost port 11434` | Levantar Ollama: `ollama serve` |
| "No such model: gemma3:4b" | Descargar: `ollama pull gemma3:4b` |
| Respuesta lenta | El modelo se está cargando; la primera consulta tarda ~1 minuto |
| No hay modelos en Open WebUI | Revisar el puente: `curl http://localhost:5050/health` |
| Error 502 en el chat | Ver `./scripts/estudio-ia.sh logs` (key de OpenRouter u Ollama) |

### Ejemplos

```bash
# Menú Ollama
./scripts/llm-fallback.sh

# Chat directo con el modelo local
ollama run gemma3:4b "Hola, soy el estudio Cerutti."

# Stack completo (chat + tablero)
./scripts/estudio-ia.sh start
```

## Historial

- **7 de diciembre de 2026:** se descarga `gemma3:4b`, se integra Open WebUI con
  el puente del estudio y se activa **OpenRouter en modo temporal**. El tablero
  Pixel Office muestra a los profesionales cuando responden por Open WebUI.
- **7 de diciembre de 2026:** actualización a Ollama 0.40.21 con modelo phi3.
- Anteriormente se usaba un `llama-server` personalizado compilado desde fuentes
  GGUF; ahora se usa Ollama nativo por ser más fácil de instalar y mantener.
