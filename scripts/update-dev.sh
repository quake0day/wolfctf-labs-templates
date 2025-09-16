#!/bin/bash

# Update development environment after git pull
# This script updates containers while preserving data

set -e

echo "=== Wolverine Development Environment Update ==="
echo "This script will update your Docker containers while preserving data"
echo ""

# Check if docker is running
if ! docker info > /dev/null 2>&1; then
    echo "ERROR: Docker is not running. Please start Docker first."
    exit 1
fi

# Navigate to project root
cd "$(dirname "$0")/.." || exit 1

echo "=== Step 1: Pulling external Docker images ==="
# Only pull images that are not built locally (like postgres)
docker compose pull postgres 2>/dev/null || echo "Note: Some images will be built locally"

echo ""
echo "=== Step 2: Building updated containers ==="
# Build local images (frontend and backend)
docker compose build

echo ""
echo "=== Step 3: Updating containers (preserving data) ==="
# This will recreate containers that have changed while keeping volumes
docker compose up -d --remove-orphans

echo ""
echo "=== Step 4: Installing frontend dependencies if needed ==="
# Check if package.json has changed
if git diff HEAD~1 HEAD --name-only | grep -q "frontend/package.json"; then
    echo "package.json changed, updating dependencies..."
    docker exec wolverine-frontend npm install
else
    echo "No package.json changes detected"
fi

echo ""
echo "=== Step 5: Running database migrations if needed ==="
# Check if there are any SQL migration files
if [ -d "docker/migrations" ] && [ "$(ls -A docker/migrations 2>/dev/null)" ]; then
    echo "Found migration files, applying..."
    for migration in docker/migrations/*.sql; do
        if [ -f "$migration" ]; then
            echo "Applying migration: $(basename "$migration")"
            docker exec -i wolverine-postgres psql -U wolverine -d wolverine < "$migration"
        fi
    done
else
    echo "No migrations to apply"
fi

echo ""
echo "=== Step 6: Cleaning up unused resources ==="
docker image prune -f

echo ""
echo "=== Step 7: Checking service health ==="
sleep 5
docker compose ps

echo ""
echo "=== Update Complete! ==="
echo ""
echo "Services running at:"
echo "  - Frontend: http://localhost:3000"
echo "  - Backend: http://localhost:8088"
echo "  - Database: localhost:5432"
echo ""
echo "View logs: docker compose logs -f [service-name]"
echo "Stop services: docker compose down"
echo ""
echo "NOTE: Your data in PostgreSQL and volumes is preserved."