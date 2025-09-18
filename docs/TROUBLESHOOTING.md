# Troubleshooting Guide

## Common Issues and Solutions

This guide helps diagnose and resolve common issues with the Wolverine Lab Portal.

## 🔴 Critical Issues

### Guacamole 516 Error: "Resource not found"

**Symptoms:**
- Terminal shows error: `Tunnel error: Guacamole.Status {code: 516, message: '516'}`
- Cannot connect to terminal after clicking "Start Terminal"

**Causes:**
1. Connection ID is missing or incorrect
2. User doesn't have permission for the connection
3. Connection exists in database but not in Guacamole

**Solutions:**

1. **Check the connection ID in API response**:
   ```bash
   # Check backend logs
   docker logs wolverine-backend --tail 50 | grep -i guac
   
   # Look for lines like:
   # "guac_connection_id":"" <- This is the problem
   # "guac_connection_id":"98" <- This is correct
   ```

2. **Verify database state**:
   ```bash
   docker exec wolverine-postgres psql -U wolverine -d wolverine \
     -c "SELECT lab_id, pve_vmid, guac_connection_id, status 
         FROM lab_instances 
         WHERE user_id = 'USER_UUID_HERE';"
   ```

3. **Force recreation of instance**:
   - Clear the problematic instance from database
   - Let the system recreate it with proper Guacamole connection

4. **Check Guacamole permissions**:
   ```sql
   -- In Guacamole database
   SELECT * FROM guacamole_connection WHERE connection_name LIKE '%USERNAME%';
   SELECT * FROM guacamole_connection_permission WHERE user_id = (
     SELECT user_id FROM guacamole_user WHERE username = 'USERNAME'
   );
   ```

### Duplicate LXC Container Creation

**Symptoms:**
- Multiple containers created for the same user/lab
- Resource exhaustion due to too many VMs

**Causes:**
1. Race condition during concurrent requests
2. Missing instance checks before creation
3. Database/cache inconsistency

**Solutions:**

1. **Verify single instance enforcement**:
   ```bash
   # Check for duplicates
   docker exec wolverine-postgres psql -U wolverine -d wolverine \
     -c "SELECT user_id, lab_id, COUNT(*) as count 
         FROM lab_instances 
         GROUP BY user_id, lab_id 
         HAVING COUNT(*) > 1;"
   ```

2. **Clean up duplicates** (if found):
   ```sql
   -- Keep only the latest instance
   DELETE FROM lab_instances 
   WHERE id NOT IN (
     SELECT MAX(id) 
     FROM lab_instances 
     GROUP BY user_id, lab_id
   );
   ```

3. **Restart backend to clear cache**:
   ```bash
   docker restart wolverine-backend
   ```

### Instance Not Found After Docker Restart

**Symptoms:**
- "No instance found" error after Docker restart
- Need to recreate instances that previously worked

**Causes:**
1. Instance only in memory cache, not database
2. Database connection lost during save
3. Transaction rollback

**Solutions:**

1. **Check if instance is in database**:
   ```bash
   docker exec wolverine-postgres psql -U wolverine -d wolverine \
     -c "SELECT * FROM lab_instances WHERE user_id = 'USER_UUID';"
   ```

2. **If missing, check PVE for orphaned VMs**:
   ```bash
   # List all LXC containers in the 10000-10999 range
   pvesh get /nodes/NODE_NAME/lxc --output-format json | \
     jq '.[] | select(.vmid >= 10000 and .vmid <= 10999)'
   ```

3. **Manual database insertion** (if VM exists but not in DB):
   ```sql
   INSERT INTO lab_instances (
     id, user_id, lab_id, pve_vmid, pve_node, 
     ip_addr, status, created_at, updated_at
   ) VALUES (
     gen_random_uuid(), 
     'USER_UUID', 
     'LAB_ID', 
     VMID, 
     'NODE_NAME',
     'IP_ADDRESS',
     'running',
     NOW(),
     NOW()
   );
   ```

## 🟡 Connection Issues

### LDAP Authentication Failures

