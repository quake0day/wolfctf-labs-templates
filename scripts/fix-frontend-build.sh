#!/bin/bash

# Quick fix for frontend build issues
# Run this on the server if you encounter module not found errors

set -e

echo "=== Fixing frontend build issues ==="

cd frontend

echo "=== Cleaning caches ==="
rm -rf .next
rm -rf node_modules

echo "=== Installing dependencies fresh ==="
npm install

echo "=== Verifying @tailwindcss/typography is installed ==="
npm list @tailwindcss/typography || npm install @tailwindcss/typography

echo "=== Building frontend ==="
npm run build

echo "=== Fix complete! ==="
echo "You can now start the frontend with: npm start"
echo "Or restart Docker with: docker-compose up -d --build"