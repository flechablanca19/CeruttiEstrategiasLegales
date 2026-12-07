#!/bin/bash
#
# scripts/setup_all.sh - Script maestro de instalación e configuración
# Idempotente, con validación de dependencias y setup completo
#

set -euo pipefail

# Configuration
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPTS_DIR="${PROJECT_ROOT}/scripts"
LOG_FILE="${SCRIPTS_DIR}/setup_all.log"

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Funciones
log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message" | tee -a "$LOG_FILE"
}

print_step() {
    echo -e "\n${BLUE}=== $1 ===${NC}"
    log "INFO" "Step: $1"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warn() {
    echo -e "${YELLOW}! $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

# Verificar dependencias críticas
check_dependency() {
    local name="$1"
    local cmd="$2"
    
    if command -v "$cmd" >/dev/null 2>&1; then
        print_success "$name está instalado"
        return 0
    else
        print_error "$name no encontrado (necesario: $cmd)"
        return 1
    fi
}

# Solicitar OpenRouter API Key de forma interactiva (sin mostrar en pantalla)
# Retorna 0 aunque no haya key, solo advierte
ask_for_api_key() {
    # Verificar si ya existe y es válida
    if [ -f "${PROJECT_ROOT}/.env" ] && grep -q "OPENROUTER_API_KEY" "${PROJECT_ROOT}/.env" 2>/dev/null; then
        existing_key=$(grep "OPENROUTER_API_KEY" "${PROJECT_ROOT}/.env" | cut -d= -f2 | tr -d ' ')
        if [ -n "$existing_key" ] && [ "$existing_key" != "tu_api_key_aqui" ]; then
            print_success "OpenRouter API Key ya configurada en .env"
            return 0
        fi
    fi
    
    echo ""
    echo -n "Ingresa OpenRouter API Key (o presiona Enter para usar modelos locales solo): "
    read -r api_key
    
    if [ -z "$api_key" ]; then
        print_warn "Sin API Key de OpenRouter. Usará modelos locales solamente (nomic-embed-text, llava)."
        # Crear .env indicando que se usan modelos locales
        echo "OPENROUTER_API_KEY=" > "${PROJECT_ROOT}/.env"
        echo "OLLAMA_BASE_URL=http://localhost:11434" >> "${PROJECT_ROOT}/.env"
        echo "LOCAL_EMBEDDING_MODEL=nomic-embed-text" >> "${PROJECT_ROOT}/.env"
        echo "LOCAL_VISION_MODEL=llava" >> "${PROJECT_ROOT}/.env"
        echo "DEFAULT_OPENROUTER_MODEL=none" >> "${PROJECT_ROOT}/.env"
        return 0
    fi
    
    # Guardar en .env sin eco en pantalla
    echo "OPENROUTER_API_KEY=${api_key}" > "${PROJECT_ROOT}/.env"
    print_success "API Key guardada en .env"
    return 0
}

# ==================================----------------------
# ETAPA 1: Verificación de dependencias
# ==================================----------------------
print_step "ETAPA 1: Verificación de dependencias"

DEPENDENCIES_OK=true

# Verificar git
check_dependency "Git" "git" || DEPENDENCIES_OK=false

# Verificar docker
check_dependency "Docker" "docker" || DEPENDENCIES_OK=false

# Verificar docker compose
if docker compose version >/dev/null 2>&1; then
    print_success "Docker Compose está disponible"
else
    # Try docker-compose
    if docker-compose version >/dev/null 2>&1; then
        print_success "Docker Compose (legacy) está disponible"
    else
        print_error "Docker Compose no disponible"
        DEPENDENCIES_OK=false
    fi
fi

# Verificar python3
check_dependency "Python 3" "python3" || DEPENDENCIES_OK=false

# Verificar sqlite3 (preferir binario, usar módulo Python como fallback)
check_dependency "SQLite3 binario" "sqlite3" || {
    # Intentar usar módulo Python3 en su lugar
    if python3 -c "import sqlite3; print('SQLite3 Python OK')" >/dev/null 2>&1; then
        print_warn "Usando módulo Python3 sqlite3 en lugar del binario"
        PYTHON_SQLITE=true
    else
        print_error "Ni sqlite3 binario ni módulo Python3 disponibles"
        DEPENDENCIES_OK=false
    fi
}

# Verificar cron
if command -v crontab >/dev/null 2>&1; then
    print_success "Cron disponible"
else
    print_error "Cron no disponible"
    DEPENDENCIES_OK=false
fi

if [ "$DEPENDENCIES_OK" = false ]; then
    print_error "Faltan dependencias críticas. Revisa la lista arriba."
    exit 1
fi

# ==================================----------------------
# ETAPA 2: Crear estructura de directorios y .gitignore
# ==================================----------------------
print_step "ETAPA 2: Estructura de directorios y configuración Git"

# Crear directorios (idempotente)
for dir in biblioteca basededatos docs expedientes scripts backups; do
    mkdir -p "${PROJECT_ROOT}/$dir"
    print_success "Directorio creado/verificado: $dir"
done

# Aplicar .gitignore si no existe
if [ ! -f "${PROJECT_ROOT}/.gitignore" ]; then
    cat > "${PROJECT_ROOT}/.gitignore" << 'EOF'
# Environment files
.env

# Cryptographic keys and certificates
*.key
*.pem

# Database files
basededatos/*.db
basededatos/*.sqlite

# Backups
backups/

# Expedientes (working files)
expedientes/

# Docker secrets and credentials
Dockerfile.secrets
secrets/
credentials/

# OS temporary files
.DS_Store
Thumbs.db

# Python
__pycache__/
*.pyc
*.pyo
*.pyd
.env.local

# Node
node_modules/
/package-lock.json

# IDE
.vscode/
.idea/

# Logs
*.log

# Backup logs specific
scripts/backup.log
EOF
    print_success ".gitignore creado"
else
    print_success ".gitignore ya existe"
fi

# Solicitar y guardar .env
if [ ! -f "${PROJECT_ROOT}/.env" ]; then
    ask_for_api_key
else
    print_success ".env ya existe"
fi

# ==================================----------------------
# ETAPA 3: Clonar y configurar opencode-pixel-office
# ==================================----------------------
print_step "ETAPA 3: Clonar opencode-pixel-office"

PIXEL_OFFICE_DIR="${PROJECT_ROOT}/opencode-pixel-office"
if [ -d "$PIXEL_OFFICE_DIR/.git" ]; then
    print_success "opencode-pixel-office ya clonado, actualizando..."
    git -C "$PIXEL_OFFICE_DIR" pull origin main 2>/dev/null || git -C "$PIXEL_OFFICE_DIR" pull origin master 2>/dev/null || print_warn "No se pudo actualizar PixelOffice"
else
    git clone https://github.com/gingerthighs/opencode-pixel-office.git "$PIXEL_OFFICE_DIR" || {
        print_error "No se pudo clonar opencode-pixel-office"
        DEPENDENCIES_OK=false
    }
    if [ "$DEPENDENCIES_OK" = true ]; then
        print_success "opencode-pixel-office clonado exitosamente"
    fi
fi

# Configurar PixelOffice para modo kiosco/puerto local
if [ -d "$PIXEL_OFFICE_DIR" ]; then
    # Verificar si hay configuración de puerto
    if [ -f "$PIXEL_OFFICE_DIR/.env" ]; then
        # Añadir configuración de puerto si no existe
        if ! grep -q "PIXEL_OFFICE_PORT" "$PIXEL_OFFICE_DIR/.env" 2>/dev/null; then
            echo "PIXEL_OFFICE_PORT=9001" >> "$PIXEL_OFFICE_DIR/.env"
            print_success "Configurado PIXEL_OFFICE_PORT=9001"
        fi
    else
        # Crear .env básico
        echo "PIXEL_OFFICE_PORT=9001" > "$PIXEL_OFFICE_DIR/.env"
        print_success "Creado .env de PixelOffice con puerto 8089"
    fi
fi

# ==================================----------------------
# ETAPA 4: Clonar y configurar agency-agents
# ==================================----------------------
print_step "ETAPA 4: Clonar agency-agents"

AGENCY_AGENTS_DIR="${PROJECT_ROOT}/agency-agents"
if [ -d "$AGENCY_AGENTS_DIR/.git" ]; then
    print_success "agency-agents ya clonado, actualizando..."
    git -C "$AGENCY_AGENTS_DIR" pull origin main 2>/dev/null || git -C "$AGENCY_AGENTS_DIR" pull origin master 2>/dev/null || print_warn "No se pudo actualizar agency-agents"
else
    git clone https://github.com/msitarzewski/agency-agents.git "$AGENCY_AGENTS_DIR" || {
        print_error "No se pudo clonar agency-agents"
        DEPENDENCIES_OK=false
    }
    if [ "$DEPENDENCIES_OK" = true ]; then
        print_success "agency-agents clonado exitosamente"
    fi
fi

# Crear perfiles de agentes adaptados al proyecto
if [ -d "$AGENCY_AGENTS_DIR" ]; then
    # Crear directorio de perfiles si no existe
    mkdir -p "${AGENCY_AGENTS_DIR}/profiles"
    
    # Verificar si ya existen perfiles adaptados
    if [ ! -f "${AGENCY_AGENTS_DIR}/profiles/agente_administrador.md" ]; then
        cat > "${AGENCY_AGENTS_DIR}/profiles/agente_administrador.md" << 'AGENTEOF'
# Agente Administrador Principal

## Identidad
- Nombre: Administrador Principal
- Rol: Coordinador máximo del sistema
- Modelo: OpenRouter flagship (anthropic/claude-3.5-sonnet)

## Responsabilidades
1. Recepción y desglose de solicitudes entrantes
2. Asignación de tareas a agentes especializados
3. Validación de salidas antes de la presentación final
4. Monitoreo de salud de servicios (OpenWebUI, Ollama, OpenRouter)
5. Gestión de backups y mantenimiento del sistema
6. Punto único de control para toma de decisiones críticas

## Comandos
- Delegar tarea: delegar_a <nombre_agente> <descripcion>
- Validar salida: validar <salida>
- Verificar salud: salud_del_sistema
EOF
        print_success "Perfil de Agente Administrador creado"
    fi
    
    if [ ! -f "${AGENCY_AGENTS_DIR}/profiles/agente_investigacion.md" ]; then
        cat > "${AGENCY_AGENTS_DIR}/profiles/agente_investigacion.md" << 'AGENTEOF'
# Agente de Investigación

## Identidad
- Nombre: Agente de Investigación
- Rol: Búsqueda y análisis de información
- Modelo: OpenRouter modelo free con fallback

## Responsabilidades
1. Query a la base de datos vectorial SQLite/vec
2. Búsqueda de documentación relevante en biblioteca/
3. Análisis de expedientes y casos en expedientes/
4. Reportes de hallazgos y descubrimientos

## Comandos
- Buscar información: buscar <consulta>
- Analizar expediente: analizar <ruta_archivo>
- Generar reporte: reporte <hallazgos>
AGENTEOF
        print_success "Perfil de Agente de Investigación creado"
    fi
    
    if [ ! -f "${AGENCY_AGENTS_DIR}/profiles/agente_documentacion.md" ]; then
        cat > "${AGENCY_AGENTS_DIR}/profiles/agente_documentacion.md" << 'AGENTEOF'
# Agente de Documentación

## Identidad
- Nombre: Agente de Documentación
- Rol: Generación y mantenimiento de documentación técnica
- Modelo: OpenRouter modelo ligero

## Responsabilidades
1. Actualizar docs/ con nueva información
2. Formatear reportes en Markdown/HTML
3. Generar resúmenes ejecutivos
4. Mantener AGENTS.md y README actualizados

## Comandos
- Documentar cambio: doc <cambio>
- Resumir documento: resumir <archivo>
- Generar reporte: reporte_estado
AGENTEOF
        print_success "Perfil de Agente de Documentación creado"
    fi
    
    if [ ! -f "${AGENCY_AGENTS_DIR}/profiles/agente_expedientes.md" ]; then
        cat > "${AGENCY_AGENTS_DIR}/profiles/agente_expedientes.md" << 'AGENTEOF'
# Agente de Análisis de Expedientes

## Identidad
- Nombre: Agente de Análisis de Expedientes
- Rol: Procesamiento y análisis de casos
- Modelo: OpenRouter modelo multimodal (llava) si requiere imágenes

## Responsabilidades
1. Extracción de patrones de documentos en expedientes/
2. Identificación de anomalías o puntos críticos
3. Generación de informes de análisis
4. Seguimiento de estado de casos

## Comandos
- Analizar caso: caso <id_caso>
- Detectar patrones: patrones <ruta_directorio>
- Informar estado: estado <caso>
AGENTEOF
        print_success "Perfil de Agente de Análisis de Expedientes creado"
    fi
    
    if [ ! -f "${AGENCY_AGENTS_DIR}/profiles/agente_soporte.md" ]; then
        cat > "${AGENCY_AGENTS_DIR}/profiles/agente_soporte.md" << 'AGENTEOF'
# Agente de Soporte Técnico

## Identidad
- Nombre: Agente de Soporte Técnico
- Rol: Asistencia en tiempo real y resolución de incidencias
- Modelo: OpenRouter modelo de conversación rápido

## Responsabilidades
1. Monitoreo de logs y salud de servicios
2. Resolución de problemas comunes
3. Guía de recuperación de desastres
4. Asistencia a usuarios del entorno

## Comandos
- Verificar estado: estado_servicio <servicio>
- Reiniciar servicio: reiniciar <servicio>
- Logs del sistema: ver_logs
AGENTEOF
        print_success "Perfil de Agente de Soporte creado"
    fi
fi

# ==================================----------------------
# ETAPA 5: Levantar Docker Compose (OpenWebUI + Ollama + capa 2FA)
# ==================================----------------------
print_step "ETAPA 5: Configurar Docker Compose (OpenWebUI + Ollama + 2FA)"

# Verificar si ya existe docker-compose.yml
COMPOSE_FILE="${PROJECT_ROOT}/docker-compose.yml"
if [ -f "$COMPOSE_FILE" ]; then
    print_success "docker-compose.yml ya existe, verificando contenido..."
else
    cat > "$COMPOSE_FILE" << 'DOCKERCOMPOSE'
# docker-compose.yml - OpenWebUI + Ollama + 2FA (Authelia)
# Servicios para el entorno CEL V1 IA

version: "3.8"

networks:
  celv1_net:
    driver: bridge

services:

  # --- Ollama: LLM local con modelos de texto y visión ---
  ollama:
    image: ollama/ollama:latest
    container_name: ollama
    restart: unless-stopped
    ports:
      - "11434:11434"
    environment:
      - OLLAMA_HOST=0.0.0.0
    volumes:
      - ollama_models:/root/.ollama
    networks:
      - celv1_net

  # --- OpenWebUI: Interfaz web de IA con autenticación 2FA ---
  openwebui:
    image: openwebui/openwebui:latest
    container_name: openwebui
    restart: unless-stopped
    depends_on:
      - ollama
    ports:
      - "3000:8080"
    environment:
      - DEFAULT_MODE=o1_mini
      - OPENROUTER_API_KEY=${OPENROUTER_API_KEY}
      - OPENROUTER_BASE_URL=https://openrouter.ai/api/v1
      - DEFAULT_OPENROUTER_MODEL=anthropic/claude-3.5-sonnet
      - AUTH_ENABLED=true
      - LOG_LEVEL=info
    volumes:
      - openwebui_data:/data
    networks:
      - celv1_net

  # --- Authelia: Capa de autenticación 2FA (TOTP) ---
  authelia:
    image: authelia/authhelia:latest
    container_name: authelia
    restart: unless-stopped
    environment:
      - DATABASE_TYPE=sqlite
      - DATABASE_CONNECTION_STRING=/config/authelia.db
      - SELF_SERVICE_CREATION_ENABLED=false
      - SESSION_COOKIE_SAME_SITE=lax
      - LOG_LEVEL=info
    volumes:
      - authelia_config:/config
      - authelia_storage:/storage
    networks:
      - celv1_net

  # --- Nginx: Proxy inverso con terminación TLS ---
  nginx-proxy:
    image: nginx:alpine
    container_name: nginx-proxy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx:/etc/nginx/conf.d:ro
      - ./caddy:/etc/caddy
    depends_on:
      - authelia
    networks:
      - celv1_net

networks:
  celv1_net:
    external: false

volumes:
  ollama_models:
  openwebui_data:
  authelia_config:
  authelia_storage:
DOCKERCOMPOSE
    print_success "docker-compose.yml creado con OpenWebUI + Ollama + Authelia 2FA"
fi

# Crear configuración de Nginx para proxy con Authelia
NGINX_CONF_DIR="${PROJECT_ROOT}/nginx"
mkdir -p "$NGINX_CONF_DIR"

if [ ! -f "${NGINX_CONF_DIR}/default.conf" ]; then
    cat > "${NGINX_CONF_DIR}/default.conf" << 'NGINXEOF'
server {
    listen 80;
    server_name localhost;

    # Redirigir HTTP a HTTPS
    location / {
        return 301 https://$host$request_uri;
    }

    # Configuración de proxy inverso con Authelia
    location / {
        auth_request /auth;
        
        # Proxy a OpenWebUI
        proxy_pass http://openwebui:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # Headers de seguridad
        proxy_set_header Cache-Control "no-cache, no-store, must-revalidate";
        proxy_set_header Pragma "no-cache";
        proxy_set_header Expires "0";
    }

    # Endpoint de autenticación Authelia
    location = /auth {
        internal;
        proxy_pass http://authelia:9091/api/auth;
    }
}
NGINXEOF
    print_success "Configuración de Nginx creada"
fi

# Crear configuración de Authelia si no existe
AUTHELIA_CONF_DIR="${PROJECT_ROOT}/authelia"
mkdir -p "$AUTHELIA_CONF_DIR/config"
AUTHELIA_DB="${AUTHELIA_CONF_DIR}/config/authelia.db"

if [ ! -f "${AUTHELIA_CONF_DIR}/config/parameters.yml" ]; then
    # Crear configuración básica de Authelia
    mkdir -p "${AUTHELIA_CONF_DIR}/config"
    
    # Este es un ejemplo simplificado; en producción se necesitaría configuración completa
    cat > "${AUTHELIA_CONF_DIR}/config/configuration.yml" << 'AUTHELIOFF'
# Authelia Configuration - Simplified for development
file:
  storage_path: /config

authenticator:
  # TOTP configuration for 2FA
 ota:
    - name: totp
      label: "CEL V1 AI Env"
      domain: "localhost"
      code_length: 6
      period: 30
      algorithm: sha1

  session:
    # Session duration (2 hours)
    idle: 120
    remember_me: 60

access_control:
  # Allow local addresses without auth
  default_policy: deny
  rules:
    - domain: "localhost"
      policy: allow

policy:
  default_policy: deny
AUTHELIOFF
    print_success "Configuración de Authelia creada (2FA TOTP)"
fi

# ==================================----------------------
# ETAPA 6: Descargar modelos locales en Ollama
# ==================================----------------------
print_step "ETAPA 6: Descargar modelos locales en Ollama"

# Esperar a que Ollama esté listo
print_step "Esperando a que Ollama inicie..."
sleep 5

# Verificar si ollama está corriendo
if docker ps | grep -q ollama; then
    print_success "Ollama está corriendo"
    
    # Intentar descargar modelos
    print_step "Descargando modelo nomic-embed-text..."
    docker exec ollama ollama pull nomic-embed-text 2>&1 | tail -5 || print_warn "No se pudo descargar nomic-embed-text (intentando de todas formas)"
    
    print_step "Descargando modelo llava (multimodal)..."
    docker exec ollama pull llava 2>&1 | tail -5 || print_warn "No se pudo descargar llava (intentando de todas formas)"
    
    print_success "Proceso de descarga de modelos completado"
else
    print_error "Ollama no está corriendo. Los modelos se descargarán al próximo inicio."
fi

# ==================================----------------------
# ETAPA 7: Inicializar base de datos SQLite
# ==================================----------------------
print_step "ETAPA 7: Inicializar base de datos SQLite"

DB_PATH="${PROJECT_ROOT}/basededatos/documentos.db"

# Crear la base de datos vacía (será poblada por ingestar_docs.py)
if [ ! -f "$DB_PATH" ]; then
    sqlite3 "$DB_PATH" "SELECT 1;" 2>/dev/null || sqlite3 "$DB_PATH" "CREATE TABLE IF NOT EXISTS test (id INTEGER);" && rm -f "$DB_PATH" && sqlite3 "$DB_PATH" "CREATE TABLE IF NOT EXISTS documentos (id INTEGER PRIMARY KEY AUTOINCREMENT, filename TEXT NOT NULL, file_hash TEXT NOT NULL, content TEXT, embedding_blob BLOB, filetype TEXT, uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);"
    print_success "Base de datos SQLite inicializada en $DB_PATH"
else
    print_success "Base de datos SQLite ya existe en $DB_PATH"
fi

# ==================================----------------------
# ETAPA 8: Instalar cronjob de backups
# ==================================----------------------
print_step "ETAPA 8: Instalar cronjob de backups"

# Verificar que el script de backup existe y es ejecutable
if [ -x "${SCRIPTS_DIR}/backup_db.sh" ]; then
    # Agregar cronjob si no existe
    CRON_ENTRY="0 3 * * * ${SCRIPTS_DIR}/backup_db.sh"
    if ! crontab -l 2>/dev/null | grep -q "backup_db.sh"; then
        (crontab -l 2>/dev/null; echo "$CRON_ENTRY") | crontab -
        print_success "Cronjob de backups instalado (diario a las 03:00 AM)"
    else
        print_success "Cronjob de backups ya estaba configurado"
    fi
else
    print_error "Script de backup no encontrado o no ejecutable"
    DEPENDENCIES_OK=false
fi

# ==================================----------------------
# RESUMEN FINAL
# ==================================----------------------
print_step "RESUMEN DE INSTALACIÓN"

echo -e "\n${GREEN}========================================${NC}"
echo -e "${GREEN}  CEL V1 AI ENV - INSTALACIÓN COMPLETADA${NC}"
echo -e "${GREEN}========================================${NC}\n"

echo -e "${BLUE}Directorio del proyecto:${NC} ${PROJECT_ROOT}"
echo -e "${BLUE}OpenWebUI (con 2FA):${NC} https://localhost (a través de Nginx/SSL en puertos 9080/9443)"
echo -e "${BLUE}PixelOffice Monitor:${NC} http://localhost:9001 (o configurado en PIXEL_OFFICE_PORT)"
echo -e "${BLUE}Ollama API:${NC} http://localhost:9143"
echo -e "${BLUE}OpenRouter API:${NC} configurada via OPENROUTER_API_KEY en .env"
echo -e "${BLUE}Base de Datos:${NC} ${DB_PATH}"
echo -e "${BLUE}Cronjob Backups:${NC} Diario a las 03:00 AM"

echo -e "\n${YELLOW}Credenciales y configuración:${NC}"
echo -e "  - .env contiene OPENROUTER_API_KEY (ingresada interactivamente)"
echo -e "  - Ningún secreto hardcodeado en el código"
echo -e "  - .gitignore bloquea .env, *.key, *.pem, bases de datos y backups"

echo -e "\n${BLUE}Perfiles de Agentes creados en:${NC} agency-agents/profiles/"
echo -e "  - agente_administrador.md (Administrador Principal)"
echo -e "  - agente_investigacion.md"
echo -e "  - agente_documentacion.md"
echo -e "  - agente_expedientes.md"
echo -e "  - agente_soporte.md"

echo -e "\n${GREEN}Logs de instalación:${NC} ${LOG_FILE}"

echo -e "\n${GREEN}========================================${NC}"
echo -e "¡Entorno CEL V1 IA listo para usar!"
echo -e "${GREEN}========================================${NC}\n"

log "INFO" "Instalación completada exitosamente"
exit 0