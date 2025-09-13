# Wolverine Lab Portal

A comprehensive student lab environment management system that provides isolated VM environments with web-based terminal access through Apache Guacamole. Built for educational institutions to provide secure, scalable, and easy-to-manage lab environments.

## 🌟 Overview

Wolverine is designed for educational institutions that need to provide students with isolated, secure lab environments accessible through a web browser. It integrates with existing infrastructure (LDAP, Proxmox VE, Apache Guacamole) to deliver a seamless experience.

## 🚀 Features

- **LDAP Authentication**: Enterprise-grade authentication with existing LDAP/Active Directory infrastructure
- **Isolated Lab Environments**: One dedicated VM per student per lab using Proxmox VE virtualization
- **Web-based Terminal Access**: Browser-based SSH access via Apache Guacamole (no client software needed)
- **LeetCode-style Interface**: Split-screen view with lab instructions and interactive terminal
- **Automatic VM Lifecycle Management**: 
  - On-demand VM cloning from templates
  - Automatic startup and shutdown
  - Resource cleanup after idle periods (60+ minutes)
  - IP address detection via QEMU Guest Agent
- **Session Management**: HTTP-only cookie-based sessions with JWT tokens
- **Resource Optimization**: Automatic VM reclamation and resource pooling
- **Modern Tech Stack**: Go backend, Next.js frontend, PostgreSQL database
- **Production Ready**: Docker containerization, health checks, and monitoring

## 📋 Prerequisites

### Required External Services
- **Proxmox VE Server**: For VM hosting and management
- **LDAP Server**: For user authentication (OpenLDAP, Active Directory, etc.)
- **Apache Guacamole Server**: For web-based terminal access
- **PostgreSQL Database**: For application data (can be containerized)

### System Requirements
- Docker & Docker Compose
- 4GB+ RAM for development environment
- Network access to PVE, LDAP, and Guacamole servers

## 🚀 Quick Start with Docker

### Development Environment

1. **Clone and Setup**
   ```bash
   git clone <repository-url>
   cd wolverine
   cp .env.example .env
   ```

2. **Configure Environment Variables**
   Edit `.env` file with your infrastructure details:
   ```bash
   # External LDAP Server
   LDAP_HOST=your.ldap.server.com
   LDAP_PORT=389
   LDAP_BASE_DN=ou=Student,ou=People,dc=cs
   LDAP_BIND_DN=cn=admin,dc=cs
   LDAP_BIND_PASSWORD=your_ldap_password
   
   # External Guacamole Server
   GUAC_BASE=https://your.guacamole.server.com/guacamole
   GUAC_PUBLIC_URL=https://your.guacamole.server.com/guacamole
   
   # Proxmox VE Server
   PVE_API_BASE=https://your.proxmox.server.com:8006/api2/json
   PVE_TOKEN_ID=wolverine@pve!api-token
   PVE_TOKEN_SECRET=your_pve_token_secret
   ```

3. **Start Services with Docker Compose**
   ```bash
   # Development mode (with hot reload)
   docker-compose up -d
   
   # Or use Make command
   make dev
   ```

4. **Access the Application**
   - Frontend: http://localhost:3000
   - Backend API: http://localhost:8088
   - Health Check: http://localhost:8088/health

### Production Deployment

1. **Use Production Docker Compose**
   ```bash
   # Build production images
   docker-compose -f docker-compose.production.yml build
   
   # Start production services
   docker-compose -f docker-compose.production.yml up -d
   ```

2. **With Nginx Reverse Proxy**
   ```bash
   # Copy and configure Nginx settings
   cp nginx/conf.d/default.conf.example nginx/conf.d/default.conf
   
   # Start with Nginx
   docker-compose -f docker-compose.production.yml \
     -f docker-compose.nginx.yml up -d
   ```

## 🏗️ System Architecture

