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

## Perfiles

| Perfil | Archivo | Rol | Modelo recomendado |
|---|---|---|---|
| Administrador Principal | [`profiles/agente_administrador.md`](profiles/agente_administrador.md) | Coordinador máximo | OpenRouter flagship |
| Investigación | [`profiles/agente_investigacion.md`](profiles/agente_investigacion.md) | Búsqueda y análisis | `nomic-embed-text` + fallback |
| Documentación | [`profiles/agente_documentacion.md`](profiles/agente_documentacion.md) | Documentación técnica | `phi3:mini` (local) |
| Análisis de Expedientes | [`profiles/agente_expedientes.md`](profiles/agente_expedientes.md) | Casos y patrones | `llama3.2:3b` (local) |
| Soporte Técnico | [`profiles/agente_soporte.md`](profiles/agente_soporte.md) | Incidencias y monitoreo | `phi3:mini` (local) |

## Jerarquía

1. **Administrador Principal** — recibe solicitudes, delega a los agentes especializados,
   valida las salidas y centraliza el flujo. Este es el punto de entrada único.
2. **Investigación** — consulta la base vectorial SQLite (`basededatos/documentos.db`),
   busca en `biblioteca/` y analiza expedientes. Usa embeddings `nomic-embed-text`.
3. **Documentación** — actualiza `docs/`, `AGENTS.md` y genera reportes a partir de la
   base de conocimientos. Usa `phi3:mini` en modo local para consistencia.
4. **Análisis de Expedientes** — procesa `expedientes/`, identifica patrones y genera
   informes estructurados. Usa `llama3.2:3b` para análisis de texto.
5. **Soporte Técnico** — monitorea la salud de los servicios (OpenWebUI, Ollama,
   Authelia, Nginx), revisa logs y guía de recuperación de incidencias. Usa
   `phi3:mini` para respuestas rápidas.

La definición operativa completa está en [`../AGENTS.md`](../AGENTS.md).
