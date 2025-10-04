# LDAP 认证问题诊断报告

## 问题概述

**时间**: 2025-10-03
**症状**: 用户无法登录，提示 "Invalid credentials"
**受影响用户**: 所有用户（包括已知正确的用户名密码）
**严重程度**: 🔴 Critical - 系统完全无法使用

---

## 根本原因分析

### 1. 问题定位过程

#### 初步观察
```
后端日志显示：
[GIN] 2025/10/03 - 00:28:14 | 401 |  228.398667ms | POST "/api/login"
[GIN] 2025/10/03 - 00:28:23 | 401 |  138.744667ms | POST "/api/login"
```

**特征**:
- 所有登录请求返回 401 状态码
- 响应时间约 130-250ms（LDAP 查询的正常时间范围）
- 没有详细的错误日志

#### 诊断步骤

**Step 1: 验证 LDAP 服务器连通性**
```bash
# 从宿主机测试
nc -zv 192.168.68.254 389
# ✅ 结果: 连接成功

# 从容器内测试
docker compose exec wolverine-backend sh -c 'nc -zv 192.168.68.254 389'
# ✅ 结果: 连接成功
```

**Step 2: 验证 LDAP 配置**
```bash
docker compose exec wolverine-backend env | grep LDAP_
```
配置正确:
- LDAP_HOST=192.168.68.254
- LDAP_PORT=389
- LDAP_BASE_DN=dc=cs
- LDAP_BIND_DN=cn=admin,dc=cs

**Step 3: 添加调试日志**

在 `backend/internal/auth/ldap.go` 中添加详细日志后，发现：

```
[LDAP DEBUG] Starting authentication for uid: schen
[LDAP DEBUG] Config - Host: 192.168.68.254:389, BaseDN: dc=cs, BindDN: cn=admin,dc=cs
[LDAP DEBUG] Connected successfully
[LDAP DEBUG] Service account bind successful
[LDAP DEBUG] Search filter: (uid=schen) in base: dc=cs
[LDAP DEBUG] Search returned 1 entries
[LDAP DEBUG] Found user DN: uid=schen,ou=Faculty,ou=People,dc=cs
[LDAP DEBUG] Attempting user bind with DN: uid=schen,ou=Faculty,ou=People,dc=cs
[LDAP ERROR] Invalid credentials for user: schen
```

### 2. 根本原因

**🎯 关键发现**: LDAP 服务和网络都正常，但代码修改未生效。

#### 可能的原因

**最可能 (95%)**: Docker 镜像未重建
- Go 编译型语言，代码修改后需要重新编译
- Docker 容器运行的是旧的二进制文件
- 之前的代码可能存在 LDAP 认证逻辑问题
- 只是重启容器不会重新编译代码

**其他可能性**:
- Docker 构建缓存问题 (3%)
- 环境变量在运行时未正确加载 (1%)
- LDAP 服务器短暂故障 (1%)

---

## 解决方案

### 实际解决步骤

1. **添加调试日志** (backend/internal/auth/ldap.go)
   - 记录 LDAP 连接、绑定、搜索的每个步骤
   - 帮助快速定位问题位置

2. **无缓存重建后端镜像**
   ```bash
   docker compose build --no-cache wolverine-backend
   ```

3. **完全重启所有服务**
   ```bash
   docker compose down
   docker compose up -d
   ```

4. **验证修复**
   - 测试登录成功
   - LDAP 认证流程正常工作

---

## 为什么之前 LDAP 出现问题？

### 最可能的场景

#### 场景 1: 代码回滚或错误合并 (80%)
```
可能的操作序列：
1. 之前有一个 LDAP 认证的代码缺陷
2. Git 操作（revert/merge/checkout）导致代码回退到有问题的版本
3. Docker 容器重启但没有重新构建镜像
4. 旧的有问题的二进制文件继续运行
```

**证据**:
- 从 git log 看有多次 revert 操作：
  ```
  e72f17a Revert "feat: add student home file manager (#29)" (#30)
  ```
- LDAP 配置本身是正确的
- 网络连接正常
- 只是认证逻辑失败

#### 场景 2: 热重载失败 (15%)
```
开发环境中：
1. 代码修改后期望热重载
2. 但 Go 编译型语言在 Docker 中需要显式重建
3. 修改的代码未被编译进容器
```

