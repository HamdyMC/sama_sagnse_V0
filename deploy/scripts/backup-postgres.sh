#!/usr/bin/env bash
# ==============================================================================
# SAMA SAGNSÉ — Sauvegarde quotidienne PostgreSQL 16 (Cron VPS Contabo)
# ==============================================================================
set -euo pipefail

BACKUP_DIR="/var/backups/sama-sagnse"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
mkdir -p "$BACKUP_DIR"

docker exec sama_sagnse_db pg_dump -U "${POSTGRES_USER:-samasagnse}" "${POSTGRES_DB:-samasagnse_db}" \
  | gzip > "$BACKUP_DIR/samasagnse_db_${TIMESTAMP}.sql.gz"

# Conservation glissante sur 14 jours
find "$BACKUP_DIR" -type f -name "samasagnse_db_*.sql.gz" -mtime +14 -delete
echo "Backup PostgreSQL créé : $BACKUP_DIR/samasagnse_db_${TIMESTAMP}.sql.gz"
