#!/bin/bash

echo "========================================="
echo "启动本地开发环境"
echo "========================================="

# 1. 检查 .env 文件
if [ ! -f .env ]; then
    echo "❌ 未找到 .env 文件"
    echo "请先复制 .env.example 并配置："
    echo "  cp .env.example .env"
    echo "  vim .env"
    exit 1
fi

# 2. 检查必要的环境变量
echo ""
echo "检查配置..."
source .env

required_vars=(
    "PVE_API_BASE"
    "PVE_TOKEN_ID"
    "PVE_TOKEN_SECRET"
    "LDAP_HOST"
)

missing_vars=()
for var in "${required_vars[@]}"; do
    if [ -z "${!var}" ]; then
        missing_vars+=("$var")
    fi
done

if [ ${#missing_vars[@]} -gt 0 ]; then
    echo "⚠️  警告：以下环境变量未设置："
    printf '   - %s\n' "${missing_vars[@]}"
    echo ""
    echo "部分功能可能无法正常工作。是否继续？(y/N)"
    read -r response
    if [[ ! "$response" =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# 3. 停止并清理旧容器
echo ""
echo "停止旧的本地开发容器..."
docker compose -f docker-compose.local.yml down

# 4. 构建镜像
echo ""
echo "构建 Docker 镜像..."
docker compose -f docker-compose.local.yml build

# 5. 启动所有服务
echo ""
echo "启动所有服务..."
docker compose -f docker-compose.local.yml up -d

# 6. 等待服务启动
echo ""
echo "等待服务启动..."
for i in {1..15}; do
    echo -n "."
    sleep 1
done
echo ""

# 7. 检查服务状态
echo ""
echo "服务状态："
docker compose -f docker-compose.local.yml ps

# 8. 显示服务日志
echo ""
echo "服务启动日志："
echo ""
echo "--- PostgreSQL ---"
docker compose -f docker-compose.local.yml logs postgres --tail 10

echo ""
echo "--- Backend ---"
docker compose -f docker-compose.local.yml logs wolverine-backend --tail 10

echo ""
echo "--- Telemetry ---"
docker compose -f docker-compose.local.yml logs wolverine-telemetry --tail 10

echo ""
echo "--- Frontend ---"
docker compose -f docker-compose.local.yml logs wolverine-frontend --tail 10

# 9. 显示访问信息
echo ""
echo "========================================="
echo "✅ 本地开发环境启动完成！"
echo "========================================="
echo ""
echo "访问地址："
echo "  前端: http://localhost:${FRONTEND_PORT:-3000}"
echo "  后端: http://localhost:${SERVER_PORT:-8088}"
echo "  Telemetry: http://localhost:${TELEMETRY_PORT:-8090}"
echo "  数据库: localhost:5432"
echo ""
echo "常用命令："
echo "  查看日志: docker compose -f docker-compose.local.yml logs -f [service]"
echo "  重启服务: docker compose -f docker-compose.local.yml restart [service]"
echo "  停止所有: docker compose -f docker-compose.local.yml down"
echo "  进入容器: docker exec -it wolverine-backend-local sh"
echo ""
echo "提示："
echo "  - 代码修改会自动重载（热更新）"
echo "  - 前端开发模式已启用（Dockerfile.dev）"
echo "  - 数据库数据保存在 Docker volume 中"
echo ""
