# 维护和扩展指南

## 日常维护

### 定期检查

**每周：**
```bash
# 检查容器健康状态
docker ps --format "table {{.Names}}\t{{.Status}}"

# 检查磁盘使用
docker system df

# 查看最近错误日志
docker compose logs --tail=100 | grep -i error
```

**每月：**
```bash
# 清理未使用的 Docker 资源
docker system prune -a --volumes

# 备份数据库
docker exec mindbase-postgres-dev pg_dump -U mindbase mindbase > ~/backups/mindbase-$(date +%Y%m%d).sql

# 检查和更新镜像
docker compose pull
```

### 日志管理

**查看日志：**
```bash
# 实时查看所有日志
docker compose logs -f

# 查看特定服务日志
docker logs -f --tail=100 airis-mcp-gateway

# 按时间过滤
docker logs airis-mcp-gateway --since "2 hours ago"
```

**日志保存：**
```bash
# 导出日志到文件
docker compose logs > /tmp/gateway-logs-$(date +%Y%m%d-%H%M%S).txt

# 查看日志大小
docker ps -a --format "{{.Names}}" | xargs -I {} du -h $(docker inspect -f '{{.LogPath}}' {})
```

### 性能监视

**实时监视：**
```bash
# 监视所有容器
docker stats

# 监视特定容器
docker stats airis-mcp-gateway airis-mcp-gateway-core mindbase-postgres-dev --no-stream

# 导出性能数据
docker stats --no-stream > performance-$(date +%Y%m%d-%H%M%S).txt
```

**分析性能：**
```bash
# 检查容器的最大内存使用
docker inspect airis-mcp-gateway | jq '.[0].State | {Pid, Memory: .Memory}'
```

---

## 重启和更新

### 重启服务

**重启特定服务：**
```bash
# 重启 API Gateway
docker compose restart api

# 重启 Docker Gateway
docker compose restart gateway

# 重启 PostgreSQL
docker compose restart mindbase-postgres-dev
```

**重启所有服务：**
```bash
# 保持数据卷
docker compose restart

# 或完全重启
docker compose down && docker compose up -d
```

### 更新镜像

**检查更新：**
```bash
# 拉取最新镜像
docker compose pull

# 查看拉取结果
docker compose images
```

**应用更新：**
```bash
# 重建 API 镜像（如 Dockerfile 更改）
docker compose build --no-cache api

# 更新并重启所有服务
docker compose pull && docker compose up -d
```

---

## 数据备份和恢复

### 备份数据库

**完整备份：**
```bash
# 备份到 SQL 文件
docker exec mindbase-postgres-dev pg_dump -U mindbase mindbase > ~/backups/mindbase-$(date +%Y%m%d-%H%M%S).sql

# 备份包括 schema
docker exec mindbase-postgres-dev pg_dump -U mindbase -d mindbase --schema-only > ~/backups/mindbase-schema.sql
```

**增量备份（WAL）：**
```bash
# PostgreSQL WAL 文件位置
docker volume inspect airis-mcp-gateway_mindbase-data | jq '.[0].Mountpoint'

# 备份 WAL 文件（需要访问 Docker volume）
```

### 恢复数据库

**从 SQL 文件恢复：**
```bash
# 1. 确保数据库存在（如果不存在则创建）
docker exec -it mindbase-postgres-dev createdb -U mindbase mindbase 2>/dev/null || true

# 2. 恢复数据
cat ~/backups/mindbase-20240101-000000.sql | docker exec -i mindbase-postgres-dev psql -U mindbase mindbase

# 3. 验证
docker exec mindbase-postgres-dev psql -U mindbase mindbase -c "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public';"
```

### 备份 Docker Volumes

**备份 Volume：**
```bash
# 备份 PostgreSQL 数据卷
docker run --rm -v airis-mcp-gateway_mindbase-data:/data -v ~/backups:/backups \
  busybox tar czf /backups/mindbase-data-$(date +%Y%m%d).tar.gz -C / data

# 备份所有 volumes
docker run --rm -v airis-mcp-gateway_mindbase-data:/data -v ~/backups:/backups \
  busybox tar czf /backups/all-volumes-$(date +%Y%m%d).tar.gz -C / data
```

