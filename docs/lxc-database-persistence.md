# LXC Instance Database Persistence Implementation

## Overview
This document describes the implementation of database persistence for LXC container instances in the Wolverine lab environment system.

## Problem Statement
Previously, LXC instances were only stored in memory within the `LabLXCService`. This caused instances to be "lost" when the backend service restarted, leading to:
- Frontend showing "Creating Your Container..." indefinitely after backend restart
- Status endpoint unable to find instances after restart
- Users having to recreate instances after every backend restart

## Solution Implemented

### 1. Database Schema Update
Added `guac_connection_id` column to the `lab_instances` table to store the Guacamole connection identifier:
```sql
ALTER TABLE lab_instances ADD COLUMN IF NOT EXISTS guac_connection_id TEXT
```

### 2. Database Interface in LXC Service
Modified `LabLXCService` to accept a database connection through dependency injection:
```go
type Database interface {
    GetLabInstance(ctx context.Context, userID uuid.UUID, labID string) (*models.LabInstance, error)
    CreateLabInstance(ctx context.Context, instance *models.LabInstance) error
    UpdateLabInstance(ctx context.Context, instance *models.LabInstance) error
    GetUserByUID(ctx context.Context, uid string) (*models.User, error)
}

type LabLXCService struct {
    config     *config.Config
    db         Database
    // ... other fields
}
```

### 3. Persistence Implementation

#### Creating Instances
When creating a new LXC instance, the service now:
1. Creates the container via Proxmox API
2. Configures Guacamole connection
3. **Saves the instance to the database** (new)
4. Stores instance in memory for quick access

```go
// Save instance to database first
ctx := context.Background()
err = s.db.CreateLabInstance(ctx, instance)
if err != nil {
    log.Printf("Error saving instance to database: %v", err)
    // Continue anyway - at least we have it in memory
} else {
    log.Printf("Successfully saved instance to database for user %s, lab %s", userID.String(), labID)
}
```

#### Retrieving Instances
When retrieving an existing instance, the service now:
1. **First checks the database** (new)
2. If found, updates the memory cache
3. Falls back to memory-only lookup for backward compatibility
4. Checks container status via Proxmox API

```go
// First check database
ctx := context.Background()
instance, err := s.db.GetLabInstance(ctx, userID, labID)
if err != nil {
    log.Printf("Error getting instance from database: %v", err)
    // Continue to check memory
}

if instance != nil {
    // Found in database, update memory cache
    instanceKey := fmt.Sprintf("%s:%s", userID.String(), labID)
    s.mu.Lock()
    s.instances[instanceKey] = instance
    s.mu.Unlock()
    
    // Check container status
    // ... status checking code ...
    
    return instance, nil
}

// Fall back to memory lookup...
```

### 4. Service Initialization
Updated `main.go` to pass the database connection to the LXC service:
```go
labLXCService, err := services.NewLabLXCService(cfg, db)
```

## Benefits
1. **Persistence across restarts**: Instances survive backend service restarts
2. **Improved reliability**: Frontend can always find existing instances
3. **Better user experience**: No more stuck "Creating Your Container..." states
4. **Backward compatibility**: Still works with memory-only instances

## Testing
To verify the implementation:
1. Create an instance through the frontend
2. Check database: `SELECT * FROM lab_instances WHERE user_id = '...'`
3. Restart backend: `docker restart wolverine-backend`
4. Try to access the instance again - it should still be found

## Database Fields Stored
- `id`: Instance UUID
- `user_id`: User UUID (foreign key to users table)
- `lab_id`: Lab identifier
- `pve_vmid`: Proxmox container ID
- `pve_node`: Proxmox node name
- `ip_addr`: Container IP address
- `guac_connection_uuid`: Guacamole connection UUID
- `guac_connection_id`: Guacamole connection identifier (new)
- `status`: Instance status (creating, running, etc.)
- `created_at`, `updated_at`, `last_active_at`: Timestamps

## Future Improvements
- Implement periodic sync between database and Proxmox state
- Add cleanup for orphaned database records
- Implement instance migration between nodes
- Add monitoring for database connection health