#!/bin/bash

echo "========================================="
echo "强制重建后端服务（无缓存）"
echo "========================================="

# 1. 拉取最新代码
echo "拉取最新代码..."
git pull origin main

# 2. 检查关键代码是否更新
echo ""
echo "检查代码更新状态..."
echo "查找 'Found existing LXC instance' 相关代码："
grep -n "Found existing LXC instance" backend/internal/handlers/lab.go || echo "未找到旧代码"
grep -n "Found existing LXC instance with valid connection ID" backend/internal/handlers/lab.go || echo "未找到新代码"

# 3. 停止所有服务
echo ""
echo "停止所有服务..."
docker compose down

# 4. 删除旧的后端镜像
echo ""
echo "删除旧的后端镜像..."
docker rmi wolverine-backend:latest || true

# 5. 强制重新构建（无缓存）
echo ""
echo "强制重新构建后端（无缓存）..."
docker compose build --no-cache wolverine-backend

# 6. 启动所有服务
echo ""
echo "启动所有服务..."
docker compose up -d

# 7. 等待服务完全启动
echo ""
echo "等待服务启动..."
for i in {1..10}; do
    echo -n "."
    sleep 1
done
echo ""

# 8. 检查服务状态
echo ""
echo "服务状态："
docker compose ps

# 9. 显示后端启动日志
echo ""
echo "后端启动日志："
docker compose logs wolverine-backend --tail 30

echo ""
echo "========================================="
echo "强制重建完成！"
echo "========================================="
echo ""
echo "重要提示："
echo "1. 代码已更新到最新版本"
echo "2. Docker镜像已完全重建（无缓存）"
echo "3. 现在系统会自动处理缺少connection ID的实例"
echo ""
echo "测试步骤："
echo "1. 访问一个之前有问题的lab（如lab4）"
echo "2. 查看日志：docker compose logs -f wolverine-backend"
echo "3. 应该看到：'Found instance without Guacamole connection ID, will create new instance'"