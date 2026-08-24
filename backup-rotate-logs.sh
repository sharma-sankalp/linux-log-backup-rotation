#!/bin/bash

# ==============================================================================
# Application Log Disaster Recovery Backup
# ==============================================================================
#
# Description:
#   Creates a compressed backup of application logs, uploads the archive to
#   Amazon S3 for disaster recovery, and removes backups older than 90 days.
#
# Author:
#   Sankalp Sharma
#
# Version:
#   1.0.0
#
# Date:
#   2026-08-24
#
# ==============================================================================

set -e

# Application log directory
LOG_DIR="/var/log/myapp"

# Local staging directory
BACKUP_DIR="/var/backups/myapp-logs"

# Remote DR backup location
S3_BUCKET="s3://myapp-dr-backups/logs"

# Backup retention period
RETENTION_DAYS=90

# Timestamp for unique backup name
TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)

ARCHIVE="$BACKUP_DIR/myapp-logs_${TIMESTAMP}.tar.gz"


prepare_backup_dir() {
    if [[ ! -d "$BACKUP_DIR" ]]; then
        mkdir -p "$BACKUP_DIR"
        echo "Created backup directory: $BACKUP_DIR"
    fi
}


validate_environment() {
    if [[ ! -d "$LOG_DIR" ]]; then
        echo "ERROR: Log directory not found: $LOG_DIR"
        exit 1
    fi

    if ! command -v aws &> /dev/null; then
        echo "ERROR: AWS CLI is not installed."
        exit 1
    fi
}


create_backup() {
    tar -czf "$ARCHIVE" \
        -C "$(dirname "$LOG_DIR")" \
        "$(basename "$LOG_DIR")"

    echo "Backup created: $ARCHIVE"
    echo "Backup size: $(du -h "$ARCHIVE" | awk '{print $1}')"
}


upload_backup() {
    aws s3 cp "$ARCHIVE" "$S3_BUCKET/" --only-show-errors

    echo "Backup uploaded to: $S3_BUCKET"
}


cleanup_old_backups() {
    echo "Removing local backups older than $RETENTION_DAYS days..."

    find "$BACKUP_DIR" \
        -type f \
        -name "myapp-logs_*.tar.gz" \
        -mtime +"$RETENTION_DAYS" \
        -delete
}


cleanup_remote_backups() {
    echo "Removing remote backups older than $RETENTION_DAYS days..."

    # Remove S3 objects older than the retention period.
    # For large-scale production environments, prefer an S3 Lifecycle Policy.
    CUTOFF_DATE=$(date -d "$RETENTION_DAYS days ago" +%s)

    aws s3api list-objects-v2 \
        --bucket "${S3_BUCKET#s3://}" \
        --prefix "" \
        --query 'Contents[].[Key,LastModified]' \
        --output text |
    while read -r key modified; do

        [[ -z "$key" ]] && continue

        OBJECT_DATE=$(date -d "$modified" +%s)

        if (( OBJECT_DATE < CUTOFF_DATE )); then
            aws s3 rm "${S3_BUCKET}/${key}" --only-show-errors
            echo "Deleted old remote backup: $key"
        fi
    done
}


validate_environment
prepare_backup_dir
create_backup
upload_backup
cleanup_old_backups
cleanup_remote_backups

echo "Disaster recovery backup completed successfully."
