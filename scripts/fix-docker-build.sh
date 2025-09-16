#!/bin/bash

# Fix Docker build issues with missing modules
# This script rebuilds Docker images with cache cleared

set -e

echo "=== Fixing Docker build issues ==="

echo "=== Stopping existing containers ==="
docker-compose down

echo "=== Removing old Docker images and caches ==="
# Remove the frontend container and image
docker rm -f wolverine-frontend 2>/dev/null || true
docker rmi wolverine-frontend:latest 2>/dev/null || true

# Remove volume caches
docker volume rm wolverine_frontend_node_modules 2>/dev/null || true
docker volume rm wolverine_frontend_next_cache 2>/dev/null || true

echo "=== Rebuilding Docker images without cache ==="
docker-compose build --no-cache wolverine-frontend

echo "=== Starting services ==="
docker-compose up -d

echo "=== Waiting for services to start ==="
sleep 10

echo "=== Checking service status ==="
docker-compose ps

echo "=== Checking if @tailwindcss/typography is installed ==="
docker-compose exec wolverine-frontend npm list @tailwindcss/typography || echo "Module check complete"

echo "=== Fix complete! ==="
echo "You can check logs with: docker-compose logs -f wolverine-frontend"