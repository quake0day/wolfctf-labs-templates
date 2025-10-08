#!/bin/bash

echo "========================================="
echo "重建本地开发环境（无缓存）"
echo "========================================="

# 1. 停止所有服务
echo ""
echo "停止所有服务..."
docker compose -f docker-compose.local.yml down

# 2. 删除旧镜像
echo ""
echo "删除旧镜像..."
docker rmi wolverine-backend:local wolverine-frontend:local wolverine-telemetry:local 2>/dev/null || true

# 3. 强制重新构建（无缓存）
echo ""
echo "强制重新构建所有服务（无缓存）..."
docker compose -f docker-compose.local.yml build --no-cache

# 4. 启动所有服务
echo ""
echo "启动所有服务..."
docker compose -f docker-compose.local.yml up -d

# 5. 等待服务启动
echo ""
echo "等待服务启动..."
for i in {1..15}; do
    echo -n "."
    sleep 1
done
echo ""

# 6. 检查服务状态
echo ""
echo "服务状态："
docker compose -f docker-compose.local.yml ps

# 7. 显示日志
echo ""
echo "服务日志："
docker compose -f docker-compose.local.yml logs --tail 20

echo ""
echo "========================================="
echo "✅ 重建完成！"
echo "========================================="
echo ""
echo "访问地址："
echo "  前端: http://localhost:3000"
echo "  后端: http://localhost:8088"
echo "  Telemetry: http://localhost:8090"
echo ""
