#!/usr/bin/env bash
# ct-dyn-home.sh — 在 pre-start 解析 LDAP_ID，补齐默认点文件；在 post-start 注入/启用容器内 oneshot
set -euo pipefail
PHASE="${1:-}"; CTID="${2:-}"

# 常量路径（模板已预置为 bind-mount）
COURSES="/mnt/course"
STUDENTS="/mnt/students"
STUDENT_USER="student"

log(){ echo "[hooks][$CTID][$PHASE] $*"; }

get_desc(){
  pct config "$CTID" | awk -F': ' '/^description:/{print $2}' || true
}

mount_rootfs(){
  pct mount "$CTID"
}
umount_rootfs(){
  pct unmount "$CTID" || true
}

detect_uidgid(){
  local rootfs="$1" uid gid
  if [ -f "$rootfs/etc/passwd" ]; then
    uid="$(awk -F: -v u="$STUDENT_USER" '$1==u{print $3}' "$rootfs/etc/passwd")"
    gid="$(awk -F: -v u="$STUDENT_USER" '$1==u{print $4}' "$rootfs/etc/passwd")"
  fi
  [ -z "${uid:-}" ] && uid=1000
  [ -z "${gid:-}" ] && gid=1000
  echo "$uid:$gid"
}

copy_skel_if_missing(){
  local rootfs="$1" host_home="$2" uidgid="$3"
  mkdir -p "$host_home"
  # 先从容器内已有的 /home/student 补缺（不覆盖）
  if [ -d "$rootfs/home/$STUDENT_USER" ]; then
    cp -an "$rootfs/home/$STUDENT_USER/." "$host_home/" 2>/dev/null || true
  fi
  # 再从 /etc/skel 补缺（不覆盖）
  if [ -d "$rootfs/etc/skel" ]; then
    cp -an "$rootfs/etc/skel/." "$host_home/" 2>/dev/null || true
  fi
  # 最后兜底 .bashrc
  if [ ! -f "$host_home/.bashrc" ]; then
    cat >"$host_home/.bashrc" <<'EOF'
# Default .bashrc (created by hookscript)
if [ -f /etc/bash.bashrc ]; then . /etc/bash.bashrc; fi
alias ll='ls -alF'; alias la='ls -A'; alias l='ls -CF'
EOF
  fi
  chown -R "$uidgid" "$host_home" || true
}

case "$PHASE" in
  pre-start)
    log "pre-start begin"
    DESC="$(get_desc)"
    LDAP_ID="$(echo "$DESC" | sed -n 's/.*LDAP_ID=\([A-Za-z0-9._-]\+\).*/\1/p')"
    if [ -z "${LDAP_ID:-}" ]; then
      log "ERROR: LDAP_ID missing in description"; exit 1
    fi
    # 挂 rootfs，补齐宿主机 /edu/students/<uid> 的默认点文件
    ROOTFS="$(mount_rootfs)" || { log "pct mount failed"; exit 1; }
    UIDGID="$(detect_uidgid "$ROOTFS")"
    HOST_HOME="$STUDENTS/$LDAP_ID"
    copy_skel_if_missing "$ROOTFS" "$HOST_HOME" "$UIDGID"

    # 把 LDAP_ID 写入容器内的环境文件，供 oneshot 使用
    pct exec "$CTID" -- mkdir -p /etc/edu
    echo "LDAP_ID=$LDAP_ID" | pct exec "$CTID" -- tee /etc/edu/student.env >/dev/null

    umount_rootfs
    log "pre-start done (LDAP_ID=$LDAP_ID)"
    ;;

  post-start)
    log "post-start begin"
    # 注入容器内脚本与 systemd 单元
    pct exec "$CTID" -- bash -lc 'cat >/usr/local/sbin/edu-home-setup.sh <<EOF
#!/usr/bin/env bash
set -euo pipefail
. /etc/edu/student.env
if [ -z "\${LDAP_ID:-}" ]; then exit 0; fi
# 1) /home/student -> /mnt/students/<uid>（用符号链接实现"覆盖"，不需要特权 mount）
if [ -e /home/student ] && [ ! -L /home/student ]; then
  # 若已是目录，尽量保持目录内容：移动非隐藏文件（可按需调整）
  shopt -s dotglob
  mkdir -p "/mnt/students/\$LDAP_ID"
  for f in /home/student/*; do
    [ -e "\$f" ] || continue
    # 避免覆盖：仅当目标不存在时移动
    base="\$(basename "\$f")"
    [ -e "/mnt/students/\$LDAP_ID/\$base" ] || mv "\$f" "/mnt/students/\$LDAP_ID/" || true
  done
  rmdir /home/student 2>/dev/null || true
fi
ln -sfn "/mnt/students/\$LDAP_ID" /home/student

# 2) 课程目录联到 /home/student/course（只读在宿主机侧保障）
mkdir -p /home/student
ln -sfn /mnt/course /home/student/course

# 3) 归属（容器内 student:student）
getent passwd student >/dev/null 2>&1 || useradd -m student || true
chown -h student:student /home/student || true
chown -h student:student /home/student/course || true
EOF
chmod 755 /usr/local/sbin/edu-home-setup.sh

cat >/etc/systemd/system/edu-home-setup.service <<EOF
[Unit]
Description=EDU dynamic home symlink
After=network-online.target
Wants=network-online.target
[Service]
Type=oneshot
EnvironmentFile=/etc/edu/student.env
ExecStart=/usr/local/sbin/edu-home-setup.sh
RemainAfterExit=yes
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now edu-home-setup.service || true
'
    log "post-start done"
    ;;
  post-stop)
    log "post-stop noop"
    ;;
  *)
    log "unknown phase $PHASE"
    ;;
esac