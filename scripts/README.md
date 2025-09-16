# Wolverine Scripts

This directory contains utility scripts for managing the Wolverine application.

## Deployment Scripts

- **deploy.sh** - Basic deployment script for development environment
- **deploy-production.sh** - Production deployment with full Docker setup and Nginx

## Fix Scripts

- **fix-frontend-build.sh** - Fixes frontend build issues (missing modules, cache problems)
- **fix-docker-build.sh** - Rebuilds Docker containers when experiencing build issues

## Maintenance Scripts

- **force-rebuild.sh** - Forces a complete rebuild of all Docker containers
- **update-server.sh** - Updates server code and restarts services

## Usage Examples

```bash
# Deploy to production
./scripts/deploy-production.sh

# Fix frontend build issues
./scripts/fix-frontend-build.sh

# Force rebuild all containers
./scripts/force-rebuild.sh
```

## Note

All scripts should be run from the project root directory.