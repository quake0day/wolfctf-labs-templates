# DHCP扩展快速参考

## 一句话总结
将pfSense DHCP从 `/22` (1k IPs) 扩展到 `/18` (16k IPs) 以支持10,000+容器

## 关键配置参数

```
网络:      10.0.0.0/18
子网掩码:  255.255.192.0
网关:      10.0.0.1
DHCP范围:  10.0.1.1 - 10.0.63.254
可用IP:    16,382 个
```

## pfSense 配置命令行

### 方法1: Web界面（推荐）
```
1. Interfaces > [vmbr1] > 设置 10.0.0.1/18
2. Services > DHCP Server > [vmbr1]
   - Range: 10.0.1.1 to 10.0.63.254
3. Save & Apply
```

### 方法2: 命令行（高级）
```bash
# SSH到pfSense
pfSsh.php playback enableallowallwan
pfSsh.php playback changepassword admin newpassword

# 编辑配置（需要从XML备份修改后还原）
```

## Proxmox配置（如适用）

```bash
# 编辑网络配置
nano /etc/network/interfaces

# 修改vmbr1
auto vmbr1
iface vmbr1 inet static
    address 10.0.0.2/18
    bridge-ports none
    bridge-stp off
    bridge-fd 0

# 重启网络
systemctl restart networking
```

## 验证脚本

```bash
# 测试新容器获取IP
pct clone 9002 99999 --hostname test-dhcp
pct start 99999
pct exec 99999 -- ip addr show eth0

# 清理测试容器
pct stop 99999 && pct destroy 99999
```

## 检查DHCP状态

```bash
# pfSense查看租约
cat /var/dhcpd/var/db/dhcpd.leases | grep "lease 10.0" | wc -l

# Proxmox查看所有容器IP
for v in $(pct list | awk 'NR>1 {print $1}'); do
  echo -n "VMID $v: "
  pct exec $v -- ip -4 -br addr show eth0 2>/dev/null | awk '{print $3}' || echo "NO IP"
done
```

## 故障排查

| 问题 | 快速修复 |
|------|---------|
| 容器无IP | `pct reboot VMID` |
| DHCP冲突 | pfSense: Status > DHCP Leases > Delete All |
| 无法上网 | 检查: Firewall > Rules > 允许10.0.0.0/18 |
| 租约满 | 扩展范围或清理旧租约 |

## 回滚

```bash
# pfSense
Diagnostics > Backup & Restore > 上传备份XML

# Proxmox
# 恢复 /etc/network/interfaces 到 10.0.1.1/22
systemctl restart networking
```

## 扩展规模对照表

| CIDR | 子网掩码 | 可用IP | 适合容器数 |
|------|---------|--------|-----------|
| /22 | 255.255.252.0 | 1,022 | ~1,000 |
| /21 | 255.255.248.0 | 2,046 | ~2,000 |
| /20 | 255.255.240.0 | 4,094 | ~4,000 |
| /19 | 255.255.224.0 | 8,190 | ~8,000 |
| /18 | 255.255.192.0 | 16,382 | ~16,000 ✅ |
| /17 | 255.255.128.0 | 32,766 | ~32,000 |

## 详细文档

- [完整配置指南](./PFSENSE_DHCP_EXPANSION.md)
- [网络建议](./NETWORK_RECOMMENDATIONS.md)

---
**最后更新**: 2025-10-04
**状态**: 生产就绪
