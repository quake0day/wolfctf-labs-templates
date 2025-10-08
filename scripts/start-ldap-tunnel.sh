#!/bin/bash
# LDAP SSH Tunnel for macOS Development
# This creates an SSH tunnel to forward LDAP traffic from Docker to the LDAP server

# Check if tunnel already exists
if lsof -Pi :3389 -sTCP:LISTEN -t >/dev/null ; then
    echo "LDAP tunnel already running on port 3389"
    exit 0
fi

# Create SSH tunnel (you may need to adjust the SSH connection details)
# This forwards local port 3389 to LDAP server 192.168.68.254:389
echo "Starting LDAP SSH tunnel..."
echo "Forwarding localhost:3389 -> 192.168.68.254:389"

# Replace with your SSH server details that can reach 192.168.68.254
# ssh -L 3389:192.168.68.254:389 user@jump-host -N &

echo "Please configure SSH tunnel manually or update LDAP server ACLs to allow 172.16.0.0/12"
