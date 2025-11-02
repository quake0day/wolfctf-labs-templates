#!/bin/bash

# Wolverine 远程开发启动脚本 (Cloudflare Access TCP 方案)
# 此脚本使用 Cloudflare Access TCP 访问 LDAP，并启动开发环境

set -e

echo "🚀 Wolverine 远程开发环境启动器 (Cloudflare Access)"
echo "========================================================"
echo ""

# 检查 cloudflared 是否安装
if ! command -v cloudflared &> /dev/null; then
    echo "❌ 未找到 cloudflared"
    echo ""
    echo "请先安装 cloudflared:"
    echo "  macOS: brew install cloudflare/cloudflare/cloudflared"
    echo "  Linux: https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/"
    exit 1
fi

echo "✅ 检测到 cloudflared"
echo ""

# 配置变量
LOCAL_PORT=3890
LDAP_HOSTNAME=ldap.wolfctf.com

# 检查是否已有 cloudflared access tcp 进程在运行
echo "🔍 检查现有 Cloudflare Access 进程..."
EXISTING_PID=$(ps aux | grep "cloudflared access tcp" | grep "$LDAP_HOSTNAME" | grep -v grep | awk '{print $2}' | head -1)

if [ -n "$EXISTING_PID" ]; then
    echo "⚠️  检测到已运行的 Cloudflare Access 进程 (PID: $EXISTING_PID)"
    read -p "是否关闭并重新启动? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "🔄 关闭现有进程..."
        kill $EXISTING_PID 2>/dev/null || true
        sleep 2
    else
        echo "✅ 保持现有进程，跳过 Cloudflare Access 启动"
        SKIP_CLOUDFLARED=true
    fi
fi

if [ "$SKIP_CLOUDFLARED" != "true" ]; then
    # 启动 Cloudflare Access TCP
    echo "🌐 启动 Cloudflare Access TCP..."
    echo "   连接到: $LDAP_HOSTNAME"
    echo "   本地端口: localhost:$LOCAL_PORT"
    echo ""

    # 在后台启动 cloudflared access tcp
    nohup cloudflared access tcp --hostname $LDAP_HOSTNAME --url localhost:$LOCAL_PORT \
        > /tmp/cloudflared-ldap.log 2>&1 &

    CLOUDFLARED_PID=$!
    echo "   进程 ID: $CLOUDFLARED_PID"

    # 等待服务启动
    echo "⏳ 等待 Cloudflare Access 启动..."
    sleep 5

    # 验证进程是否还在运行
    if ! ps -p $CLOUDFLARED_PID > /dev/null 2>&1; then
        echo "❌ Cloudflare Access 启动失败"
        echo ""
        echo "日志输出:"
        cat /tmp/cloudflared-ldap.log
        echo ""
        echo "故障排查："
        echo "   1. 确保内网 Cloudflare Tunnel 已配置 LDAP 映射"
        echo "   2. 确保您有访问 ldap.wolfctf.com 的权限"
        echo "   3. 运行: cloudflared tunnel info"
        exit 1
    fi
fi

# 验证端口
echo "🔍 验证 LDAP 连接..."
if nc -z localhost $LOCAL_PORT 2>/dev/null; then
    echo "✅ LDAP 端口已就绪 (localhost:$LOCAL_PORT)"

    # 测试 LDAP 连接
    if command -v ldapsearch &> /dev/null; then
        echo "🧪 测试 LDAP 认证..."
        if timeout 5 ldapsearch -x -H ldap://localhost:$LOCAL_PORT -b "dc=cs" -D "cn=admin,dc=cs" -w SuperFoo > /dev/null 2>&1; then
            echo "✅ LDAP 连接成功！"
        else
            echo "⚠️  LDAP 连接失败（端口可达但认证失败）"
            echo "   这可能是正常的，继续启动..."
        fi
    fi
else
    echo "❌ 无法连接到 localhost:$LOCAL_PORT"
    echo ""
    echo "日志输出:"
    cat /tmp/cloudflared-ldap.log 2>/dev/null || echo "无日志文件"
    exit 1
fi

echo ""
echo "📝 切换到本地开发环境配置..."

# 切换到本地开发环境配置（使用 Cloudflare Tunnel）
if [ -f ".env.local.dev" ]; then
    cp .env.local.dev .env
    echo "✅ 已使用 .env.local.dev 配置"
    echo "   - Frontend: http://localhost:8088"
    echo "   - Telemetry: http://localhost:8090"
    echo "   - LDAP: host.docker.internal:3890 (via Cloudflare Access)"
elif [ -f ".env.remote" ]; then
    # 备用：使用旧的 .env.remote
    cp .env.remote .env
    echo "✅ 已使用 .env.remote 配置（请考虑迁移到 .env.local.dev）"
else
    echo "❌ 未找到 .env.local.dev 或 .env.remote 文件"
    exit 1
fi

echo ""
echo "🔍 测试 Proxmox VE 连接..."
if curl -s -k --max-time 5 https://pve.wolfctf.com/api2/json/version > /dev/null 2>&1; then
    echo "✅ Proxmox VE API 可访问"
else
    echo "⚠️  无法连接到 Proxmox VE"
    echo "   请确保内网 Cloudflare Tunnel 正在运行"
    echo "   运行: cloudflared tunnel run wolverine-dev"
fi

echo ""
echo "🐳 重启 Docker 容器..."
docker compose down
docker compose up -d --build

echo ""
echo "⏳ 等待容器启动..."
sleep 10

echo ""
echo "📊 检查容器状态..."
docker compose ps

echo ""
echo "✅ 远程开发环境已就绪！"
echo ""
echo "📍 服务地址:"
echo "   Frontend:  http://localhost:3000"
echo "   Backend:   http://localhost:8088"
echo "   Telemetry: http://localhost:8090"
echo ""
echo "🔗 通过 Cloudflare:"
echo "   Proxmox VE: https://pve.wolfctf.com"
echo "   LDAP:       localhost:$LOCAL_PORT (via Cloudflare Access)"
echo ""
echo "📝 管理命令:"
echo "   查看日志:              docker compose logs -f"
echo "   查看 Cloudflare 日志:  cat /tmp/cloudflared-ldap.log"
echo "   停止 Cloudflare:       kill $CLOUDFLARED_PID"
echo "   停止容器:              docker compose down"
echo ""
echo "🎓 进程信息:"
if [ "$SKIP_CLOUDFLARED" != "true" ]; then
    echo "   Cloudflare Access PID: $CLOUDFLARED_PID"
fi
ps aux | grep "cloudflared access tcp" | grep -v grep || echo "   (无 Cloudflare Access 进程)"
