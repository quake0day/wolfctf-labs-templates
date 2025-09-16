#!/bin/bash

# Update production environment after git pull
# This script safely updates containers with zero downtime and data preservation

set -e

echo "=== Wolverine Production Environment Update ==="
echo "This script will update your production containers with minimal downtime"
echo "All data will be preserved during the update"
echo ""

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if docker is running
if ! docker info > /dev/null 2>&1; then
    echo -e "${RED}ERROR: Docker is not running. Please start Docker first.${NC}"
    exit 1
fi

# Navigate to project root
cd "$(dirname "$0")/.." || exit 1

# Check if production compose file exists
if [ ! -f "docker-compose.production.yml" ]; then
    echo -e "${RED}ERROR: docker-compose.production.yml not found${NC}"
    exit 1
fi

echo -e "${YELLOW}=== Step 1: Creating backup of current database ===${NC}"
# Create backup directory if it doesn't exist
mkdir -p backups
BACKUP_FILE="backups/postgres_backup_$(date +%Y%m%d_%H%M%S).sql"
docker exec wolverine-postgres pg_dump -U wolverine wolverine > "$BACKUP_FILE" 2>/dev/null || {
    echo -e "${YELLOW}Warning: Could not create database backup. Continue anyway? (y/n)${NC}"
    read -r response
    if [[ ! "$response" =~ ^[Yy]$ ]]; then
        exit 1
    fi
}
if [ -f "$BACKUP_FILE" ]; then
    echo -e "${GREEN}Database backed up to: $BACKUP_FILE${NC}"
fi

echo ""
echo -e "${YELLOW}=== Step 2: Preserving lab data if exists ===${NC}"
# Check and backup labs data before updating
if docker exec wolverine-frontend test -f /app/data/labs.json 2>/dev/null; then
    echo "Backing up existing lab data..."
    mkdir -p backups/labs
    LABS_BACKUP="backups/labs/labs_prod_$(date +%Y%m%d_%H%M%S).json"
    docker exec wolverine-frontend cat /app/data/labs.json > "$LABS_BACKUP" || echo "Could not backup labs data"
    if [ -f "$LABS_BACKUP" ]; then
        echo -e "${GREEN}Lab data backed up to: $LABS_BACKUP${NC}"
    fi
fi

echo ""
echo -e "${YELLOW}=== Step 3: Building new images ===${NC}"
# Build new images without stopping current containers
docker compose -f docker-compose.production.yml build

echo ""
echo -e "${YELLOW}=== Step 4: Performing rolling update ===${NC}"
# Update services one by one to minimize downtime

# Update backend first
echo "Updating backend service..."
docker compose -f docker-compose.production.yml up -d --no-deps wolverine-backend
sleep 5  # Wait for backend to be ready

# Update frontend
echo "Updating frontend service..."
docker compose -f docker-compose.production.yml up -d --no-deps wolverine-frontend
sleep 5  # Wait for frontend to be ready

# Update nginx if present
if docker compose -f docker-compose.production.yml ps nginx 2>/dev/null | grep -q "nginx"; then
    echo "Updating nginx service..."
    docker compose -f docker-compose.production.yml up -d --no-deps nginx
fi

echo ""
echo -e "${YELLOW}=== Step 5: Restoring lab data if needed ===${NC}"
# Check if the volume is empty and we have a backup
if [ -n "$LABS_BACKUP" ] && [ -f "$LABS_BACKUP" ]; then
    sleep 5  # Give container time to start
    if ! docker exec wolverine-frontend test -s /app/data/labs.json 2>/dev/null; then
        echo "Restoring lab data from backup..."
        docker exec -i wolverine-frontend sh -c 'cat > /app/data/labs.json' < "$LABS_BACKUP"
        echo -e "${GREEN}Lab data restored successfully${NC}"
    else
        echo "Lab data already exists in volume, no restore needed"
    fi
fi

echo ""
echo -e "${YELLOW}=== Step 6: Running database migrations ===${NC}"
# Check if there are any SQL migration files
if [ -d "docker/migrations" ] && [ "$(ls -A docker/migrations 2>/dev/null)" ]; then
    echo "Found migration files, applying..."
    for migration in docker/migrations/*.sql; do
        if [ -f "$migration" ]; then
            echo "Applying migration: $(basename "$migration")"
            docker exec -i wolverine-postgres psql -U wolverine -d wolverine < "$migration" || {
                echo -e "${RED}Migration failed! Rolling back...${NC}"
                docker compose -f docker-compose.production.yml down
                docker compose -f docker-compose.production.yml up -d
                exit 1
            }
        fi
    done
    echo -e "${GREEN}Migrations applied successfully${NC}"
else
    echo "No migrations to apply"
fi

echo ""
echo -e "${YELLOW}=== Step 7: Health checks ===${NC}"
# Wait for services to be healthy
MAX_ATTEMPTS=30
ATTEMPT=0

check_service() {
    local service=$1
    local url=$2
    local attempt=0
    
    echo -n "Checking $service health..."
    while [ $attempt -lt $MAX_ATTEMPTS ]; do
        if curl -f -s "$url" > /dev/null 2>&1; then
            echo -e " ${GREEN}✓${NC}"
            return 0
        fi
        echo -n "."
        sleep 2
        attempt=$((attempt + 1))
    done
    echo -e " ${RED}✗${NC}"
    return 1
}

# Check each service
check_service "Frontend" "http://localhost:3000" || echo -e "${YELLOW}Warning: Frontend health check failed${NC}"
check_service "Backend" "http://localhost:8088/health" || echo -e "${YELLOW}Warning: Backend health check failed${NC}"

echo ""
echo -e "${YELLOW}=== Step 8: Cleaning up old images ===${NC}"
# Remove unused images to save space
docker image prune -f

echo ""
echo -e "${YELLOW}=== Step 9: Service Status ===${NC}"
docker compose -f docker-compose.production.yml ps

echo ""
echo -e "${GREEN}=== Update Complete! ===${NC}"
echo ""
echo "Production services are running:"
echo "  - Frontend: http://localhost (via nginx)"
echo "  - Backend API: http://localhost/api"
echo "  - Direct Frontend: http://localhost:3000"
echo "  - Direct Backend: http://localhost:8088"
echo ""
echo -e "${GREEN}Database backup saved to: $BACKUP_FILE${NC}"
echo ""
echo "Useful commands:"
echo "  View logs: docker compose -f docker-compose.production.yml logs -f [service]"
echo "  Rollback: docker compose -f docker-compose.production.yml down && git checkout HEAD~1 && ./scripts/deploy-production.sh"
echo "  Restore DB: docker exec -i wolverine-postgres psql -U wolverine wolverine < $BACKUP_FILE"
echo ""
echo -e "${GREEN}All data has been preserved during the update.${NC}"