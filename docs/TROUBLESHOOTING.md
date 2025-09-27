# Wolverine 故障排查指南

本文列举运行 Wolverine 时常见问题与处理方法。排查顺序建议：浏览器控制台 → 后端日志 → 外部服务（PVE / LDAP / Guacamole）→ 数据库。

## 1. 登录与会话问题

### 1.1 始终提示 "Invalid credentials"
- 确认 `.env` 中 `LDAP_HOST`、`LDAP_PORT`、`LDAP_BIND_DN`、`LDAP_BIND_PASSWORD` 配置正确。
- 在后端容器中执行：
  ```bash
  docker compose exec wolverine-backend sh -c \
    'ldapsearch -x -H ldap://$LDAP_HOST:$LDAP_PORT -D "$LDAP_BIND_DN" -w "$LDAP_BIND_PASSWORD" -b "$LDAP_BASE_DN" "(uid=testuser)"'
  ```
- 若使用 LDAPS，需导入 CA 证书或将 `LDAP_USE_TLS=false`（仅限测试环境）。

### 1.2 登录后页面仍然跳转回 /login
- 检查浏览器是否写入 `auth_token` Cookie。若没有：
  - 本地开发应确保通过 `http://localhost` 访问；跨域访问会触发 SameSite=Lax 限制。
  - 生产环境需启用 HTTPS 并设置 `COOKIE_DOMAIN` 为顶级域。
- 后端日志若出现 `Using COOKIE_DOMAIN` 说明 Cookie 正常设置，可进一步检查浏览器控制台的网络响应头。

## 2. 实验实例问题

### 2.1 `Start Terminal` 一直显示 "Creating..."
1. 查看后端日志：
   ```bash
   docker compose logs -f wolverine-backend | grep -i lxc
   ```
2. 在 PostgreSQL 中确认是否已写入实例：
   ```sql
   SELECT lab_id, pve_vmid, status, guac_connection_id
   FROM lab_instances
   WHERE user_id = 'USER_UUID';
   ```
3. 若 `status` 长期停留在 `pending`/`booting`：
   - 检查 PVE 是否成功创建容器：`pvesh get /nodes/<node>/lxc`。
   - 确认模板已安装 QEMU Guest Agent，否则无法获取 IP。
4. 如日志出现 "Failed to create LXC instance"，检查 `PVE_TOKEN_ID` 权限及节点存储空间。

### 2.2 Guacamole 516 错误（Tunnel error）
- 说明 `guac_connection_id` 为空或用户未拥有连接权限。
- 执行以下 SQL 检查：
  ```sql
  SELECT lab_id, guac_connection_id FROM lab_instances WHERE user_id = 'USER_UUID';
  ```
  若字段为空，可通过 `/api/lab/:id/reset` 或 `/force-recreate` 重新生成。
- 确认 Guacamole 管理员凭据在 `.env` 中正确，并且后端日志包含 `Token generated`。

### 2.3 重置/重建失败
- `Reset` 接口会调用 `StopVM` → `DeleteVM` → `Clone`。若删除旧容器失败，后台会记录 `Failed to delete old container`。
- 可手动在 PVE 中执行：
  ```bash
  pct stop <VMID>
  pct destroy <VMID>
  ```
- 删除数据库中的旧记录后重新启动：
  ```sql
  DELETE FROM lab_instances WHERE user_id = 'USER_UUID' AND lab_id = 'lab1';
  ```

## 3. Proxmox 相关

### 3.1 API 403/401
- 确认使用的是 `pve` realm 的 API Token，而非 `pam`。
- 为 Token 绑定的角色需包含 `Datastore.Audit`, `VM.Clone`, `VM.Config.Network`, `VM.PowerMgmt` 等权限。

### 3.2 无法设置挂载点
- 由于 PVE API Token 限制，`ConfigureLXCMountPoints` 已被禁用。若需要共享目录，请参考 [ALTERNATIVE_SOLUTION.md](./ALTERNATIVE_SOLUTION.md)。

## 4. Guacamole 相关

### 4.1 管理界面无法登录
- 仓库默认的 `docker-compose.prod.yml` 会初始化一个 PostgreSQL 数据库并启用 `guacadmin/guacadmin`，部署后应立即修改：
  ```bash
  docker exec -it guacamole bash -c 'guacctl set-password guacadmin <new-password>'
  ```
- 使用外部 Guacamole 时，需手动创建 Wolverine 使用的管理员账号。

### 4.2 WebSocket 连接失败
- 检查浏览器 Console 是否有 `token` 参数错误；确认 `/api/guacamole/token` 返回 `connectionID` 而非空值。
- 若通过 Nginx 反向代理，需在配置中启用 WebSocket 转发：
  ```nginx
  proxy_set_header Upgrade $http_upgrade;
  proxy_set_header Connection "upgrade";
  ```

## 5. 数据库与数据一致性

### 5.1 后端重启后实例丢失
- `lab_instances` 表应在创建实例时写入记录。若为空：
  - 检查后端日志中是否出现 `Failed to create lab instance record`。
  - 确认数据库连接串 `DATABASE_URL` 正确，且容器可以访问 PostgreSQL。

### 5.2 重复实例
- 数据表对 `(user_id, lab_id)` 建有唯一约束；若出现重复，大概率是直接在数据库手动插入导致。
- 清理方法：
  ```sql
  DELETE FROM lab_instances a
  USING lab_instances b
  WHERE a.ctid < b.ctid AND a.user_id = b.user_id AND a.lab_id = b.lab_id;
  ```

## 6. 监控建议

- **后端健康检查**：`curl -f http://<host>:8088/health`
- **资源占用**：`docker stats`
- **PVE 任务队列**：`pvesh get /nodes/<node>/tasks`
- **Guacamole 连接数**：登录管理界面查看 `Active Connections`

更多细节可结合 [API 文档](./API.md) 和 [部署指南](./DEPLOYMENT.md) 使用。

