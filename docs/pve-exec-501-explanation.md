# PVE API 501 Error Explanation

## Issue
When creating LXC containers, the backend logs show:
```
PVE API Error - Status: 501, URL: .../lxc/{vmid}/exec
```

## Root Cause
The 501 (Not Implemented) error occurs because:
1. PVE's `/exec` endpoint requires `root@pam` authentication
2. API Tokens have limited permissions and cannot execute arbitrary commands
3. This is a security feature, not a bug

## Current Behavior
The system has a **3-tier fallback mechanism** for getting container IP:

### Method 1: exec "ip addr" (Fails with 501)
- Attempts to run `ip addr show` inside container
- Requires root@pam permissions
- **Always fails with API Token authentication**

### Method 2: exec "hostname -I" (Fails with 501)  
- Attempts to run `hostname -I` inside container
- Also requires root@pam permissions
- **Always fails with API Token authentication**

### Method 3: GET /interfaces (Always Works)
- Uses the standard PVE API to get network interfaces
- Works with API Token permissions
- **Successfully retrieves IP address**

## Impact Assessment
- **Functional Impact**: None - IP is successfully retrieved via Method 3
- **Performance Impact**: Minimal - adds ~100ms for the failed attempts
- **Log Noise**: Generates error logs that can be ignored

## Recommendations

### Option 1: Keep As-Is (Recommended)
- The current implementation is robust with proper fallbacks
- No functional issues
- Error logs can be ignored or filtered

### Option 2: Skip exec Methods for API Token Auth
If you want to eliminate the error logs, modify `backend/internal/pve/lxc.go`:

```go
func (c *LXCClient) GetLXCIP(vmid int) (string, error) {
    // Skip exec methods if using API token (they require root@pam)
    if strings.Contains(c.config.PVETokenID, "!") {
        // This is an API token, skip directly to Method 3
        return c.getLXCIPViaInterfaces(vmid)
    }
    
    // Try exec methods for root@pam auth
    // ... existing exec code ...
}
```

### Option 3: Suppress Error Logging
Change the log level for 501 errors:
```go
if err != nil {
    if !strings.Contains(err.Error(), "status 501") {
        log.Printf("DEBUG: Failed to exec command: %v\n", err)
    }
    // Continue silently for 501 errors
}
```

## Conclusion
The 501 errors are **expected and harmless**. The system design anticipates this limitation and handles it gracefully with fallback methods. No action is required unless the error logs become problematic for monitoring.