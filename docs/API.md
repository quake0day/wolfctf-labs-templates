# Wolverine API 参考

Wolverine 后端提供一组基于 REST 的 JSON 接口。所有业务接口均挂载在 `/api` 下，使用 `auth_token` HTTP-only Cookie 进行会话管理。

- 默认开发基地址：`http://localhost:8088`
- 生产部署推荐通过反向代理暴露：`https://<domain>/api`
- 所有请求与响应均为 `application/json; charset=utf-8`

## 1. 鉴权与会话

### 1.1 登录
- **POST** `/api/login`
- **请求体**：
  ```json
  { "uid": "student1", "password": "ldap_password" }
  ```
- **成功响应 (200)**：
  ```json
  {
    "id": "8f5c...",
    "uid": "student1",
    "display_name": "Student One",
    "role": "student"
  }
  ```
  后端会在响应头中设置 `auth_token` Cookie（有效期 24h，SameSite=Lax）。
- **失败响应 (401)**：`{"error": "Invalid credentials"}`

### 1.2 登出
- **POST** `/api/logout`
- 清空 `auth_token` Cookie，返回 `{"success": true}`。

### 1.3 获取当前用户
- **GET** `/api/user`
- **响应 (200)**：
  ```json
  {
    "id": "8f5c...",
    "uid": "student1",
    "display_name": "Student One",
    "role": "student"
  }
  ```
  若 Cookie 失效则返回 401。

## 2. 实验目录 (Labs)

所有 `labs` 接口都要求登录用户。教师角色（`role = "faculty"`）才允许写操作。

### 2.1 列出所有实验
- **GET** `/api/labs`
- **响应 (200)**：数组，元素示例：
  ```json
  {
    "id": "lab1",
    "title": "Lab 1: Introduction to Linux",
    "description": "Basic Linux commands",
    "content": "# Lab 1...",
    "template_id": 9002,
    "hidden": false,
    "created_by": "00000000-0000-0000-0000-000000000000",
    "updated_by": "00000000-0000-0000-0000-000000000000",
    "created_at": "2024-01-01T00:00:00Z",
    "updated_at": "2024-01-01T00:00:00Z"
  }
  ```
  学生会在前端过滤 `hidden = true` 的实验。

### 2.2 获取单个实验
- **GET** `/api/labs/:id`
- **响应 (200)**：同上。
- **错误 (404)**：`{"error": "Lab not found"}`

### 2.3 创建实验（教师）
- **POST** `/api/labs`
- **请求体**：
  ```json
  {
    "id": "lab5",
    "title": "New Lab",
    "description": "Optional intro",
    "content": "# Markdown...",
    "template_id": 9002,
    "hidden": false
  }
  ```
- **成功 (201)**：`{"message": "Lab created successfully", "lab_id": "lab5"}`
- **冲突 (409)**：`{"error": "Lab with this ID already exists"}`

### 2.4 更新实验（教师）
- **PUT** `/api/labs/:id`
- **请求体**：与创建相同字段。
- **成功 (200)**：`{"message": "Lab updated successfully", "lab_id": "lab5"}`

### 2.5 删除实验（教师）
- **DELETE** `/api/labs/:id`
- **成功 (200)**：`{"message": "Lab deleted successfully"}`

### 2.6 切换可见性（教师）
- **PATCH** `/api/labs/:id`
- **请求体**：`{"hidden": true}`
- **成功 (200)**：`{"message": "Lab visibility updated"}`

## 3. 实验实例 (LXC)

实例接口有两组：历史遗留的 `/api/lab/:labID/*` 以及新的 `/api/lxc/:id/*`（两者当前共用相同的底层逻辑）。所有接口都要求登录用户。

### 3.1 创建或获取实例
- **POST** `/api/lab/:labID/ensure-instance`
- **请求体**：`{"password": "ldap_password"}`（用于后续生成 Guacamole token，可为空字符串）
- **响应**：
  - **200**：已有实例且可用。
    ```json
    {
      "connection_uuid": "8c1f...",
      "connection_id": "135",
      "vmid": 20031,
      "ip_addr": "10.0.0.42",
      "status": "running"
    }
    ```
  - **202**：实例正在创建或启动中（继续调用 `/status` 轮询）。
    ```json
    {
      "connection_uuid": "8c1f...",
      "status": "pending"
    }
    ```
  - **500**：外部服务错误，例如 `{"error": "Failed to create LXC instance: ..."}`。