**Symptoms:**
- "Invalid credentials" even with correct password
- Login timeouts

**Solutions:**

1. **Test LDAP connectivity**:
   ```bash
   # From backend container
   docker exec wolverine-backend sh -c \
     'ldapsearch -x -H ldap://$LDAP_HOST:$LDAP_PORT -D "$LDAP_BIND_DN" -w "$LDAP_BIND_PASSWORD" -b "$LDAP_BASE_DN" "(uid=testuser)"'
   ```

2. **Check LDAP configuration**:
   ```bash
   docker exec wolverine-backend env | grep LDAP
   ```

3. **Verify LDAP certificate** (if using LDAPS):
   ```bash
   openssl s_client -connect ldap.server.com:636
   ```

### Proxmox VE API Errors

**Symptoms:**
- "PVE API error (status 500)"
- Cannot create or manage VMs

**Solutions:**

1. **Test PVE connectivity**:
   ```bash
   curl -k -H "Authorization: PVEAPIToken=TOKEN_ID=TOKEN_SECRET" \
     https://pve.server.com:8006/api2/json/nodes
   ```

2. **Check token permissions**:
   - Need: `VM.Clone`, `VM.PowerMgmt`, `VM.Audit`
   - On PVE: Datacenter → Permissions → API Tokens

3. **Verify template exists**:
   ```bash
   # Check if template ID exists
   pvesh get /nodes/NODE_NAME/lxc/TEMPLATE_ID/status/current
   ```

### Guacamole Connection Timeouts

**Symptoms:**
- Terminal connects but immediately disconnects
- "Connection closed" errors

**Solutions:**

1. **Check Guacamole server status**:
   ```bash
   curl https://guacamole.server.com/guacamole/api/session
   ```

2. **Verify network connectivity from container to VM**:
   ```bash
   # From backend container to VM
   docker exec wolverine-backend ping VM_IP_ADDRESS
   ```

3. **Check SSH service in VM**:
   ```bash
   # If you can access the VM directly
   systemctl status sshd
   ```

## 🟠 Performance Issues

### Slow Container Creation

**Symptoms:**
- Takes >30 seconds to create instance
- Timeout errors during creation

**Solutions:**

1. **Check PVE server load**:
   ```bash
   # On PVE server
   pvesh get /nodes/NODE_NAME/status
   ```

2. **Optimize template**:
   - Use smaller base images
   - Pre-install common packages
   - Disable unnecessary services

3. **Increase timeout**:
   ```javascript
   // In frontend code
   const timeoutPromise = new Promise((_, reject) => {
     setTimeout(() => reject(new Error('TIMEOUT')), 30000); // Increase from 10000
   });
   ```

### Database Connection Pool Exhaustion

**Symptoms:**
- "too many connections" errors
- Slow API responses

**Solutions:**

1. **Check current connections**:
   ```sql
   SELECT count(*) FROM pg_stat_activity;
   ```

2. **Identify long-running queries**:
   ```sql
   SELECT pid, age(clock_timestamp(), query_start), usename, query 
   FROM pg_stat_activity 
   WHERE query != '<IDLE>' 
   ORDER BY query_start DESC;
   ```

3. **Adjust pool settings** in backend code:
   ```go
   config.MaxConns = 25  // Increase if needed
   config.MinConns = 5
   ```

## 🔵 Development Environment Issues

### Container Build Failures

**Symptoms:**
- "no new variables on left side of :=" error
- Module not found errors

**Solutions:**

1. **Clear Go module cache**:
   ```bash
   docker compose down -v
   docker compose up -d --build
   ```

2. **Update dependencies**:
   ```bash
   cd backend
   go mod download
   go mod tidy
   ```

### Frontend Hot Reload Not Working

**Symptoms:**
- Changes not reflected in browser
- Need to restart container

**Solutions:**

1. **Check volume mounts**:
   ```bash
   docker inspect wolverine-frontend | grep -A 10 Mounts
   ```

2. **Clear Next.js cache**:
   ```bash
   docker exec wolverine-frontend rm -rf .next
   docker restart wolverine-frontend
   ```

