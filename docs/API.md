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

### 2.7 Lab Agent（教师）
Lab Agent 端点使用 OpenAI API 帮助教师设计、审查和生成实验资产。所有接口都要求用户为 `faculty` 角色或超级管理员。

- **POST** `/api/lab-agent/brainstorm`
  - **用途**：根据课程上下文生成新的实验计划。
  - **请求体示例**：
    ```json
    {
      "course_name": "CSC 402 Secure Systems",
      "course_level": "Intermediate",
      "student_profile": "Second year CS majors",
      "duration_minutes": 90,
      "learning_objectives": ["Harden SSH", "Automate baseline checks"],
      "skill_focus": ["Linux CLI", "Automation"],
      "tools": ["Debian", "systemd"],
      "constraints": "Must run on shared Proxmox cluster",
      "additional_context": "Align with week 5 security lecture"
    }
    ```
  - **成功 (200)**：返回结构化实验计划，包含 `title`、`summary`、`learning_objectives`、`outline`（数组，含标题、描述、时间、交付物）、`setup_checklist`、`resources`、`assessment_ideas` 等字段。

- **POST** `/api/lab-agent/refine`
  - **用途**：审查现有 Markdown 内容并给出改进建议。
  - **请求体示例**：
    ```json
    {
      "lab_title": "Secure SSH Hardening Lab",
      "existing_content": "## Lab steps...",
      "target_skills": ["SSH", "systemd"],
      "pain_points": ["Students forget to restart services"],
      "student_profile": "Upper division security course",
      "additional_context": "Need stronger assessment coverage"
    }
    ```
  - **成功 (200)**：返回 `summary`、`strengths`、`gaps`、`recommendations`（含优先级）以及 `updated_sections`（建议替换的 Markdown 段落）。

- **POST** `/api/lab-agent/assets`
  - **用途**：生成实验起始代码、自动化测试和评分 Rubric。
  - **请求体示例**：
    ```json
    {
      "lab_title": "SSH Compliance Scanner",
      "language": "Python 3",
      "requirements": ["Parse sshd_config", "Report weak ciphers"],
      "outline": ["Read configuration", "Evaluate policies", "Generate report"],
      "starter_expectations": "Provide CLI skeleton with argparse",
      "assessment_focus": ["Command line flags", "Unit tests", "Code clarity"]
    }
    ```
  - **成功 (200)**：返回 `starter_code`、`solution_sketch`、`test_cases`（命令、期望输出）、`rubric`（评分等级）以及 `additional_notes`。

- **POST** `/api/lab-agent/claude-skills`
  - **用途**：将 CVE 式漏洞描述自动转化为可导入的 Docker 实验模板与教学材料，遵循 Claude Skills 流水线。
  - **请求体示例**：
    ```json
    {
      "cve_id": "CVE-2025-XXXX",
      "vulnerability_summary": "Heap OOB read in js_bigint_to_string1 when radix digits are over-counted.",
      "audience": "应用安全课程教师",
      "target_environment": "Ubuntu 22.04 + QuickJS",
      "learning_goals": ["BigInt 转换流程", "内存越界分析", "PoC 复现"],
      "constraints": "所有脚本需可在无网环境构建",
      "references": ["https://bellard.org/quickjs/Changelog"],
      "additional_notes": "对齐 CSC_TEST_LAB_SETUP.md 的目录规范"
    }
    ```
  - **成功 (200)**：返回 `title`、`summary`、`skill_route`，以及包含 Dockerfile/Compose/startup 脚本的 `docker` 区块、PoC 演示的 `poc`、学生视角的 `lab_guide`、教师验收清单 `teacher_checklist` 与 `student_deliverables` 等字段。

出现 OpenAI 配置错误时将返回 `502` 或 `500`，`error` 字段包含详细原因。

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

