# Alternative Solution: No Mount Points

Since linked clones conflict with mount points in PVE, here are alternative approaches:

## Option 1: Use NFS or CIFS Inside Container

Instead of PVE bind mounts, configure NFS/CIFS mounts inside the container:

1. Set up NFS server on PVE host
2. Export `/edu/courses` and `/edu/students`  
3. Mount inside container using /etc/fstab or systemd mount units

## Option 2: Use Full Clones (Slower but Works)

Change `full: "0"` to `full: "1"` in CloneLXC function. This allows mount points but:
- Takes longer to clone (copies entire disk)
- Uses more storage space
- But works with pre-configured mount points

## Option 3: Post-Clone SSH Configuration (Recommended)

1. Keep template clean (no mount points)
2. Clone with linked clone (fast)
3. After clone, use SSH to run as root@pam:
   ```bash
   pct set <VMID> -mp0 /edu/courses,mp=/mnt/course,ro=1
   pct set <VMID> -mp1 /edu/students,mp=/mnt/students
   ```

## Option 4: Use Different Sharing Method

1. **Shared Volume**: Create a shared volume that all containers can access
2. **Object Storage**: Use MinIO or similar for file sharing
3. **Git Repository**: Store course materials in git, clone inside container
4. **HTTP Server**: Serve course materials via HTTP, download in container

## Current Limitation Summary

The issue is that Proxmox VE doesn't support linked clones with bind mount points. This is a known limitation:

- **Linked clones** share the base template's root filesystem  
- **Bind mounts** require independent container configuration
- These two features conflict in PVE's implementation

## Recommended Approach

For now, the simplest solution is:

1. **Remove mount points from template 9001**:
   ```bash
   pct set 9001 -delete mp0
   pct set 9001 -delete mp1
   ```

2. **Keep using linked clones** (fast and efficient)

3. **Share files differently**:
   - Option A: Copy files into container after creation
   - Option B: Use network file sharing (NFS/CIFS)
   - Option C: Use a shared storage solution