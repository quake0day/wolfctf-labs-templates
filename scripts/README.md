# Wolverine Scripts

This directory contains utility scripts for managing the Wolverine application.

## 🔄 Update Scripts (Most Important)

### **update-dev.sh** - Update Development Environment
```bash
# After git pull, run this to update your development environment
./scripts/update-dev.sh
```
- Updates Docker containers while preserving all data
- Installs new dependencies if package.json changed
- Runs database migrations if needed
- Cleans up unused Docker images

### **update-prod.sh** - Update Production Environment
```bash
# After git pull, run this for production updates
./scripts/update-prod.sh
```
- Creates database backup before updating
- Performs rolling update with minimal downtime
- Runs health checks after update
- Preserves all user data and database content
- Provides rollback instructions if needed

## 🚀 Deployment Scripts

### **deploy.sh** - Initial Development Deployment
```bash
# First time setup for development
./scripts/deploy.sh
```
- Sets up development environment from scratch
- Creates necessary volumes and networks

### **deploy-production.sh** - Initial Production Deployment
```bash
# First time setup for production
./scripts/deploy-production.sh
```
- Sets up production environment with Nginx
- Configures all services for production use

## 🔧 Fix Scripts

### **fix-frontend-build.sh** - Fix Frontend Issues
```bash
# When frontend has build errors or missing modules
./scripts/fix-frontend-build.sh
```
- Cleans Next.js cache
- Reinstalls dependencies
- Fixes @tailwindcss/typography issues

### **fix-docker-build.sh** - Fix Docker Build Issues
```bash
# When Docker containers have build problems
./scripts/fix-docker-build.sh
```
- Removes old images and volumes
- Rebuilds containers from scratch
- Maintains data integrity

### **force-rebuild.sh** - Force Complete Rebuild
```bash
# Nuclear option - rebuilds everything
./scripts/force-rebuild.sh
```
- Completely rebuilds all containers
- Use when other fixes don't work
- ⚠️ May cause temporary downtime

## 📝 Usage Examples

### Daily Workflow
```bash
# 1. Pull latest changes
git pull origin main

# 2. Update your environment (choose one)
./scripts/update-dev.sh    # For development
./scripts/update-prod.sh   # For production

# 3. Check services
docker compose ps
```

### Troubleshooting
```bash
# Frontend not compiling?
./scripts/fix-frontend-build.sh

# Docker issues?
./scripts/fix-docker-build.sh

# Everything broken? (last resort)
./scripts/force-rebuild.sh
```

## ⚠️ Important Notes

1. **Data Preservation**: The update scripts preserve your database and volumes
2. **Backups**: Production update script creates automatic backups
3. **Downtime**: Development updates have minimal downtime, production uses rolling updates
4. **Requirements**: Docker must be running before using any script

## 🗂️ Directory Structure
```
scripts/
├── README.md              # This file
├── update-dev.sh          # Update development (preserves data)
├── update-prod.sh         # Update production (zero-downtime)
├── deploy.sh              # Initial dev setup
├── deploy-production.sh   # Initial prod setup
├── fix-frontend-build.sh  # Fix frontend issues
├── fix-docker-build.sh    # Fix Docker issues
└── force-rebuild.sh       # Complete rebuild
```