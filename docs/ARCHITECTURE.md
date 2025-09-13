# Wolverine System Architecture

## Table of Contents
- [Overview](#overview)
- [System Components](#system-components)
- [Technology Stack](#technology-stack)
- [Data Flow](#data-flow)
- [Security Architecture](#security-architecture)
- [Scalability Design](#scalability-design)
- [Integration Points](#integration-points)

## Overview

Wolverine is a distributed lab environment management system that orchestrates multiple enterprise services to provide isolated, secure virtual machine environments for educational purposes. The system follows a microservices architecture pattern with clear separation of concerns between frontend, backend, and infrastructure services.

### Key Design Principles

1. **Separation of Concerns**: Each component has a single, well-defined responsibility
2. **Stateless Services**: Backend API is stateless, enabling horizontal scaling
3. **Security by Design**: Multiple layers of security from network to application
4. **Resource Efficiency**: Automatic cleanup and resource pooling
5. **High Availability**: Designed for fault tolerance and graceful degradation

## System Components

### Core Application Components

#### Frontend (Next.js)
- **Purpose**: User interface and client-side application logic
- **Technology**: Next.js 14 with TypeScript
- **Key Features**:
  - Server-side rendering for optimal performance
  - Split-screen interface (documentation + terminal)
  - Real-time WebSocket communication with Guacamole
  - Responsive design for various screen sizes
- **Communication**: REST API calls to backend, WebSocket to Guacamole

#### Backend API (Go)
- **Purpose**: Business logic, authentication, and service orchestration
- **Technology**: Go 1.21+ with Gin framework
- **Key Responsibilities**:
  - LDAP authentication and session management
  - Proxmox VE API integration for VM lifecycle
  - Guacamole database management
  - Resource allocation and cleanup
- **Design Patterns**:
  - Repository pattern for data access
  - Service layer for business logic
  - Middleware for authentication and logging

#### PostgreSQL Database
- **Purpose**: Application state and configuration storage
- **Version**: PostgreSQL 15
- **Schemas**:
  - `app`: Application data (users, lab_instances, sessions)
  - `guacamole`: Guacamole connection configurations
- **Key Features**:
  - Connection pooling via pgx
  - Prepared statements for security
  - Automatic schema migrations

### External Service Integrations

#### Proxmox VE (Virtualization Platform)
- **Purpose**: VM hosting, cloning, and management
- **Integration Method**: REST API with token authentication
- **Key Operations**:
  ```
  VM Lifecycle:
  Template → Clone → Configure → Start → Monitor → Stop → Delete
  ```
- **Resource Management**:
  - Template-based VM cloning
  - QEMU Guest Agent for IP detection
  - Resource limits per VM
  - Automatic cleanup of idle VMs

#### Apache Guacamole (Remote Access Gateway)
- **Purpose**: Browser-based terminal access to VMs
- **Integration Method**: Database manipulation + WebSocket proxy
- **Architecture**:
  ```
  Browser ←WebSocket→ Guacamole ←SSH→ Student VM
  ```
- **Security Features**:
  - Per-user connection isolation
  - Session recording capability
  - Connection limits

#### LDAP/Active Directory (Authentication)
- **Purpose**: Enterprise user authentication and authorization
- **Integration Method**: LDAP v3 protocol with bind authentication
- **User Flow**:
  ```
  Login → LDAP Bind → Verify → Create Session → Return JWT
  ```
- **Security**: TLS/SSL encryption, service account for queries

## Technology Stack

### Backend Technologies

```yaml
Core:
  Language: Go 1.21+
  Framework: Gin Web Framework
  Database: PostgreSQL 15 with pgx driver
  
Libraries:
  Authentication: golang-jwt/jwt v5
  LDAP: go-ldap/ldap v3
  HTTP Client: Standard library with custom PVE client
  Logging: Structured logging with logrus
  
Patterns:
  - Clean Architecture
  - Repository Pattern
  - Dependency Injection
  - Middleware Pipeline
```

### Frontend Technologies

```yaml
Core:
  Framework: Next.js 14
  Language: TypeScript 5
  Styling: Tailwind CSS 3
  
Libraries:
  Terminal: guacamole-common-js
  HTTP Client: Axios
  Markdown: React Markdown
  State Management: React Context API
  
Build Tools:
  Bundler: Webpack (via Next.js)
  Transpiler: SWC
  Linter: ESLint
  Formatter: Prettier
```

### Infrastructure

```yaml
Containerization:
  Runtime: Docker 20.10+
  Orchestration: Docker Compose 2.0+
  
Networking:
  Reverse Proxy: Nginx
  SSL/TLS: Let's Encrypt (production)
  
Monitoring:
  Health Checks: Built-in endpoints
  Logging: JSON structured logs
  Metrics: Prometheus-compatible (optional)
```

## Data Flow

### Authentication Flow

```mermaid
sequenceDiagram
    participant User
    participant Frontend
    participant Backend
    participant LDAP
    participant Database
    
    User->>Frontend: Enter credentials
    Frontend->>Backend: POST /api/login
    Backend->>LDAP: Bind with user DN
    LDAP-->>Backend: Success/Failure
    Backend->>Database: Create session
    Backend-->>Frontend: JWT in HTTP-only cookie
    Frontend-->>User: Redirect to dashboard
```

### Lab Instance Creation Flow

```mermaid
sequenceDiagram
    participant User
    participant Frontend
    participant Backend
    participant PVE
    participant Guacamole
    participant Database
    
    User->>Frontend: Select lab
    Frontend->>Backend: POST /api/lab/{id}/ensure-instance
    Backend->>Database: Check existing instance
    
    alt No instance exists
        Backend->>PVE: Clone VM from template
        PVE-->>Backend: New VM ID
        Backend->>PVE: Configure and start VM
        Backend->>PVE: Get IP via QEMU agent
        Backend->>Database: Create Guacamole connection
        Backend->>Database: Save instance info
    end
    
    Backend-->>Frontend: Connection details
    Frontend->>Guacamole: WebSocket connection
    Guacamole-->>User: Terminal ready
```

### Resource Cleanup Flow

```mermaid
sequenceDiagram
    participant Scheduler
    participant Backend
    participant Database
    participant PVE
    participant Guacamole
    
    Scheduler->>Backend: Trigger cleanup job
    Backend->>Database: Find idle instances
    
    loop For each idle instance
        Backend->>PVE: Stop VM
        Backend->>PVE: Delete VM
        Backend->>Database: Remove Guacamole connection
        Backend->>Database: Update instance status
    end
    
    Backend-->>Scheduler: Cleanup complete
```

## Security Architecture

### Network Security

```
Internet
    ↓ HTTPS (TLS 1.3)
[Nginx Reverse Proxy]
    ├── Rate Limiting
    ├── DDoS Protection
    └── Header Injection
    ↓
[Application Layer]
    ├── Frontend (Next.js)
    └── Backend API (Go)
    ↓
[Service Layer]
    ├── PostgreSQL (TLS)
    ├── LDAP (LDAPS)
    ├── Proxmox (HTTPS)
    └── Guacamole (HTTPS)
```

### Authentication & Authorization

#### Multi-Layer Security Model

1. **Network Layer**
   - Firewall rules
   - VPN for administrative access
   - Network segmentation

2. **Application Layer**
   - JWT token validation
   - HTTP-only secure cookies
   - CORS policies
   - Input validation

3. **Service Layer**
   - LDAP bind authentication
   - API token authentication (PVE)
   - Database user isolation

### Security Features

```yaml
Authentication:
  - LDAP/AD integration
  - JWT tokens with expiration
  - HTTP-only cookies
  - Session management
  
Authorization:
  - Role-based access control (RBAC)
  - Per-user resource isolation
  - Connection-level permissions
  
Data Protection:
  - TLS/SSL for all communications
  - Encrypted passwords (LDAP)
  - Parameterized SQL queries
  - Secret management via environment variables
  
Monitoring:
  - Audit logging
  - Failed login tracking
  - Resource usage monitoring
  - Security event alerting
```

## Scalability Design

### Horizontal Scaling Strategy

```yaml
Stateless Services:
  Frontend:
    - Multiple Next.js instances
    - Load balancer distribution
    - Shared session store
  
  Backend:
    - Multiple API instances
    - Database connection pooling
    - Shared JWT secret
  
  Database:
    - Read replicas for queries
    - Connection pooling
    - Query optimization
```

### Vertical Scaling Considerations

```yaml
Resource Limits:
  Per VM:
    CPU: 1-2 cores
    RAM: 1-2 GB
    Disk: 10-20 GB
  
  Per User:
    Concurrent VMs: 1-3
    Total VMs: 5-10
    Storage: 50-100 GB
```

### Performance Optimization

```yaml
Caching:
  - Browser caching for static assets
  - API response caching
  - Database query caching
  - Template VM caching in PVE
  
Connection Pooling:
  - Database connections
  - LDAP connections
  - HTTP client connections
  
Resource Management:
  - Automatic cleanup of idle resources
  - VM template optimization
  - Lazy loading of components
  - Code splitting in frontend
```

## Integration Points

### API Endpoints

#### Public Endpoints
```yaml
Health:
  GET /health: Service health check
  GET /ready: Readiness probe

Authentication:
  POST /api/login: User authentication
  POST /api/logout: Session termination
```

#### Protected Endpoints
```yaml
User:
  GET /api/user: Current user info
  PUT /api/user/profile: Update profile

Labs:
  GET /api/labs: List available labs
  GET /api/lab/{id}: Lab details
  POST /api/lab/{id}/ensure-instance: Create/get VM instance
  DELETE /api/lab/{id}/instance: Stop VM instance

Admin:
  GET /api/admin/users: List all users
  GET /api/admin/instances: List all instances
  POST /api/admin/cleanup: Trigger cleanup
```

### External Service APIs

#### Proxmox VE API
```yaml
Authentication:
  Token: "PVEAPIToken=<id>=<secret>"

Operations:
  POST /nodes/{node}/qemu/{vmid}/clone: Clone VM
  POST /nodes/{node}/qemu/{vmid}/status/start: Start VM
  GET /nodes/{node}/qemu/{vmid}/agent/network-get-interfaces: Get IP
  DELETE /nodes/{node}/qemu/{vmid}: Delete VM
```

#### LDAP Operations
```yaml
Bind:
  DN: "uid={username},ou=Student,ou=People,dc=cs"
  Password: User-provided

Search:
  Base: "ou=Student,ou=People,dc=cs"
  Filter: "(uid={username})"
  Attributes: [uid, cn, mail]
```

### Database Schema

#### Application Schema
```sql
-- Users table (cached from LDAP)
CREATE TABLE app.users (
    id SERIAL PRIMARY KEY,
    uid VARCHAR(255) UNIQUE NOT NULL,
    cn VARCHAR(255),
    mail VARCHAR(255),
    role VARCHAR(50) DEFAULT 'student',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Lab instances
CREATE TABLE app.lab_instances (
    id SERIAL PRIMARY KEY,
    user_uid VARCHAR(255) NOT NULL,
    lab_id VARCHAR(255) NOT NULL,
    vm_id INTEGER NOT NULL,
    vm_name VARCHAR(255) NOT NULL,
    vm_ip VARCHAR(45),
    status VARCHAR(50) DEFAULT 'creating',
    pve_node VARCHAR(255),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_accessed TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_uid, lab_id),
    FOREIGN KEY (user_uid) REFERENCES app.users(uid)
);

-- Sessions
CREATE TABLE app.sessions (
    id SERIAL PRIMARY KEY,
    user_uid VARCHAR(255) NOT NULL,
    token VARCHAR(255) UNIQUE NOT NULL,
    expires_at TIMESTAMP NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_uid) REFERENCES app.users(uid)
);

-- Lab definitions
CREATE TABLE app.labs (
    id VARCHAR(255) PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    template_vmid INTEGER NOT NULL,
    instructions_md TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

## Deployment Architecture

### Development Environment
```yaml
Deployment: Docker Compose
Services: All in containers
Database: PostgreSQL container
External: Mock services optional
```

### Production Environment
```yaml
Deployment: Docker Swarm / Kubernetes
Services:
  - Frontend: 2-3 replicas
  - Backend: 3-5 replicas
  - Database: Primary + read replicas
Load Balancer: Nginx / HAProxy
SSL: Let's Encrypt / Commercial cert
Monitoring: Prometheus + Grafana
Logging: ELK Stack / Loki
```

### High Availability Design
```yaml
Frontend:
  - Multiple instances behind load balancer
  - CDN for static assets
  - Health checks and auto-restart

Backend:
  - Stateless design for easy scaling
  - Database connection pooling
  - Circuit breakers for external services

Database:
  - Primary-replica setup
  - Automatic failover
  - Regular backups

External Services:
  - Retry logic with exponential backoff
  - Fallback mechanisms
  - Graceful degradation
```

## Monitoring and Observability

### Health Checks
```yaml
Application:
  - /health: Basic liveness
  - /ready: Full readiness including dependencies
  
Dependencies:
  - Database connectivity
  - LDAP reachability
  - PVE API availability
  - Guacamole status
```

### Metrics
```yaml
Business Metrics:
  - Active users
  - Lab usage statistics
  - VM creation/deletion rates
  - Resource utilization

Technical Metrics:
  - API response times
  - Database query performance
  - Error rates
  - Resource consumption
```

### Logging
```yaml
Structured Logging:
  Format: JSON
  Levels: DEBUG, INFO, WARN, ERROR
  
Fields:
  - timestamp
  - level
  - message
  - user_id
  - request_id
  - duration
  - error
```

## Future Considerations

### Planned Enhancements
1. **Kubernetes Deployment**: Helm charts for K8s deployment
2. **Multi-tenancy**: Organization-level isolation
3. **Advanced Templates**: Version-controlled lab templates
4. **Real-time Collaboration**: Shared terminal sessions
5. **Auto-scaling**: Dynamic resource allocation based on demand

### Technology Upgrades
1. **GraphQL API**: More efficient data fetching
2. **WebAssembly**: Client-side terminal emulation
3. **Container Labs**: Docker/K8s based labs
4. **GPU Support**: For ML/AI workloads
5. **IPv6 Support**: Future-proof networking

## Conclusion

The Wolverine architecture is designed to be scalable, secure, and maintainable while providing a seamless experience for students accessing lab environments. The modular design allows for easy enhancement and integration with additional services as requirements evolve.