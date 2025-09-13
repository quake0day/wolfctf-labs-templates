# Proxmox VE Template Setup for Wolverine

This document describes how to configure the PVE template (9001) for the Wolverine educational system.

## Prerequisites

1. Proxmox VE host with root access
2. Template container ID 9001 already created
3. Host directories created:
   - `/edu/courses` - Course materials (read-only)
   - `/edu/students` - Student home directories
   - `/edu/ct-scripts` - Container scripts (optional)

## Step 1: Configure Template (Hookscript Only)

**Important**: Do NOT configure mount points on the template as they conflict with linked clones.

SSH into your PVE host as root and only set the hookscript:

```bash
# DO NOT set mount points on template - they cause issues with linked clones
# Mount points will be added dynamically after cloning
```

## Step 2: Install Hookscript

1. Copy the hookscript to PVE snippets directory:

```bash
# Create snippets directory if it doesn't exist
mkdir -p /var/lib/vz/snippets

# Copy the hookscript (from scripts/ct-dyn-home.sh)
cp ct-dyn-home.sh /var/lib/vz/snippets/ct-dyn-home.sh
chmod +x /var/lib/vz/snippets/ct-dyn-home.sh
```

2. Set the hookscript on the template:

```bash
pct set 9001 -hookscript local:snippets/ct-dyn-home.sh
```

## Step 3: Verify Template Configuration

Check the template configuration:

```bash
pct config 9001 | grep -E "mp0|mp1|hookscript"
```

You should see:
```
hookscript: local:snippets/ct-dyn-home.sh
mp0: /edu/courses,mp=/mnt/course,ro=1
mp1: /edu/students,mp=/mnt/students
```

## How It Works

1. **Template Inheritance**: When containers are cloned from template 9001, they inherit:
   - Mount points (mp0, mp1)
   - Hookscript configuration

2. **LDAP_ID Annotation**: The Wolverine backend sets `description=LDAP_ID=<student_id>` on each container after cloning.

3. **Hookscript Execution**:
   - **pre-start**: Reads LDAP_ID from description, creates student directory if needed
   - **post-start**: Sets up symbolic links inside container:
     - `/home/student` → `/mnt/students/<LDAP_ID>`
     - `/home/student/course` → `/mnt/course`

4. **Result**: Each student gets:
   - Personal writable home directory at `/home/student` (actually `/edu/students/<LDAP_ID>` on host)
   - Read-only course materials at `/home/student/course`

## Troubleshooting

### Check Hookscript Logs

```bash
# View container start logs
journalctl -u pve-container@<VMID> -n 50
```

### Verify Mount Points in Container

```bash
# Enter container
pct enter <VMID>

# Check mounts
ls -la /mnt/course
ls -la /mnt/students
ls -la /home/student
```

### Manual LDAP_ID Setting

If automatic annotation fails, you can manually set it:

```bash
pct set <VMID> -description "LDAP_ID=<student_id>"
pct reboot <VMID>
```

## Security Notes

1. Mount points require `root@pam` privileges - API tokens cannot set them
2. Template configuration is done once by administrator
3. Student containers inherit secure configuration automatically
4. Students cannot modify mount points from inside containers