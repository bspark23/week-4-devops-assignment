#!/bin/bash
# backup.sh
# This script creates a MySQL database dump from the running Docker container
# and uploads it to an S3 bucket for safe offsite storage.

set -e  # Exit immediately if any command fails

# ----------------------------
# Configuration
# Update these variables to match your setup
# ----------------------------
CONTAINER_NAME="wordpress-db"           # Name of the MySQL Docker container
DB_NAME="wordpress"                     # Name of the database to back up
DB_USER="root"                          # MySQL user
DB_PASSWORD="rootpassword123"           # MySQL root password (use your actual password)
S3_BUCKET="s3://your-s3-bucket-name"          # S3 bucket name (no trailing slash)
BACKUP_DIR="/tmp/db-backups"            # Local temp directory for backup files

# ----------------------------
# Step 1: Create local backup directory if it doesn't exist
# ----------------------------
echo "Creating local backup directory at $BACKUP_DIR..."
mkdir -p "$BACKUP_DIR"

# ----------------------------
# Step 2: Generate a timestamped filename
# Format: backup-YYYY-MM-DD-HHMM.sql
# ----------------------------
TIMESTAMP=$(date +"%Y-%m-%d-%H%M")
BACKUP_FILE="$BACKUP_DIR/backup-$TIMESTAMP.sql"

echo "Backup filename: $BACKUP_FILE"

# ----------------------------
# Step 3: Run mysqldump inside the MySQL container
# This dumps the entire database to a .sql file on the host
# ----------------------------
echo "Running mysqldump inside container '$CONTAINER_NAME'..."
docker exec "$CONTAINER_NAME" \
    mysqldump -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" > "$BACKUP_FILE"

echo "Database dump created successfully."

# ----------------------------
# Step 4: Upload the backup file to S3
# Requires AWS CLI to be installed and configured with appropriate IAM permissions
# ----------------------------
S3_PATH="$S3_BUCKET/backups/backup-$TIMESTAMP.sql"

echo "Uploading backup to S3: $S3_PATH ..."
aws s3 cp "$BACKUP_FILE" "$S3_PATH"

# ----------------------------
# Step 5: Confirm success and clean up local file
# ----------------------------
echo ""
echo "Backup uploaded successfully to: $S3_PATH"

# Remove the local backup file to save disk space
rm -f "$BACKUP_FILE"
echo "Local backup file removed."
echo "=== Backup complete ==="
