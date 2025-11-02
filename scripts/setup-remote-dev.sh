#!/bin/bash

# Wolverine Remote Development Setup Script
# 此脚本帮助您快速切换到远程开发环境

set -e

echo "🚀 Wolverine 远程开发环境设置"
echo "================================"
echo ""

# 检查是否已配置 Cloudflare Tunnel
if [ ! -f "$HOME/.cloudflared/config.yml" ]; then
    echo "⚠️  未检测到 Cloudflare Tunnel 配置"
    echo ""
    echo "请先完成以下步骤："
    echo "1. 在内网机器上安装 cloudflared"
    echo "2. 运行: cloudflared tunnel login"
    echo "3. 运行: cloudflared tunnel create wolverine-dev"
    echo "4. 复制 cloudflared-config.example.yml 到 ~/.cloudflared/config.yml"
    echo "5. 配置 DNS 记录"
    echo "6. 启动 tunnel: cloudflared tunnel run wolverine-dev"
    echo ""
    echo "详细步骤请查看: cloudflare-tunnel-setup.md"
    exit 1
fi

echo "✅ 检测到 Cloudflare Tunnel 配置"
echo ""

# 切换到远程开发环境配置
echo "📝 切换到远程开发环境配置..."
if [ -f ".env.remote" ]; then
    cp .env.remote .env
    echo "✅ 已使用 .env.remote 配置"
else
    echo "❌ 未找到 .env.remote 文件"
    exit 1
fi

echo ""
echo "🔍 测试连接..."

# 测试 Proxmox VE 连接
echo -n "测试 Proxmox VE (pve.wolfctf.com)... "
if curl -s -k --max-time 5 https://pve.wolfctf.com/api2/json/version > /dev/null 2>&1; then
    echo "✅ 成功"
else
    echo "❌ 失败"
    echo "   请确保 Cloudflare Tunnel 正在运行（内网机器）"
    echo "   运行: cloudflared tunnel run wolverine-dev"
fi

# 检查 SSH 隧道是否已建立
echo -n "检查 LDAP SSH 隧道 (localhost:3890)... "
if nc -z localhost 3890 2>/dev/null; then
    echo "✅ 已建立"

    # 测试 LDAP 连接
    if command -v ldapsearch &> /dev/null; then
        echo -n "测试 LDAP 连接... "
        if timeout 5 ldapsearch -x -H ldap://localhost:3890 -b "dc=cs" -D "cn=admin,dc=cs" -w SuperFoo > /dev/null 2>&1; then
            echo "✅ 成功"
        else
            echo "❌ 失败（隧道已建立但 LDAP 无响应）"
        fi
    fi
else
    echo "❌ 未建立"
    echo ""
    echo "   ⚠️  需要建立 SSH 隧道访问 LDAP！"
    echo "   运行以下命令："
    echo "   ssh -L 3890:192.168.68.254:389 user@内网机器 -N -f"
    echo ""
    echo "   或者如果您有 Cloudflare Access TCP："
    echo "   cloudflared access tcp --hostname ldap.wolfctf.com --url localhost:3890"
    echo ""
    read -p "   是否继续（不建立 LDAP 连接）? [y/N] " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

echo ""
echo "🐳 重启 Docker 容器..."
docker compose down
docker compose up -d --build

echo ""
echo "✅ 远程开发环境已就绪！"
echo ""
echo "📍 服务地址:"
echo "   Frontend: http://localhost:3000"
echo "   Backend:  http://localhost:8088"
echo "   Telemetry: http://localhost:8090"
echo ""
echo "🔗 内网服务（通过 Cloudflare Tunnel）:"
echo "   Proxmox VE: https://pve.wolfctf.com"
echo "   LDAP:       ldap://ldap.wolfctf.com"
echo ""
echo "📚 查看日志: docker compose logs -f"
