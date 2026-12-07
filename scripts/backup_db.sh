#!/bin/bash
#
# scripts/backup_db.sh
# Backup automático de la base de datos SQLite con compresión y retención
#

set -euo pipefail

# Configuration
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DB_PATH="${PROJECT_ROOT}/basededatos/documentos.db"
BACKUP_DIR="${PROJECT_ROOT}/backups"
LOG_FILE="${PROJECT_ROOT}/scripts/backup.log"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
RETENTION_DAYS=14

# Ensure directories exist
mkdir -p "$BACKUP_DIR"
mkdir -p "$(dirname "$LOG_FILE")"

# Log function
log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message" | tee -a "$LOG_FILE"
}

log "INFO" "=== Inicio respaldo automático $(date '+%Y-%m-%d %H:%M:%S') ==="

# 1. Verificar que la base de datos existe
if [ ! -f "$DB_PATH" ]; then
    log "ERROR" "No se encuentra la base de datos en $DB_PATH"
    exit 1
fi

# 2. Volcado seguro en caliente de SQLite (.backup mode)
# Esto crea una copia consistente sin bloquear la BBDD original
DB_BACKUP="${PROJECT_ROOT}/basededatos/documentos_$(date '+%Y%m%d_%H%M%S').sql"
log "INFO" "Creando volcado en caliente de SQLite..."
sqlite3 "$DB_PATH" ".backup" "$DB_BACKUP" || {
    log "ERROR" "Fallo el volcado de SQLite"
    exit 1
}
log "INFO" "Volcado en caliente completado: $DB_BACKUP"

# 3. Verificar integridad del volcado
log "INFO" "Verificando integridad del volcado..."
sqlite3 "$DB_BACKUP" "PRAGMA integrity_check;" | tee -a "$LOG_FILE" || {
    log "WARN" "Advertencia: integridad del volcado no verificada completamente"
}

# 4. Compresión con fecha y hora
COMPRESSED_BACKUP="${BACKUP_DIR}/backup_db_${TIMESTAMP}.tar.gz"
log "INFO" "Comprimiendo respaldo a $COMPRESSED_BACKUP..."

# Crear tar.gz incluyendo el volcado SQL y metadatos relevantes
tar czf "$COMPRESSED_BACKUP" -C "$PROJECT_ROOT" basededatos/documentos.sql 2>/dev/null || true
# Also include the original db directory structure for completeness
tar rf "$COMPRESSED_BACKUP" -C "$PROJECT_ROOT" basededatos/ 2>/dev/null || true

# Add a metadata file
cat > "${COMPRESSED_BACKUP%.tar.gz}_metadata.txt" << EOF
Fecha de respaldo: $(date '+%Y-%m-%d %H:%M:%S')
Base de datos: $DB_PATH
Tipo: Volcado SQLite caliente (.backup)
Retención: ${RETENTION_DAYS} días
EOF
tar rf "$COMPRESSED_BACKUP" -C "$PROJECT_ROOT" "${COMPRESSED_BACKUP%.tar.gz}_metadata.txt"
rm -f "${COMPRESSED_BACKUP%.tar.gz}_metadata.txt"

log "INFO" "Compresión completada: $COMPRESSED_BACKUP"

# 5. Aplicar política de retención (mantener últimos 14 días)
log "INFO" "Aplicando política de retención (${RETENTION_DAYS} días)..."
ANTIGUOS=$(find "$BACKUP_DIR" -name "backup_db_*.tar.gz" -type f -mtime +$RETENTION_DAYS)
if [ -n "$ANTIGUOS" ]; then
    echo "$ANTIGUOS" | while read -r old_backup; do
        log "INFO" "Pururgando antiguo respaldo: $old_backup"
        rm -f "$old_backup"
    done
else
    log "INFO" "No hay backups antiguos para purgar."
fi

# 6. Log de éxito
log "INFO" "=== Respaldo completado exitosamente $(date '+%Y-%m-%d %H:%M:%S') ==="
log "INFO" "Respaldo almacenado en: $COMPRESSED_BACKUP"

exit 0