**恢复 Volume：**
```bash
# 1. 停止使用该 volume 的容器
docker compose down

# 2. 恢复数据
docker run --rm -v airis-mcp-gateway_mindbase-data:/data -v ~/backups:/backups \
  busybox tar xzf /backups/mindbase-data-20240101.tar.gz -C /

# 3. 重启服务
docker compose up -d
```

---

## MCP 服务器管理

### 启用/禁用服务器

**查看当前状态：**
```bash
# 查看所有 MCP 服务器
claude mcp list

# 查看配置文件
cat ~/.claude.json | jq '.mcpServers | keys'
```

**启用 Process MCP 服务器：**
```bash
# 手动编辑配置
python << 'EOF'
import json

with open('/home/howie/.claude.json', 'r') as f:
    config = json.load(f)

# 启用特定服务器
for server in ['sequential-thinking', 'tavily', 'serena']:
    if server in config['mcpServers']:
        config['mcpServers'][server]['enabled'] = True

with open('/home/howie/.claude.json', 'w') as f:
    json.dump(config, f, indent=2)

print("✅ 已启用 MCP 服务器")
EOF

# 重启 Claude Code
claude
```

**禁用所有非 Gateway 服务器：**
```bash
./scripts/setup-mindbase.sh
```

**恢复所有 MCP 服务器：**
```bash
./scripts/restore-other-mcps.sh
```

### 添加新的 MCP 服务器

**添加 Docker MCP 服务器：**

1. 编辑 `catalogs/airis-catalog.yaml`：
```yaml
registry:
  my-custom-server:
    title: My Custom MCP Server
    description: Description of the server
    type: server
    image: my-org/my-server:latest
    command: ["node", "dist/index.js"]
    category: Custom
    tools:
      - name: tool1
      - name: tool2
```

2. 重启 Gateway：
```bash
docker compose restart gateway
```

**添加 Process MCP 服务器：**

1. 编辑 `mcp-config.json`：
```json
{
  "mcpServers": {
    "my-process-server": {
      "command": "npx",
      "args": ["-y", "my-process-server@latest"],
      "env": {},
      "enabled": true
    }
  }
}
```

2. 重启 API：
```bash
docker compose restart api
```

### 更新 MCP 服务器

**更新 Docker 镜像：**
```bash
# 拉取最新镜像
docker pull my-org/my-server:latest

# 重启服务
docker compose restart gateway
```

**更新 Process 服务器：**
```bash
# 清理 npm/uvx 缓存
npm cache clean --force

# 重新安装（uvx 会自动获取最新版本）
# 只需重启 Claude Code
claude
```

---

## 性能优化

### 减少内存占用

**禁用不需要的 MCP 服务器：**
```bash
# 禁用 tavily（Web 搜索）
python << 'EOF'
import json
with open('/home/howie/.claude.json', 'r') as f:
    config = json.load(f)
config['mcpServers']['tavily']['enabled'] = False
with open('/home/howie/.claude.json', 'w') as f:
    json.dump(config, f, indent=2)
EOF
```

**限制 Docker 资源：**

编辑 docker-compose.yml：
```yaml
api:
  deploy:
    resources:
      limits:
        cpus: '2'
        memory: 1G

gateway:
  deploy:
    resources:
      limits:
        cpus: '1'
        memory: 512M

mindbase-postgres-dev:
  deploy:
    resources:
      limits:
        cpus: '1'
        memory: 512M
```

### 加快启动速度

**缓存优化：**
```bash
# 保留 npm/uvx 缓存
# 缓存位置：~/.cache/uv, ~/.npm

# 预热 Docker 镜像
docker compose pull

# 预先加载常用的 Process 服务器
claude mcp list  # 启动所有注册的服务器
```

