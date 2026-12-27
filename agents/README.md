# Agentes del entorno CEL V1

Esta carpeta contiene los perfiles de los agentes **propios del proyecto**, separados del
repositorio externo [`agency-agents`](../agency-agents/) (que aporta la biblioteca base de
especialistas).

## Jerarquía

1. **Administrador Principal** — coordina, delega y valida todo el flujo.
2. **Investigación** — consulta la biblioteca y la base vectorial SQLite.
3. **Documentación** — mantiene `docs/` y `AGENTS.md`.
4. **Análisis de Expedientes** — procesa `expedientes/`.
5. **Soporte Técnico** — salud de servicios, logs y recuperación.
6. **Perito Informático Forense** — análisis técnico y pericial de evidencia digital.

## Perfiles

| Perfil | Archivo | Rol | Modelo recomendado |
|---|---|---|---|
| Administrador Principal | [`profiles/agente_administrador.md`](profiles/agente_administrador.md) | Coordinador máximo | OpenRouter flagship (`moonshotai/kimi-k3.2-flash`) / FreeLLMAPI |
| Investigación | [`profiles/agente_investigacion.md`](profiles/agente_investigacion.md) | Búsqueda y análisis | OpenRouter / FreeLLMAPI |
| Documentación | [`profiles/agente_documentacion.md`](profiles/agente_documentacion.md) | Documentación técnica | OpenRouter / FreeLLMAPI |
| Análisis de Expedientes | [`profiles/agente_expedientes.md`](profiles/agente_expedientes.md) | Casos y patrones | OpenRouter / FreeLLMAPI |
| Soporte Técnico | [`profiles/agente_soporte.md`](profiles/agente_soporte.md) | Incidencias y monitoreo | OpenRouter / FreeLLMAPI |
| Perito Informático Forense | [`profiles/agente_perito_forense.md`](profiles/agente_perito_forense.md) | Evidencia digital y pericia | OpenRouter `moonshotai/kimi-k3.2-flash` / FreeLLMAPI |

## Jerarquía

1. **Administrador Principal** — recibe solicitudes, delega a los agentes especializados,
   valida las salidas y centraliza el flujo. Este es el punto de entrada único.
2. **Investigación** — consulta la base vectorial SQLite (`basededatos/documentos.db`),
   busca en `biblioteca/` y analiza expedientes. El índice RAG existente está en
   `basededatos/documentos.db` (768 dim; sin reingesta local mientras no haya proveedor de embeddings).
3. **Documentación** — actualiza `docs/`, `AGENTS.md` y genera reportes a partir de la
   base de conocimientos. Usa OpenRouter (`moonshotai/kimi-k3.2-flash`) o FreeLLMAPI.
4. **Análisis de Expedientes** — procesa `expedientes/`, identifica patrones y genera
   informes estructurados. Usa OpenRouter o FreeLLMAPI para análisis de texto.
5. **Soporte Técnico** — monitorea la salud de los servicios (OpenWebUI, FreeLLMAPI,
   OpenRouter, Authelia, Nginx), revisa logs y guía de recuperación de incidencias.
   Usa OpenRouter o FreeLLMAPI para respuestas rápidas.
6. **Perito Informático Forense** — análisis técnico, cadena de custodia y dictamen
   pericial de evidencia digital. Usa OpenRouter `moonshotai/kimi-k3.2-flash` o
   FreeLLMAPI; visión vía modelo multimodal de OpenRouter. Su marco obligatorio es
   `docs/bibliografia_obligatoria_perito.txt`.

La definición operativa completa está en [`../AGENTS.md`](../AGENTS.md).