## 📊 Diagnostic Commands

### Quick Health Check

```bash
# Check all services
docker ps --format "table {{.Names}}\t{{.Status}}"

# API health
curl http://localhost:8088/health

# Database health
docker exec wolverine-postgres pg_isready

# View recent errors
docker compose logs --tail=50 | grep -i error
```

### Database Diagnostics

```bash
# Instance statistics
docker exec wolverine-postgres psql -U wolverine -d wolverine -c "
SELECT 
  lab_id, 
  COUNT(*) as instances,
  COUNT(DISTINCT user_id) as users,
  AVG(EXTRACT(epoch FROM (NOW() - created_at))/3600)::int as avg_age_hours
FROM lab_instances
GROUP BY lab_id;"

# Orphaned instances
docker exec wolverine-postgres psql -U wolverine -d wolverine -c "
SELECT * FROM lab_instances 
WHERE guac_connection_id IS NULL OR guac_connection_id = '';"
```

### Backend Diagnostics

```bash
# Memory usage
docker stats wolverine-backend --no-stream

# Goroutine count (potential leak indicator)
docker exec wolverine-backend sh -c 'curl -s http://localhost:6060/debug/pprof/goroutine?debug=1 | head -20'

# Recent API calls
docker logs wolverine-backend --tail 100 | grep GIN
```

## 🚨 Emergency Procedures

### Complete System Reset

```bash
# 1. Stop everything
docker compose down

# 2. Remove all data (WARNING: Destructive!)
docker compose down -v

# 3. Rebuild from scratch
docker compose up -d --build

# 4. Recreate database schema
docker exec wolverine-postgres psql -U wolverine -d wolverine < /docker-entrypoint-initdb.d/init-db.sql
```

### Clear Specific User's Instances

```sql
-- In PostgreSQL
DELETE FROM lab_instances WHERE user_id = 'USER_UUID_HERE';

-- In Guacamole database
DELETE FROM guacamole_connection 
WHERE connection_name LIKE '%USERNAME%';
```

### Force Stop All Student VMs

```bash
# On PVE server
for vmid in $(pvesh get /nodes/NODE_NAME/lxc --output-format json | \
  jq -r '.[] | select(.vmid >= 10000 and .vmid <= 10999) | .vmid'); do
  pvesh create /nodes/NODE_NAME/lxc/$vmid/status/stop
done
```

## 📞 Getting Help

If these solutions don't resolve your issue:

1. **Collect diagnostic information**:
   ```bash
   # Create diagnostic bundle
   mkdir -p /tmp/wolverine-debug
   docker compose logs > /tmp/wolverine-debug/docker-logs.txt
   docker ps -a > /tmp/wolverine-debug/containers.txt
   docker exec wolverine-postgres pg_dump -U wolverine wolverine > /tmp/wolverine-debug/database.sql
   tar -czf wolverine-debug.tar.gz /tmp/wolverine-debug
   ```

2. **Check GitHub Issues**: 
   https://github.com/yourusername/wolverine/issues

3. **Important Information to Include**:
   - Error messages and stack traces
   - Steps to reproduce
   - Environment details (OS, Docker version)
   - Configuration (sanitized .env file)
   - Relevant log excerpts

## 🔄 Maintenance Tasks

### Regular Maintenance

**Daily:**
- Check health endpoints
- Monitor disk usage
- Review error logs

**Weekly:**
- Clean up orphaned VMs
- Vacuum PostgreSQL database
- Review resource utilization

**Monthly:**
- Update container images
- Rotate logs
- Audit user permissions
- Performance baseline review

### Database Maintenance

```sql
-- Vacuum and analyze
VACUUM ANALYZE lab_instances;

-- Reindex for performance
REINDEX TABLE lab_instances;

-- Clean old sessions (if implemented)
DELETE FROM sessions WHERE expires_at < NOW();
```

### VM Template Updates

```bash
# 1. Create new template from updated base
# 2. Update template ID in database
UPDATE labs SET template_id = NEW_TEMPLATE_ID WHERE id = 'LAB_ID';

# 3. New instances will use updated template
```