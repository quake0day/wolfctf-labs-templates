# Wolverine Lab Portal

A modern student lab environment management system that provides isolated VM environments with web-based terminal access through Apache Guacamole.

## 🚀 Features

- **LDAP Authentication**: Secure login with LDAP integration
- **Isolated Lab Environments**: One VM per student per lab using Proxmox VE
- **Web-based Terminal**: Seamless SSH access via Apache Guacamole
- **LeetCode-style Interface**: Split view with instructions and terminal
- **Automatic VM Management**: Clone, start, stop, and cleanup lab instances
- **Resource Monitoring**: Idle detection and automatic cleanup
- **Modern Tech Stack**: Go backend, Next.js frontend, PostgreSQL database

## 📋 Quick Start

1. **Setup Environment**
   ```bash
   git clone <repository-url>
   cd wolverine
   cp .env.example .env
   # Edit .env with your configuration
   ```

2. **Start Development Environment**
   ```bash
   make dev
   ```

3. **Access the Application**
   - Frontend: http://localhost
   - LDAP Admin: http://localhost:8080

4. **Test Login**
   - Username: `student1`
   - Password: `password123`

## 🏗️ Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Next.js       │    │   Go API        │    │   Proxmox VE    │
│   Frontend      │────│   Backend       │────│   Hypervisor    │
│   (Port 3000)   │    │   (Port 8088)   │    │                 │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       
         │              ┌─────────────────┐              
         │              │   PostgreSQL    │              
         │              │   Database      │              
         │              └─────────────────┘              
         │                                                
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Nginx         │    │   Apache        │    │   OpenLDAP      │
│   Reverse Proxy │    │   Guacamole     │    │   Directory     │
│   (Port 80/443) │    │   (Port 8080)   │    │   (Port 389)    │
└─────────────────┘    └─────────────────┘    └─────────────────┘
```

### Component Overview

- **Frontend (Next.js)**: Modern React-based UI with TypeScript
- **Backend (Go)**: RESTful API with LDAP authentication and PVE integration
- **Guacamole**: Web-based remote desktop gateway for terminal access
- **PostgreSQL**: Application data and Guacamole connection management
- **Nginx**: Reverse proxy with header-based authentication
- **LDAP**: User authentication and directory services

## 🔧 Technology Stack

### Backend
- **Go 1.21**: High-performance backend API
- **Gin**: HTTP web framework
- **pgx**: PostgreSQL driver and connection pool
- **LDAP v3**: Directory service integration
- **JWT**: Stateless authentication tokens

### Frontend
- **Next.js 14**: React framework with SSR/SSG
- **TypeScript**: Type-safe JavaScript
- **Tailwind CSS**: Utility-first CSS framework
- **React Markdown**: Lab instruction rendering
- **Guacamole Client**: Terminal integration

### Infrastructure
- **Docker & Docker Compose**: Containerized deployment
- **Nginx**: Reverse proxy and load balancer
- **PostgreSQL 15**: Relational database
- **Apache Guacamole**: Remote desktop gateway
- **OpenLDAP**: Directory server (for testing)

## 📚 Documentation

- [Development Guide](./DEVELOPMENT.md) - Detailed setup and development instructions
- [Architecture Guide](./CLAUDE.md) - System architecture and code guidance
- [API Documentation](./backend/README.md) - Backend API endpoints
- [Deployment Guide](./docs/deployment.md) - Production deployment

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

## 🛠️ Development Commands

```bash
# Start development environment
make dev

# View logs
make logs
make logs-backend
make logs-frontend

# Run tests
make test

# Database operations
make shell-postgres
make db-reset

# Build for production
make build-prod
```

## 🚀 Production Deployment

### Prerequisites

1. **Infrastructure Requirements**
   - Proxmox VE cluster or standalone server
   - PostgreSQL database server
   - LDAP/Active Directory server
   - Linux server for application hosting

2. **Network Requirements**
   - SSL certificates for HTTPS
   - Firewall configuration
   - DNS resolution

3. **Security Considerations**
   - LDAP over SSL (LDAPS)
   - Network segmentation
   - Regular security updates

### Deployment Steps

1. **Configure Environment**
   ```bash
   # Update production environment variables
   cp .env.example .env.prod
   # Edit with production values
   ```

2. **SSL Setup**
   ```bash
   # Place certificates in nginx/ssl/
   # Update nginx configuration
   ```

3. **Deploy Services**
   ```bash
   docker-compose -f docker-compose.prod.yml up -d
   ```

4. **Initialize Database**
   ```bash
   # Run database migrations
   # Create initial admin user
   ```

## 🔐 Security Features

- **TLS Encryption**: All communication encrypted in transit
- **LDAP Integration**: Centralized authentication
- **JWT Tokens**: Stateless session management
- **HTTP-Only Cookies**: XSS protection
- **CORS Configuration**: Cross-origin request protection
- **Rate Limiting**: Brute force attack prevention
- **Header Authentication**: Secure Guacamole integration

## 📊 Monitoring & Logging

- **Structured Logging**: JSON-formatted logs with contextual information
- **Health Checks**: Application and service health monitoring
- **Resource Usage**: VM and container resource tracking
- **User Activity**: Lab usage and session analytics
- **Error Tracking**: Centralized error collection and alerting

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Development Guidelines

- Follow Go and TypeScript best practices
- Write tests for new features
- Update documentation for API changes
- Use conventional commit messages

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙋 Support

- **Issues**: GitHub Issues for bug reports and feature requests
- **Discussions**: GitHub Discussions for questions and community support
- **Documentation**: Check the docs/ directory for detailed guides

## 🎯 Roadmap

- [ ] Multi-tenant support
- [ ] Advanced lab templates
- [ ] Real-time collaboration
- [ ] Progress tracking and analytics
- [ ] Mobile-responsive improvements
- [ ] Kubernetes deployment
- [ ] Advanced security features
- [ ] Integration with LMS platforms