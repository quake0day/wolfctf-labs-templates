#!/bin/bash

echo "========================================="
echo "更新服务器代码并重建服务"
echo "========================================="

# 1. 拉取最新代码
echo "拉取最新代码..."
git pull origin main

# 2. 显示最新的提交
echo ""
echo "最新提交："
git log --oneline -5

# 3. 重新构建后端
echo ""
echo "重新构建后端服务..."
docker compose build wolverine-backend

# 4. 停止后端服务
echo ""
echo "停止后端服务..."
docker compose stop wolverine-backend

# 5. 启动后端服务
echo ""
echo "启动后端服务..."
docker compose up -d wolverine-backend

# 6. 等待服务启动
echo ""
echo "等待服务启动..."
sleep 5

# 7. 显示服务状态
echo ""
echo "服务状态："
docker compose ps

# 8. 显示最新日志
echo ""
echo "最新日志："
docker compose logs wolverine-backend --tail 20

echo ""
echo "========================================="
echo "更新完成！"
echo "========================================="
echo ""
echo "请测试连接功能，系统会自动："
echo "1. 检测缺少connection ID的实例"
echo "2. 删除无效记录"
echo "3. 创建新的LXC容器"