**Gateway 优化：**
```bash
# 使用 Dynamic MCP 模式（默认启用）
# 仅加载 3 个元工具，减少 Token 使用

# 按需加载工具 schema（使用 airis-schema）
```

---

## 扩展和集成

### 自定义 Mindbase 配置

**修改 Embedding 模型：**

编辑 catalogs/airis-catalog.yaml：
```yaml
mindbase:
  env:
    EMBEDDING_MODEL: all-MiniLM-L6-v2  # 或其他支持的模型
```

然后：
```bash
# 拉取新模型
ollama pull all-MiniLM-L6-v2

# 重启
docker compose restart gateway
```

**连接到远程 PostgreSQL：**

编辑 catalogs/airis-catalog.yaml：
```yaml
mindbase:
  env:
    DATABASE_URL: postgresql://user:pass@remote-host:5432/mindbase
```

### 集成外部工具

**通过 Docker Gateway 集成新的 MCP 容器：**

```yaml
# 在 catalogs/airis-catalog.yaml 中添加
my-analytics-server:
  image: my-org/my-analytics-server:latest
  command: ["python", "app.py"]
  env:
    API_KEY: ${ANALYTICS_API_KEY}
```

**通过 Process Manager 集成新的 npm/uvx 包：**

```json
// 在 mcp-config.json 中添加
{
  "my-new-tool": {
    "command": "npx",
    "args": ["-y", "my-new-tool-mcp@latest"],
    "enabled": true
  }
}
```

---

## 故障恢复

### 重置单个组件

**重置 API Gateway：**
```bash
docker compose restart api
# 或
docker compose down api && docker compose up -d api
```

**重置 Docker Gateway：**
```bash
docker compose restart gateway
```

**重置数据库：**
```bash
# 警告：删除所有 Mindbase 数据
docker compose down -v mindbase-postgres-dev
docker compose up -d mindbase-postgres-dev
sleep 30  # 等待初始化
```

### 完全重置（不删除数据）

```bash
# 1. 保存备份
docker exec mindbase-postgres-dev pg_dump -U mindbase mindbase > backup.sql

# 2. 停止服务
docker compose down

# 3. 重新启动
docker compose up -d

# 4. 验证
sleep 60 && docker ps
```

---

## 监视和告警

### 自动监视脚本

创建 `scripts/monitor.sh`：
```bash
#!/bin/bash

# 监视 Docker 服务健康状态
while true; do
    echo "=== Container Status ==="
    docker ps --format "table {{.Names}}\t{{.Status}}"

    echo ""
    echo "=== API Health ==="
    curl -s http://localhost:9400/health || echo "UNHEALTHY"

    echo ""
    echo "=== Memory Usage ==="
    docker stats --no-stream --format "table {{.Container}}\t{{.MemUsage}}"

    sleep 300  # 每 5 分钟检查一次
done
```

运行：
```bash
chmod +x scripts/monitor.sh
./scripts/monitor.sh
```

### 日志告警

**搜索错误日志：**
```bash
# 查找最后 1 小时的错误
docker compose logs --since 1h | grep -i error

# 设置持续监视
watch -n 60 'docker compose logs --tail=20 | grep -i error'
```

---

## 许可证和版权

本项目包含以下组件：

- **FastAPI Gateway**: Apache 2.0 许可证
- **Docker MCP Gateway**: Docker 官方
- **Mindbase**: MIT 许可证
- **PostgreSQL**: PostgreSQL 许可证
- **Ollama**: MIT 许可证

---

## 支持资源

- [SETUP_GUIDE.md](./SETUP_GUIDE.md) - 安装指南
- [ARCHITECTURE.md](./ARCHITECTURE.md) - 架构说明
- [TROUBLESHOOTING.md](./TROUBLESHOOTING.md) - 故障排除
- [GitHub Issues](https://github.com/agiletec-inc/airis-mcp-gateway/issues)
- [Docker 文档](https://docs.docker.com/)

