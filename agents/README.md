# Agentes del entorno CEL V1

Esta carpeta contiene los perfiles de los agentes **propios del proyecto**, separados del
repositorio externo [`agency-agents`](../agency-agents/) (que aporta la biblioteca base de
especialistas).

## Jerarquía

1. **Administrador Principal** — coordina, delega y valida todo el flujo.
2. **Investigación** — consulta la biblioteca y la base vectorial.
3. **Documentación** — mantiene `docs/` y `AGENTS.md`.
4. **Análisis de Expedientes** — procesa `expedientes/`.
5. **Soporte Técnico** — salud de servicios, logs y recuperación.

La definición operativa completa está en [`../AGENTS.md`](../AGENTS.md).

## Perfiles

| Perfil | Archivo | Rol |
|---|---|---|
| Administrador Principal | [`profiles/agente_administrador.md`](profiles/agente_administrador.md) | Coordinador máximo |
| Investigación | [`profiles/agente_investigacion.md`](profiles/agente_investigacion.md) | Búsqueda y análisis |
| Documentación | [`profiles/agente_documentacion.md`](profiles/agente_documentacion.md) | Documentación técnica |
| Análisis de Expedientes | [`profiles/agente_expedientes.md`](profiles/agente_expedientes.md) | Casos y patrones |
| Soporte Técnico | [`profiles/agente_soporte.md`](profiles/agente_soporte.md) | Incidencias y monitoreo |
