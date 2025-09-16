#!/bin/bash

# Deploy script for Wolverine application
# This script should be run on the server after git pull

set -e  # Exit on error

echo "=== Starting Wolverine deployment ==="

# Navigate to frontend directory
cd frontend

echo "=== Cleaning Next.js cache ==="
rm -rf .next
rm -rf node_modules/.cache

echo "=== Installing dependencies ==="
npm install

echo "=== Building frontend ==="
npm run build

echo "=== Restarting services ==="
cd ..
docker compose down
docker compose up -d --build

echo "=== Deployment complete ==="
echo "Frontend should be accessible at http://localhost:3000"