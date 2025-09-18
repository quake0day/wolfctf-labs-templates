# API Documentation

## Overview

The Wolverine Lab Portal API is a RESTful API built with Go and the Gin framework. It provides endpoints for authentication, lab management, instance control, and Guacamole integration.

## Base URL

- Development: `http://localhost:8088/api`
- Production: `https://your-domain.com/api`

## Authentication

The API uses JWT tokens stored in HTTP-only cookies for authentication.

### Login
**POST** `/api/login`

Authenticates a user against LDAP and creates a session.

**Request Body:**
```json
{
  "uid": "student_username",
  "password": "ldap_password"
}
```

**Response (200 OK):**
```json
{
  "success": true,
  "user": {
    "id": "uuid",
    "uid": "student_username",
    "email": "student@example.com",
    "display_name": "Student Name"
  }
}
```

**Response (401 Unauthorized):**
```json
{
  "error": "Invalid credentials"
}
```

**Cookies Set:**
- `token`: JWT token (HTTP-only, Secure in production)

### Logout
**POST** `/api/logout`

Invalidates the current session.

**Response (200 OK):**
```json
{
  "success": true
}
```

### Get Current User
**GET** `/api/user`

Returns the authenticated user's information.

**Headers Required:**
- Cookie with valid JWT token

**Response (200 OK):**
```json
{
  "user": {
    "id": "uuid",
    "uid": "student_username",
    "email": "student@example.com",
    "display_name": "Student Name"
  }
}
```

## Lab Management

### List All Labs
**GET** `/api/labs`

Returns all available labs in the system.

**Response (200 OK):**
```json
[
  {
    "id": "lab1",
    "title": "Introduction to Linux",
    "description": "Learn basic Linux commands",
    "difficulty": "beginner",
    "estimated_time": "30 minutes",
    "tags": ["linux", "basics"],
    "template_id": 9001,
    "created_at": "2024-01-01T00:00:00Z"
  },
  {
    "id": "lab2",
    "title": "Network Configuration",
    "description": "Configure network interfaces",
    "difficulty": "intermediate",
    "estimated_time": "45 minutes",
    "tags": ["networking", "configuration"],
    "template_id": 9002,
    "created_at": "2024-01-01T00:00:00Z"
  }
]
```

### Get Lab Details
**GET** `/api/labs/{labId}`

Returns detailed information about a specific lab, including content.

**Parameters:**
- `labId` (path): The lab identifier (e.g., "lab1")

**Response (200 OK):**
```json
{
  "id": "lab1",
  "title": "Introduction to Linux",
  "description": "Learn basic Linux commands",
  "difficulty": "beginner",
  "estimated_time": "30 minutes",
  "tags": ["linux", "basics"],
  "template_id": 9001,
  "content": "# Lab 1: Introduction to Linux\n\n## Objectives\n...",
  "created_at": "2024-01-01T00:00:00Z",
  "updated_at": "2024-01-01T00:00:00Z"
}
```

## LXC Instance Management

### Ensure Instance
**POST** `/api/lab/{labId}/ensure-instance`

Creates or returns an existing LXC container instance for the authenticated user and specified lab.

**Parameters:**
- `labId` (path): The lab identifier

**Request Body:**
```json
{
  "password": "user_ldap_password"  // Required for Guacamole authentication
}
```

**Response (200 OK) - Existing Instance:**
```json
{
  "status": "running",
  "instance_id": 10001,
  "connection_uuid": "uuid-string",
  "guac_connection_id": "98",  // Numeric ID for Guacamole connection
  "ip_address": "192.168.1.100"
}
```

**Response (200 OK) - New Instance:**
```json
{
  "status": "ready",
  "instance_id": 10002,
  "connection_uuid": "uuid-string",
  "guac_connection_id": "99",
  "ip_address": "192.168.1.101"
}
```

**Important Notes:**
- This endpoint ensures each user has only ONE instance per lab
- If an instance exists without a Guacamole connection, it will be recreated
- The instance is automatically started if it was stopped

### Get Instance Status
**GET** `/api/lab/{labId}/status`

Returns the current status of a user's lab instance.

**Parameters:**
- `labId` (path): The lab identifier

