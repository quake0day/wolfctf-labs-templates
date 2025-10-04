#!/bin/bash

echo "========================================="
echo "开发环境服务重启脚本"
echo "========================================="

# 切换到项目根目录
cd "$(dirname "$0")/.."

# 1. 显示当前服务状态
echo ""
echo "当前服务状态："
docker compose ps

# 2. 重启所有服务（保留数据库）
echo ""
echo "重启前后端服务..."
docker compose restart wolverine-frontend wolverine-backend wolverine-telemetry

# 3. 等待服务启动
echo ""
echo "等待服务启动..."
for i in {1..10}; do
    echo -n "."
    sleep 1
done
echo ""

# 4. 显示重启后的服务状态
echo ""
echo "重启后服务状态："
docker compose ps

# 5. 显示最新日志
echo ""
echo "========================================="
echo "前端最新日志（最后10行）："
echo "========================================="
docker compose logs wolverine-frontend --tail 10

echo ""
echo "========================================="
echo "后端最新日志（最后10行）："
echo "========================================="
docker compose logs wolverine-backend --tail 10

echo ""
echo "========================================="
echo "遥测服务最新日志（最后10行）："
echo "========================================="
docker compose logs wolverine-telemetry --tail 10

echo ""
echo "========================================="
echo "服务重启完成！"
echo "========================================="
echo ""
echo "快速命令："
echo "  查看前端日志: docker compose logs -f wolverine-frontend"
echo "  查看后端日志: docker compose logs -f wolverine-backend"
echo "  查看遥测日志: docker compose logs -f wolverine-telemetry"
echo "  查看所有日志: docker compose logs -f"
echo "  停止所有服务: docker compose down"
echo "  完全重建: ./scripts/force-rebuild.sh"
echo ""
