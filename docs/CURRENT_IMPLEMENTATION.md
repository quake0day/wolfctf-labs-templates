# 当前 LXC 实现状态

本文件描述 Wolverine 在 2024 年 12 月的 LXC 实验实例实现情况，便于后续维护人员快速了解现状与限制。

## 1. 已实现功能

1. **容器克隆与启动**
   - `services.LabLXCService.CreateLXCInstance` 使用 Proxmox API 从模板 (`PVE_LXC_TEMPLATE_ID`, 默认 9002) 创建链接克隆。
   - 自动尝试 10 个不同的 VMID（基于时间戳），避免冲突。
   - 克隆后立即调用 `StartLXC` 并轮询 `GetLXCIPAddress`（最多 60 秒）获取 IP。

2. **Guacamole 集成**
   - 对于每个实例创建/更新 SSH 连接，名称格式 `Lab <id> - <studentID> - VM<vmid>`。
   - 记录 `guac_connection_uuid` 与 `guac_connection_id`，前端使用后者建立 WebSocket。
   - 通过 `/api/guacamole/token` 使用学生 LDAP 密码申请令牌。

3. **数据库持久化**
   - 实例写入 `lab_instances` 表；服务启动时调用 `loadActiveInstances` 恢复内存缓存。
   - `CleanupInactiveLXCInstances` 会定期清理长时间不活跃的实例并释放缓存。

4. **前端功能**
   - 学生可在 `/labs/:id` 查看 Markdown 指引并启动终端。
   - 教师可在 `/labs/manage` 编辑实验、修改模板 ID、隐藏实验、删除实验。

## 2. 未实现/被禁用的能力

| 功能 | 状态 | 原因 |
| ---- | ---- | ---- |
| LXC 挂载点 (mp0/mp1) | ❌ | PVE API Token 无法配置 bind mount，仅 `root@pam` 可用。 |
| 容器描述写入 `LDAP_ID` | ❌ | 调用 `pct set` 设置 description 会返回 501，代码已注释。 |
| Hookscript 自动映射主机目录 | ❌ | 依赖上游两个能力，当前模板无法动态挂载。 |
| 直接执行 LXC 命令 (`pct exec`) | ❌ | API 返回 501，改为通过接口获取网络信息。 |
| 实例自动删除 | ⚠️ | 默认仅停止空闲容器，不会删除数据库记录和 Guacamole 连接。 |

> 若业务需要挂载课程目录，可参考 [ALTERNATIVE_SOLUTION.md](./ALTERNATIVE_SOLUTION.md) 采取 NFS/SSH 等替代方案。

## 3. 关键配置与默认值

| 项目 | 默认值 | 说明 |
| ---- | ---- | ---- |
| `PVE_LXC_TEMPLATE_ID` | `9002` | 容器模板 ID，可在实验定义中覆盖。 |
| `LAB_USERNAME` / `LAB_PASSWORD` | `student` / `Lab@12345` | 创建 Guacamole 连接时使用。 |
| `EDU_*` | `/edu/...` | 预留挂载路径，当前未使用。 |
| `CleanupInactiveLXCInstances` | 2 小时阈值 | 每 30 分钟执行一次，停止空闲实例。 |

## 4. 后续改进方向

1. **文件共享策略**：确定使用 NFS、对象存储或其他方式向学生提供课程资料，并在容器中自动挂载。
2. **实例同步**：实现 PVE 与数据库的定期对账，清理孤儿连接与容器。
3. **权限细化**：根据业务需要扩展 `faculty` / `admin` 角色，使教师可查看学生实例列表。
4. **指标与监控**：记录实例创建耗时、Guacamole 连接失败率，纳入运维告警。

如需修改核心逻辑，请同步更新本文档与 [FINAL_IMPLEMENTATION_STATUS.md](./FINAL_IMPLEMENTATION_STATUS.md)。

