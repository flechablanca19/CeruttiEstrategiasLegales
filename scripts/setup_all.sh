#!/bin/bash
#
# scripts/setup_all.sh - Script maestro de instalación y configuración
# Idempotente, con validación de dependencias y setup completo del entorno CEL V1.
#

set -euo pipefail

# Configuration
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPTS_DIR="${PROJECT_ROOT}/scripts"
LOG_FILE="${SCRIPTS_DIR}/setup_all.log"
DB_PATH="${PROJECT_ROOT}/basededatos/documentos.db"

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
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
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
ask_for_api_key() {
    if [ -f "${PROJECT_ROOT}/.env" ] && grep -q "OPENROUTER_API_KEY=" "${PROJECT_ROOT}/.env" 2>/dev/null; then
        local existing_key
        existing_key=$(grep "^OPENROUTER_API_KEY=" "${PROJECT_ROOT}/.env" | cut -d= -f2 | tr -d ' ')
        if [ -n "$existing_key" ] && [ "$existing_key" != "tu_api_key_aqui" ]; then
            print_success "OpenRouter API Key ya configurada en .env"
            return 0
        fi
    fi

    echo ""
    echo -n "Ingresa OpenRouter API Key (o presiona Enter para usar modelos locales solo): "
    read -r api_key

    if [ ! -f "${PROJECT_ROOT}/.env" ]; then
        cp "${PROJECT_ROOT}/.env.example" "${PROJECT_ROOT}/.env"
        chmod 600 "${PROJECT_ROOT}/.env"
    fi

    if [ -z "$api_key" ]; then
        print_warn "Sin API Key de OpenRouter. Usará modelos locales solamente."
        sed -i 's/^OPENROUTER_API_KEY=.*/OPENROUTER_API_KEY=/' "${PROJECT_ROOT}/.env"
    else
        sed -i "s/^OPENROUTER_API_KEY=.*/OPENROUTER_API_KEY=${api_key}/" "${PROJECT_ROOT}/.env"
        print_success "API Key guardada en .env"
    fi
    return 0
}

# ==================================----------------------
# ETAPA 1: Verificación de dependencias
# ==================================----------------------
print_step "ETAPA 1: Verificación de dependencias"

DEPENDENCIES_OK=true

check_dependency "Git" "git" || DEPENDENCIES_OK=false
check_dependency "Docker" "docker" || DEPENDENCIES_OK=false
check_dependency "Python 3" "python3" || DEPENDENCIES_OK=false

if docker compose version >/dev/null 2>&1; then
    print_success "Docker Compose está disponible"
else
    print_error "Docker Compose no disponible (se requiere 'docker compose')"
    DEPENDENCIES_OK=false
fi

if command -v crontab >/dev/null 2>&1; then
    print_success "Cron disponible"
else
    print_warn "Cron no disponible: el backup automático no se instalará"
fi

if [ "$DEPENDENCIES_OK" = false ]; then
    print_error "Faltan dependencias críticas. Revisa la lista arriba."
    exit 1
fi

# ==================================----------------------
# ETAPA 2: Estructura de directorios, .gitignore y .env
# ==================================----------------------
print_step "ETAPA 2: Estructura de directorios y configuración"

for dir in biblioteca basededatos docs expedientes scripts backups ssl pdf markdown; do
    mkdir -p "${PROJECT_ROOT}/$dir"
    print_success "Directorio verificado: $dir"
done

if [ -f "${PROJECT_ROOT}/.gitignore" ]; then
    print_success ".gitignore presente"
else
    print_warn ".gitignore no encontrado; revisá el repositorio"
fi

if [ ! -f "${PROJECT_ROOT}/.env" ]; then
    cp "${PROJECT_ROOT}/.env.example" "${PROJECT_ROOT}/.env"
    chmod 600 "${PROJECT_ROOT}/.env"
    ask_for_api_key
else
    print_success ".env ya existe"
fi

# ==================================----------------------
# ETAPA 3: Dependencias externas (submódulos)
# ==================================----------------------
print_step "ETAPA 3: Verificar submódulos (agency-agents y markitdown)"

if [ -f "${PROJECT_ROOT}/.gitmodules" ]; then
    git -C "$PROJECT_ROOT" submodule update --init --recursive \
        || print_warn "No se pudo inicializar el submódulo (revisar red/config git)"
else
    print_warn ".gitmodules no encontrado"
fi

MARKITDOWN_DIR="${PROJECT_ROOT}/markitdown"
if [ -d "$MARKITDOWN_DIR/packages/markitdown" ]; then
    print_success "markitdown presente"
else
    print_warn "markitdown no está clonado (ejecutar: git submodule update --init --recursive)"
fi

AGENCY_AGENTS_DIR="${PROJECT_ROOT}/agency-agents"
if [ -d "$AGENCY_AGENTS_DIR/.git" ]; then
    print_success "agency-agents presente"
else
    print_warn "agency-agents no está clonado (ejecutar: git submodule update --init --recursive)"
fi

if [ -d "${PROJECT_ROOT}/agents/profiles" ]; then
    print_success "Perfiles propios en agents/profiles/"
else
    print_warn "No se encontró agents/profiles/"
fi

# ==================================----------------------
# ETAPA 4: Modo HTTP local (sin certificados TLS)
# ==================================----------------------
print_step "ETAPA 4: Modo HTTP local"
print_success "Nginx expone OpenWebUI en http://127.0.0.1:9080 y Authelia en http://127.0.0.1:9091 (sin TLS)"

