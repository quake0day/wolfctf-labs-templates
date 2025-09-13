# Status Polling Improvement Suggestions

## Current Issue
During LXC container creation, the frontend polls `/api/lab/{labId}/status` every 3 seconds. This causes 500 errors in the console when:
1. The container is being created but not yet saved to database
2. Database query fails temporarily (e.g., during schema migrations)
3. Instance is in "pending" or "booting" state

## Impact Assessment
- **Functional Impact**: None - system works correctly
- **User Experience**: No visible impact - UI shows "Creating container..." normally  
- **Developer Experience**: Console shows error messages that can be ignored

## Proposed Solutions (if desired)

### Option 1: Graceful Handling in GetStatus (Recommended)
Modify `backend/internal/handlers/lab.go` GetStatus method:

```go
func (h *LabHandler) GetStatus(c *gin.Context) {
    labID := c.Param("labID")
    userID, _ := c.Get("userID")
    userUUID := userID.(uuid.UUID)
    
    ctx := context.Background()
    
    // Handle database errors gracefully
    instance, err := h.db.GetLabInstance(ctx, userUUID, labID)
    if err != nil {
        // Log as warning instead of error during creation phase
        h.logger.WithError(err).Warn("Instance lookup failed, might be creating")
        
        // Return pending status instead of error
        c.JSON(http.StatusOK, models.LabStatusResponse{
            Status: "pending",
        })
        return
    }
    
    // Rest of the code...
}
```

### Option 2: Save to Database Earlier
Modify `backend/internal/services/lab_lxc.go` to save instance with "pending" status immediately:

```go
func (s *LXCService) CreateLXCInstance(userID uuid.UUID, labID, studentID, password string) (*models.LabInstance, error) {
    // Save to database first with pending status
    instance := &models.LabInstance{
        UserID: userID,
        LabID:  labID,
        Status: models.InstanceStatusPending,
        // ... other fields
    }
    
    ctx := context.Background()
    if err := s.db.CreateLabInstance(ctx, instance); err != nil {
        return nil, err
    }
    
    // Then create the actual container
    // Update status as creation progresses
    // ...
}
```

### Option 3: Frontend Error Suppression
Modify `frontend/pages/labs/[labId].tsx` to suppress expected errors:

```typescript
try {
    const response = await axios.get(`/api/lab/${labId}/status`);
    // ... handle response
} catch (error) {
    // Only log unexpected errors
    if (error.response?.status !== 500 || pollCount >= maxPolls) {
        console.error('Failed to poll status:', error);
    }
    // Continue polling silently for expected errors
}
```

## Recommendation
Given that this issue:
- Does not affect functionality
- Has minimal user impact  
- Only occurs during the brief creation period
- Self-resolves once creation completes

**Recommendation: Leave as-is unless the error logs become problematic for monitoring/debugging other issues.**

If you do want to fix it, Option 1 (Graceful Handling in GetStatus) is the simplest and least risky approach.