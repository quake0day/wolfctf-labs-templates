#!/bin/bash
# setup-lxc-mounts.sh - Add mount points to a cloned LXC container
# This must be run as root@pam on the PVE host after cloning

VMID=$1
STUDENT_ID=$2

if [ -z "$VMID" ] || [ -z "$STUDENT_ID" ]; then
    echo "Usage: $0 <VMID> <STUDENT_ID>"
    exit 1
fi

echo "Setting up mount points for container $VMID (student: $STUDENT_ID)"

# Add mount points to the cloned container
pct set $VMID -mp0 /edu/courses,mp=/mnt/course,ro=1
pct set $VMID -mp1 /edu/students,mp=/mnt/students

# Set description with LDAP_ID for hookscript
pct set $VMID -description "LDAP_ID=$STUDENT_ID"

echo "Mount points configured for container $VMID"