# Current LXC Implementation Status

## What Works

1. **LXC Container Cloning**
   - Uses linked clones (fast and efficient)
   - Automatically assigns VMIDs
   - Sets hostname and description

2. **Container Annotation**
   - Sets `LDAP_ID` in container description after cloning
   - This allows hookscripts to identify the student

3. **Container Lifecycle**
   - Starts containers after cloning
   - Gets IP addresses
   - Creates Guacamole connections

## What's Removed (Due to PVE Limitations)

1. **Mount Point Configuration**
   - Cannot configure bind mounts via API tokens (requires root@pam)
   - Removed `ConfigureLXCMountPoints` calls to eliminate 403 errors
   - Mount points conflict with linked clones anyway

2. **Student Directory Creation**
   - `CreateStudentDataDirectory` only prints debug info
   - Actual directory creation needs to be done by admin or hookscript

## Current Limitations

### PVE API Restrictions
- **Bind mounts**: Only root@pam can configure bind mount points
- **Linked clones**: Cannot have pre-configured mount points in template
- These are PVE security features, not bugs

### Solutions for File Sharing

Since we can't use PVE mount points with linked clones, consider:

1. **Network File Systems**
   - NFS or CIFS mounts inside containers
   - Configure in container's /etc/fstab

2. **Copy Files on Start**
   - Use hookscript to copy files into container
   - Or use pct push command after creation

3. **HTTP/Git Access**
   - Serve course materials via web server
   - Clone git repositories inside container

4. **Shared Storage**
   - Use PVE storage volumes instead of bind mounts
   - Or use object storage like MinIO

## Code Structure

### Key Files
- `backend/internal/pve/lxc.go` - LXC operations (clone, start, get IP)
- `backend/internal/services/lab_lxc.go` - LXC service orchestration
- `backend/internal/handlers/lab.go` - HTTP handlers and LDAP annotation

### Removed Functions
- ❌ `ConfigureLXCMountPoints` - Called but returns immediately with warning
- ❌ Mount point configuration - Causes 403 errors with API tokens

### Working Functions
- ✅ `CloneLXC` - Creates linked clones
- ✅ `StartLXC` - Starts containers
- ✅ `GetLXCIPAddress` - Gets container IP
- ✅ `annotateLXCWithLDAP` - Sets LDAP_ID in description

## Next Steps

If you need file sharing, choose one approach:

1. **Accept current limitations**: No shared files, containers are isolated
2. **Use network shares**: Configure NFS/CIFS inside containers
3. **Switch to full clones**: Change `full: "0"` to `full: "1"` (slower but allows mount points)
4. **Implement SSH solution**: Use SSH as root@pam to configure mount points after cloning