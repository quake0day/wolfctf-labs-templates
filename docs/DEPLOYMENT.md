# Wolverine Production Deployment Guide

## Table of Contents
- [Prerequisites](#prerequisites)
- [Infrastructure Setup](#infrastructure-setup)
- [Docker Deployment](#docker-deployment)
- [Configuration Management](#configuration-management)
- [SSL/TLS Setup](#ssltls-setup)
- [Database Setup](#database-setup)
- [Service Integration](#service-integration)
- [Monitoring Setup](#monitoring-setup)
- [Backup and Recovery](#backup-and-recovery)
- [Troubleshooting](#troubleshooting)

## Prerequisites

### Hardware Requirements

#### Application Server
- **CPU**: 4+ cores (8 recommended for production)
- **RAM**: 8GB minimum (16GB recommended)
- **Storage**: 100GB SSD (for application and logs)
- **Network**: 1Gbps connection
- **OS**: Ubuntu 20.04/22.04 LTS, Debian 11/12, or RHEL 8/9

#### Database Server (if separate)
- **CPU**: 2+ cores
- **RAM**: 4GB minimum (8GB recommended)
- **Storage**: 200GB SSD (RAID recommended)
- **Backup**: Additional storage for backups

### Software Requirements

```bash
# Required software
- Docker Engine 20.10+
- Docker Compose 2.0+
- Nginx (for reverse proxy)
- PostgreSQL 15+ (can be containerized)
- Git
- SSL certificates

# Optional software
- Prometheus (monitoring)
- Grafana (visualization)
- Elasticsearch (logging)
```

### External Service Requirements

#### 1. Proxmox VE Server
```yaml
Version: 7.0 or higher
Requirements:
  - API user with appropriate permissions
  - Template VM with QEMU Guest Agent
  - Sufficient resources for student VMs
  - Network bridge configured
  
API Permissions Required:
  - VM.Clone
  - VM.Config.Network
  - VM.Config.Disk
  - VM.PowerMgmt
  - VM.Monitor
```

#### 2. Apache Guacamole Server
```yaml
Version: 1.5.0 or higher
Requirements:
  - PostgreSQL database for connections
  - Configured for header authentication or LDAP
  - SSL/TLS enabled
  - Sufficient bandwidth for concurrent connections
```

#### 3. LDAP/Active Directory
```yaml
Protocol: LDAP v3
Requirements:
  - Service account for bind operations
  - TLS/SSL enabled (recommended)
  - User search base configured
  - Network accessibility from application server
```

## Infrastructure Setup

### 1. Server Preparation

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install required packages
sudo apt install -y \
  apt-transport-https \
  ca-certificates \
  curl \
  software-properties-common \
  git \
  ufw \
  fail2ban

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER

# Install Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker compose
sudo chmod +x /usr/local/bin/docker compose

# Verify installations
docker --version
docker compose --version
```

### 2. Firewall Configuration

```bash
# Configure UFW firewall
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Allow SSH (adjust port as needed)
sudo ufw allow 22/tcp

# Allow HTTP and HTTPS
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp

# Allow application ports (if not using reverse proxy)
# sudo ufw allow 3000/tcp  # Frontend
# sudo ufw allow 8088/tcp  # Backend

# Allow PostgreSQL (if external access needed)
# sudo ufw allow 5432/tcp

# Enable firewall
sudo ufw enable
```

### 3. Directory Structure

```bash
# Create application directory
sudo mkdir -p /opt/wolverine
sudo chown $USER:$USER /opt/wolverine
cd /opt/wolverine

# Create required directories
mkdir -p \
  nginx/conf.d \
  nginx/ssl \
  backups \
  logs \
  data
```

## Docker Deployment

### 1. Clone Repository

```bash
cd /opt/wolverine
git clone https://github.com/yourusername/wolverine.git .
```

### 2. Environment Configuration

```bash
# Copy and configure environment file
cp .env.example .env.production
chmod 600 .env.production

# Edit with production values
nano .env.production
```

#### Production Environment Variables

```bash
# Database Configuration
DB_NAME=wolverine
DB_USER=wolverine
DB_PASSWORD=STRONG_PASSWORD_HERE  # Generate with: openssl rand -base64 32
DB_HOST=postgres
DB_PORT=5432

# Application Configuration
NODE_ENV=production
JWT_SECRET=STRONG_SECRET_HERE  # Generate with: openssl rand -base64 64
SERVER_PORT=8088
FRONTEND_PORT=3000

# External LDAP Server
LDAP_HOST=ldap.your-domain.com
LDAP_PORT=636  # Use 636 for LDAPS
LDAP_BASE_DN=ou=Student,ou=People,dc=your-domain,dc=com
LDAP_BIND_DN=cn=service-account,dc=your-domain,dc=com
LDAP_BIND_PASSWORD=LDAP_SERVICE_PASSWORD
LDAP_USE_TLS=true

# External Guacamole Server
GUAC_BASE=https://guacamole.your-domain.com/guacamole
GUAC_PUBLIC_URL=https://guacamole.your-domain.com/guacamole
GUAC_ADMIN_USER=guacadmin
GUAC_ADMIN_PASSWORD=GUAC_ADMIN_PASSWORD

# Proxmox VE Configuration
PVE_API_BASE=https://pve.your-domain.com:8006/api2/json
PVE_TOKEN_ID=wolverine@pve!api-token
PVE_TOKEN_SECRET=PVE_API_TOKEN_SECRET
PVE_NODE=pve-node1
PVE_STORAGE=local-lvm
PVE_NETWORK_BRIDGE=vmbr0
PVE_TEMPLATE_VMID=9000
PVE_INSECURE_TLS=false

# Frontend Configuration
NEXT_PUBLIC_API_URL=https://api.your-domain.com
NEXT_PUBLIC_GUAC_URL=https://guacamole.your-domain.com/guacamole
```

### 3. Production Docker Compose

Create `docker compose.production.yml`:

```yaml
version: '3.8'

services:
  postgres:
    image: postgres:15-alpine
    container_name: wolverine-postgres
    restart: unless-stopped
    environment:
      POSTGRES_DB: ${DB_NAME}
      POSTGRES_USER: ${DB_USER}
      POSTGRES_PASSWORD: ${DB_PASSWORD}
      POSTGRES_INITDB_ARGS: "--encoding=UTF8"
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./scripts/init-db.sql:/docker-entrypoint-initdb.d/init.sql:ro
    networks:
      - wolverine-net
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${DB_USER}"]
      interval: 10s
      timeout: 5s
      retries: 5

  wolverine-backend:
    image: wolverine-backend:production
    build:
      context: ./backend
      dockerfile: Dockerfile.prod
    container_name: wolverine-backend
    restart: unless-stopped
    depends_on:
      postgres:
        condition: service_healthy
    env_file:
      - .env.production
    networks:
      - wolverine-net
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8088/health"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s

  wolverine-frontend:
    image: wolverine-frontend:production
    build:
      context: ./frontend
      dockerfile: Dockerfile.prod
    container_name: wolverine-frontend
    restart: unless-stopped
    depends_on:
      - wolverine-backend
    environment:
      NODE_ENV: production
      NEXT_PUBLIC_API_URL: ${NEXT_PUBLIC_API_URL}
      NEXT_PUBLIC_GUAC_URL: ${NEXT_PUBLIC_GUAC_URL}
    networks:
      - wolverine-net
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:3000"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s

  nginx:
    image: nginx:alpine
    container_name: wolverine-nginx
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/conf.d:/etc/nginx/conf.d:ro
      - ./nginx/ssl:/etc/nginx/ssl:ro
      - ./nginx/html:/usr/share/nginx/html:ro
    depends_on:
      - wolverine-frontend
      - wolverine-backend
    networks:
      - wolverine-net

networks:
  wolverine-net:
    driver: bridge

volumes:
  postgres_data:
    driver: local
```

### 4. Build and Deploy

```bash
# Build production images
docker compose -f docker compose.production.yml build

# Start services
docker compose -f docker compose.production.yml up -d

# Check status
docker compose -f docker compose.production.yml ps

# View logs
docker compose -f docker compose.production.yml logs -f
```

## Configuration Management

### Nginx Configuration

Create `nginx/conf.d/wolverine.conf`:

```nginx
upstream frontend {
    server wolverine-frontend:3000;
}

upstream backend {
    server wolverine-backend:8088;
}

# Rate limiting
limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;
limit_req_zone $binary_remote_addr zone=login:10m rate=5r/m;

server {
    listen 80;
    server_name your-domain.com;
    
    # Redirect to HTTPS
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name your-domain.com;

    # SSL Configuration
    ssl_certificate /etc/nginx/ssl/cert.pem;
    ssl_certificate_key /etc/nginx/ssl/key.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;
    ssl_session_cache shared:SSL:10m;
    ssl_session_timeout 10m;

    # Security Headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;

    # Frontend
    location / {
        proxy_pass http://frontend;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;
    }

    # Backend API
    location /api {
        limit_req zone=api burst=20 nodelay;
        
        proxy_pass http://backend;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # Timeouts for long-running requests
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }

    # Login endpoint with stricter rate limiting
    location /api/login {
        limit_req zone=login burst=2 nodelay;
        
        proxy_pass http://backend;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Health check endpoints
    location /health {
        proxy_pass http://backend;
        access_log off;
    }

    # Static files
    location /static {
        alias /usr/share/nginx/html/static;
        expires 30d;
        add_header Cache-Control "public, immutable";
    }
}
```

## SSL/TLS Setup

### Option 1: Let's Encrypt (Recommended)

```bash
# Install Certbot
sudo apt install certbot python3-certbot-nginx

# Obtain certificate
sudo certbot --nginx -d your-domain.com -d www.your-domain.com

# Test auto-renewal
sudo certbot renew --dry-run

# Add to crontab for auto-renewal
echo "0 0,12 * * * root python3 -c 'import random; import time; time.sleep(random.random() * 3600)' && certbot renew -q" | sudo tee -a /etc/crontab > /dev/null
```

### Option 2: Commercial Certificate

```bash
# Place certificates in nginx/ssl/
cp /path/to/cert.pem nginx/ssl/
cp /path/to/key.pem nginx/ssl/
cp /path/to/chain.pem nginx/ssl/

# Set proper permissions
chmod 644 nginx/ssl/cert.pem
chmod 600 nginx/ssl/key.pem
```

## Database Setup

### 1. Initialize Database

```sql
-- Create application schema
CREATE SCHEMA IF NOT EXISTS app;

-- Create users table
CREATE TABLE app.users (
    id SERIAL PRIMARY KEY,
    uid VARCHAR(255) UNIQUE NOT NULL,
    cn VARCHAR(255),
    mail VARCHAR(255),
    role VARCHAR(50) DEFAULT 'student',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create lab instances table
CREATE TABLE app.lab_instances (
    id SERIAL PRIMARY KEY,
    user_uid VARCHAR(255) NOT NULL REFERENCES app.users(uid),
    lab_id VARCHAR(255) NOT NULL,
    vm_id INTEGER NOT NULL,
    vm_name VARCHAR(255) NOT NULL,
    vm_ip VARCHAR(45),
    status VARCHAR(50) DEFAULT 'creating',
    pve_node VARCHAR(255),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_accessed TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_uid, lab_id)
);

-- Create sessions table
CREATE TABLE app.sessions (
    id SERIAL PRIMARY KEY,
    user_uid VARCHAR(255) NOT NULL REFERENCES app.users(uid),
    token VARCHAR(255) UNIQUE NOT NULL,
    expires_at TIMESTAMP NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes
CREATE INDEX idx_lab_instances_user_uid ON app.lab_instances(user_uid);
CREATE INDEX idx_lab_instances_status ON app.lab_instances(status);
CREATE INDEX idx_sessions_token ON app.sessions(token);
CREATE INDEX idx_sessions_expires ON app.sessions(expires_at);
```

### 2. Database Backup Setup

```bash
# Create backup script
cat > /opt/wolverine/scripts/backup-db.sh <<'EOF'
#!/bin/bash
BACKUP_DIR="/opt/wolverine/backups"
DATE=$(date +%Y%m%d_%H%M%S)
DB_NAME="wolverine"
DB_USER="wolverine"

# Create backup
docker exec wolverine-postgres pg_dump -U $DB_USER $DB_NAME | gzip > $BACKUP_DIR/wolverine_$DATE.sql.gz

# Keep only last 7 days of backups
find $BACKUP_DIR -name "wolverine_*.sql.gz" -mtime +7 -delete

echo "Backup completed: wolverine_$DATE.sql.gz"
EOF

chmod +x /opt/wolverine/scripts/backup-db.sh

# Add to crontab (daily at 2 AM)
echo "0 2 * * * /opt/wolverine/scripts/backup-db.sh" | crontab -
```

## Service Integration

### 1. Proxmox VE Integration

```bash
# Test PVE connectivity
curl -k -H "Authorization: PVEAPIToken=TOKEN_ID=TOKEN_SECRET" \
  https://pve.your-domain.com:8006/api2/json/nodes

# Create API token in PVE
pveum user token add wolverine@pve api-token --privsep 0
pveum acl modify / --user wolverine@pve --role PVEVMAdmin
```

### 2. LDAP Integration Testing

```bash
# Test LDAP connectivity from container
docker exec wolverine-backend ldapsearch \
  -H ldaps://ldap.your-domain.com:636 \
  -D "cn=service-account,dc=your-domain,dc=com" \
  -w "PASSWORD" \
  -b "ou=Student,ou=People,dc=your-domain,dc=com" \
  "(uid=testuser)"
```

### 3. Guacamole Integration

```bash
# Configure Guacamole for header authentication
# Edit /etc/guacamole/guacamole.properties
http-auth-header: X-Guacamole-User

# Or configure LDAP authentication
ldap-hostname: ldap.your-domain.com
ldap-port: 636
ldap-encryption-method: ssl
ldap-user-base-dn: ou=Student,ou=People,dc=your-domain,dc=com
```

## Monitoring Setup

### 1. Health Monitoring

```bash
# Create health check script
cat > /opt/wolverine/scripts/health-check.sh <<'EOF'
#!/bin/bash

# Check backend health
BACKEND_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8088/health)
if [ $BACKEND_STATUS -ne 200 ]; then
    echo "Backend unhealthy: $BACKEND_STATUS"
    # Send alert
fi

# Check frontend health
FRONTEND_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000)
if [ $FRONTEND_STATUS -ne 200 ]; then
    echo "Frontend unhealthy: $FRONTEND_STATUS"
    # Send alert
fi

# Check database
DB_STATUS=$(docker exec wolverine-postgres pg_isready -U wolverine)
if [ $? -ne 0 ]; then
    echo "Database unhealthy"
    # Send alert
fi
EOF

chmod +x /opt/wolverine/scripts/health-check.sh

# Add to crontab (every 5 minutes)
echo "*/5 * * * * /opt/wolverine/scripts/health-check.sh" | crontab -
```

### 2. Prometheus + Grafana (Optional)

```yaml
# docker compose.monitoring.yml
version: '3.8'

services:
  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    volumes:
      - ./prometheus/prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus_data:/prometheus
    ports:
      - "9090:9090"
    networks:
      - wolverine-net

  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    environment:
      - GF_SECURITY_ADMIN_PASSWORD=admin
      - GF_INSTALL_PLUGINS=redis-datasource
    volumes:
      - grafana_data:/var/lib/grafana
    ports:
      - "3001:3000"
    networks:
      - wolverine-net

  node-exporter:
    image: prom/node-exporter:latest
    container_name: node-exporter
    ports:
      - "9100:9100"
    networks:
      - wolverine-net

volumes:
  prometheus_data:
  grafana_data:

networks:
  wolverine-net:
    external: true
```

### 3. Log Aggregation

```bash
# Configure Docker logging
cat > /etc/docker/daemon.json <<EOF
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "10"
  }
}
EOF

# Restart Docker
sudo systemctl restart docker

# View aggregated logs
docker compose -f docker compose.production.yml logs -f --tail=100
```

## Backup and Recovery

### 1. Full System Backup

```bash
# Create full backup script
cat > /opt/wolverine/scripts/full-backup.sh <<'EOF'
#!/bin/bash
BACKUP_DIR="/opt/wolverine/backups"
DATE=$(date +%Y%m%d_%H%M%S)

# Backup database
docker exec wolverine-postgres pg_dumpall -U wolverine | gzip > $BACKUP_DIR/full_db_$DATE.sql.gz

# Backup application data
tar -czf $BACKUP_DIR/app_data_$DATE.tar.gz /opt/wolverine/data

# Backup configuration
tar -czf $BACKUP_DIR/config_$DATE.tar.gz /opt/wolverine/.env.production /opt/wolverine/nginx

# Upload to remote storage (optional)
# aws s3 cp $BACKUP_DIR/full_db_$DATE.sql.gz s3://backup-bucket/wolverine/
# rclone copy $BACKUP_DIR/full_db_$DATE.sql.gz remote:backup/wolverine/

echo "Full backup completed: $DATE"
EOF

chmod +x /opt/wolverine/scripts/full-backup.sh
```

### 2. Recovery Procedure

```bash
# Stop services
docker compose -f docker compose.production.yml down

# Restore database
gunzip < backups/full_db_20240101_020000.sql.gz | docker exec -i wolverine-postgres psql -U wolverine

# Restore application data
tar -xzf backups/app_data_20240101_020000.tar.gz -C /

# Restore configuration
tar -xzf backups/config_20240101_020000.tar.gz -C /

# Start services
docker compose -f docker compose.production.yml up -d
```

## Troubleshooting

### Common Issues and Solutions

#### 1. Container Won't Start

```bash
# Check logs
docker compose -f docker compose.production.yml logs wolverine-backend

# Check resource usage
docker system df
df -h

# Clean up if needed
docker system prune -a
```

#### 2. Database Connection Issues

```bash
# Test database connectivity
docker exec wolverine-backend pg_isready -h postgres -U wolverine

# Check database logs
docker logs wolverine-postgres

# Reset database connection pool
docker compose -f docker compose.production.yml restart wolverine-backend
```

#### 3. LDAP Authentication Failures

```bash
# Test LDAP from backend container
docker exec -it wolverine-backend /bin/sh
apk add openldap-clients
ldapsearch -H ldaps://ldap.your-domain.com:636 -D "cn=service,dc=domain,dc=com" -w "password" -b "dc=domain,dc=com"
```

#### 4. Performance Issues

```bash
# Check resource usage
docker stats

# Analyze slow queries
docker exec wolverine-postgres psql -U wolverine -c "SELECT * FROM pg_stat_statements ORDER BY total_time DESC LIMIT 10;"

# Scale services
docker compose -f docker compose.production.yml up -d --scale wolverine-backend=3
```

### Maintenance Tasks

#### Regular Maintenance

```bash
# Weekly: Clean up old logs
find /opt/wolverine/logs -name "*.log" -mtime +30 -delete

# Monthly: Update Docker images
docker compose -f docker compose.production.yml pull
docker compose -f docker compose.production.yml up -d

# Quarterly: Security updates
sudo apt update && sudo apt upgrade -y
docker system prune -a
```

#### Emergency Procedures

```bash
# Emergency stop
docker compose -f docker compose.production.yml stop

# Force removal
docker compose -f docker compose.production.yml down -v

# Rollback to previous version
git checkout <previous-tag>
docker compose -f docker compose.production.yml build
docker compose -f docker compose.production.yml up -d
```

## Security Hardening

### 1. System Security

```bash
# Install fail2ban
sudo apt install fail2ban

# Configure fail2ban for Docker
cat > /etc/fail2ban/jail.local <<EOF
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 5

[sshd]
enabled = true

[nginx-limit-req]
enabled = true
filter = nginx-limit-req
logpath = /opt/wolverine/logs/nginx/*.log
EOF

# Enable and start fail2ban
sudo systemctl enable fail2ban
sudo systemctl start fail2ban
```

### 2. Docker Security

```bash
# Run containers as non-root user
# Add to Dockerfiles:
RUN addgroup -g 1001 -S wolverine && adduser -u 1001 -S wolverine -G wolverine
USER wolverine

# Enable Docker Content Trust
export DOCKER_CONTENT_TRUST=1

# Scan images for vulnerabilities
docker scan wolverine-backend:production
docker scan wolverine-frontend:production
```

### 3. Network Security

```bash
# Implement network segmentation
docker network create --driver bridge --subnet=172.20.0.0/16 wolverine-internal
docker network create --driver bridge --subnet=172.21.0.0/16 wolverine-external

# Configure iptables rules
iptables -A INPUT -p tcp --dport 22 -m state --state NEW -m recent --set
iptables -A INPUT -p tcp --dport 22 -m state --state NEW -m recent --update --seconds 60 --hitcount 4 -j DROP
```

## Performance Optimization

### 1. Database Optimization

```sql
-- Analyze and vacuum regularly
VACUUM ANALYZE;

-- Create appropriate indexes
CREATE INDEX CONCURRENTLY idx_lab_instances_last_accessed ON app.lab_instances(last_accessed);

-- Configure connection pooling
ALTER SYSTEM SET max_connections = 200;
ALTER SYSTEM SET shared_buffers = '256MB';
```

### 2. Application Optimization

```bash
# Enable caching headers in Nginx
location ~* \.(jpg|jpeg|png|gif|ico|css|js)$ {
    expires 30d;
    add_header Cache-Control "public, immutable";
}

# Enable gzip compression
gzip on;
gzip_types text/plain text/css application/json application/javascript;
gzip_min_length 1000;
```

### 3. Docker Optimization

```bash
# Use multi-stage builds
# Minimize layers
# Use specific versions instead of 'latest'
# Enable BuildKit for faster builds
export DOCKER_BUILDKIT=1
```

## Conclusion

This deployment guide provides a comprehensive approach to deploying Wolverine in a production environment. Remember to:

1. Always test changes in a staging environment first
2. Maintain regular backups
3. Monitor system health and performance
4. Keep all components updated with security patches
5. Document any custom configurations or changes

For additional support or questions, refer to the [project documentation](https://github.com/yourusername/wolverine) or open an issue on GitHub.