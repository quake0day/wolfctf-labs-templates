#!/bin/bash

echo "========================================="
echo "停止本地开发环境"
echo "========================================="

echo ""
echo "停止所有本地开发容器..."
docker compose -f docker-compose.local.yml down

echo ""
echo "容器状态："
docker compose -f docker-compose.local.yml ps

echo ""
echo "✅ 本地开发环境已停止"
echo ""
echo "数据保留："
echo "  - 数据库数据保存在 volume 中，下次启动会保留"
echo "  - 要清除所有数据，运行: docker compose -f docker-compose.local.yml down -v"
echo ""
