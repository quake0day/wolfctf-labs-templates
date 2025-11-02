#!/bin/bash

# Wolverine Local Development Setup Script
# 此脚本帮助您切换回本地开发环境（内网）

set -e

echo "🏠 Wolverine 本地开发环境设置"
echo "================================"
echo ""

# 切换到本地开发环境配置
echo "📝 切换到本地开发环境配置..."
if [ -f ".env.local" ]; then
    cp .env.local .env
    echo "✅ 已使用 .env.local 配置"
else
    echo "❌ 未找到 .env.local 文件"
    exit 1
fi

echo ""
echo "🔍 测试连接..."

# 测试 Proxmox VE 连接
echo -n "测试 Proxmox VE (192.168.68.56)... "
if curl -s -k --max-time 5 https://192.168.68.56:8006/api2/json/version > /dev/null 2>&1; then
    echo "✅ 成功"
else
    echo "❌ 失败"
    echo "   请确保您在内网环境中"
fi

# 测试 LDAP 连接
if command -v ldapsearch &> /dev/null; then
    echo -n "测试 LDAP (192.168.68.254)... "
    if timeout 5 ldapsearch -x -H ldap://192.168.68.254:389 -b "dc=cs" -D "cn=admin,dc=cs" -w SuperFoo > /dev/null 2>&1; then
        echo "✅ 成功"
    else
        echo "❌ 失败"
        echo "   请确保您在内网环境中"
    fi
else
    echo "⏭️  跳过 LDAP 测试（未安装 ldapsearch）"
fi

echo ""
echo "🐳 重启 Docker 容器..."
docker compose down
docker compose up -d --build

echo ""
echo "✅ 本地开发环境已就绪！"
echo ""
echo "📍 服务地址:"
echo "   Frontend: http://localhost:3000"
echo "   Backend:  http://localhost:8088"
echo "   Telemetry: http://localhost:8090"
echo ""
echo "🔗 内网服务（直连）:"
echo "   Proxmox VE: https://192.168.68.56:8006"
echo "   LDAP:       ldap://192.168.68.254:389"
echo ""
echo "📚 查看日志: docker compose logs -f"
