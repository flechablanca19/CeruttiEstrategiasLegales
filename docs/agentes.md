# Agentes

![Flujo de agentes](assets/flujo-agentes.svg)

## Regla obligatoria

Debe existir siempre un **Administrador Principal** activo que reciba las solicitudes,
delegue a los agentes especializados, valide las salidas y centralice el flujo.
Las reglas completas están en [`../AGENTS.md`](../AGENTS.md).

## Jerarquía de flujo

1. Solicitud del usuario → Administrador Principal.
2. Administrador Principal → agente especializado.
3. El agente ejecuta y devuelve el resultado al Administrador Principal.
4. El Administrador Principal valida y formatea la salida final.
5. Resultado → usuario o siguiente paso del flujo.

## Perfiles propios

Ubicados en `agents/profiles/` (versionados en este repositorio, fuera del submódulo
`agency-agents/`):

| Agente | Perfil | Modelo recomendado | Ámbito |
|---|---|---|---|
| Administrador Principal | [`agente_administrador.md`](../agents/profiles/agente_administrador.md) | OpenRouter `moonshotai/kimi-k3.2-flash` (flagship) o FreeLLMAPI | Coordinación y validación |
| Investigación | [`agente_investigacion.md`](../agents/profiles/agente_investigacion.md) | OpenRouter free + fallback (`moonshotai/kimi-k3.2-flash`) / FreeLLMAPI; RAG SQLite existente | `biblioteca/`, SQLite vectorial |
| Documentación | [`agente_documentacion.md`](../agents/profiles/agente_documentacion.md) | OpenRouter ligero (`moonshotai/kimi-k3.2-flash`) o FreeLLMAPI | `docs/`, `AGENTS.md`, `README.md` |
| Análisis de Expedientes | [`agente_expedientes.md`](../agents/profiles/agente_expedientes.md) | Multimodal de OpenRouter (visión) o FreeLLMAPI/OpenRouter para texto | `expedientes/` |
| Soporte Técnico | [`agente_soporte.md`](../agents/profiles/agente_soporte.md) | OpenRouter (`moonshotai/kimi-k3.2-flash`) o FreeLLMAPI (`auto`) | Servicios, logs, backups |
| Perito Informático Forense | [`agente_perito_forense.md`](../agents/profiles/agente_perito_forense.md) | OpenRouter `moonshotai/kimi-k3.2-flash` (tools) o FreeLLMAPI; visión vía OpenRouter | Evidencia digital, pericia, cadena de custodia |

## Biblioteca externa

`agency-agents/` es un submódulo con la colección completa de especialistas
([msitarzewski/agency-agents](https://github.com/msitarzewski/agency-agents), MIT).
Se usa como referencia o para instalar agentes en herramientas como OpenCode/Claude Code.
Los perfiles propios del proyecto se mantienen separados en `agents/`.

## Comandos de control

| Acción | Comando |
|---|---|
| Inicializar/reequilibrar entorno | `./scripts/setup_all.sh` |
| Backup (solo administrador) | `./scripts/backup_db.sh` |
| Ver estado de archivos | `git status --short` |
| Ver estado de servicios | `docker compose ps` |
| Ingesta de conocimiento (RAG) | `python3 scripts/ingestar_docs.py` (desactivada: requiere proveedor de embeddings) |
