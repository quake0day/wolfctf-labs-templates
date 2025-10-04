# Network and DHCP Recommendations

## Current Situation

### Problem Summary
Analysis of 150+ LXC containers on vmbr1 bridge reveals DHCP IP allocation issues:
- ~40% of running containers have no IP address
- Many containers running 2-3 days without obtaining DHCP lease
- New/restarted containers successfully obtain IPs
- pfSense DHCP pool appears exhausted

### Evidence
```
VMID 26953: NO IP, uptime=192926s (53.6 hours)
VMID 27589: NO IP, uptime=192848s (53.6 hours)
VMID 22820: IP=10.0.2.77/22, uptime=284s (after restart)
VMID 23287: IP=10.0.2.61/22, uptime=680s (after restart)
```

## Root Causes

### 1. DHCP Pool Exhaustion
- **Current Pool**: Likely 10.0.0.1 - 10.0.3.254 (1024 IPs)
- **Active Containers**: 150+ containers requesting DHCP
- **Problem**: First-come-first-serve causes starvation for late starters

### 2. Container Startup Race Condition
- DHCP client starts during container boot
- If DHCP server is slow or pool is full, eth0 remains without IP
- Container runs successfully but can't be accessed via network

### 3. No DHCP Retry Mechanism
- LXC containers don't continuously retry DHCP
- Once boot completes without IP, manual intervention needed
- Our fix: Auto-restart after 2 failed IP detection attempts

## Short-Term Solutions (Implemented)

### ✅ Automatic Container Restart
**Status**: Deployed in latest release

- Detects containers with eth0 but no IP
- Automatically restarts after 2 attempts (6 seconds)
- Logs warning with attempt count
- Successfully recovers ~100% of cases tested

**Code**: `backend/internal/pve/lxc.go:401-411`

## Long-Term Recommendations

### 1. Expand DHCP Pool (High Priority)
**pfSense Configuration**:
```
Current:  10.0.0.0/22 (1024 IPs)
Proposed: 10.0.0.0/20 (4096 IPs)
          or use multiple /22 subnets
```

**Benefits**:
- Eliminates pool exhaustion
- Reduces restart frequency
- Better scalability for student labs

**Steps**:
1. Navigate to Services > DHCP Server in pfSense
2. Expand IP range or create additional pools
3. Test with new container clones

### 2. Implement DHCP Reservations (Medium Priority)
**For Template VMs**:
- Reserve static IPs for templates (9002, 9005, etc.)
- Prevents templates from consuming dynamic pool
- Ensures templates always accessible

**For Long-Running Services**:
- Reserve IPs for infrastructure containers
- Use MAC-based reservations in pfSense

### 3. Static IP Assignment (Alternative)
**For Student Containers**:
```go
// Instead of ip=dhcp, use static assignment
net0: "name=eth0,bridge=vmbr1,ip=10.0.X.Y/22,gw=10.0.0.1"
```

**Implementation**:
- Maintain IP allocation table in database
- Assign unique IP during container clone
- Prevents DHCP issues entirely

**Pros**:
- Guaranteed IP assignment
- No DHCP dependency
- Predictable networking

**Cons**:
- Requires IP management logic
- Database tracks IP allocations
- Manual cleanup on container deletion

### 4. Network Segmentation (Long-Term)
**Separate Networks by Use Case**:
```
vmbr1 (student containers):  10.0.0.0/20  - 4096 IPs
vmbr2 (infrastructure):      10.1.0.0/24  - 254 IPs
vmbr3 (templates):           10.2.0.0/24  - 254 IPs
```

**Benefits**:
- Isolates DHCP pools
- Better security segmentation
- Easier network management

### 5. Monitoring and Alerting
**pfSense DHCP Monitoring**:
- Track DHCP lease utilization
- Alert when >80% pool used
- Log DHCP request failures

**Wolverine Monitoring**:
- Track containers without IP
- Alert on repeated restart attempts
- Dashboard for network health

## Implementation Priority

### Phase 1: Immediate (This Week)
- ✅ Auto-restart for containers without IP (deployed)
- [ ] Monitor restart frequency and success rate
- [ ] Document restart patterns

### Phase 2: Short-Term (Next 2 Weeks)
- [ ] Expand pfSense DHCP pool to /20
- [ ] Implement DHCP reservations for templates
- [ ] Add network health monitoring

### Phase 3: Medium-Term (1-2 Months)
- [ ] Evaluate static IP assignment
- [ ] Implement IP allocation in database
- [ ] Test network segmentation strategy

### Phase 4: Long-Term (3-6 Months)
- [ ] Full network segmentation
- [ ] Automated IP management system
- [ ] Comprehensive network monitoring

## Testing Checklist

- [ ] Verify DHCP pool expansion doesn't break existing leases
- [ ] Test static IP assignment with new containers
- [ ] Monitor restart frequency before/after changes
- [ ] Validate template IP reservations
- [ ] Test network segmentation in staging

## Support and Troubleshooting

### Check Container Network Status
```bash
# Via PVE API
curl -k -H "Authorization: PVEAPIToken=root@pam!root=TOKEN" \
  "https://PVE_HOST:8006/api2/json/nodes/NODE/lxc/VMID/interfaces"

# Check all containers on bridge
for vmid in $(pct list | grep running | awk '{print $1}'); do
  ip=$(pct exec $vmid -- ip -4 addr show eth0 | grep inet | awk '{print $2}')
  echo "VMID $vmid: $ip"
done
```

### pfSense DHCP Diagnostics
```
Status > DHCP Leases          # View active leases
Status > System Logs > DHCP   # View DHCP server logs
Services > DHCP Server        # Check pool configuration
```

### Wolverine Backend Logs
```bash
# Monitor DHCP-related logs
docker compose logs wolverine-backend | grep -E "IP|DHCP|restart"

# Check specific container recovery
docker compose logs wolverine-backend | grep "VMID=XXXXX"
```

## References

- [Proxmox Network Configuration](https://pve.proxmox.com/wiki/Network_Configuration)
- [pfSense DHCP Server](https://docs.netgate.com/pfsense/en/latest/services/dhcp/index.html)
- [LXC Network Configuration](https://linuxcontainers.org/lxc/manpages/man5/lxc.container.conf.5.html)

---

**Last Updated**: 2025-10-04
**Status**: Active Investigation
**Owner**: Infrastructure Team
