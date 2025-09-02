# 学生实验环境管理系统 - 开发与首期部署

## 0. 目标与范围

### 目标

基于 PVE（KVM/QEMU），为学生按课程发放 Linux/Windows/ARM 实验环境。

**浏览器即实验室**：通过 Apache Guacamole（无客户端）统一进入 RDP/VNC/SSH。

**学生门户（Student Portal）**：OIDC 登录（Keycloak），列出个人实验，一键开机并跳转 Guacamole 会话。

**自动化**：脚本/服务调用 PVE API 克隆模板、注入 Cloud-Init/Cloudbase-Init 元数据。

**审计与评分**：记录开关机、登录、IP/端口等，为后续 xAPI/成绩回传打基础。

## 1. 技术架构

### 1.1 系统组件

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   学生门户      │    │   Keycloak      │    │   PVE 集群      │
│  (Student       │◄──►│   (OIDC 认证)   │    │  (KVM/QEMU)     │
│   Portal)       │    │                 │    │                 │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         │                       │                       │
         ▼                       ▼                       ▼
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│  Apache         │    │   管理服务      │    │   数据库        │
│  Guacamole      │◄──►│  (API 网关)     │◄──►│  (PostgreSQL)   │
│  (RDP/VNC/SSH)  │    │                 │    │                 │
└─────────────────┘    └─────────────────┘    └─────────────────┘
```

### 1.2 核心服务

- **学生门户**：React/Vue.js 前端应用
- **认证服务**：Keycloak OIDC 提供商
- **管理服务**：Node.js/Python 后端 API
- **远程访问**：Apache Guacamole
- **虚拟化**：Proxmox VE (PVE)
- **数据库**：PostgreSQL
- **消息队列**：Redis (可选)

## 2. 技术具体方案

### 2.1 学生门户 (Student Portal)

#### 前端技术栈
- **框架**：React 18 + TypeScript
- **状态管理**：Redux Toolkit + RTK Query
- **UI 组件库**：Ant Design / Material-UI
- **路由**：React Router v6
- **HTTP 客户端**：Axios
- **构建工具**：Vite

#### 核心功能模块
```typescript
// 主要页面组件
- LoginPage: OIDC 登录集成
- DashboardPage: 实验环境概览
- LabListPage: 个人实验列表
- LabDetailPage: 实验详情与操作
- ProfilePage: 用户信息管理
```

#### 状态管理结构
```typescript
interface AppState {
  auth: {
    user: User | null;
    token: string | null;
    isAuthenticated: boolean;
  };
  labs: {
    list: Lab[];
    current: Lab | null;
    loading: boolean;
  };
  guacamole: {
    connectionId: string | null;
    sessionUrl: string | null;
  };
}
```

### 2.2 认证与授权

#### Keycloak 配置
```yaml
# keycloak-config.yml
realm: student-labs
clients:
  - clientId: student-portal
    protocol: openid-connect
    publicClient: true
    redirectUris:
      - "http://localhost:3000/*"
      - "https://portal.example.com/*"
    webOrigins:
      - "http://localhost:3000"
      - "https://portal.example.com"
```

#### OIDC 集成
```typescript
// auth.service.ts
import { createAuthClient } from '@keycloak/keycloak-admin-client';

class AuthService {
  private keycloak: KeycloakInstance;
  
  async login(): Promise<void> {
    await this.keycloak.login({
      redirectUri: window.location.origin + '/dashboard'
    });
  }
  
  async logout(): Promise<void> {
    await this.keycloak.logout();
  }
  
  getToken(): string | null {
    return this.keycloak.token;
  }
}
```

### 2.3 管理服务 (Management Service)

#### 后端技术栈
- **运行时**：Node.js 18+ / Python 3.11+
- **框架**：Express.js / FastAPI
- **数据库 ORM**：Prisma / SQLAlchemy
- **API 文档**：Swagger/OpenAPI
- **认证中间件**：JWT 验证
- **任务队列**：Bull (Redis) / Celery

#### API 设计
```typescript
// API 路由结构
/api/v1/
├── auth/
│   ├── login          # OIDC 回调处理
│   ├── refresh        # Token 刷新
│   └── logout         # 登出
├── labs/
│   ├── GET /          # 获取用户实验列表
│   ├── POST /         # 创建新实验
│   ├── GET /:id       # 获取实验详情
│   ├── PUT /:id/start # 启动实验环境
│   ├── PUT /:id/stop  # 停止实验环境
│   └── DELETE /:id    # 删除实验
├── guacamole/
│   ├── POST /connect  # 创建 Guacamole 连接
│   └── GET /session/:id # 获取会话信息
└── admin/
    ├── templates/     # 模板管理
    ├── courses/       # 课程管理
    └── users/         # 用户管理
