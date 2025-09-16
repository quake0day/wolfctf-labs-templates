#!/bin/bash

# Production deployment script for Wolverine application
# This script deploys the application in production mode

set -e  # Exit on error

echo "=== Starting Wolverine PRODUCTION deployment ==="

# Check if .env file exists
if [ ! -f .env ]; then
    echo "ERROR: .env file not found! Please create it with production configurations."
    echo "Copy .env.example to .env and update with production values."
    exit 1
fi

# Ensure production directories exist
mkdir -p nginx/logs
mkdir -p nginx/ssl

echo "=== Pulling latest code from git ==="
git pull origin main

echo "=== Building and starting production services ==="
docker-compose -f docker-compose.production.yml down
docker-compose -f docker-compose.production.yml build --no-cache
docker-compose -f docker-compose.production.yml up -d

echo "=== Waiting for services to be healthy ==="
sleep 10

echo "=== Checking service status ==="
docker-compose -f docker-compose.production.yml ps

echo "=== Production deployment complete! ==="
echo ""
echo "Services running:"
echo "  - Frontend: http://localhost (via nginx)"
echo "  - Backend API: http://localhost/api"
echo "  - Direct Frontend: http://localhost:3000 (if exposed)"
echo "  - Direct Backend: http://localhost:8088 (if exposed)"
echo ""
echo "To view logs: docker-compose -f docker-compose.production.yml logs -f"
echo "To stop: docker-compose -f docker-compose.production.yml down"