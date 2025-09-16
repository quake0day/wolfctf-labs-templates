#!/bin/bash

# Migrate existing labs data from container to persistent volume
# This should be run BEFORE updating containers

set -e

echo "=== Wolverine Labs Data Migration ==="
echo "This script will preserve your existing lab content"
echo ""

# Check if container is running
if ! docker ps | grep -q wolverine-frontend; then
    echo "ERROR: Frontend container is not running"
    echo "Please start the container first with: docker compose up -d"
    exit 1
fi

# Check if labs.json exists in container
echo "=== Step 1: Checking for existing lab data ==="
if docker exec wolverine-frontend test -f /app/data/labs.json 2>/dev/null; then
    echo "Found labs.json in container"
    
    # Backup the current labs.json from container
    echo ""
    echo "=== Step 2: Backing up current lab data ==="
    mkdir -p backups/labs
    BACKUP_FILE="backups/labs/labs_backup_$(date +%Y%m%d_%H%M%S).json"
    
    docker exec wolverine-frontend cat /app/data/labs.json > "$BACKUP_FILE"
    echo "Lab data backed up to: $BACKUP_FILE"
    
    # Show some info about the backup
    if [ -s "$BACKUP_FILE" ]; then
        FILE_SIZE=$(wc -c < "$BACKUP_FILE")
        echo "Backup size: $FILE_SIZE bytes"
        
        # Count labs in backup (rough estimate)
        LAB_COUNT=$(grep -o '"id":' "$BACKUP_FILE" 2>/dev/null | wc -l || echo "0")
        echo "Estimated number of labs: $LAB_COUNT"
    fi
else
    echo "No labs.json found in container (or container not accessible)"
    echo "This might be a fresh installation"
fi

echo ""
echo "=== Step 3: Creating persistent volume ==="
# The volume will be created when containers are recreated
echo "Volume 'frontend_labs_data' will be created during next container update"

echo ""
echo "=== Migration preparation complete! ==="
echo ""
echo "Next steps:"
echo "1. Run the update script: ./scripts/update-dev.sh or ./scripts/update-prod.sh"
echo "2. The update will preserve your lab data in the new persistent volume"
echo ""
echo "Your lab data backup is stored in: $BACKUP_FILE"
echo "You can restore it manually if needed with:"
echo "  docker exec -i wolverine-frontend sh -c 'cat > /app/data/labs.json' < $BACKUP_FILE"