### High-Level Architecture
```
┌─────────────────────────────────────────────────────────────────┐
│                        Student Browser                           │
└────────────────────────────┬────────────────────────────────────┘
                             │ HTTPS
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Nginx Reverse Proxy                           │
│                    (SSL Termination)                             │
└──────────┬─────────────────┴────────────────┬───────────────────┘
           │                                   │
           ▼                                   ▼
┌──────────────────────┐            ┌──────────────────────┐
│   Next.js Frontend   │            │    Go API Backend    │
│     (Port 3000)      │◄───────────│     (Port 8088)      │
│                      │   REST API  │                      │
└──────────────────────┘            └───────┬──────────────┘
                                            │
                ┌───────────────────────────┼───────────────────────┐
                │                           │                       │
                ▼                           ▼                       ▼
    ┌──────────────────┐      ┌──────────────────┐    ┌──────────────────┐
    │   PostgreSQL     │      │   LDAP Server    │    │   Proxmox VE     │
    │   Database       │      │  (External)      │    │   (External)     │
    └──────────────────┘      └──────────────────┘    └──────────────────┘
                                                                │
                                                                ▼
                                                    ┌──────────────────┐
                                                    │  Apache Guacamole│
                                                    │   (External)     │
                                                    └──────────────────┘
```

### Component Details

#### **Frontend (Next.js)**
- Modern React-based UI with TypeScript
- Server-side rendering for performance
- Guacamole terminal integration via guacamole-common-js
- Responsive design with Tailwind CSS

#### **Backend API (Go)**
- RESTful API with Gin framework
- LDAP authentication integration
- Proxmox VE API integration for VM management
- Guacamole database management for connections
- JWT-based session management

#### **External Services Integration**
- **Proxmox VE**: VM hosting, cloning, and lifecycle management
- **Apache Guacamole**: Web-based SSH terminal access
- **LDAP Server**: Enterprise user authentication
- **PostgreSQL**: Application state and Guacamole configuration

## 🔧 Technology Stack

### Backend Technologies
- **Go 1.21+**: High-performance, concurrent backend API
- **Gin Web Framework**: Fast HTTP router and middleware
- **pgx v5**: PostgreSQL driver with connection pooling
- **go-ldap/ldap v3**: LDAP authentication integration
- **golang-jwt/jwt v5**: JWT token generation and validation
- **Proxmox Go SDK**: Custom PVE API client

### Frontend Technologies
- **Next.js 14**: React framework with SSR/SSG capabilities
- **TypeScript 5**: Type-safe development
- **Tailwind CSS 3**: Utility-first CSS framework
- **React Markdown**: Dynamic lab instruction rendering
- **guacamole-common-js**: Apache Guacamole client integration
- **Axios**: HTTP client for API communication

### Infrastructure & DevOps
- **Docker & Docker Compose**: Container orchestration
- **Nginx**: Reverse proxy, SSL termination, load balancing
- **PostgreSQL 15**: Primary database for application and Guacamole
- **GitHub Actions**: CI/CD pipeline (optional)
- **Health Checks**: Built-in monitoring endpoints

### External Services
- **Proxmox VE 7.0+**: Enterprise virtualization platform
- **Apache Guacamole 1.5+**: Clientless remote desktop gateway
- **OpenLDAP/Active Directory**: Enterprise authentication
- **QEMU Guest Agent**: VM IP detection and management

## 📚 Documentation

- [Development Guide](./DEVELOPMENT.md) - Detailed setup and development instructions
- [Architecture Deep Dive](./docs/ARCHITECTURE.md) - Comprehensive system architecture
- [Deployment Guide](./docs/DEPLOYMENT.md) - Production deployment strategies
- [API Documentation](./docs/API.md) - Complete API reference
- [Troubleshooting Guide](./docs/TROUBLESHOOTING.md) - Common issues and solutions
- [Claude AI Guide](./CLAUDE.md) - AI assistant integration guide

## 🔑 Authentication Flow

1. **User Login**
   - Student enters LDAP credentials
   - Backend authenticates against LDAP server
   - JWT token issued and stored as HTTP-only cookie

