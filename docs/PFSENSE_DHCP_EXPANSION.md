# pfSense DHCP Pool Expansion Guide

支持10,000+个LXC容器的网络配置方案

## 当前配置 vs 推荐配置

| 项目 | 当前 | 推荐 |
|------|------|------|
| CIDR | 10.0.1.1/22 | 10.0.0.0/18 |
| 子网掩码 | 255.255.252.0 | 255.255.192.0 |
| 可用IP数 | 1,022 | 16,382 |
| IP范围 | 10.0.0.1 - 10.0.3.254 | 10.0.0.1 - 10.0.63.254 |
| 支持容器数 | ~1,000 | ~16,000 |

## 推荐方案：10.0.0.0/18

### 优势
- ✅ 支持 16,382 个IP地址
- ✅ 充分满足10,000容器需求，有60%余量
- ✅ 单一子网，简化管理
- ✅ 无需复杂路由配置
- ✅ 向下兼容现有容器

### 网络参数
```
网络地址:    10.0.0.0
子网掩码:    255.255.192.0 (/18)
网关:        10.0.0.1
广播地址:    10.0.63.255
第一个可用IP: 10.0.0.1
最后可用IP:   10.0.63.254
```

## pfSense 配置步骤

### 步骤 1: 备份当前配置
```
Diagnostics > Backup & Restore
- 下载当前配置XML文件
- 保存到安全位置
```

### 步骤 2: 修改接口配置

1. **导航到接口配置**
   ```
   Interfaces > [vmbr1对应的接口，如LAN/OPT1]
   ```

2. **更新接口IP地址**
   ```
   IPv4 Address: 10.0.0.1
   Subnet Mask:  18 (255.255.192.0)
   ```

3. **保存并应用**
   - 点击 "Save"
   - 点击 "Apply Changes"

### 步骤 3: 配置DHCP服务器

1. **导航到DHCP服务器配置**
   ```
   Services > DHCP Server > [vmbr1接口]
   ```

2. **启用DHCP服务器**
   ```
   ☑ Enable DHCP server on [interface] interface
   ```

3. **配置DHCP范围**
   ```
   Subnet:           10.0.0.0
   Subnet Mask:      255.255.192.0
   Available Range:  10.0.0.2 - 10.0.63.254

   Range:
     From: 10.0.1.1      (保留10.0.0.1-10.0.0.255给基础设施)
     To:   10.0.63.254
   ```

4. **可选: DNS服务器**
   ```
   DNS Servers: [你的DNS服务器IP]
   例如: 8.8.8.8, 8.8.4.4
   ```

5. **可选: 网关**
   ```
   Gateway: 10.0.0.1 (通常自动填充)
   ```

6. **高级选项（推荐）**
   ```
   Default Lease Time: 7200 (2小时)
   Maximum Lease Time: 86400 (24小时)

   Enable:
   ☑ Deny unknown clients (可选，如果只允许已知MAC)
   ```

### 步骤 4: 配置静态映射（可选）

为基础设施和模板预留IP：

```
Static DHCP Mappings:

MAC Address: BC:24:11:7C:1A:1F
IP Address:  10.0.0.10
Hostname:    template-9002
Description: LXC Template 9002

MAC Address: [其他模板MAC]
IP Address:  10.0.0.11
Hostname:    template-9005
Description: LXC Template 9005
```

### 步骤 5: 应用配置

1. **保存配置**
   ```
   点击 "Save" 按钮
   ```

2. **重启DHCP服务**
   ```
   Status > Services
   找到 "dhcpd" 服务
   点击 重启图标
   ```

## Proxmox 配置调整

### 更新网桥IP（如果Proxmox直接管理网桥）

如果vmbr1是在Proxmox上配置的：

1. **编辑网络配置**
   ```bash
   nano /etc/network/interfaces
   ```

2. **更新vmbr1配置**
   ```
   auto vmbr1
   iface vmbr1 inet static
       address 10.0.0.2/18
       bridge-ports none
       bridge-stp off
       bridge-fd 0
   ```

3. **重启网络或重启节点**
   ```bash
   systemctl restart networking
   # 或
   reboot
   ```

## 验证配置

### 1. 验证pfSense DHCP池

