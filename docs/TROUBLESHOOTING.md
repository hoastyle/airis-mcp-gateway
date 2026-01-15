# 故障排除指南

## 常见问题和解决方案

### 问题 1: Docker Compose 启动失败 - 网络错误

**症状：**
```
ERROR [api  2/20] RUN apt-get update && apt-get install -y...
Unable to connect to 192.168.71.38:7890
```

**原因：**
- Docker 继承了系统代理设置
- 代理服务器地址无法访问

**解决方案：**

**方案 A：清除 Docker 代理设置（推荐）**
```bash
# 1. 移除 Docker 配置文件
rm -f ~/.docker/config.json

# 2. 重启 Docker daemon
sudo systemctl restart docker

# 3. 取消 Shell 环境变量
unset HTTP_PROXY
unset HTTPS_PROXY
unset ALL_PROXY

# 4. 重试
docker compose up -d
```

**方案 B：临时绕过代理**
```bash
# 在启动前清除代理变量
unset HTTP_PROXY HTTPS_PROXY ALL_PROXY
docker compose up -d
```

**方案 C：修改 Dockerfile**
```dockerfile
# 在 Dockerfile 中禁用代理
ENV http_proxy=
ENV https_proxy=
ENV HTTP_PROXY=
ENV HTTPS_PROXY=
```

---

### 问题 2: Gateway 容器启动失败 - 健康检查超时

**症状：**
```
dependency failed to start: container airis-mcp-gateway-core is unhealthy
Container airis-mcp-gateway-core  Error
```

**原因：**
- Gateway 初始化时间超过健康检查超时（3 秒）
- 需要加载 Catalog 和初始化服务器

**根本原因分析：**
```
Gateway 启动流程：
1. 读取官方 Catalog（https://desktop.docker.com/...）  → 3-5 秒
2. 读取本地 Catalog（airis-catalog.yaml）              → 1-2 秒
3. 预拉取 Docker 镜像                                  → 5-10 秒
4. 初始化 MCP 服务器                                   → 2-3 秒
```

**总计：** 11-20 秒，但健康检查只等待 3 秒 ❌

**解决方案：**

**方案 A：增加健康检查超时（已应用）**

检查 docker-compose.yml：
```yaml
gateway:
  healthcheck:
    test: ["CMD-SHELL", "wget -qS --spider http://localhost:9390/health 2>&1 | grep -q '200'"]
    interval: 10s
    timeout: 30s          # ✅ 从 3s 增加到 30s
    retries: 10           # ✅ 从 5 增加到 10
    start_period: 60s     # ✅ 新增：启动宽限期
```

**如果问题仍然存在，按以下步骤操作：**

```bash
# 1. 检查当前配置
cat docker-compose.yml | grep -A 5 "gateway:" | grep -A 5 "healthcheck"

# 2. 如果超时仍为 3s，手动编辑
nano docker-compose.yml

# 3. 将 timeout 改为 30s，retries 改为 10，添加 start_period: 60s

# 4. 重新启动
docker compose down && docker compose up -d

# 5. 监视日志
docker logs -f airis-mcp-gateway-core
```

---

### 问题 3: Mindbase 无法连接 Ollama - Embedding 失败

**症状：**
```
mindbase: Error connecting to Ollama at http://host.docker.internal:11434
mindbase: Failed to generate embeddings
```

**原因：**
- Ollama 服务未运行
- 容器无法访问 `host.docker.internal`（主要是 Windows/macOS 问题）
- Ollama 未拉取 `nomic-embed-text` 模型

**解决方案：**

**步骤 1：检查 Ollama 运行状态**
```bash
# 检查 Ollama 进程
ps aux | grep ollama

# 或检查 systemd 状态
sudo systemctl status ollama

# 如果未运行，启动它
ollama serve &

# 或使用 systemd
sudo systemctl start ollama
```

**步骤 2：验证模型已安装**
```bash
# 列出已安装的模型
ollama list

# 预期输出应该包含：
# nomic-embed-text     274M    3 hours ago

# 如果缺失，拉取模型
ollama pull nomic-embed-text
```

**步骤 3：测试 Ollama 连接**
```bash
# 从容器内测试
docker exec airis-mcp-gateway-core curl http://host.docker.internal:11434/api/version

# 或从主机测试
curl http://localhost:11434/api/version

# 预期输出应该是 JSON，包含版本信息
```

**步骤 4：Linux 特殊处理**

如果在 Linux 上，`host.docker.internal` 可能不可用：

```bash
# 方案 A：使用主机 IP（推荐）
# 1. 获取主机 IP
hostname -I | awk '{print $1}'

# 2. 编辑 docker-compose.yml
# 改变 OLLAMA_URL 为实际 IP：
# OLLAMA_URL: http://192.168.1.100:11434

# 3. 重启
docker compose restart gateway
```

