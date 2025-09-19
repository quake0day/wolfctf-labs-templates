# Proxmox VE 模板准备指南

本指南说明如何在 Proxmox VE 上为 Wolverine 准备可克隆的 LXC 模板。由于当前实现受到 API Token 权限限制，模板配置的重点是保证网络、Guest Agent 与基础用户环境，挂载点与 Hookscript 需由管理员手动管理。

## 1. 基础要求

- Proxmox VE 7.x 及以上版本
- 模板 ID：推荐使用 `9002`（与 `.env` 默认值一致，可自定义）
- 模板类型：Debian/Ubuntu LXC，包含 openssh-server、sudo
- 已安装 QEMU Guest Agent (`apt install qemu-guest-agent`)
- 网络接口配置为 DHCP，确保克隆后自动获取 IP

## 2. 创建模板

1. 在 PVE Web UI 中创建新的 LXC 容器（例如 `9002`）：
   - 选择想要的发行版模板
   - 设置 Root 密码与 SSH 公钥（可选）
   - 勾选 "启动时运行 QEMU guest agent"
   - CPU/内存可根据课程需求调整（如 2 vCPU / 2GB RAM）
2. 登录容器并执行：
   ```bash
   apt update && apt upgrade -y
   apt install qemu-guest-agent sudo vim curl git -y
   systemctl enable qemu-guest-agent
   ```
3. 创建学生账号（与 `.env` 中 `LAB_USERNAME` 保持一致）：
   ```bash
   adduser student
   usermod -aG sudo student
   ```
4. 关闭容器并转换为模板：
   ```bash
   pct stop 9002
   pct template 9002
   ```

## 3. 挂载点与 Hookscript（可选）

> 当前 Wolverine 后端由于使用 API Token 克隆容器，无法在克隆后自动配置 `mp0/mp1` 或写入 `description`。若需要共享目录，请由 PVE 管理员以 `root@pam` 身份手动配置。

- **手动挂载**（模板模式下）：
  ```bash
  # 在模板上添加示例挂载（仅当使用全克隆且拥有 root@pam 权限时）
  pct set 9002 -mp0 /edu/courses,mp=/mnt/course,ro=1
  pct set 9002 -mp1 /edu/students,mp=/mnt/students
  ```
- **Hookscript**：若要根据学生 ID 创建目录，可编写脚本并在克隆完成后手动执行 `pct set <vmid> -hookscript ...`。注意该操作无法通过 API Token 完成。

## 4. 模板维护建议

- 定期更新模板系统补丁，并重新执行 `pct template` 生成最新版本。
- 在模板中保留 `/home/student` 的基础目录结构，避免克隆后缺失必要文件。
- 使用 `pct config <vmid>` 验证模板配置，记录 CPU/内存/磁盘等参数以便排障。
- 若需要多个课程模板，可在 `labs.template_id` 中为不同实验指定不同的模板 ID。

## 5. 故障排查

| 现象 | 排查步骤 |
| ---- | ---- |
| 克隆后容器无 IP | 确认模板已安装 QEMU Guest Agent，并在 PVE 中启用；检查 DHCP 服务是否可用。 |
| SSH 登录失败 | 确保模板中存在 `student` 账号，密码与 `.env` 中的 `LAB_PASSWORD` 一致；或使用 Cloud-Init 注入密钥。 |
| 克隆失败 (403/401) | 检查 API Token 权限是否包含 `VM.Clone`，以及模板所在存储是否允许克隆。 |

> 关于文件共享与挂载的替代方案，请参见 [ALTERNATIVE_SOLUTION.md](./ALTERNATIVE_SOLUTION.md)。

