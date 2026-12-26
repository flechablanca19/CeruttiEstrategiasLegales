#!/bin/bash
#
# scripts/backup_db.sh
# Backup automático de la base de datos SQLite con compresión y retención.
# Usa el módulo sqlite3 de Python (no requiere el binario sqlite3 del sistema).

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
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message" | tee -a "$LOG_FILE"
}

log "INFO" "=== Inicio respaldo automático $(date '+%Y-%m-%d %H:%M:%S') ==="

# 1. Verificar que la base de datos existe
if [ ! -f "$DB_PATH" ]; then
    log "ERROR" "No se encuentra la base de datos en $DB_PATH"
    exit 1
fi

# 2. Directorio temporal de trabajo (se limpia siempre al salir)
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

SNAPSHOT="${TMP_DIR}/documentos.db"
METADATA="${TMP_DIR}/metadata.txt"

# 3. Volcado seguro en caliente con la API de backup de sqlite3 (Python)
log "INFO" "Creando snapshot en caliente de SQLite..."
python3 - "$DB_PATH" "$SNAPSHOT" <<'PY'
import sqlite3
import sys

src_path, dst_path = sys.argv[1], sys.argv[2]
src = sqlite3.connect(f"file:{src_path}?mode=ro", uri=True)
dst = sqlite3.connect(dst_path)
try:
    with dst:
        src.backup(dst)
    result = dst.execute("PRAGMA integrity_check").fetchone()
    if not result or result[0] != "ok":
        raise SystemExit(f"integrity_check falló: {result}")
finally:
    src.close()
    dst.close()
PY

log "INFO" "Snapshot creado y verificado (integrity_check OK)"

# 4. Metadatos del respaldo
cat > "$METADATA" <<EOF
Fecha de respaldo: $(date '+%Y-%m-%d %H:%M:%S')
Base de datos: $DB_PATH
Tipo: Snapshot SQLite caliente (API backup de Python)
Retención: ${RETENTION_DAYS} días
Integridad: OK
EOF

# 5. Compresión con fecha y hora
COMPRESSED_BACKUP="${BACKUP_DIR}/backup_db_${TIMESTAMP}.tar.gz"
log "INFO" "Comprimiendo respaldo a $COMPRESSED_BACKUP..."
tar -czf "$COMPRESSED_BACKUP" -C "$TMP_DIR" documentos.db metadata.txt
log "INFO" "Compresión completada: $COMPRESSED_BACKUP ($(du -h "$COMPRESSED_BACKUP" | cut -f1))"

# 6. Aplicar política de retención (mantener últimos 14 días)
log "INFO" "Aplicando política de retención (${RETENTION_DAYS} días)..."
ANTIGUOS=$(find "$BACKUP_DIR" -name "backup_db_*.tar.gz" -type f -mtime +"$RETENTION_DAYS")
if [ -n "$ANTIGUOS" ]; then
    echo "$ANTIGUOS" | while read -r old_backup; do
        log "INFO" "Purgando antiguo respaldo: $old_backup"
        rm -f "$old_backup"
    done
else
    log "INFO" "No hay backups antiguos para purgar."
fi

# 7. Log de éxito
log "INFO" "=== Respaldo completado exitosamente $(date '+%Y-%m-%d %H:%M:%S') ==="
log "INFO" "Respaldo almacenado en: $COMPRESSED_BACKUP"

exit 0