```bash
# 方案 B：使用网络桥接
# 在 docker-compose.yml 中配置：
networks:
  default:
    driver: bridge
    driver_opts:
      com.docker.driver.mtu: 1500
```

**步骤 5：验证 Mindbase 连接**
```bash
# 查看 mindbase 日志
docker logs airis-mcp-gateway-core | grep -A 5 "mindbase:"

# 预期输出：
# mindbase: [MindBase MCP] Server running on stdio
# mindbase: [MindBase MCP] Ollama: http://host.docker.internal:11434
# mindbase: [MindBase MCP] Database: postgresql://...
```

---

### 问题 4: Claude Code 找不到 airis-mcp-gateway

**症状：**
```
claude mcp list 不显示 airis-mcp-gateway
或显示：airis-mcp-gateway: (pending)
```

**原因：**
- MCP 服务器未注册
- Gateway 服务未运行
- SSE 端口 9400 无法访问

**解决方案：**

**步骤 1：验证 Gateway 运行**
```bash
# 检查容器状态
docker ps | grep airis-mcp-gateway

# 预期：airis-mcp-gateway  Up X minutes (healthy)

# 如果不在列表中，启动
docker compose up -d
```

**步骤 2：测试 API 连接**
```bash
# 检查健康状态
curl http://localhost:9400/health

# 预期：{"status":"healthy"}

# 如果失败，检查防火墙
sudo ufw allow 9400/tcp
```

**步骤 3：注册 MCP 服务器**
```bash
# 检查是否已注册
claude mcp list | grep airis

# 如果未出现，注册
claude mcp add --scope user --transport sse airis-mcp-gateway http://localhost:9400/sse

# 验证注册
claude mcp list | grep airis
```

**步骤 4：重启 Claude Code**
```bash
# 按 Ctrl+C 退出 Claude Code
# 重新启动
claude
```

---

### 问题 5: PostgreSQL 连接被拒绝

**症状：**
```
mindbase: Error connecting to database: connection refused
Error: getaddrinfo ENOTFOUND mindbase-postgres-dev
```

**原因：**
- PostgreSQL 容器未运行或初始化失败
- 容器网络未连接
- 密码或用户错误

**解决方案：**

**步骤 1：检查 PostgreSQL 容器**
```bash
# 检查容器状态
docker ps | grep postgres

# 预期：mindbase-postgres-dev  Up X minutes (healthy)

# 查看容器日志
docker logs mindbase-postgres-dev | tail -20
```

**步骤 2：验证网络连接**
```bash
# 检查 Docker 网络
docker network ls

# 检查网络内的容器
docker network inspect airis-mcp-gateway_default

# 验证 mindbase-postgres-dev 在列表中
```

**步骤 3：重启 PostgreSQL**
```bash
# 停止并删除旧容器
docker compose down -v  # 注意：-v 会删除数据卷！

# 或仅重启
docker compose restart mindbase-postgres-dev

# 等待初始化（20-30 秒）
sleep 30 && docker logs mindbase-postgres-dev | tail -5
```

**步骤 4：验证凭证**

检查 docker-compose.yml 和 catalogs/airis-catalog.yaml：
```yaml
# 应该相匹配：
environment:
  POSTGRES_USER: mindbase
  POSTGRES_PASSWORD: mindbase
  POSTGRES_DB: mindbase

# 在 Mindbase 配置中：
DATABASE_URL: postgresql://mindbase:mindbase@mindbase-postgres-dev:5432/mindbase
```

---

### 问题 6: 某个 MCP 服务器在 pending 状态

**症状：**
```
claude mcp list 显示：
sequential-thinking: ... (pending)
playwright: ... (pending)
```

**原因：**
- 服务器启动失败
- 网络问题阻止连接
- npm/uvx 缓存问题

**解决方案：**

**步骤 1：检查服务器日志**
```bash
# 对于已启用的 Process 服务器
cat ~/.cache/claude-code/logs/*.log | grep "sequential-thinking"

# 或检查 ~/.claude.json 中的启用状态
jq '.mcpServers.sequential-thinking' ~/.claude.json
```

**步骤 2：手动启动测试**
```bash
# 对于 npx 服务器
npx -y @modelcontextprotocol/server-sequential-thinking

# 对于 uvx 服务器
uvx --from git+https://github.com/oraios/serena serena start-mcp-server

# 如果看到错误，运行：
npm cache clean --force
npx cache clean --force
```

**步骤 3：禁用未使用的服务器**
```bash
# 如果服务器不需要，禁用以节省资源
./scripts/restore-other-mcps.sh  # 要恢复某个服务器

# 或手动编辑 ~/.claude.json
# 将 "enabled": false 改为 "enabled": true（或相反）
```

---

### 问题 7: 高内存使用率