2. **Lab Access**
   - User selects lab from catalog
   - Backend clones VM from Proxmox template
   - Guacamole connection created with proper permissions
   - Terminal becomes available in split-screen interface

3. **Session Management**
   - Idle detection and automatic VM cleanup
   - Session persistence across browser refreshes
   - Secure logout with token invalidation

## 🛠️ Docker Commands

### Development Commands
```bash
# Start all services (development mode)
docker-compose up -d

# Start with build
docker-compose up -d --build

# View logs
docker-compose logs -f
docker-compose logs -f wolverine-backend
docker-compose logs -f wolverine-frontend

# Stop all services
docker-compose down

# Stop and remove volumes (clean slate)
docker-compose down -v
```

### Production Commands
```bash
# Build production images
docker-compose -f docker-compose.production.yml build

# Start production services
docker-compose -f docker-compose.production.yml up -d

# Scale services
docker-compose -f docker-compose.production.yml up -d --scale wolverine-backend=3
```

### Utility Commands
```bash
# Access service shells
docker exec -it wolverine-backend /bin/sh
docker exec -it wolverine-frontend /bin/sh
docker exec -it wolverine-postgres psql -U wolverine

# Check service health
docker ps
docker stats

# View service logs
docker logs wolverine-backend --tail 100 -f
docker logs wolverine-frontend --tail 100 -f
```

### Make Commands (if Makefile exists)
```bash
# Start development environment
make dev

# Run tests
make test

# Database operations
make shell-postgres
make db-reset

# Build for production
make build-prod
```

## 🚀 Production Deployment

### Infrastructure Requirements

#### Minimum Hardware Requirements
- **Application Server**: 4 CPU cores, 8GB RAM, 50GB SSD
- **Database Server**: 2 CPU cores, 4GB RAM, 100GB SSD (or use managed PostgreSQL)
- **Network**: 1Gbps connection recommended

#### Required External Services
1. **Proxmox VE Server**
   - Version 7.0 or higher
   - Sufficient resources for student VMs
   - Template VM with QEMU Guest Agent installed
   - API token with VM.Clone, VM.PowerMgmt permissions

2. **Apache Guacamole Server**
   - Version 1.5.0 or higher
   - PostgreSQL database for connection storage
   - Configured for header authentication or LDAP
   - SSL/TLS enabled

3. **LDAP/Active Directory**
   - LDAP v3 compatible
   - Service account for queries
   - Student accounts in searchable OU
   - TLS/SSL enabled (recommended)

### Deployment Options

#### Option 1: Docker Compose (Recommended)
```bash
# 1. Clone repository
git clone <repository-url> /opt/wolverine
cd /opt/wolverine

# 2. Configure environment
cp .env.example .env.production
vim .env.production  # Add your configuration

# 3. Set up SSL certificates
mkdir -p nginx/ssl
cp /path/to/cert.pem nginx/ssl/
cp /path/to/key.pem nginx/ssl/

# 4. Deploy
docker-compose -f docker-compose.production.yml up -d

# 5. Check deployment
docker-compose -f docker-compose.production.yml ps
curl https://your-domain.com/health
```

#### Option 2: Kubernetes Deployment
```bash
# Use provided Helm chart (coming soon)
helm install wolverine ./charts/wolverine \
  --values production-values.yaml
```

#### Option 3: Manual Deployment
See [Deployment Guide](./docs/DEPLOYMENT.md) for detailed manual deployment instructions.

## 🔐 Security Features

### Authentication & Authorization
- **LDAP/AD Integration**: Enterprise-grade centralized authentication
- **JWT Tokens**: Secure, stateless session management
- **HTTP-Only Cookies**: Protection against XSS attacks
- **Session Timeout**: Automatic logout after inactivity
- **Role-Based Access**: Student, instructor, admin roles (configurable)

### Network Security
- **TLS/SSL Encryption**: All traffic encrypted in transit
- **CORS Protection**: Configurable cross-origin policies
- **Rate Limiting**: API endpoint protection against abuse
- **Header Authentication**: Secure Guacamole proxy integration
- **Network Isolation**: Per-student VM network segmentation