```

#### 数据库模型
```sql
-- 用户表
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    keycloak_id VARCHAR(255) UNIQUE NOT NULL,
    username VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- 课程表
CREATE TABLE courses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(200) NOT NULL,
    code VARCHAR(50) UNIQUE NOT NULL,
    description TEXT,
    template_vm_id INTEGER NOT NULL, -- PVE 模板 VM ID
    max_duration_hours INTEGER DEFAULT 24,
    created_at TIMESTAMP DEFAULT NOW()
);

-- 实验环境表
CREATE TABLE labs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id),
    course_id UUID REFERENCES courses(id),
    vm_id INTEGER NOT NULL, -- PVE VM ID
    name VARCHAR(200) NOT NULL,
    status VARCHAR(50) DEFAULT 'stopped', -- stopped, running, error
    ip_address INET,
    guacamole_connection_id VARCHAR(255),
    created_at TIMESTAMP DEFAULT NOW(),
    started_at TIMESTAMP,
    stopped_at TIMESTAMP
);

-- 审计日志表
CREATE TABLE audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id),
    lab_id UUID REFERENCES labs(id),
    action VARCHAR(100) NOT NULL, -- start, stop, connect, disconnect
    details JSONB,
    ip_address INET,
    user_agent TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);
```

### 2.4 PVE 集成

#### PVE API 客户端
```typescript
// pve.service.ts
import axios from 'axios';

class PVEService {
  private baseUrl: string;
  private token: string;
  
  constructor(baseUrl: string, token: string) {
    this.baseUrl = baseUrl;
    this.token = token;
  }
  
  // 克隆虚拟机
  async cloneVM(templateId: number, newId: number, name: string): Promise<void> {
    const response = await axios.post(
      `${this.baseUrl}/api2/json/nodes/${this.node}/qemu/${templateId}/clone`,
      {
        newid: newId,
        name: name,
        full: 1
      },
      {
        headers: {
          'Authorization': `PVEAPIToken=${this.token}`
        }
      }
    );
    return response.data;
  }
  
  // 启动虚拟机
  async startVM(vmId: number): Promise<void> {
    await axios.post(
      `${this.baseUrl}/api2/json/nodes/${this.node}/qemu/${vmId}/status/start`,
      {},
      {
        headers: {
          'Authorization': `PVEAPIToken=${this.token}`
        }
      }
    );
  }
  
  // 停止虚拟机
  async stopVM(vmId: number): Promise<void> {
    await axios.post(
      `${this.baseUrl}/api2/json/nodes/${this.node}/qemu/${vmId}/status/stop`,
      {},
      {
        headers: {
          'Authorization': `PVEAPIToken=${this.token}`
        }
      }
    );
  }
  
  // 获取虚拟机状态
  async getVMStatus(vmId: number): Promise<any> {
    const response = await axios.get(
      `${this.baseUrl}/api2/json/nodes/${this.node}/qemu/${vmId}/status/current`,
      {
        headers: {
          'Authorization': `PVEAPIToken=${this.token}`
        }
      }
    );
    return response.data;
  }
}
```

#### Cloud-Init 配置
```yaml
# cloud-init 配置模板
#cloud-config
users:
  - name: student
    sudo: ALL=(ALL) NOPASSWD:ALL
    shell: /bin/bash
    ssh_authorized_keys:
      - ${SSH_PUBLIC_KEY}

package_update: true
package_upgrade: true

packages:
  - openssh-server
  - curl
  - wget
  - git

runcmd:
  - systemctl enable ssh
  - systemctl start ssh
  - echo "Lab environment ready" > /home/student/welcome.txt

write_files:
  - path: /etc/motd
    content: |
      Welcome to Student Lab Environment
      Course: ${COURSE_NAME}
      Student: ${STUDENT_NAME}
      Created: ${CREATION_DATE}
