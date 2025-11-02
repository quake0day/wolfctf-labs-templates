#!/bin/bash

# 环境配置验证脚本
# 快速检查本地开发环境是否配置正确

echo "🔍 Wolverine 环境配置验证"
echo "========================================"
echo ""

ERRORS=0
WARNINGS=0

# 1. 检查 Cloudflare Access TCP
echo "1️⃣  Cloudflare Access TCP"
if ps aux | grep "cloudflared access tcp" | grep -v grep > /dev/null; then
    PID=$(ps aux | grep "cloudflared access tcp" | grep -v grep | awk '{print $2}' | head -1)
    echo "   ✅ 运行中 (PID: $PID)"

    # 检查端口
    if nc -z localhost 3890 2>/dev/null; then
        echo "   ✅ 端口 3890 可访问"
    else
        echo "   ❌ 端口 3890 无法访问"
        ((ERRORS++))
    fi
else
    echo "   ❌ 未运行"
    echo "      运行: cloudflared access tcp --hostname ldap.wolfctf.com --url localhost:3890"
    ((ERRORS++))
fi

echo ""

# 2. 检查 Docker 容器
echo "2️⃣  Docker 容器状态"
if docker compose ps | grep -q "wolverine-backend.*Up"; then
    echo "   ✅ Backend 运行中"
else
    echo "   ❌ Backend 未运行"
    ((ERRORS++))
fi

if docker compose ps | grep -q "wolverine-frontend.*Up"; then
    echo "   ✅ Frontend 运行中"
else
    echo "   ❌ Frontend 未运行"
    ((ERRORS++))
fi

if docker compose ps | grep -q "wolverine-telemetry.*Up"; then
    echo "   ✅ Telemetry 运行中"
else
    echo "   ❌ Telemetry 未运行"
    ((ERRORS++))
fi

echo ""

# 3. 检查环境变量配置
echo "3️⃣  环境变量配置"

# Frontend API URL
API_URL=$(docker exec wolverine-frontend printenv NEXT_PUBLIC_API_URL 2>/dev/null)
if [ "$API_URL" = "http://localhost:8088" ]; then
    echo "   ✅ NEXT_PUBLIC_API_URL: $API_URL"
else
    echo "   ⚠️  NEXT_PUBLIC_API_URL: $API_URL (应该是 http://localhost:8088)"
    ((WARNINGS++))
fi

# Telemetry URL
TELEMETRY_URL=$(docker exec wolverine-frontend printenv NEXT_PUBLIC_TELEMETRY_URL 2>/dev/null)
if [ "$TELEMETRY_URL" = "http://localhost:8090" ]; then
    echo "   ✅ NEXT_PUBLIC_TELEMETRY_URL: $TELEMETRY_URL"
else
    echo "   ⚠️  NEXT_PUBLIC_TELEMETRY_URL: $TELEMETRY_URL (应该是 http://localhost:8090)"
    ((WARNINGS++))
fi

# LDAP 配置
LDAP_HOST=$(docker exec wolverine-backend printenv LDAP_HOST 2>/dev/null)
LDAP_PORT=$(docker exec wolverine-backend printenv LDAP_PORT 2>/dev/null)
if [ "$LDAP_HOST" = "host.docker.internal" ] && [ "$LDAP_PORT" = "3890" ]; then
    echo "   ✅ LDAP: $LDAP_HOST:$LDAP_PORT"
else
    echo "   ⚠️  LDAP: $LDAP_HOST:$LDAP_PORT (应该是 host.docker.internal:3890)"
    ((WARNINGS++))
fi

# Telemetry CORS
CORS=$(docker exec wolverine-telemetry printenv TELEMETRY_ALLOW_ORIGINS 2>/dev/null)
if echo "$CORS" | grep -q "localhost:3000"; then
    echo "   ✅ TELEMETRY_ALLOW_ORIGINS 包含 localhost:3000"
else
    echo "   ❌ TELEMETRY_ALLOW_ORIGINS 未包含 localhost:3000"
    echo "      当前: $CORS"
    ((ERRORS++))
fi

echo ""

# 4. 服务健康检查
echo "4️⃣  服务健康检查"

# Backend health
if curl -s --max-time 5 http://localhost:8088/health > /dev/null 2>&1; then
    echo "   ✅ Backend API (http://localhost:8088)"
else
    echo "   ❌ Backend API 无响应"
    ((ERRORS++))
fi

# Telemetry health
if curl -s --max-time 5 http://localhost:8090/health > /dev/null 2>&1; then
    echo "   ✅ Telemetry API (http://localhost:8090)"
else
    echo "   ❌ Telemetry API 无响应"
    ((ERRORS++))
fi

# Frontend
if curl -s --max-time 5 http://localhost:3000 > /dev/null 2>&1; then
    echo "   ✅ Frontend (http://localhost:3000)"
else
    echo "   ❌ Frontend 无响应"
    ((ERRORS++))
fi

echo ""

# 5. LDAP 连接测试
echo "5️⃣  LDAP 连接测试"
if command -v ldapsearch &> /dev/null; then
    if timeout 5 ldapsearch -x -H ldap://localhost:3890 -b "dc=cs" -D "cn=admin,dc=cs" -w SuperFoo > /dev/null 2>&1; then
        echo "   ✅ LDAP 连接成功"
    else
        echo "   ❌ LDAP 连接失败"
        ((ERRORS++))
    fi
else
    echo "   ⏭️  跳过（未安装 ldapsearch）"
fi

echo ""

# 6. PVE API 测试（可选）
echo "6️⃣  Proxmox VE API 测试（可选）"
if curl -s -k --max-time 5 https://pve.wolfctf.com/api2/json/version > /dev/null 2>&1; then
    echo "   ✅ PVE API 可访问"
else
    echo "   ⚠️  PVE API 无法访问（需要内网 Cloudflare Tunnel 运行）"
    ((WARNINGS++))
fi

echo ""
echo "========================================"
echo "📊 验证结果总结"
echo "========================================"
if [ $ERRORS -eq 0 ] && [ $WARNINGS -eq 0 ]; then
    echo "✅ 所有检查通过！环境配置正确。"
    echo ""
    echo "🎉 您可以开始开发了："
    echo "   访问: http://localhost:3000"
    exit 0
elif [ $ERRORS -eq 0 ]; then
    echo "⚠️  有 $WARNINGS 个警告，但可以继续开发"
    echo ""
    echo "💡 建议修复警告以获得最佳体验"
    exit 0
else
    echo "❌ 发现 $ERRORS 个错误，$WARNINGS 个警告"
    echo ""
    echo "🔧 修复建议："
    if ! ps aux | grep "cloudflared access tcp" | grep -v grep > /dev/null; then
        echo "   1. 启动 Cloudflare Access TCP:"
        echo "      cloudflared access tcp --hostname ldap.wolfctf.com --url localhost:3890 &"
    fi
    if ! docker compose ps | grep -q "wolverine.*Up"; then
        echo "   2. 启动 Docker 容器:"
        echo "      docker compose up -d"
    fi
    if [ "$API_URL" != "http://localhost:8088" ]; then
        echo "   3. 修复环境变量配置:"
        echo "      cp .env.local.dev .env"
        echo "      docker compose down && docker compose up -d"
    fi
    exit 1
fi