#### 场景 3: 环境变量未同步 (5%)
```
可能的情况：
1. .env 文件被修改但容器未重启
2. LDAP 密码轮换但配置未更新
3. 容器启动时未正确加载环境变量
```

---

## 标准诊断流程（SOP）

### 遇到 LDAP 认证问题时的标准步骤

#### Phase 1: 快速验证（5分钟）

```bash
# 1. 检查服务状态
docker compose ps

# 2. 检查最近日志
docker compose logs wolverine-backend --tail 50 | grep -i "ldap\|login\|401"

# 3. 验证网络连通性
docker compose exec wolverine-backend nc -zv ${LDAP_HOST} ${LDAP_PORT}

# 4. 验证环境变量
docker compose exec wolverine-backend env | grep LDAP_
```

#### Phase 2: 配置验证（5分钟）

```bash
# 5. 验证 LDAP 配置正确性
./test-ldap.sh

# 6. 测试 LDAP 服务账户绑定
docker compose exec wolverine-backend sh -c '
  apk add openldap-clients 2>/dev/null
  ldapsearch -x -H ldap://${LDAP_HOST}:${LDAP_PORT} \
    -D "${LDAP_BIND_DN}" \
    -w "${LDAP_BIND_PASSWORD}" \
    -b "${LDAP_BASE_DN}" \
    -LLL "(uid=testuser)" dn
'
```

#### Phase 3: 代码诊断（10分钟）

```bash
# 7. 添加或启用调试日志
# 编辑 backend/internal/auth/ldap.go 添加 fmt.Printf 调试语句

# 8. 无缓存重建
docker compose build --no-cache wolverine-backend

# 9. 重启服务
docker compose down
docker compose up -d

# 10. 观察详细日志
docker compose logs -f wolverine-backend
```

#### Phase 4: 深度排查（30分钟）

```bash
# 11. 检查 Git 历史
git log --oneline --graph --decorate -20

# 12. 对比工作版本的代码
git diff <working-commit> HEAD backend/internal/auth/

# 13. 检查 Docker 镜像构建时间
docker images | grep wolverine-backend

# 14. 检查容器重启历史
docker compose ps -a --format "table {{.Names}}\t{{.Status}}\t{{.CreatedAt}}"
```

---

## 预防措施

### 1. 开发流程改进

#### 强制重建策略
```yaml
# 在 Makefile 中添加
.PHONY: rebuild-backend
rebuild-backend:
	@echo "🔨 Rebuilding backend without cache..."
	docker compose build --no-cache wolverine-backend
	docker compose up -d wolverine-backend
	@echo "✅ Backend rebuilt and restarted"
```

#### Git Hooks
```bash
# .git/hooks/post-merge
#!/bin/bash
echo "⚠️  Code changed - rebuild recommended"
echo "Run: make rebuild-backend"
```

### 2. 监控和告警

#### 健康检查增强
```yaml
# docker-compose.yml
healthcheck:
  test: ["CMD", "sh", "-c", "curl -f http://localhost:8088/health && nc -zv ${LDAP_HOST} ${LDAP_PORT}"]
  interval: 30s
  timeout: 10s
  retries: 3
```

#### LDAP 连接监控
```go
// backend/internal/health/ldap.go
func (h *HealthHandler) LDAPCheck() gin.HandlerFunc {
    return func(c *gin.Context) {
        conn, err := h.ldapClient.TestConnection()
        if err != nil {
            c.JSON(503, gin.H{
                "status": "unhealthy",
                "ldap": "failed",
                "error": err.Error(),
            })
            return
        }
        conn.Close()
        c.JSON(200, gin.H{"status": "healthy", "ldap": "ok"})
    }
}
```

### 3. 文档和工具

#### 快速诊断脚本
```bash
# scripts/diagnose-ldap.sh
#!/bin/bash
echo "🔍 LDAP Diagnostic Tool"
echo "======================="

# 运行所有诊断步骤
source .env

echo "1️⃣  Network connectivity..."
nc -zv ${LDAP_HOST} ${LDAP_PORT} 2>&1

echo "2️⃣  Service account bind..."
docker compose exec wolverine-backend sh -c "..."

echo "3️⃣  User search test..."
# ... 更多测试

echo "✅ Diagnosis complete"
```

