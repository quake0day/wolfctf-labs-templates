# Development Notes and Best Practices

## Critical Implementation Details

This document contains important implementation notes that developers must understand before modifying the codebase.

## 🔴 Critical: Instance Management

### One Instance Per User Per Lab Rule

**IMPORTANT**: The system is designed to ensure each user has exactly ONE LXC container instance per lab.

#### Implementation Details:
1. **Double-Check Mechanism**: 
   - Handler level: `EnsureLXCInstance` checks for existing instance first
   - Service level: `CreateLXCInstance` has additional checks to prevent race conditions
   - Both memory cache and database are checked

2. **Race Condition Prevention**:
   ```go
   // In CreateLXCInstance
   s.mu.Lock()
   defer s.mu.Unlock()
   
   // Check memory cache
   if existingInstance, exists := s.instances[instanceKey]; exists {
       return existingInstance, nil
   }
   
   // Check database
   existingInstance, err := s.db.GetLabInstance(ctx, userID, labID)
   if err == nil && existingInstance != nil {
       s.instances[instanceKey] = existingInstance
       return existingInstance, nil
   }
   ```

3. **Docker Restart Resilience**:
   - Instances are stored in PostgreSQL with persistent volumes
   - On service restart, instances are loaded from database on-demand
   - Memory cache is rebuilt as instances are accessed

### Guacamole Connection Management

**CRITICAL**: Always distinguish between Connection ID and UUID:

- `GuacConnectionID`: Numeric string ID used by Guacamole (e.g., "98", "99")
- `GuacConnectionUUID`: Internal UUID for tracking

**Common Mistake to Avoid**:
```go
// WRONG - Will cause 516 error
response["guac_connection_id"] = instance.GuacConnectionUUID.String()

// CORRECT
response["guac_connection_id"] = instance.GuacConnectionID
```

**File transfer**: SSH 连接默认开启 Guacamole 的 SFTP 面板，学生可在浏览器侧边栏上传/下载文件。目录模板由 `GUAC_SFTP_ROOT_TEMPLATE` 控制（默认 `/home/%u`），若课程需要共享 `/srv/course/<lab>` 等路径，可在环境变量中替换 `%u` 或指定绝对路径。

### Instance Validation

Before returning an existing instance, **ALWAYS** check if it has a valid Guacamole connection:

```go
if existingInstance.GuacConnectionID == "" {
    // Instance exists but missing Guacamole connection
    // Need to recreate or repair the instance
}
```

## 🟡 Important: Database Operations

### Transaction Management

1. **Use Transactions for Multi-Table Operations**:
   ```go
   tx, err := db.BeginTx(ctx, nil)
   if err != nil {
       return err
   }
   defer tx.Rollback()
   
   // Perform operations
   
   return tx.Commit()
   ```

2. **Context Usage**:
   - Always pass context for database operations
   - Use `context.WithTimeout` for long-running queries

### Connection Pooling

The database uses pgx v5 with connection pooling:
- Max connections: 25
- Min connections: 5
- Max connection lifetime: 1 hour
- Max connection idle time: 30 minutes

## 🟠 Frontend Integration

### Guacamole Terminal Connection Flow

1. **Get Instance**: Call `/api/lab/{labId}/ensure-instance`
2. **Get Token**: Call `/api/guacamole/token` with connection info
3. **Create Tunnel**: Connect to WebSocket with proper parameters

**Critical Parameters**:
```javascript
const tunnelPath = `/guacamole/websocket-tunnel?` +
  `token=${encodeURIComponent(tokenData.token)}` +
  `&GUAC_DATA_SOURCE=${dataSource}` +
  `&GUAC_ID=${connectionId}` +  // Must be numeric ID, not UUID!
  `&GUAC_TYPE=c` +
  // ... other parameters
```

### Session Management

- JWT tokens stored in HTTP-only cookies
- No localStorage/sessionStorage for sensitive data
- Password for Guacamole temporarily stored in sessionStorage (base64 encoded)

## 🔵 External Service Integration

### Proxmox VE (PVE)

1. **API Token Requirements**:
   - Token needs permissions: `VM.Clone`, `VM.PowerMgmt`, `VM.Audit`
   - Token format: `user@realm!token-name`

2. **LXC Container ID Range**:
   - Reserved range: 10000-10999
   - Prevents conflicts with existing VMs

3. **Template Requirements**:
   - Must have QEMU Guest Agent installed
   - Network configured for DHCP
   - SSH enabled

### Apache Guacamole

1. **Database Direct Access**:
   - System directly manages Guacamole's MySQL database
   - Creates connections and permissions programmatically

2. **Authentication Methods**:
   - Header authentication (recommended for production)
   - Database authentication with REST API

3. **Connection Parameters**:
   - Always use SSH protocol for LXC containers
   - Default port: 22
   - Enable clipboard support

### LDAP Integration

1. **Search Configuration**:
   ```go
   searchRequest := ldap.NewSearchRequest(
       config.LDAPBaseDN,
       ldap.ScopeWholeSubtree,
       ldap.NeverDerefAliases,
       0, 0, false,
       fmt.Sprintf("(uid=%s)", uid),
       []string{"dn", "uid", "cn", "mail"},
       nil,
   )
   ```

