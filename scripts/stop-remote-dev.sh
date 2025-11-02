#!/bin/bash

# Wolverine 远程开发环境停止脚本
# 停止 Cloudflare Access 和 Docker 容器

echo "🛑 停止 Wolverine 远程开发环境"
echo "================================"
echo ""

# 停止 Cloudflare Access TCP 进程
echo "🔍 查找 Cloudflare Access 进程..."
CLOUDFLARED_PIDS=$(ps aux | grep "cloudflared access tcp" | grep -v grep | awk '{print $2}')

if [ -n "$CLOUDFLARED_PIDS" ]; then
    echo "找到以下进程:"
    ps aux | grep "cloudflared access tcp" | grep -v grep
    echo ""
    echo "🔄 停止 Cloudflare Access..."
    echo "$CLOUDFLARED_PIDS" | xargs kill
    echo "✅ Cloudflare Access 已停止"
else
    echo "⏭️  未找到 Cloudflare Access 进程"
fi

echo ""

# 停止 SSH 隧道（如果使用 SSH 方案）
echo "🔍 查找 SSH LDAP 隧道..."
SSH_PIDS=$(ps aux | grep "ssh -L 3890" | grep -v grep | awk '{print $2}')

if [ -n "$SSH_PIDS" ]; then
    echo "找到以下 SSH 隧道:"
    ps aux | grep "ssh -L 3890" | grep -v grep
    echo ""
    echo "🔄 停止 SSH 隧道..."
    echo "$SSH_PIDS" | xargs kill
    echo "✅ SSH 隧道已停止"
else
    echo "⏭️  未找到 SSH 隧道进程"
fi

echo ""

# 停止 Docker 容器
echo "🐳 停止 Docker 容器..."
docker compose down

echo ""
echo "✅ 远程开发环境已完全停止"
echo ""
echo "💡 要重新启动，运行:"
echo "   Cloudflare 方案: ./scripts/start-remote-dev-cloudflare.sh"
echo "   SSH 隧道方案:    ./scripts/start-ldap-tunnel.sh && ./scripts/setup-remote-dev.sh"
