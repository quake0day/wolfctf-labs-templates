# Wolverine 系统架构

Wolverine 是一套面向教学场景的实验环境管理平台。系统整体遵循「前端 UI + 单体 API + 外部基础设施」的结构：Next.js 提供门户与终端界面，Go 编写的 API 负责认证、容器生命周期、Guacamole 集成以及数据库访问，实验环境则托管在 Proxmox VE 上。

## 1. 组件总览

| 组件 | 职责 | 技术栈 |
| ---- | ---- | ------ |
| **前端 Portal** | 登录、实验目录、Markdown 渲染、终端面板、教师管理界面 | Next.js 14、TypeScript、Tailwind CSS、React Markdown |
| **后端 API** | LDAP 登录、Lab CRUD、LXC 实例调度、Guacamole 令牌生成、后台清理任务 | Go 1.23、Gin、pgx、logrus |
| **数据库** | 存储用户、实验定义、实例状态、Guacamole 关联信息 | PostgreSQL 15（Docker Compose 提供） |
| **Proxmox VE** | 存储并克隆 LXC 模板、为学生提供独立容器 | 外部集群，通过 REST API with token 调用 |
| **Apache Guacamole** | 浏览器终端访问，持久化连接配置 | 外部服务，通过 HTTP API 与数据库权限管理 |
| **LDAP/AD** | 权限与角色来源（student/faculty） | 外部目录服务 |

核心代码分布：

```
backend/
  internal/
    handlers/    # HTTP 层 (auth, lab, lab_content)
    services/    # LXC 管理、Guacamole 协调
    database/    # PostgreSQL 封装与 Schema 初始化
    auth/        # LDAP 客户端、JWT 管理
    pve/, guacamole/ # 与外部 API 的轻量 SDK
frontend/
  pages/         # 登录、实验列表、管理、实验详情
  components/    # Guacamole 终端、Markdown 预览、表单组件
```

## 2. 运行时拓扑

```
浏览器 ──HTTPS──► Next.js (3000)
                 └──REST──► Go API (8088)
                               ├── PostgreSQL (lab、实例状态)
                               ├── LDAP (Bind & role detection)
                               ├── Proxmox VE (LXC clone/start/stop)
                               └── Guacamole (创建连接 & 获取 token)
```

- Go API 对外统一暴露 `/api/*`，所有需要身份的请求都依赖 `auth_token` Cookie。
- Go API 作为 Guacamole 与 Proxmox 的中间层，屏蔽了外部服务的凭证与请求细节。
- PostgreSQL 持久化所有与实验相关的数据，使得后端容器重启后仍能恢复实例状态。

## 3. 数据模型

### 3.1 表结构

- `users`：同步自 LDAP 的用户信息，字段包括 `uid`、`display_name`、`role`。
- `lab_instances`：记录学生与实验的对应关系、PVE VMID、Guacamole 连接 ID/UUID、状态、最近活跃时间。
- `labs`：实验定义，包含 `content` (Markdown)、`template_id` (LXC 模板)、`hidden` (学生可见性) 等。

> `database.InitSchema()` 会在启动时确保表存在，并填充四个示例实验。

### 3.2 内存状态

`services.LabLXCService` 会维护一个 `map[userID:labID]LabInstance` 作为快速缓存，同时所有实例都会写入数据库以便重启恢复。

## 4. 核心流程

### 4.1 登录

1. 前端发送 `POST /api/login`，Body 包含 `uid` 与 `password`。
2. `AuthHandler` 使用 LDAP Bind 验证账号，若成功则在数据库创建/更新用户记录。
3. 通过 `auth.JWTManager` 生成 JWT，并写入 `auth_token` Cookie（24h 有效、SameSite=Lax）。
4. 前端 `useAuth` 钩子读取 `/api/user` 获取用户详情与角色，驱动页面跳转。

### 4.2 启动实验实例