```

### 2.5 Apache Guacamole 集成

#### Guacamole 配置
```xml
<!-- guacamole.properties -->
guacd-hostname: localhost
guacd-port: 4822

# 数据库配置
mysql-hostname: localhost
mysql-port: 3306
mysql-database: guacamole_db
mysql-username: guacamole_user
mysql-password: ${GUACAMOLE_DB_PASSWORD}

# 认证配置
auth-provider: net.sourceforge.guacamole.net.auth.ldap.LDAPAuthenticationProvider
ldap-server-hostname: localhost
ldap-server-port: 389
ldap-user-base-dn: ou=users,dc=example,dc=com
ldap-username-attribute: uid
```

#### 动态连接创建
```typescript
// guacamole.service.ts
class GuacamoleService {
  private apiUrl: string;
  private token: string;
  
  // 创建 RDP 连接
  async createRDPConnection(
    name: string,
    hostname: string,
    port: number,
    username: string,
    password: string
  ): Promise<string> {
    const connection = {
      name: name,
      protocol: 'rdp',
      parameters: {
        hostname: hostname,
        port: port,
        username: username,
        password: password,
        'ignore-cert': 'true',
        'security': 'any'
      }
    };
    
    const response = await axios.post(
      `${this.apiUrl}/api/session/data/mysql/connections`,
      connection,
      {
        headers: {
          'Authorization': `Bearer ${this.token}`,
          'Content-Type': 'application/json'
        }
      }
    );
    
    return response.data.identifier;
  }
  
  // 创建 SSH 连接
  async createSSHConnection(
    name: string,
    hostname: string,
    port: number,
    username: string,
    privateKey: string
  ): Promise<string> {
    const connection = {
      name: name,
      protocol: 'ssh',
      parameters: {
        hostname: hostname,
        port: port,
        username: username,
        'private-key': privateKey,
        'passphrase': ''
      }
    };
    
    const response = await axios.post(
      `${this.apiUrl}/api/session/data/mysql/connections`,
      connection,
      {
        headers: {
          'Authorization': `Bearer ${this.token}`,
          'Content-Type': 'application/json'
        }
      }
    );
    
    return response.data.identifier;
  }
}
```

### 2.6 部署架构

#### Docker Compose 配置
```yaml
# docker-compose.yml
version: '3.8'

services:
  # 学生门户前端
  student-portal:
    build: ./frontend
    ports:
      - "3000:80"
    environment:
      - REACT_APP_API_URL=http://localhost:8000
      - REACT_APP_KEYCLOAK_URL=http://localhost:8080
    depends_on:
      - management-service

  # 管理服务后端
  management-service:
    build: ./backend
    ports:
      - "8000:8000"
    environment:
      - DATABASE_URL=postgresql://user:pass@postgres:5432/student_labs
      - REDIS_URL=redis://redis:6379
      - PVE_API_URL=https://pve.example.com:8006
      - PVE_TOKEN=user@pve!token=xxx
      - KEYCLOAK_URL=http://keycloak:8080
    depends_on:
      - postgres
      - redis

  # Keycloak 认证服务
  keycloak:
    image: quay.io/keycloak/keycloak:22.0
    ports:
      - "8080:8080"
    environment:
      - KEYCLOAK_ADMIN=admin
      - KEYCLOAK_ADMIN_PASSWORD=admin
      - KC_DB=postgres
      - KC_DB_URL=jdbc:postgresql://postgres:5432/keycloak
      - KC_DB_USERNAME=keycloak
      - KC_DB_PASSWORD=keycloak
    command: start-dev
    depends_on:
      - postgres

  # Apache Guacamole
  guacamole:
    image: guacamole/guacamole:1.5.3
    ports:
      - "8081:8080"
    environment:
      - GUACD_HOSTNAME=guacd
      - GUACD_PORT=4822
      - MYSQL_HOSTNAME=postgres
      - MYSQL_PORT=5432
      - MYSQL_DATABASE=guacamole_db
      - MYSQL_USERNAME=guacamole
      - MYSQL_PASSWORD=guacamole
    depends_on:
      - guacd
      - postgres

  # Guacamole 守护进程
  guacd:
    image: guacamole/guacd:1.5.3
    ports:
      - "4822:4822"

  # PostgreSQL 数据库
  postgres:
    image: postgres:15
    environment:
      - POSTGRES_DB=student_labs
      - POSTGRES_USER=postgres
      - POSTGRES_PASSWORD=postgres
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./init-scripts:/docker-entrypoint-initdb.d

  # Redis 缓存
  redis:
    image: redis:7-alpine
    ports:
      - "6379:6379"