**Response (200 OK) - Instance Exists:**
```json
{
  "status": "running",
  "instance_id": 10001,
  "created_at": "2024-01-01T00:00:00Z",
  "ip_address": "192.168.1.100",
  "connection_uuid": "uuid-string",
  "guac_connection_id": "98",
  "last_active_at": "2024-01-01T01:00:00Z"
}
```

**Response (404 Not Found):**
```json
{
  "status": "not_found",
  "message": "No instance found"
}
```

### Stop Instance (Disabled)
**DELETE** `/api/lab/{labId}/instance`

**Note:** This endpoint is currently disabled. Instances are preserved for reuse.

**Response (200 OK):**
```json
{
  "message": "Delete operation is disabled - instances are preserved"
}
```

## Guacamole Integration

### Generate Guacamole Token
**POST** `/api/guacamole/token`

Generates an authentication token for Guacamole WebSocket connection.

**Request Body:**
```json
{
  "connection_uuid": "uuid-string",
  "connection_id": "98"  // Optional, but recommended for better compatibility
}
```

**Response (200 OK):**
```json
{
  "token": "base64_encoded_token",
  "data_source": "mysql",
  "connection_id": "98"
}
```

**Error Response (404 Not Found):**
```json
{
  "error": "Connection not found for user"
}
```

## Health & Monitoring

### Health Check
**GET** `/health`

Returns the health status of the API service.

**Response (200 OK):**
```json
{
  "status": "healthy",
  "timestamp": "2024-01-01T00:00:00Z",
  "version": "1.0.0"
}
```

### Readiness Check
**GET** `/ready`

Checks if the service is ready to handle requests (database connected, etc.).

**Response (200 OK):**
```json
{
  "ready": true,
  "checks": {
    "database": "connected",
    "ldap": "reachable",
    "pve": "connected",
    "guacamole": "connected"
  }
}
```

## Error Responses

All error responses follow this format:

```json
{
  "error": "Error message description"
}
```

### Common Status Codes

- **200 OK**: Request successful
- **400 Bad Request**: Invalid request parameters
- **401 Unauthorized**: Authentication required or invalid credentials
- **403 Forbidden**: Insufficient permissions
- **404 Not Found**: Resource not found
- **500 Internal Server Error**: Server error

## Rate Limiting

API endpoints are rate-limited to prevent abuse:

- **Authentication endpoints**: 10 requests per minute per IP
- **Instance creation**: 5 requests per minute per user
- **General endpoints**: 100 requests per minute per user

## Security Headers

All API responses include these security headers:

```
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
X-XSS-Protection: 1; mode=block
Strict-Transport-Security: max-age=31536000; includeSubDomains (in production)
```

## CORS Configuration

CORS is configured to allow requests from the frontend domain:

```
Access-Control-Allow-Origin: http://localhost:3000 (development)
Access-Control-Allow-Credentials: true
Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS
Access-Control-Allow-Headers: Content-Type, Authorization
```

## WebSocket Tunneling

For Guacamole terminal connections, use the WebSocket tunnel endpoint:

```
wss://lab.badgerctf.com/guacamole/websocket-tunnel
```

Required query parameters:
- `token`: Token from `/api/guacamole/token`
- `GUAC_DATA_SOURCE`: Database source (usually "mysql")
- `GUAC_ID`: Connection ID
- `GUAC_TYPE`: Connection type ("c" for connection)
- `GUAC_WIDTH`: Display width in pixels
- `GUAC_HEIGHT`: Display height in pixels
- `GUAC_DPI`: Display DPI (96-144)

## Important Implementation Notes

### Instance Uniqueness
- Each user can have only ONE instance per lab
- The system checks both memory cache and database for existing instances
- Duplicate creation is prevented at multiple levels

### Connection ID vs UUID
- `guac_connection_id`: Numeric ID used by Guacamole (e.g., "98")
- `connection_uuid`: UUID for internal tracking
- Always use `guac_connection_id` when connecting to Guacamole

### Session Management
- JWT tokens expire after 24 hours
- Tokens are stored in HTTP-only cookies
- No Bearer token authentication (security best practice)

### Resource Management
- Instances are NOT automatically deleted
- Manual cleanup may be needed for orphaned resources
- VM IDs range: 10000-10999 for LXC containers