### Application Security
- **Input Validation**: All user inputs sanitized
- **SQL Injection Prevention**: Parameterized queries
- **Secret Management**: Environment-based configuration
- **Audit Logging**: User action tracking
- **Automatic Cleanup**: Resource reclamation for security

## 📊 Monitoring & Operations

### Health Monitoring
- **Health Endpoints**: `/health` for liveness, `/ready` for readiness
- **Docker Health Checks**: Automatic container health monitoring
- **Service Dependencies**: Automatic dependency health verification

### Logging
- **Structured Logging**: JSON format for log aggregation
- **Log Levels**: DEBUG, INFO, WARN, ERROR with environment control
- **Correlation IDs**: Request tracking across services
- **Audit Trail**: User actions and system events

### Metrics & Analytics
- **Resource Utilization**: CPU, memory, disk usage tracking
- **VM Lifecycle**: Creation, usage, cleanup statistics
- **User Activity**: Login patterns, lab usage metrics
- **Performance Metrics**: API response times, database query performance

### Troubleshooting
```bash
# Check service status
docker-compose ps

# View recent logs
docker-compose logs --tail=100 -f wolverine-backend

# Check resource usage
docker stats

# Database connection test
docker exec wolverine-postgres pg_isready

# API health check
curl http://localhost:8088/health
```

## 🤝 Contributing

We welcome contributions! Please see our [Contributing Guide](CONTRIBUTING.md) for details.

### Quick Start for Contributors
1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Make your changes with tests
4. Run tests locally (`make test`)
5. Commit your changes (`git commit -m 'feat: add amazing feature'`)
6. Push to the branch (`git push origin feature/amazing-feature`)
7. Open a Pull Request

### Development Guidelines
- **Code Style**: Follow Go fmt and ESLint/Prettier for TypeScript
- **Testing**: Maintain >80% code coverage
- **Documentation**: Update docs for any API changes
- **Commits**: Use [Conventional Commits](https://www.conventionalcommits.org/)
- **Security**: Run security checks before submitting

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙋 Support & Community

### Getting Help
- **Documentation**: Start with our [comprehensive docs](./docs/)
- **Issues**: [GitHub Issues](https://github.com/yourusername/wolverine/issues) for bug reports
- **Discussions**: [GitHub Discussions](https://github.com/yourusername/wolverine/discussions) for Q&A
- **Security**: Report security vulnerabilities to security@example.com

### Commercial Support
For enterprise support, training, and consulting, contact: enterprise@example.com

## 🙏 Acknowledgments

- Apache Guacamole team for the excellent remote desktop gateway
- Proxmox VE team for the robust virtualization platform
- All contributors who have helped improve this project

## 📝 Changelog

See [CHANGELOG.md](CHANGELOG.md) for a list of changes in each release.

## 🎯 Roadmap

### Phase 1 - Core Features ✅
- [x] LDAP authentication integration
- [x] Proxmox VE VM management
- [x] Guacamole terminal integration
- [x] Basic lab management
- [x] Docker containerization

### Phase 2 - Enhanced Features (Current)
- [ ] Multi-tenant support with organization isolation
- [ ] Advanced lab templates with version control
- [ ] Lab progress tracking and checkpoints
- [ ] Instructor dashboard with monitoring
- [ ] Automated grading system

### Phase 3 - Enterprise Features
- [ ] Kubernetes deployment with Helm charts
- [ ] High availability configuration
- [ ] Real-time collaboration features
- [ ] Advanced analytics and reporting
- [ ] LMS (Canvas, Moodle) integration
- [ ] SAML 2.0 support

### Phase 4 - Advanced Features
- [ ] Auto-scaling based on demand
- [ ] GPU passthrough support
- [ ] Container-based labs (Docker/K8s)
- [ ] Built-in IDE integration
- [ ] Video recording of lab sessions
- [ ] AI-powered hint system