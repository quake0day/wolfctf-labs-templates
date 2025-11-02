#!/bin/bash

# LDAP SSH Tunnel 启动脚本
# 用于远程开发时建立到内网 LDAP 服务器的 SSH 隧道

set -e

echo "🔐 LDAP SSH 隧道启动器"
echo "================================"
echo ""

# 配置变量
LOCAL_PORT=3890
REMOTE_LDAP_HOST=192.168.68.254
REMOTE_LDAP_PORT=389
SSH_USER="${SSH_USER:-root}"  # 从环境变量读取，默认 root
SSH_HOST="${SSH_HOST}"         # 从环境变量读取

# 如果没有设置 SSH_HOST，提示用户
if [ -z "$SSH_HOST" ]; then
    echo "请设置内网机器地址："
    echo ""
    read -p "SSH 主机地址 (例如: 192.168.68.56): " SSH_HOST
    echo ""
fi

# 如果需要不同的用户名
read -p "SSH 用户名 [default: $SSH_USER]: " INPUT_USER
if [ -n "$INPUT_USER" ]; then
    SSH_USER=$INPUT_USER
fi

echo ""

# 检查隧道是否已经在运行
if nc -z localhost $LOCAL_PORT 2>/dev/null; then
    echo "⚠️  端口 $LOCAL_PORT 已被占用"
    echo ""
    echo "检查现有进程："
    ps aux | grep "ssh -L $LOCAL_PORT" | grep -v grep
    echo ""
    read -p "是否关闭现有隧道并重新建立? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "🔄 关闭现有隧道..."
        ps aux | grep "ssh -L $LOCAL_PORT" | grep -v grep | awk '{print $2}' | xargs kill 2>/dev/null || true
        sleep 1
    else
        echo "✅ 保持现有隧道"
        exit 0
    fi
fi

echo "🚇 建立 SSH 隧道..."
echo "   本地端口: $LOCAL_PORT"
echo "   远程地址: $SSH_USER@$SSH_HOST → $REMOTE_LDAP_HOST:$REMOTE_LDAP_PORT"
echo ""

# 建立 SSH 隧道
# -L: 本地端口转发
# -N: 不执行远程命令
# -f: 后台运行
ssh -L $LOCAL_PORT:$REMOTE_LDAP_HOST:$REMOTE_LDAP_PORT \
    $SSH_USER@$SSH_HOST \
    -N -f \
    -o ServerAliveInterval=60 \
    -o ServerAliveCountMax=3

# 等待隧道建立
sleep 2

# 验证隧道
echo "🔍 验证隧道..."
if nc -z localhost $LOCAL_PORT 2>/dev/null; then
    echo "✅ SSH 隧道已成功建立！"
    echo ""
    echo "📊 连接信息:"
    echo "   本地连接: localhost:$LOCAL_PORT"
    echo "   实际转发: $REMOTE_LDAP_HOST:$REMOTE_LDAP_PORT"
    echo ""

    # 测试 LDAP 连接（如果安装了 ldapsearch）
    if command -v ldapsearch &> /dev/null; then
        echo "🧪 测试 LDAP 连接..."
        if timeout 5 ldapsearch -x -H ldap://localhost:$LOCAL_PORT -b "dc=cs" -D "cn=admin,dc=cs" -w SuperFoo > /dev/null 2>&1; then
            echo "✅ LDAP 连接成功！"
        else
            echo "⚠️  LDAP 连接失败（隧道正常但 LDAP 服务可能未响应）"
        fi
    fi

    echo ""
    echo "💡 提示："
    echo "   - 隧道在后台运行"
    echo "   - 查看进程: ps aux | grep 'ssh -L $LOCAL_PORT'"
    echo "   - 关闭隧道: ./scripts/stop-ldap-tunnel.sh"
    echo "   - 在 .env 中使用: LDAP_HOST=localhost LDAP_PORT=$LOCAL_PORT"
    echo ""
    echo "✨ 现在可以运行: ./scripts/setup-remote-dev.sh"
else
    echo "❌ SSH 隧道建立失败"
    echo ""
    echo "故障排查："
    echo "   1. 检查 SSH 连接: ssh $SSH_USER@$SSH_HOST"
    echo "   2. 检查内网机器能否访问 LDAP: nc -zv $REMOTE_LDAP_HOST $REMOTE_LDAP_PORT"
    echo "   3. 检查防火墙设置"
    exit 1
fi
