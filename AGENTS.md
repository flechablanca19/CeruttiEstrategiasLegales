# AGENTS.md - Jerarquía y Perfiles de Agentes

## Visión General
Este proyecto utiliza una arquitectura de agentes con **Agency-Agents**. Siempre debe haber un **Administrador Principal** que coordine, delegue tareas, valide salidas y centralice el flujo entre los demás agentes.

## Regla Obligatoria
- **HABÍA**: Debe existir siempre un agente Administrador Principal activo.
- El Administrador Principal tiene la autoridad para detener, reenviar o modificar las tareas de cualquier otro agente.
- No se permiten bucles de coordinación sin la supervisión del Administrador Principal.

## Perfiles de Agentes

### 1. Administrador Principal (PRIMARIO)
**Rol**: Coordinador máximo, validación de salidas, delegación de tareas, flujo centralizado.
**Responsabilidades**:
- Recepción y desglose de solicitudes entrantes
- Asignación de tareas a agentes especializados
- Validación de salidas antes de la presentación final
- Monitoreo de salud de los servicios (OpenWebUI, Ollama, OpenRouter)
- Gestión de backups y mantenimiento del sistema
- Punto único de fallo controlado para la toma de decisiones críticas

**Modelo recomendado**: OpenRouter modelo flagship con alta razónabilidad

### 2. Agente de Investigación
**Rol**: Búsqueda y análisis de información en la biblioteca y fuentes externas.
**Responsabilidades**:
- Query a la base de datos vectorial SQLite/vec
- Búsqueda de documentación relevante
- Análisis de expedientes y casos
- Reportes de hallazgos

**Modelo recomendado**: Modelo free de OpenRouter (con fallback)

### 3. Agente de Documentación
**Rol**: Generación y mantenimiento de documentación técnica.
**Responsabilidades**:
- Actualizar docs/ con nueva información
- Formatear reportes en Markdown/HTML
- Generar resúmenes ejecutivos
- Mantener AGENTS.md y README actualizados

**Modelo recomendado**: Modelo ligero de OpenRouter

### 4. Agente de Análisis de Expedientes
**Rol**: Procesamiento y análisis de casos en expedientes/.
**Responsabilidades**:
- Extracción de patrones de documentos en expedientes/
- Identificación de anomalías o puntos críticos
- Generación de informes de análisis
- Seguimiento de estado de casos

**Modelo recomendado**: Modelo multimodal si requiere análisis de imágenes

### 5. Agente de Soporte Técnico
**Rol**: Asistencia en tiempo real y resolución de incidencias.
**Responsabilidades**:
- Monitoreo de logs y salud de servicios
- Resolución de problemas comunes
- Guía de recuperación de desastres
- Asistencia a usuarios del entorno

**Modelo recomendado**: Modelo de conversación rápido de OpenRouter

## Jerarquía de Flujo
1. Entrada de solicitud → Administrador Principal
2. Administrador Principal → Agente correspondiente (según especialización)
3. Agente → Ejecuta tarea → Devuelve resultado a Administrador Principal
4. Administrador Principal → Valida y formatea resultado final
5. Resultado → Presentación al usuario o siguiente paso en el flujo

## Comandos de Control
- `./scripts/setup_all.sh` - Inicializar/reequilibrar todos los agentes
- `./scripts/backup_db.sh` - Trigger backup (administrador only)
- `git status` - Verificar estado actual de todos los agentes (ficheros)

## Seguridad
- Nunca hardcodear credenciales en prompts de agentes
- El Administrador Principal valida toda salida que contenga datos sensibles
- Los agentes deben operar con mínimo privilegio
- Las claves API deben leerse siempre de .env (nunca commitadas)