# ==================================----------------------
# ETAPA 5: Levantar Docker Compose
# ==================================----------------------
print_step "ETAPA 5: Levantar Docker Compose (OpenWebUI + Ollama + Authelia + Nginx)"

if [ -f "${PROJECT_ROOT}/docker-compose.yml" ]; then
    (cd "$PROJECT_ROOT" && docker compose up -d)
    print_success "Servicios levantados con docker compose"
else
    print_error "docker-compose.yml no encontrado"
    exit 1
fi

# ==================================----------------------
# ETAPA 6: Descargar modelos locales en Ollama
# ==================================----------------------
print_step "ETAPA 6: Descargar modelos locales en Ollama"

print_step "Esperando a que Ollama esté listo..."
for _ in $(seq 1 30); do
    if docker exec ollama ollama list >/dev/null 2>&1; then
        break
    fi
    sleep 2
done

if docker ps --format '{{.Names}}' | grep -qx "ollama"; then
    print_success "Ollama está corriendo"
    print_step "Descargando modelo nomic-embed-text..."
    docker exec ollama ollama pull nomic-embed-text || print_warn "No se pudo descargar nomic-embed-text"
    print_step "Descargando modelo llava (multimodal)..."
    docker exec ollama ollama pull llava || print_warn "No se pudo descargar llava"
else
    print_error "Ollama no está corriendo. Los modelos se descargarán al próximo inicio."
fi

# ==================================----------------------
# ETAPA 7: Inicializar base de datos SQLite
# ==================================----------------------
print_step "ETAPA 7: Inicializar base de datos SQLite"

python3 "${SCRIPTS_DIR}/ingestar_docs.py"
if [ -f "$DB_PATH" ]; then
    print_success "Base de datos SQLite lista en $DB_PATH"
else
    print_error "No se pudo inicializar la base de datos en $DB_PATH"
fi

# ==================================----------------------
# ETAPA 8: Instalar cronjob de backups
# ==================================----------------------
print_step "ETAPA 8: Instalar cronjob de backups"

if command -v crontab >/dev/null 2>&1 && [ -x "${SCRIPTS_DIR}/backup_db.sh" ]; then
    CRON_ENTRY="0 3 * * * ${SCRIPTS_DIR}/backup_db.sh"
    if ! crontab -l 2>/dev/null | grep -q "backup_db.sh"; then
        (crontab -l 2>/dev/null; echo "$CRON_ENTRY") | crontab -
        print_success "Cronjob de backups instalado (diario a las 03:00 AM)"
    else
        print_success "Cronjob de backups ya estaba configurado"
    fi
else
    print_warn "No se instaló el cronjob (cron o backup_db.sh no disponibles)"
fi

# ==================================----------------------
# RESUMEN FINAL
# ==================================----------------------
print_step "RESUMEN DE INSTALACIÓN"

echo -e "\n${GREEN}========================================${NC}"
echo -e "${GREEN}  CEL V1 AI ENV - INSTALACIÓN COMPLETADA${NC}"
echo -e "${GREEN}========================================${NC}\n"

echo -e "${BLUE}Directorio del proyecto:${NC} ${PROJECT_ROOT}"
echo -e "${BLUE}OpenWebUI (login vía Authelia, HTTP local):${NC} http://127.0.0.1:9080"
echo -e "${BLUE}Authelia (portal 2FA HTTP local):${NC} http://127.0.0.1:9091"
echo -e "${BLUE}OpenWebUI directo (solo localhost):${NC} http://127.0.0.1:9300"
echo -e "${BLUE}Ollama API:${NC} http://localhost:9143"
echo -e "${BLUE}OpenRouter API:${NC} configurada vía OPENROUTER_API_KEY en .env"
echo -e "${BLUE}Base de Datos:${NC} ${DB_PATH}"
echo -e "${BLUE}Cronjob Backups:${NC} Diario a las 03:00 AM"

echo -e "\n${YELLOW}Credenciales y configuración:${NC}"
echo -e "  - .env contiene OPENROUTER_API_KEY (nunca commitear)"
echo -e "  - Login único vía Authelia: usuario dev soporte / soporte (CAMBIAR en producción)"
if [ -f "${PROJECT_ROOT}/authelia/config/totp-soporte.png" ]; then
    echo -e "  - TOTP dev: escanear ${PROJECT_ROOT}/authelia/config/totp-soporte.png"
fi
echo -e "  - OpenWebUI confía en headers Remote-Email/Remote-Name de Authelia"
echo -e "  - .gitignore bloquea .env, *.key, *.pem, *.db, backups y expedientes"

echo -e "\n${BLUE}Perfiles de Agentes (propios):${NC} agents/profiles/"
echo -e "  - agente_administrador.md (Administrador Principal)"
echo -e "  - agente_investigacion.md"
echo -e "  - agente_documentacion.md"
echo -e "  - agente_expedientes.md"
echo -e "  - agente_soporte.md"

echo -e "\n${BLUE}Conversión PDF -> MD:${NC} ./scripts/convertir_pdf_a_md.sh (pdf/ -> markdown/)"
echo -e "${BLUE}Documentación:${NC} docs/README.md"
echo -e "${BLUE}Logs de instalación:${NC} ${LOG_FILE}"

echo -e "\n${GREEN}========================================${NC}"
echo -e "¡Entorno CEL V1 IA listo para usar!"
echo -e "${GREEN}========================================${NC}\n"

log "INFO" "Instalación completada exitosamente"
exit 0
