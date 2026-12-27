# AGENTS.md - Jerarquía y Perfiles de Agentes

## Visión General
Este proyecto utiliza una arquitectura de agentes basada en **Agency-Agents**. Siempre debe haber un **Administrador Principal** que coordine, delegue tareas, valide salidas y centralice el flujo entre los demás agentes.

Los perfiles propios del proyecto viven en [`agents/profiles/`](agents/profiles/) (ver [`agents/README.md`](agents/README.md)). El submódulo [`agency-agents/`](agency-agents/) aporta la biblioteca externa de referencia. La documentación extendida está en [`docs/README.md`](docs/README.md).

## Regla Obligatoria
- Debe existir siempre un agente **Administrador Principal** activo.
- El Administrador Principal tiene la autoridad para detener, reenviar o modificar las tareas de cualquier otro agente.
- No se permiten bucles de coordinación sin la supervisión del Administrador Principal.
- Ningún agente ejecuta cambios destructivos sin confirmación previa del usuario.

## Perfiles de Agentes

### 1. Administrador Principal (PRIMARIO)
**Rol**: Coordinador máximo, validación de salidas, delegación de tareas, flujo centralizado.
**Perfil**: [`agents/profiles/agente_administrador.md`](agents/profiles/agente_administrador.md)
**Responsabilidades**:
- Recepción y desglose de solicitudes entrantes
- Asignación de tareas a agentes especializados
- Validación de salidas antes de la presentación final
- Monitoreo de salud de los servicios (OpenWebUI, OpenRouter, FreeLLMAPI)
- Gestión de backups y mantenimiento del sistema
- Punto único de fallo controlado para la toma de decisiones críticas

**Modelo recomendado**: OpenRouter `moonshotai/kimi-k3.2-flash` (flagship) o FreeLLMAPI (`auto` o modelo gratuito concreto)

### 2. Agente de Investigación
**Rol**: Búsqueda y análisis de información en la biblioteca y fuentes externas.
**Perfil**: [`agents/profiles/agente_investigacion.md`](agents/profiles/agente_investigacion.md)
**Responsabilidades**:
- Query a la base de datos vectorial SQLite/vec
- Búsqueda de documentación relevante en `biblioteca/`
- Análisis de expedientes y casos en `expedientes/`
- Reportes de hallazgos

**Modelo recomendado**: OpenRouter (con fallback: `moonshotai/kimi-k3.2-flash`) o FreeLLMAPI (`auto`). RAG SQLite existente en `basededatos/documentos.db` (768 dim; reingesta desactivada sin proveedor de embeddings)

### 3. Agente de Documentación
**Rol**: Generación y mantenimiento de documentación técnica.
**Perfil**: [`agents/profiles/agente_documentacion.md`](agents/profiles/agente_documentacion.md)
**Responsabilidades**:
- Actualizar `docs/` con nueva información
- Formatear reportes en Markdown/HTML
- Generar resúmenes ejecutivos
- Mantener `AGENTS.md` y `README.md` actualizados

**Modelo recomendado**: OpenRouter modelo ligero (`moonshotai/kimi-k3.2-flash`) para coherencia; FreeLLMAPI como alternativa gratuita

### 4. Agente de Análisis de Expedientes
**Rol**: Procesamiento y análisis de casos en `expedientes/`.
**Perfil**: [`agents/profiles/agente_expedientes.md`](agents/profiles/agente_expedientes.md)
**Responsabilidades**:
- Extracción de patrones de documentos en `expedientes/`
- Identificación de anomalías o puntos críticos
- Generación de informes de análisis
- Seguimiento de estado de casos

**Modelo recomendado**: OpenRouter multimodal (visión) para imágenes; OpenRouter o FreeLLMAPI para análisis de texto

### 5. Agente de Soporte Técnico
**Rol**: Asistencia en tiempo real y resolución de incidencias.
**Perfil**: [`agents/profiles/agente_soporte.md`](agents/profiles/agente_soporte.md)
**Responsabilidades**:
- Monitoreo de logs y salud de servicios
- Resolución de problemas comunes
- Guía de recuperación de desastres
- Asistencia a usuarios del entorno

**Modelo recomendado**: OpenRouter `moonshotai/kimi-k3.2-flash` o FreeLLMAPI (`auto`) para respuestas rápidas

### 6. Agente Perito Informático Forense
**Rol**: Análisis técnico, trazabilidad e informe pericial de evidencia digital.
**Perfil**: [`agents/profiles/agente_perito_forense.md`](agents/profiles/agente_perito_forense.md)
**Responsabilidades**:
- Identificación y aseguramiento de la escena digital
- Cadena de custodia digital y verificación de hashes
- Adquisición, preservación, análisis y reproducción de evidencia
- Redacción del dictamen pericial y armado del legajo técnico

**Modelo recomendado**: OpenRouter `moonshotai/kimi-k3.2-flash` (tools); FreeLLMAPI (`auto` o modelo con tools); visión vía modelo multimodal de OpenRouter

## Jerarquía de Flujo
1. Entrada de solicitud → Administrador Principal
2. Administrador Principal → Agente correspondiente (según especialización)
3. Agente → Ejecuta tarea → Devuelve resultado a Administrador Principal
4. Administrador Principal → Valida y formatea resultado final
5. Resultado → Presentación al usuario o siguiente paso en el flujo

## Comandos de Control
- `./scripts/setup_all.sh` - Inicializar/reequilibrar todos los agentes y servicios
- `./scripts/backup_db.sh` - Trigger backup (administrador only)
- `./scripts/convertir_pdf_a_md.sh` - Convierte `pdf/` a `markdown/` (modo manual; `--watch` para automático)
- `python3 scripts/ingestar_docs.py` - RAG SQLite (desactivado: requiere proveedor de embeddings)
- `./scripts/generate_ssl.sh` - Generar certificado autofirmado (opcional, solo si se activa TLS)
- `docker compose ps` - Ver estado de los servicios
- `git status --short` - Verificar estado actual de los ficheros

## Seguridad
- Nunca hardcodear credenciales en prompts de agentes
- El Administrador Principal valida toda salida que contenga datos sensibles
- Los agentes deben operar con mínimo privilegio
- Las claves API deben leerse siempre de `.env` (nunca commitadas)
- Ver [`docs/seguridad.md`](docs/seguridad.md) para el checklist de producción
