#!/bin/bash

# Wolverine Deployment Script
# This script handles zero-downtime deployment of Wolverine application

set -e  # Exit on error

# Configuration
DEPLOY_DIR="/opt/wolverine"  # Change to your deployment directory
BACKUP_DIR="/opt/wolverine-backups"
GITHUB_REPO="https://github.com/yourusername/wolverine.git"  # Change to your repo
BRANCH="main"
COMPOSE_FILE="docker-compose.yml"
MAX_BACKUPS=5

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Check if running as root or with sudo
check_permissions() {
    if [[ $EUID -ne 0 ]]; then
        error "This script must be run as root or with sudo"
        exit 1
    fi
}

# Create backup of current deployment
backup_current() {
    log "Creating backup of current deployment..."
    
    if [ ! -d "$BACKUP_DIR" ]; then
        mkdir -p "$BACKUP_DIR"
    fi
    
    BACKUP_NAME="wolverine-backup-$(date +'%Y%m%d-%H%M%S')"
    
    # Backup docker volumes
    docker run --rm \
        -v wolverine_postgres_data:/source:ro \
        -v "$BACKUP_DIR/$BACKUP_NAME":/backup \
        alpine tar -czf /backup/postgres_data.tar.gz -C /source .
    
    # Backup .env file if exists
    if [ -f "$DEPLOY_DIR/.env" ]; then
        cp "$DEPLOY_DIR/.env" "$BACKUP_DIR/$BACKUP_NAME/.env"
    fi
    
    log "Backup created: $BACKUP_NAME"
    
    # Clean up old backups (keep only MAX_BACKUPS)
    cd "$BACKUP_DIR"
    ls -t | tail -n +$((MAX_BACKUPS + 1)) | xargs -r rm -rf
}

# Pull latest code from GitHub
pull_latest_code() {
    log "Pulling latest code from GitHub..."
    
    cd "$DEPLOY_DIR"
    
    # Stash any local changes (like .env file)
    git stash
    
    # Pull latest changes
    git fetch origin
    git checkout $BRANCH
    git pull origin $BRANCH
    
    # Restore local changes
    git stash pop || true
}

# Build Docker images
build_images() {
    log "Building Docker images..."
    
    cd "$DEPLOY_DIR"
    
    # Build images with cache
    docker compose build --parallel
}

# Deploy with zero downtime
deploy_zero_downtime() {
    log "Starting zero-downtime deployment..."
    
    cd "$DEPLOY_DIR"
    
    # Deploy backend first (usually stateless)
    log "Updating backend service..."
    docker compose up -d --no-deps --scale wolverine-backend=2 wolverine-backend
    sleep 5
    docker compose up -d --no-deps wolverine-backend
    
    # Deploy frontend
    log "Updating frontend service..."
    docker compose up -d --no-deps --scale wolverine-frontend=2 wolverine-frontend
    sleep 5
    docker compose up -d --no-deps wolverine-frontend
    
    # Update other services if needed
    log "Updating supporting services..."
    docker compose up -d
}

# Health check
health_check() {
    log "Performing health checks..."
    
    # Wait for services to be ready
    sleep 10
    
    # Check if all services are running
    if ! docker compose ps | grep -q "Up"; then
        error "Some services are not running!"
        docker compose ps
        return 1
    fi
    
    # Check backend health endpoint
    if curl -f http://localhost:8088/health > /dev/null 2>&1; then
        log "Backend health check passed"
    else
        warning "Backend health check failed or not implemented"
    fi
    
    # Check frontend
    if curl -f http://localhost:3000 > /dev/null 2>&1; then
        log "Frontend health check passed"
    else
        warning "Frontend health check failed"
    fi
    
    log "All services are running"
    docker compose ps
}

# Rollback to previous version
rollback() {
    error "Deployment failed! Rolling back..."
    
    cd "$DEPLOY_DIR"
    
    # Restore from last backup
    LAST_BACKUP=$(ls -t "$BACKUP_DIR" | head -1)
    
    if [ -n "$LAST_BACKUP" ]; then
        log "Restoring from backup: $LAST_BACKUP"
        
        # Restore database volume
        docker run --rm \
            -v wolverine_postgres_data:/target \
            -v "$BACKUP_DIR/$LAST_BACKUP":/backup:ro \
            alpine tar -xzf /backup/postgres_data.tar.gz -C /target
        
        # Restore .env if exists
        if [ -f "$BACKUP_DIR/$LAST_BACKUP/.env" ]; then
            cp "$BACKUP_DIR/$LAST_BACKUP/.env" "$DEPLOY_DIR/.env"
        fi
        
        # Restart services with previous version
        docker compose down
        docker compose up -d
    else
        error "No backup found for rollback!"
    fi
}

# Clean up old Docker resources
cleanup() {
    log "Cleaning up old Docker resources..."
    
    # Remove unused images
    docker image prune -f
    
    # Remove unused volumes (be careful!)
    # docker volume prune -f
    
    # Remove stopped containers
    docker container prune -f
}

# Main deployment flow
main() {
    log "Starting Wolverine deployment..."
    
    # Check permissions
    check_permissions
    
    # Create backup
    backup_current
    
    # Pull latest code
    pull_latest_code
    
    # Build new images
    build_images
    
    # Deploy with zero downtime
    if deploy_zero_downtime; then
        # Verify deployment
        if health_check; then
            log "Deployment completed successfully!"
            cleanup
        else
            rollback
            exit 1
        fi
    else
        rollback
        exit 1
    fi
}

# Handle script arguments
case "${1:-deploy}" in
    deploy)
        main
        ;;
    rollback)
        rollback
        ;;
    backup)
        backup_current
        ;;
    health)
        health_check
        ;;
    cleanup)
        cleanup
        ;;
    *)
        echo "Usage: $0 {deploy|rollback|backup|health|cleanup}"
        exit 1
        ;;
esac