2. **Security**:
   - Always use LDAPS (port 636) in production
   - Validate certificates
   - Use service account for searches

## 🟢 Development Workflow

### Local Development Setup

1. **Environment Variables**:
   ```bash
   cp .env.example .env
   # Edit .env with your local/dev server details
   ```

2. **Docker Development Mode**:
   ```bash
   docker compose up -d
   # Backend hot-reloads with air
   # Frontend hot-reloads with Next.js
   ```

3. **Database Migrations**:
   ```bash
   docker exec wolverine-postgres psql -U wolverine -d wolverine < migrations/001_initial.sql
   ```

### Testing Checklist

Before committing code, ensure:

- [ ] No duplicate instance creation for same user/lab
- [ ] Guacamole connections use correct numeric IDs
- [ ] Docker restart doesn't break existing instances
- [ ] Concurrent requests don't create duplicates
- [ ] Error handling for external service failures
- [ ] No sensitive data in logs

### Common Development Commands

```bash
# View backend logs
docker logs wolverine-backend -f --tail 100

# Check database state
docker exec wolverine-postgres psql -U wolverine -d wolverine \
  -c "SELECT user_id, lab_id, pve_vmid, guac_connection_id FROM lab_instances;"

# Restart backend after code changes
docker restart wolverine-backend

# Clean rebuild
docker compose down -v
docker compose up -d --build
```

## 🔴 Security Considerations

### Never Do This:

1. **Don't log passwords or tokens**:
   ```go
   // WRONG
   log.Printf("User %s logged in with password %s", uid, password)
   
   // CORRECT
   log.Printf("User %s logged in successfully", uid)
   ```

2. **Don't store JWT in localStorage**:
   ```javascript
   // WRONG
   localStorage.setItem('token', token)
   
   // CORRECT - Use HTTP-only cookies
   ```

3. **Don't expose internal IPs or infrastructure details**:
   ```go
   // WRONG
   return fmt.Errorf("PVE server at 192.168.1.10 failed: %v", err)
   
   // CORRECT
   return fmt.Errorf("infrastructure service unavailable: %v", err)
   ```

### Always Do This:

1. **Validate all user input**
2. **Use parameterized queries**
3. **Implement rate limiting**
4. **Log security events**
5. **Use TLS for external services**

## 🟣 Performance Optimization

### Database Queries

1. **Use Indexes**:
   ```sql
   CREATE INDEX idx_lab_instances_user_lab 
   ON lab_instances(user_id, lab_id);
   ```

2. **Batch Operations**:
   - Fetch multiple records in one query
   - Use prepared statements

3. **Cache Strategy**:
   - Memory cache for active instances
   - 5-minute TTL for lab metadata
   - Clear cache on updates

### API Response Times

Target response times:
- Authentication: <200ms
- Instance creation: <5s (includes VM cloning)
- Status check: <100ms
- Token generation: <150ms

## 🔵 Monitoring and Debugging

### Key Log Patterns

1. **Instance Creation**:
   ```
   Creating new LXC instance for user {uuid}, lab {id}
   Successfully created LXC instance: VMID={id}, IP={ip}, GuacID={id}
   ```

2. **Duplicate Prevention**:
   ```
   Instance already exists in memory for user {uuid}, lab {id}: VMID={id}
   Instance already exists in database for user {uuid}, lab {id}: VMID={id}
   ```

3. **Error Patterns**:
   ```
   Failed to create Guacamole connection: {error}
   PVE API error (status {code}): {message}
   ```

### Debug Environment Variables

```bash
# Enable verbose logging
LOG_LEVEL=debug

# Disable instance cleanup (for testing)
DISABLE_CLEANUP=true

# Short timeout for testing
INSTANCE_IDLE_TIMEOUT=5m
```

## 📝 Code Review Checklist

When reviewing PRs, check for:

- [ ] Proper mutex usage for concurrent access
- [ ] Context propagation in async operations
- [ ] Error handling and logging
- [ ] Resource cleanup (defer statements)
- [ ] SQL injection prevention
- [ ] XSS prevention in frontend
- [ ] Rate limiting on expensive operations
- [ ] Documentation updates for API changes

## 🚀 Deployment Checklist

Before deploying to production:

1. **Configuration**:
   - [ ] All environment variables set
   - [ ] SSL certificates configured
   - [ ] CORS settings correct
   - [ ] Rate limiting enabled

2. **External Services**:
   - [ ] PVE API token valid
   - [ ] Guacamole database accessible
   - [ ] LDAP connectivity verified
   - [ ] Network routes configured

3. **Database**:
   - [ ] Migrations applied
   - [ ] Indexes created
   - [ ] Backup strategy in place
   - [ ] Connection pool sized appropriately

4. **Monitoring**:
   - [ ] Health checks configured
   - [ ] Log aggregation setup
   - [ ] Alerting rules defined
   - [ ] Performance baselines established

## 📚 Additional Resources

- [Proxmox VE API Documentation](https://pve.proxmox.com/wiki/Proxmox_VE_API)
- [Apache Guacamole Manual](https://guacamole.apache.org/doc/gug/)
- [pgx Documentation](https://github.com/jackc/pgx)
- [Gin Web Framework](https://gin-gonic.com/docs/)