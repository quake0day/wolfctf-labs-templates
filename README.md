# Wolverine Lab Portal

Wolverine 为高校和训练营提供基于浏览器的实验教学体验。系统会从 Proxmox VE 模板快速克隆出每个学生自己的 LXC 容器，通过 Apache Guacamole 暴露终端，同时提供 Markdown 说明文档与教师内容管理功能。Go 编写的后台负责调度、会话与生命周期管理，Next.js 前端提供实验目录、终端视图与教师管理界面。

## ✨ 核心能力一览

- **单点登录**：使用 LDAP/Active Directory 校验账号并自动同步昵称、角色信息，JWT 通过 `auth_token` HTTP-only Cookie 保存。
- **容器级隔离实验环境**：Lab 请求会触发 LXC 克隆、开机、IP 采集与健康检查，并将实例信息写入 PostgreSQL，重启后仍能找回。
- **Guacamole 集成**：后台为每个实例创建/更新 SSH 连接并生成临时令牌，前端可在可拖拽的终端面板中直接打开实验环境。
- **实验内容管理**：教师可以在 Portal 中新建、编辑、隐藏或删除实验；所有内容使用 Markdown 编写，并支持模板 ID 选择以映射不同的 PVE 模板。
- **后台守护任务**：定期清理长时间空闲的实例、同步数据库状态，并在 Docker Compose 启动时自动初始化基本数据结构。
- **容器重置与重建**：学生可以从 UI 主动重置实验实例，后台会停止并删除旧容器，再按实验配置重新创建。

## 🧱 组件拓扑

```
┌──────────────┐        HTTPS         ┌────────────────┐
│ Student/Staff│ ───────────────────▶│  Next.js 前端   │
└──────────────┘                     │  (pages/...)   │
                                      └──────┬─────────┘
                                             │ REST
                                             ▼
                                     ┌───────────────┐
                                     │ Go API (Gin)  │
                                     │ /api/*        │
                                     ├─────┬─────────┤
                               DB CRUD │     │ LDAP/Guac/PVE SDK
                                     ▼     ▼
                           ┌────────────┐ ┌─────────────────────┐
                           │PostgreSQL  │ │Proxmox VE  & Guac   │
                           │(docker svc)│ │外部服务 + LDAP       │
                           └────────────┘ └─────────────────────┘
```

后台的 `LabHandler` 和 `LabLXCService` 负责实例生命周期、数据库持久化与外部服务交互：

1. **认证流程**：`POST /api/login` 通过 LDAP 绑定校验用户 -> 同步/创建用户记录 -> 颁发 `auth_token` Cookie -> 前端上下文刷新。
2. **启动实验**：`POST /api/lab/:labID/ensure-instance` 会调用 LXC 克隆、等待 IP、写入 `lab_instances` 表、创建 Guacamole 连接并返回连接 UUID/ID。
3. **终端接入**：前端拿到连接 ID 后调用 `POST /api/guacamole/token`，后台用学生 LDAP 密码向 Guacamole 获取一次性令牌，浏览器使用该令牌建立 WebSocket 隧道。
4. **教师管理**：`/labs/manage` 页面基于 `labs` 表提供 CRUD、隐藏开关与 Markdown 预览，所有写操作需要 `faculty` 角色。

## 🚀 快速启动

### 前置依赖

- Docker Engine 20.10+ 与 Docker Compose v2
- 可访问的 **Proxmox VE** 集群（需要 API token、模板 ID 等）
- 可访问的 **Apache Guacamole** 实例（HTTP(S) 接口、管理员账号）
- 可访问的 **LDAP/AD** 服务（Service Account、学生/教师在可搜索 OU）

> 项目自带 PostgreSQL、前端与后台容器，外部只需提供 PVE/Guacamole/LDAP。

### 1. 配置环境变量

```bash
cp .env.example .env
# 根据实际环境填写 PVE、LDAP、Guacamole、JWT 等配置
# NEXT_PUBLIC_API_URL 默认 http://localhost:8088，可按需修改
```

常用变量说明：

| 分类 | 变量 | 说明 |
| ---- | ---- | ---- |
| Server | `SERVER_PORT` | Go API 监听端口（容器内部固定 8088） |
| Database | `DB_*` / `DATABASE_URL` | PostgreSQL 连接信息（Compose 默认 `wolverine` 库） |
| LDAP | `LDAP_HOST`, `LDAP_BASE_DN`, `LDAP_STUDENT_DN`, `LDAP_FACULTY_DN` | 用于分辨学生/教师角色 |
| Proxmox | `PVE_API_BASE`, `PVE_TOKEN_ID`, `PVE_LXC_TEMPLATE_ID`, `PVE_NODE` | LXC 克隆与启动所需配置 |
| Guacamole | `GUAC_BASE`, `GUAC_USERNAME`, `GUAC_PASSWORD` | 通过 HTTP 接口创建/更新连接 |
| Frontend | `NEXT_PUBLIC_API_URL`, `NEXT_PUBLIC_GUAC_URL` | Next.js 在构建时写入的 API 与终端地址 |
| 可选 | `COOKIE_DOMAIN` | 生产环境跨子域时设置，如 `.example.edu` |

### 2. 使用 Docker Compose 启动

```bash
# 首次运行或需要重新构建
docker compose up --build

# 常规启动（后台运行）
docker compose up -d

# 查看服务状态
docker compose ps
```

默认端口：

- 前端：<http://localhost:3000>
- 后端：<http://localhost:8088>
- 健康检查：<http://localhost:8088/health>

> Compose 文件不会启动本地 LDAP/Guacamole/PVE 模拟环境，如需端到端体验需连到真实服务。

### 3. 独立开发模式

#### 后台 API
```bash
cd backend
GO_ENV=development DATABASE_URL="postgres://..." go run ./cmd/api
```

#### 前端应用
```bash
cd frontend
npm install
NEXT_PUBLIC_API_URL=http://localhost:8088 npm run dev
```

#### 数据库迁移与调试

- 自动迁移：`backend/internal/database/database.go` 在启动时确保 `users`、`lab_instances`、`labs` 表存在。
- 连接数据库：`docker compose exec postgres psql -U wolverine -d wolverine`。

## 📚 文档导航

- [开发流程详解](./DEVELOPMENT.md) – 本地/远程开发、常用命令。
- [系统架构](./docs/ARCHITECTURE.md) – 组件职责、数据流、后台守护任务。
- [API 参考](./docs/API.md) – 认证、实验、Guacamole 等接口契约。
- [部署指南](./docs/DEPLOYMENT.md) – 生产环境准备、配置与上线步骤。
- [故障排查](./docs/TROUBLESHOOTING.md) – LDAP、Guacamole、PVE 常见问题。
- [LXC 实现现状](./docs/CURRENT_IMPLEMENTATION.md) – 当前能力、限制与待办。

## 📁 仓库结构

```
backend/       Go API（Gin）及业务逻辑
frontend/      Next.js 应用、组件与页面
docker/        辅助脚本与初始化 SQL
docs/          架构、部署、排障等文档
scripts/       自动化与部署脚本
```

## 🤝 贡献与支持

- 欢迎提交 Issue 或 Pull Request，提交前请更新相关文档并运行必要检查。
- 生产环境安全相关问题可发送至 `security@example.com`（请使用加密渠道）。