**症状：**
```
Docker 容器使用过多内存
Process Manager 启动了太多服务器
```

**解决方案：**

**方案 A：禁用不需要的 MCP 服务器**
```bash
# 运行禁用脚本
./scripts/setup-mindbase.sh

# 或手动禁用
python << 'EOF'
import json
with open('/home/howie/.claude.json', 'r') as f:
    config = json.load(f)

# 禁用特定服务器
for server in ['tavily', 'playwright', 'magic']:
    if server in config['mcpServers']:
        config['mcpServers'][server]['enabled'] = False

with open('/home/howie/.claude.json', 'w') as f:
    json.dump(config, f, indent=2)
EOF
```

**方案 B：调整 Docker 资源限制**

编辑 docker-compose.yml：
```yaml
api:
  deploy:
    resources:
      limits:
        cpus: '2'
        memory: 1G
      reservations:
        cpus: '1'
        memory: 512M
```

**方案 C：监视进程内存**
```bash
# 查看容器内存使用
docker stats

# 查看 Process Manager 进程
ps aux | grep -E "uvx|npx" | awk '{print $2, $4, $6, $12}'
```

---

### 问题 8: "Tool names must be unique" 错误

**症状：**
```
Error: Tool names must be unique
MCP tool 'xxx' already registered
```

**原因：**
- 多个 MCP 服务器注册了相同名称的工具
- Docker Gateway 和 Process Manager 中有重复工具

**解决方案：**

```bash
# 步骤 1：禁用冲突的服务器
# 编辑 ~/.claude.json，禁用 Process Manager 中的 mindbase

# 步骤 2：重启 Claude Code
# 按 Ctrl+C 退出，重新启动

# 步骤 3：验证
claude mcp list
```

---

## 调试技巧

### 启用详细日志

**Docker Compose：**
```bash
# 显示详细的构建日志
docker compose build --progress=plain

# 显示所有日志
docker compose logs -f --all
```

**特定容器：**
```bash
# 追踪特定服务的日志
docker logs -f --tail=100 airis-mcp-gateway
docker logs -f --tail=100 airis-mcp-gateway-core
docker logs -f --tail=100 mindbase-postgres-dev
```

### 进入容器调试

```bash
# 进入容器 shell
docker exec -it airis-mcp-gateway-core sh

# 在容器内运行命令
docker exec airis-mcp-gateway-core curl http://localhost:9390/health
```

### 检查网络连接

```bash
# 查看容器网络信息
docker inspect airis-mcp-gateway | jq '.[0].NetworkSettings'

# 从容器内测试外部连接
docker exec airis-mcp-gateway-core ping 8.8.8.8
docker exec airis-mcp-gateway-core curl https://api.example.com
```

### 性能分析

```bash
# 监视 CPU 和内存
docker stats airis-mcp-gateway airis-mcp-gateway-core mindbase-postgres-dev

# 查看 API 响应时间
time curl http://localhost:9400/health
```

---

## 恢复步骤

### 完全重置系统

```bash
# 警告：此命令会删除所有数据！

# 步骤 1：停止并删除所有容器
docker compose down -v

# 步骤 2：清理 Docker 缓存（可选）
docker system prune -a

# 步骤 3：重新启动
docker compose up -d

# 步骤 4：验证
sleep 60 && docker ps
```

### 数据库恢复

```bash
# 如果数据库损坏，重建：

# 1. 备份现有数据（如有重要数据）
docker exec mindbase-postgres-dev pg_dump -U mindbase mindbase > backup.sql

# 2. 删除数据卷
docker compose down -v

# 3. 重新创建
docker compose up -d mindbase-postgres-dev

# 4. 等待初始化
sleep 30

# 5. 导入备份（如需要）
cat backup.sql | docker exec -i mindbase-postgres-dev psql -U mindbase mindbase
```

---

## 获取帮助

如果问题未能解决：

1. **收集诊断信息：**
```bash
# 生成诊断报告
cat > /tmp/diagnosis.txt << 'EOF'
=== System Info ===
$(uname -a)

=== Docker Info ===
$(docker --version)
$(docker compose version)

=== Container Status ===
$(docker ps -a)

=== Recent Logs ===
$(docker compose logs --tail=50)

=== Network Test ===
$(curl http://localhost:9400/health 2>&1)
EOF

cat /tmp/diagnosis.txt
```

2. **查看相关文档：**
   - [SETUP_GUIDE.md](./SETUP_GUIDE.md) - 安装步骤
   - [ARCHITECTURE.md](./ARCHITECTURE.md) - 系统设计
   - [MAINTENANCE.md](./MAINTENANCE.md) - 维护指南

3. **提交 Issue：**
   - 包含完整的错误信息
   - 包含诊断报告输出
   - 详细描述您采取的步骤