1. 学生在 `/labs/:id` 点击 “Start Terminal”。前端调用 `POST /api/lab/:labID/ensure-instance` 并附带加密存储的 LDAP 密码（用于后续 Guacamole）。
2. `LabHandler` 先尝试通过 `LabLXCService.GetLXCInstance`/`database.GetLabInstance` 查找现有实例。
3. 若不存在：
   - `LabLXCService.CreateLXCInstance` 调用 `pve.Client.CloneLXC` 创建容器，尝试在 10 次 VMID 范围内寻址。
   - `pve.Client.StartLXC` 负责开机并轮询 `GetLXCIPAddress` 获取 IP。
   - `guacamole.Client.CreateOrUpdateConnection` 创建 SSH 连接并分配给学生。
   - 生成 `LabInstance` 记录，写入数据库并放入内存缓存。
4. API 返回 `connection_uuid`、`connection_id`、`vmid`、`status`、`ip_addr` 给前端。
5. 前端轮询 `GET /api/lab/:labID/status` 直到实例状态为 `running`，随后请求 Guacamole 令牌。

### 4.3 终端接入

1. 前端向 `POST /api/guacamole/token` 发送 `connectionUUID` 与学生 LDAP 密码。
2. 后端确认该连接属于当前用户后，通过 Guacamole REST API 获取一次性 `token` 与 `dataSource`。
3. 前端使用返回的信息拼接 `wss://<GUAC>/websocket-tunnel?token=...` 建立 WebSocket，渲染终端。

### 4.4 教师管理实验

1. 教师身份访问 `/labs/manage`。
2. `GET /api/labs` 返回全部实验（包含 `hidden`、`template_id` 等字段）。
3. 编辑操作调用：
   - `POST /api/labs`：创建新实验，需提供唯一 `id`。
   - `PUT /api/labs/:id`：更新标题、描述、Markdown 内容、模板、隐藏状态。
   - `PATCH /api/labs/:id`：仅切换 `hidden` 状态。
   - `DELETE /api/labs/:id`：删除实验定义（不会删除已创建的实例）。

## 5. 背景任务与清理

- `LabHandler.CleanupIdleInstances()`：每 5 分钟扫描数据库，若 `last_active_at` 超过 60 分钟则尝试调用 `pve.Client.StopVM` 停机并更新状态为 `stopped`。
- `LabLXCService.CleanupInactiveLXCInstances(duration)`：在 `main.go` 中以 goroutine 启动，默认每 30 分钟检查一次内存缓存，并删除超过阈值的实例。
- 实例重置 (`POST /api/lab/:labID/reset`)：停止并删除旧容器后重新走创建流程。

## 6. 关键配置

| 配置项 | 作用 | 默认值 |
| ------ | ---- | ------ |
| `PVE_LXC_TEMPLATE_ID` | 克隆所使用的模板 ID | 9002 |
| `JWT_SECRET` | `auth_token` 签名密钥 | 随机字符串（开发环境默认值） |
| `LDAP_STUDENT_DN` / `LDAP_FACULTY_DN` | 判断角色的 DN 前缀 | `ou=Student,...` / `ou=Faculty,...` |
| `EDU_*` | 预留的挂载路径配置（当前由于 PVE 权限限制未启用） | `/edu/...` |
| `LAB_USERNAME` / `LAB_PASSWORD` | 容器默认登录账号、密码 | `student` / `Lab@12345` |

## 7. 当前限制与注意事项

- **PVE API 权限**：使用 API Token 无法设置 LXC 挂载点或描述，因此与挂钩脚本相关的功能目前被禁用，详见 [CURRENT_IMPLEMENTATION.md](./CURRENT_IMPLEMENTATION.md)。
- **Guacamole 权限同步**：连接 ID 与用户权限写入 PostgreSQL 后不会自动清理，需要后台或管理员定期检查。
- **资源回收**：系统默认只停止空闲容器，不会自动删除实例记录或清理 Guacamole 连接。
- **Cookie Domain**：生产环境部署在多子域时需要显式设置 `COOKIE_DOMAIN`，否则无法共享登录态。

## 8. 参考

- [API 设计文档](./API.md)
- [部署指南](./DEPLOYMENT.md)
- [故障排查](./TROUBLESHOOTING.md)

