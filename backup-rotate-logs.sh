#!/usr/bin/env bash

# ==============================================================================
# Application Log Disaster Recovery Backup
# ==============================================================================
#
# Description:
#   Creates a compressed backup of application logs and uploads the archive to
#   Amazon S3 for disaster recovery. Local backups are retained for 90 days.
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
# Requirements:
#   - Linux
#   - Bash
#   - AWS CLI
#   - tar
#
# ==============================================================================

set -euo pipefail

# Restrict permissions on newly created backup files.
umask 077

# Application log directory
LOG_DIR="/var/log/myapp"

# Local backup/staging directory
BACKUP_DIR="/var/backups/myapp-logs"

# Remote disaster recovery location
S3_BUCKET="s3://myapp-dr-backups/logs"

# Local backup retention period
RETENTION_DAYS=90

# Timestamp used to create a unique backup name
TIMESTAMP=$(date '+%Y-%m-%d_%H-%M-%S')

# Backup archive
ARCHIVE="$BACKUP_DIR/myapp-logs_${TIMESTAMP}.tar.gz"


# ==============================================================================
# Validate environment
# ==============================================================================

validate_environment() {
    if [[ ! -d "$LOG_DIR" ]]; then
        echo "ERROR: Log directory not found: $LOG_DIR"
        exit 1
    fi

    if ! command -v aws >/dev/null 2>&1; then
        echo "ERROR: AWS CLI is not installed."
        exit 1
    fi

    if ! command -v tar >/dev/null 2>&1; then
        echo "ERROR: tar is not installed."
        exit 1
    fi
}


# ==============================================================================
# Prepare local backup directory
# ==============================================================================

prepare_backup_dir() {
    if [[ ! -d "$BACKUP_DIR" ]]; then
        mkdir -p "$BACKUP_DIR"
        echo "Created backup directory: $BACKUP_DIR"
    fi
}


# ==============================================================================
# Create compressed backup
# ==============================================================================

create_backup() {
    tar -czf "$ARCHIVE" \
        -C "$(dirname "$LOG_DIR")" \
        "$(basename "$LOG_DIR")"

    echo "Backup created: $ARCHIVE"
    echo "Backup size: $(du -h "$ARCHIVE" | awk '{print $1}')"
}


# ==============================================================================
# Upload backup to Amazon S3
# ==============================================================================

upload_backup() {
    aws s3 cp "$ARCHIVE" "$S3_BUCKET/" --only-show-errors

    echo "Backup uploaded successfully to: $S3_BUCKET"
}


# ==============================================================================
# Remove local backups older than retention period
# ==============================================================================

cleanup_old_backups() {
    echo "Removing local backups older than $RETENTION_DAYS days..."

    find "$BACKUP_DIR" \
        -type f \
        -name "myapp-logs_*.tar.gz" \
        -mtime +"$RETENTION_DAYS" \
        -delete

    echo "Local backup cleanup completed."
}


# ==============================================================================
# Main
# ==============================================================================

validate_environment
prepare_backup_dir
create_backup
upload_backup
cleanup_old_backups

echo "Disaster recovery backup completed successfully."