```bash
# 在pfSense控制台或SSH
# 查看DHCP租约
Status > DHCP Leases

# 命令行查看
cat /var/dhcpd/var/db/dhcpd.leases
```

### 2. 测试新容器

```bash
# 在Proxmox
# 克隆一个新容器
pct clone 9002 99999 --hostname test-dhcp

# 启动容器
pct start 99999

# 检查是否获得IP
pct exec 99999 -- ip addr show eth0
```

### 3. 验证现有容器

现有容器需要：
- 重启以获取新DHCP租约
- 或等待当前租约过期后自动续约

```bash
# 手动触发DHCP续约（在容器内）
dhclient -r eth0
dhclient eth0
```

## 迁移计划

### 阶段 1: 测试（1-2小时）
1. 在测试环境验证配置
2. 克隆几个容器测试DHCP
3. 确认IP正确分配

### 阶段 2: 实施（维护窗口）
1. 通知用户即将维护
2. 备份pfSense配置
3. 执行接口和DHCP配置变更
4. 重启DHCP服务

### 阶段 3: 验证（1-2小时）
1. 验证新容器获得正确IP
2. 监控DHCP租约分配
3. 检查现有容器连接性

### 阶段 4: 清理（可选）
1. 重启长期无IP的容器
2. 监控日志确认无错误
3. 更新文档和监控阈值

## 潜在问题和解决方案

### 问题 1: 现有容器无法获取新IP
**症状**: 容器保持旧IP或无IP

**解决方案**:
```bash
# 方法1: 重启容器
pct reboot VMID

# 方法2: 在容器内手动续约
pct exec VMID -- dhclient -r eth0
pct exec VMID -- dhclient eth0

# 方法3: 使用Wolverine自动修复
# 系统会在2次检测后自动重启容器
```

### 问题 2: pfSense路由问题
**症状**: 新IP范围无法访问外网

**解决方案**:
```
1. 检查防火墙规则
   Firewall > Rules > [vmbr1接口]
   确保允许10.0.0.0/18到任何目标

2. 检查NAT配置
   Firewall > NAT > Outbound
   确保包含新子网
```

### 问题 3: IP冲突
**症状**: 设备报告IP冲突

**解决方案**:
```
1. 清空旧DHCP租约
   Status > DHCP Leases > Delete All

2. 重启DHCP服务
   Status > Services > dhcpd > Restart
```

## 监控建议

### DHCP池使用率监控

```bash
# pfSense Shell脚本监控DHCP使用率
#!/bin/sh
TOTAL_IPS=16382
LEASES=$(wc -l < /var/dhcpd/var/db/dhcpd.leases | awk '{print $1}')
USAGE=$(echo "scale=2; $LEASES / $TOTAL_IPS * 100" | bc)

echo "DHCP Pool Usage: $LEASES / $TOTAL_IPS ($USAGE%)"

if [ $(echo "$USAGE > 80" | bc) -eq 1 ]; then
    echo "WARNING: DHCP pool usage above 80%"
fi
```

### Wolverine监控集成

在Wolverine后端添加监控指标：
```go
// 建议添加到监控
- containers_total
- containers_without_ip
- containers_restart_attempts
- dhcp_pool_utilization (需要从pfSense API获取)
```

## 回滚计划

如果新配置出现问题：

1. **立即回滚pfSense**
   ```
   Diagnostics > Backup & Restore
   - 上传之前的备份XML
   - 重启pfSense
   ```

2. **恢复Proxmox网桥**
   ```bash
   # 恢复到旧配置
   auto vmbr1
   iface vmbr1 inet static
       address 10.0.1.1/22

   systemctl restart networking
   ```

3. **通知用户并监控**

## 参考资料

- [pfSense DHCP Server Documentation](https://docs.netgate.com/pfsense/en/latest/services/dhcp/index.html)
- [CIDR Calculator](https://www.subnet-calculator.com/cidr.php)
- [RFC 1918 - Private Address Space](https://tools.ietf.org/html/rfc1918)

---

**创建时间**: 2025-10-04
**适用版本**: pfSense 2.6+
**风险等级**: 中等（需要维护窗口）
**预计停机时间**: 15-30分钟