> `/api/lxc/:id/ensure-instance` 提供相同语义，但返回字段命名为 `instance_id` 与 `guac_connection_id`，便于调试。

### 3.2 查询实例状态
- **GET** `/api/lab/:labID/status`
- **响应 (200)**：
  ```json
  {
    "status": "running",
    "connection_uuid": "8c1f...",
    "connection_id": "135",
    "vmid": 20031,
    "ip_addr": "10.0.0.42",
    "last_active_at": "2024-01-10T02:15:00Z"
  }
  ```
- **404**：`{"error": "Instance not found"}`

对应的 `/api/lxc/:id/status` 会返回 `{"status": "running", "instance_id": 20031, ...}`。

### 3.3 停止实例
- **POST** `/api/lab/:labID/stop`
- 触发后台异步调用 `pveClient.StopVM`，立即返回 `{"message": "Instance stopping"}`。

### 3.4 删除实例
- **DELETE** `/api/lab/:labID/instance`
- 仅删除数据库记录，返回 `{"message": "Instance deleted"}`。**不会自动删除 PVE 容器**。

### 3.5 重置实例
- **POST** `/api/lab/:labID/reset`
- 可选请求体：`{"password": "ldap_password"}`。
- 后端会停止并删除原容器，再按实验模板重新创建，响应格式与 `ensure-instance` 相同。若处理耗时，可能先返回 202 并建议前端轮询状态。

### 3.6 强制重建实例
- **POST** `/api/lab/:labID/force-recreate`
- **POST** `/api/lxc/:id/force-recreate`
- 删除旧容器（即使出现错误也会继续），随后创建新实例并返回 200。

### 3.7 删除 LXC 实例（新接口）
- **DELETE** `/api/lxc/:id/instance`
- 仅清理数据库记录与内存缓存，返回 `{"message": "LXC instance deleted"}`。

## 4. Guacamole 令牌

- **POST** `/api/guacamole/token`
- **请求体**：
  ```json
  {
    "connectionUUID": "8c1f...",
    "password": "ldap_password"
  }
  ```
- **响应 (200)**：
  ```json
  {
    "token": "c2Vzc2lvbi0...",
    "dataSource": "postgresql",
    "connectionID": "135"
  }
  ```
- **错误 (404)**：`{"error": "Failed to find connection"}` 或 `{"error": "Failed to generate authentication token"}`。

> 返回的 `token`、`dataSource` 与 `connectionID` 需要作为查询参数连接 Guacamole WebSocket：`wss://<GUAC>/websocket-tunnel?token=...&GUAC_DATA_SOURCE=...&GUAC_ID=...`

## 5. 健康检查

- **GET** `/health`
  ```json
  { "status": "healthy", "time": 1704873600 }
  ```

## 6. 错误格式与状态码

统一错误响应结构：
```json
{ "error": "描述信息", "details": "可选的补充说明" }
```

常见状态码：

| 状态码 | 场景 |
| ------ | ---- |
| 200 | 成功处理请求 |
| 201 | 创建资源成功（如 `POST /api/labs`） |
| 202 | 正在异步创建或启动实例，需要轮询 |
| 400 | 请求体缺失或格式错误 |
| 401 | 未登录或 Cookie 失效 |
| 403 | 当前角色无权限（非教师访问写操作） |
| 404 | 资源不存在（实验、实例、连接等） |
| 409 | 冲突（实验 ID 已存在） |
| 500 | 外部服务或数据库异常 |

## 7. 状态字段说明

| 字段 | 说明 |
| ---- | ---- |
| `status` | 实例状态，常见值：`pending`、`creating`、`booting`、`running`、`stopped`、`error` |
| `connection_uuid` | Guacamole 连接的 UUID，内部追踪使用 |
| `connection_id` / `guac_connection_id` | Guacamole 连接 ID（字符串，连接 WebSocket 时需要） |
| `vmid` / `instance_id` | Proxmox LXC 容器 ID |
| `ip_addr` / `ip_address` | 容器 IP（可能为空，表示尚未获取） |
| `last_active_at` | 最近一次通过 `/status` 更新的时间戳 |

## 8. 角色判定逻辑

- 后端通过 `LDAP_STUDENT_DN` 与 `LDAP_FACULTY_DN` 判断用户角色，登录成功后写入 `users.role`。
- 教师角色可访问 `/labs/manage` UI，对应的写接口会检查 `role == "faculty"`。

如需扩展角色或新增接口，请同步更新本文档。