volumes:
  postgres_data:
```

#### Kubernetes 部署 (可选)
```yaml
# k8s-deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: student-portal
spec:
  replicas: 3
  selector:
    matchLabels:
      app: student-portal
  template:
    metadata:
      labels:
        app: student-portal
    spec:
      containers:
      - name: student-portal
        image: student-portal:latest
        ports:
        - containerPort: 80
        env:
        - name: REACT_APP_API_URL
          value: "http://management-service:8000"
        - name: REACT_APP_KEYCLOAK_URL
          value: "http://keycloak:8080"
---
apiVersion: v1
kind: Service
metadata:
  name: student-portal-service
spec:
  selector:
    app: student-portal
  ports:
  - port: 80
    targetPort: 80
  type: LoadBalancer
```

## 3. 开发计划

### 3.1 第一阶段 (4周)
- [ ] 项目初始化和环境搭建
- [ ] Keycloak 认证服务部署
- [ ] 学生门户基础框架
- [ ] 管理服务 API 设计
- [ ] 数据库模型设计

### 3.2 第二阶段 (4周)
- [ ] PVE API 集成
- [ ] 虚拟机生命周期管理
- [ ] Guacamole 集成
- [ ] 前端核心功能开发
- [ ] 基础测试

### 3.3 第三阶段 (4周)
- [ ] 审计日志系统
- [ ] 性能优化
- [ ] 安全加固
- [ ] 部署自动化
- [ ] 用户验收测试

## 4. 部署指南

### 4.1 环境要求

#### 硬件要求
- **PVE 服务器**：至少 32GB RAM，500GB SSD
- **管理服务器**：8GB RAM，100GB SSD
- **网络**：千兆以太网

#### 软件要求
- **PVE**：7.4+
- **Docker**：20.10+
- **Docker Compose**：2.0+
- **Node.js**：18+ (开发环境)
- **Python**：3.11+ (可选后端)

### 4.2 快速部署

```bash
# 1. 克隆仓库
git clone https://github.com/your-org/student-lab-management.git
cd student-lab-management

# 2. 配置环境变量
cp .env.example .env
# 编辑 .env 文件，配置 PVE、数据库等连接信息

# 3. 启动服务
docker-compose up -d

# 4. 初始化数据库
docker-compose exec management-service npm run db:migrate
docker-compose exec management-service npm run db:seed

# 5. 配置 Keycloak
# 访问 http://localhost:8080 进行 Keycloak 初始配置
```

### 4.3 生产部署

```bash
# 1. 使用生产配置
docker-compose -f docker-compose.prod.yml up -d

# 2. 配置反向代理 (Nginx)
# 3. 配置 SSL 证书
# 4. 设置监控和日志
# 5. 配置备份策略
```

## 5. 监控与维护

### 5.1 监控指标
- 虚拟机资源使用率
- API 响应时间
- 用户活跃度
- 系统错误率

### 5.2 日志管理
- 应用日志：ELK Stack
- 审计日志：数据库存储
- 系统日志：Syslog

### 5.3 备份策略
- 数据库每日备份
- 配置文件版本控制
- 虚拟机快照策略

## 6. 安全考虑

### 6.1 网络安全
- VPN 访问控制
- 防火墙规则
- SSL/TLS 加密

### 6.2 应用安全
- OIDC 认证
- JWT Token 管理
- API 访问控制
- 输入验证

### 6.3 数据安全
- 敏感数据加密
- 定期安全审计
- 访问日志记录

## 7. 扩展计划

### 7.1 功能扩展
- 多租户支持
- 课程管理界面
- 自动评分系统
- 移动端应用

### 7.2 技术升级
- 微服务架构
- 容器编排 (Kubernetes)
- 服务网格 (Istio)
- 云原生部署

## 8. 联系信息

- **项目负责人**：[姓名]
- **技术支持**：[邮箱]
- **项目仓库**：https://github.com/your-org/student-lab-management

---

*最后更新：2024年12月*