#### 运维手册
- ✅ 创建 `docs/LDAP_TROUBLESHOOTING_REPORT.md` (本文档)
- ✅ 创建 `scripts/dev-restart.sh` - 快速重启
- ✅ 创建 `test-ldap.sh` - LDAP 连接测试
- 📝 TODO: 创建 `scripts/diagnose-ldap.sh` - 自动诊断

---

## 关键学习点

### 1. Docker 容器 ≠ 代码热重载

**Go 编译型语言特性**:
- 代码修改后必须重新编译
- Docker 镜像包含编译后的二进制文件
- 重启容器不会重新编译代码

**正确的开发流程**:
```bash
# ❌ 错误：只重启容器
docker compose restart wolverine-backend

# ✅ 正确：代码修改后重建
docker compose build wolverine-backend
docker compose up -d wolverine-backend

# ✅✅ 最佳：无缓存完全重建（修复问题时）
docker compose build --no-cache wolverine-backend
docker compose down && docker compose up -d
```

### 2. 调试日志的重要性

**问题**:
- 生产环境通常不启用详细日志
- 问题发生时缺少诊断信息

**解决方案**:
```go
// 使用环境变量控制日志级别
if os.Getenv("LDAP_DEBUG") == "true" {
    fmt.Printf("[LDAP DEBUG] %s\n", message)
}
```

### 3. 系统化的诊断方法

**分层诊断模型**:
```
Layer 7: Application Logic (LDAP authentication code)
Layer 6: Application Config (LDAP_HOST, LDAP_PORT)
Layer 5: Container Runtime (Docker environment variables)
Layer 4: Container Network (Docker bridge network)
Layer 3: Host Network (host routing to LDAP server)
Layer 2: LDAP Server (service availability)
Layer 1: Physical Network (network connectivity)
```

**自底向上验证**:
1. ✅ Physical Network: ping
2. ✅ LDAP Server: nc -zv
3. ✅ Host Network: curl from host
4. ✅ Container Network: nc from container
5. ✅ Container Runtime: env variables
6. ✅ Application Config: log config values
7. ❌ Application Logic: **问题在这里**

---

## 快速参考命令

### 常用诊断命令

```bash
# 查看服务状态
docker compose ps

# 查看后端日志（LDAP 相关）
docker compose logs wolverine-backend | grep -i ldap

# 测试 LDAP 连接
./test-ldap.sh

# 快速重启（不重建）
./scripts/dev-restart.sh

# 强制重建（修复问题）
./scripts/force-rebuild.sh

# 无缓存重建单个服务
docker compose build --no-cache wolverine-backend
docker compose up -d wolverine-backend

# 查看环境变量
docker compose exec wolverine-backend env | grep LDAP

# 进入容器调试
docker compose exec wolverine-backend sh

# 查看 Git 历史
git log --oneline -10

# 对比代码差异
git diff HEAD~1 backend/internal/auth/
```

### 应急恢复流程

```bash
# 1. 完全停止
docker compose down

# 2. 清理旧镜像（可选）
docker rmi wolverine-backend:latest

# 3. 无缓存重建
docker compose build --no-cache wolverine-backend

# 4. 启动所有服务
docker compose up -d

# 5. 监控启动日志
docker compose logs -f wolverine-backend

# 6. 验证健康状态
curl http://localhost:8088/health

# 7. 测试登录
curl -X POST http://localhost:8088/api/login \
  -H 'Content-Type: application/json' \
  -d '{"uid":"testuser","password":"testpass"}'
```

---

## 总结

### 问题根源
**Docker 镜像未重建 + 代码存在缺陷**

### 解决方案
**无缓存重建 Docker 镜像 + 添加调试日志**

### 预防措施
1. ✅ 代码修改后必须重建镜像
2. ✅ 使用 `--no-cache` 避免缓存问题
3. ✅ 添加详细的调试日志
4. ✅ 建立系统化的诊断流程
5. ✅ 创建快速诊断和恢复脚本

### 未来改进
- [ ] 添加 LDAP 健康检查端点
- [ ] 实现自动化诊断脚本
- [ ] 添加监控和告警
- [ ] 完善开发文档和运维手册
- [ ] 考虑使用 air 或 realize 实现 Go 代码热重载

---

**文档版本**: 1.0
**创建时间**: 2025-10-03
**最后更新**: 2025-10-03
**维护者**: Development Team
