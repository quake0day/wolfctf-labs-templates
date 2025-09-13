# CI/CD Pipeline Setup Guide

本指南将帮助你设置 Wolverine 的自动化部署流程。

## 方案对比

### 方案 1: GitHub Actions + SSH（推荐）
- **优点**: 简单、安全、GitHub 原生支持
- **缺点**: 需要配置 SSH 密钥
- **适用场景**: 大多数部署场景

### 方案 2: Webhook Server
- **优点**: 实时响应、灵活控制
- **缺点**: 需要额外的服务运行
- **适用场景**: 需要复杂部署逻辑的场景

## 方案 1: GitHub Actions + SSH 部署

### 1. 在服务器上设置

```bash
# 1. 创建部署用户（如果还没有）
sudo adduser deploy
sudo usermod -aG docker deploy

# 2. 生成 SSH 密钥对（在本地机器）
ssh-keygen -t ed25519 -f ~/.ssh/wolverine_deploy -C "github-actions"

# 3. 将公钥添加到服务器
ssh-copy-id -i ~/.ssh/wolverine_deploy.pub deploy@your-server-ip

# 4. 复制部署脚本到服务器
scp scripts/deploy.sh deploy@your-server-ip:/opt/wolverine/scripts/
chmod +x /opt/wolverine/scripts/deploy.sh

# 5. 给 deploy 用户必要的权限
sudo visudo
# 添加以下行：
# deploy ALL=(ALL) NOPASSWD: /opt/wolverine/scripts/deploy.sh
```

### 2. 配置 GitHub Secrets

在 GitHub 仓库设置中，添加以下 Secrets：

- `DEPLOY_HOST`: 服务器 IP 或域名
- `DEPLOY_USER`: deploy
- `DEPLOY_PORT`: SSH 端口（默认 22）
- `DEPLOY_SSH_KEY`: 私钥内容（~/.ssh/wolverine_deploy 的内容）

### 3. 配置 GitHub Container Registry

```bash
# 1. 创建个人访问令牌 (PAT)
# GitHub Settings -> Developer settings -> Personal access tokens
# 需要权限: write:packages, delete:packages

# 2. 登录到 ghcr.io
echo $PAT | docker login ghcr.io -u YOUR_GITHUB_USERNAME --password-stdin

# 3. 更新 docker-compose.yml 使用 ghcr.io 镜像
```

### 4. 触发部署

推送到 main 分支即可自动触发部署：

```bash
git add .
git commit -m "Deploy: Update feature X"
git push origin main
```

## 方案 2: Webhook 部署

### 1. 安装依赖

```bash
# 在服务器上
sudo apt-get update
sudo apt-get install python3-pip
pip3 install flask gunicorn
```

### 2. 设置 Webhook 服务

```bash
# 1. 复制 webhook 服务文件
sudo cp scripts/webhook-server.py /opt/wolverine/scripts/
sudo cp scripts/wolverine-webhook.service /etc/systemd/system/

# 2. 创建 webhook secret
export WEBHOOK_SECRET=$(openssl rand -hex 32)
echo "WEBHOOK_SECRET=$WEBHOOK_SECRET" >> /opt/wolverine/.env

# 3. 启动服务
sudo systemctl daemon-reload
sudo systemctl enable wolverine-webhook
sudo systemctl start wolverine-webhook

# 4. 检查状态
sudo systemctl status wolverine-webhook
```

### 3. 配置 GitHub Webhook

1. 进入 GitHub 仓库 Settings -> Webhooks
2. 点击 "Add webhook"
3. 配置:
   - Payload URL: `http://your-server-ip:5000/webhook`
   - Content type: `application/json`
   - Secret: 使用上面生成的 WEBHOOK_SECRET
   - Events: 选择 "Just the push event"

### 4. 配置 Nginx 反向代理（可选）

```nginx
# /etc/nginx/sites-available/webhook
server {
    listen 80;
    server_name deploy.your-domain.com;

    location / {
        proxy_pass http://127.0.0.1:5000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }
}
```

## 零停机部署策略

部署脚本使用以下策略实现零停机：

1. **滚动更新**: 先启动新容器，再停止旧容器
2. **健康检查**: 确保新容器正常运行后才切换
3. **自动回滚**: 部署失败时自动恢复到上一版本
4. **数据备份**: 每次部署前自动备份数据

## 监控和日志

### 查看部署日志

```bash
# GitHub Actions 日志
# 在 GitHub 仓库 Actions 标签页查看

# Webhook 服务日志
sudo journalctl -u wolverine-webhook -f

# 部署脚本日志
tail -f /var/log/wolverine-deploy.log

# Docker 容器日志
docker logs wolverine-backend -f
docker logs wolverine-frontend -f
```

### 健康检查

```bash
# 手动健康检查
curl http://localhost:8088/health
curl http://localhost:3000

# 使用部署脚本
/opt/wolverine/scripts/deploy.sh health
```

## 回滚操作

如果部署出现问题，可以快速回滚：

```bash
# 方法 1: 使用部署脚本
sudo /opt/wolverine/scripts/deploy.sh rollback

# 方法 2: 手动回滚到特定版本
docker compose down
git checkout <previous-commit>
docker compose up -d

# 方法 3: 使用 Docker 镜像标签
docker pull ghcr.io/yourusername/wolverine-backend:v1.2.3
docker compose up -d
```

## 最佳实践

1. **使用语义化版本**: 为每个发布打标签 (v1.0.0, v1.0.1, etc.)
2. **环境分离**: 使用不同的分支和环境 (dev, staging, production)
3. **秘密管理**: 使用 GitHub Secrets 或专门的密钥管理服务
4. **监控告警**: 设置部署失败的通知
5. **定期备份**: 配置自动备份策略
6. **测试流程**: 在 staging 环境测试后再部署到生产

## 故障排除

### 问题: SSH 连接失败
```bash
# 检查 SSH 密钥权限
chmod 600 ~/.ssh/wolverine_deploy
chmod 644 ~/.ssh/wolverine_deploy.pub

# 测试连接
ssh -i ~/.ssh/wolverine_deploy deploy@your-server-ip
```

### 问题: Docker 权限错误
```bash
# 确保用户在 docker 组
sudo usermod -aG docker deploy
# 重新登录生效
```

### 问题: Webhook 不触发
```bash
# 检查 webhook 日志
sudo journalctl -u wolverine-webhook -n 50

# 验证 secret
echo -n "payload" | openssl sha256 -hmac "your-secret"

# 测试 webhook
curl -X POST http://localhost:5000/webhook \
  -H "Content-Type: application/json" \
  -H "X-GitHub-Event: push" \
  -H "X-Hub-Signature-256: sha256=..." \
  -d '{"ref":"refs/heads/main"}'
```

## 安全建议

1. **限制 SSH 访问**: 使用防火墙限制 SSH 来源 IP
2. **使用 HTTPS**: 为 webhook 配置 SSL 证书
3. **定期更新**: 保持 Docker 和依赖包更新
4. **审计日志**: 定期检查部署日志
5. **最小权限**: 部署用户只给必要的权限