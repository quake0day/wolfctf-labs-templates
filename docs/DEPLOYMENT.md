# Wolverine 生产部署指南

本文描述如何在服务器上部署 Wolverine Lab Portal。目标环境为：单台或多台 Linux 服务器运行 Docker Compose，外部连接 Proxmox VE、LDAP，并可选择接入已有的 Apache Guacamole 或使用仓库提供的容器化栈。

## 1. 外部依赖

| 服务 | 要求 | 备注 |
| ---- | ---- | ---- |
| **Proxmox VE** | 7.x+，提供 API Token (`<user>@pve!<token>`)；模板 ID（默认 9002）；目标节点名称；网络桥接。 | API Token 需具备 `VM.Clone`、`VM.PowerMgmt`、`VM.Config.Network` 权限。 |
| **LDAP/AD** | 支持 LDAP v3；提供 Bind 用户和 Base DN；能够区分学生与教师 OU。 | 登录时用 Bind 用户查询，密码不缓存。 |
| **Apache Guacamole** | 若使用外部部署，需要 HTTPS 访问入口与管理员凭据。 | 生产 Compose 方案自带 `guacamole` + `guacd`，可选择关闭并改为外部服务。 |

## 2. 服务器准备

1. 安装 Docker 与 Compose：
   ```bash
   curl -fsSL https://get.docker.com | sudo sh
   sudo usermod -aG docker $USER
   sudo curl -L "https://github.com/docker/compose/releases/download/v2.24.5/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
   sudo chmod +x /usr/local/bin/docker-compose
   ```
2. 推荐开启基础安全措施（以 Ubuntu 为例）：
   ```bash
   sudo apt update && sudo apt install ufw fail2ban -y
   sudo ufw allow 22/tcp
   sudo ufw allow 80/tcp 443/tcp
   sudo ufw enable
   ```
3. 准备部署目录：
   ```bash
   sudo mkdir -p /opt/wolverine
   sudo chown $USER:$USER /opt/wolverine
   cd /opt/wolverine
   git clone https://github.com/your-org/wolverine.git .
   ```

## 3. 配置环境变量

1. 复制生产模板：
   ```bash
   cp .env.production .env
   ```
2. 编辑 `.env`，重点字段如下：
   - `DB_PASSWORD`：PostgreSQL 管理密码（Compose 默认用户 `wolverine`）。
   - `PVE_API_BASE` / `PVE_TOKEN_ID` / `PVE_TOKEN_SECRET` / `PVE_NODE` / `PVE_LXC_TEMPLATE_ID`。
   - `LDAP_*`：指向生产目录。
   - `GUAC_BASE` / `GUAC_PUBLIC_URL`：Portal 访问 Guacamole 的地址，若使用内置 Guacamole，部署完成后设为 `https://<域名>/guacamole`。
   - `GUAC_SFTP_ENABLE` / `GUAC_SFTP_ROOT_TEMPLATE` / `GUAC_SFTP_SERVER_ALIVE_INTERVAL`：启用 SSH 连接的 SFTP 面板，默认将学生限制在 `/home/<用户名>`，如需挂载课程目录可调整模板（支持 `%u` 占位符表示用户名）。
   - `NEXT_PUBLIC_API_URL`：前端构建时写入，可在生产环境设为 `/api` 以通过反向代理转发。
   - `COOKIE_DOMAIN`：如部署在 `portal.example.edu` 与 `api.example.edu`，设置 `.example.edu`。

> 修改环境变量后需重新构建或重启相关服务。

## 4. 选择部署拓扑

### 方案 A：使用仓库提供的生产 Compose（包含 Guacamole）

该方案启动以下容器：PostgreSQL、Guacamole DB、guacd、Guacamole Web、Go API、Next.js、Nginx。

1. 准备 Nginx 配置：
   ```bash
   mkdir -p nginx/sites-enabled
   cp nginx/conf.d/wolverine.conf nginx/sites-enabled/default.conf
   # 根据实际域名修改 upstream 与 server_name
   ```
2. 构建并启动：
   ```bash
   docker-compose -f docker-compose.prod.yml build
   docker-compose -f docker-compose.prod.yml up -d
   ```
3. 验证：
   - `docker-compose -f docker-compose.prod.yml ps`
   - 浏览器访问 `https://<域名>/`（Portal）、`/api/health`、`/guacamole`。
4. 配置 TLS：
   - 可使用 Certbot 创建证书并挂载到 `nginx` 容器（更新 `nginx/sites-enabled/default.conf`）。

### 方案 B：使用外部 Guacamole

如已有独立的 Guacamole：

1. 在 `docker-compose.prod.yml` 中注释 `guacamole-postgres`、`guacamole-init`、`guacd`、`guacamole` 服务以及 nginx 中的相关 upstream。
2. `.env` 中 `GUAC_BASE` / `GUAC_PUBLIC_URL` 填写外部地址。
3. 仍然使用 `docker-compose.prod.yml` 启动 `postgres`、`wolverine-backend`、`wolverine-frontend`、`nginx`。

### 方案 C：最小化部署（自行管理反向代理）

若已有外层 Nginx/Traefik，可只运行核心服务：

```bash
docker compose up -d postgres wolverine-backend wolverine-frontend
```

此时需确保：
- 反向代理将 `/api` 转发到 `wolverine-backend:8088`。
- 前端静态资源从 `wolverine-frontend` 导出的 `out` 目录提供。

## 5. 部署后检查

1. **数据库**：`docker exec -it wolverine-postgres psql -U wolverine -d wolverine -c "SELECT count(*) FROM labs;"`
2. **PVE 连通性**：检查后台日志 `docker logs wolverine-backend | grep PVE_API_BASE` 是否有错误。
3. **Guacamole**：访问 `/guacamole` 并使用管理员账号登录，确认新建的连接会写入数据库。
4. **LDAP**：尝试学生/教师账号登录 Portal，检查角色是否正确。

## 6. 维护与升级

| 操作 | 命令 |
| ---- | ---- |
| 查看日志 | `docker-compose -f docker-compose.prod.yml logs -f` |
| 更新代码 | `git pull && docker-compose -f docker-compose.prod.yml build --pull` |
| 滚动重启 | `docker-compose -f docker-compose.prod.yml up -d` |
| 停止服务 | `docker-compose -f docker-compose.prod.yml down` |
| 备份数据库 | `docker exec wolverine-postgres pg_dump -U wolverine wolverine > backup.sql` |

## 7. 常见问题

- **无法获取容器 IP**：确认模板安装了 QEMU Guest Agent，并允许 API token 访问 `/nodes/<node>/lxc/<vmid>/status/current`。
- **Guacamole 登录 401**：确保 `.env` 中的 `GUAC_USERNAME`/`GUAC_PASSWORD` 与 Guacamole 管理员一致。
- **Cookie 不生效**：生产环境需启用 HTTPS，并设置正确的 `COOKIE_DOMAIN`。
- **端口冲突**：若服务器已有 80/443，请修改 `nginx` 端口映射或使用外部反向代理。

更多问题请参考 [故障排查文档](./TROUBLESHOOTING.md)。

