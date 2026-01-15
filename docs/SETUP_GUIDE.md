# 完整安装和配置指南

## 快速开始（5分钟）

### 前置要求

```bash
# 检查依赖
docker --version          # Docker 需要已安装
docker compose --version  # Docker Compose 需要已安装
ollama --version         # 需要 Ollama 0.13.5+
claude --version         # Claude Code 需要已安装
```

### 一键启动

```bash
# 1. 启动 Ollama 服务（如果未运行）
ollama serve &

# 2. 拉取 embedding 模型
ollama pull nomic-embed-text

# 3. 启动完整的 Docker Compose 栈
cd ~/Software/utility/Reference/airis-mcp-gateway
docker compose down && docker compose up -d

# 4. 等待所有服务启动（约 30-60 秒）
sleep 30 && docker ps

# 5. 验证服务健康
curl http://localhost:9400/health
```

### 预期输出

```json
{"status":"healthy"}
```

---

## 完整安装步骤

### 步骤 1: 准备环境

#### 1.1 安装 Docker 和 Docker Compose

**Linux:**
```bash
# 安装 Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# 安装 Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose
```

**macOS:**
```bash
# 使用 Homebrew 安装
brew install docker docker-compose
```

**Windows:**
- 下载 [Docker Desktop for Windows](https://www.docker.com/products/docker-desktop)
- 安装并启用 WSL 2 后端

#### 1.2 验证 Docker 安装

```bash
docker --version
docker run hello-world
```

### 步骤 2: 配置项目

#### 2.1 克隆或进入项目

```bash
cd ~/Software/utility/Reference/airis-mcp-gateway
```

#### 2.2 检查必要的配置文件

```bash
# 应该存在以下文件：
ls -la docker-compose.yml
ls -la mcp-config.json
ls -la catalogs/airis-catalog.yaml
ls -la apps/api/Dockerfile
```

#### 2.3 理解目录结构

```
airis-mcp-gateway/
├── docker-compose.yml           # 容器编排配置
├── mcp-config.json             # Process MCP 服务器配置
├── catalogs/
│   └── airis-catalog.yaml      # Docker Gateway MCP 服务器定义
├── apps/
│   ├── api/                    # FastAPI 代理服务
│   │   ├── src/
│   │   ├── Dockerfile
│   │   └── pyproject.toml
│   └── gateway-control/        # Gateway 控制工具
├── scripts/
│   ├── setup-mindbase.sh       # Mindbase 配置脚本
│   └── restore-other-mcps.sh   # MCP 恢复脚本
└── docs/
    ├── SETUP_GUIDE.md          # 本文件
    ├── ARCHITECTURE.md         # 架构说明
    ├── TROUBLESHOOTING.md      # 故障排除
    └── MAINTENANCE.md          # 维护指南
```

### 步骤 3: 安装 Ollama 和 Embedding 模型

#### 3.1 安装 Ollama

**Linux:**
```bash
curl -fsSL https://ollama.com/install.sh | sh
```

**macOS:**
```bash
brew install ollama
```

**Windows:**
- 下载 [Ollama for Windows](https://ollama.com/download)
- 运行安装程序

#### 3.2 启动 Ollama 服务

```bash
# 后台运行
ollama serve &

# 或者使用 systemd（Linux）
sudo systemctl start ollama
sudo systemctl enable ollama
```

#### 3.3 下载 Embedding 模型

```bash
# 拉取 nomic-embed-text 模型（约 274MB）
ollama pull nomic-embed-text

# 验证模型已安装
ollama list | grep nomic-embed-text
```

### 步骤 4: 解决 Docker 网络问题（如遇到）

如果遇到 `Unable to connect to 192.168.71.38:7890` 错误：

```bash
# 1. 清除 Docker 代理设置
rm -f ~/.docker/config.json

# 2. 取消 Shell 环境代理
unset HTTP_PROXY
unset HTTPS_PROXY
unset ALL_PROXY

# 3. 重新启动 Docker daemon
sudo systemctl restart docker

# 或在 macOS 上：
# 重启 Docker Desktop 应用
```

### 步骤 5: 启动 Docker Compose 栈

#### 5.1 验证配置

```bash
# 检查 docker-compose.yml 语法
docker compose config > /dev/null && echo "✅ 配置有效"
```

#### 5.2 构建和启动服务

```bash
# 从项目根目录
cd ~/Software/utility/Reference/airis-mcp-gateway

# 移除旧容器和网络（如果存在）
docker compose down

# 构建和启动所有服务
docker compose up -d

# 查看启动过程
docker compose logs -f
```

#### 5.3 监控启动进度

```bash
# 实时查看容器状态
watch -n 2 'docker ps --format "table {{.Names}}\t{{.Status}}"'

# 或者用以下命令检查状态
docker ps --format "table {{.Names}}\t{{.Status}}"
```

### 步骤 6: 验证所有服务正常运行

#### 6.1 检查容器状态

```bash
# 预期输出：所有容器都应该是 "healthy" 或 "Up"
docker ps --format "table {{.Names}}\t{{.Status}}"
```

**预期输出：**
```
NAMES                    STATUS
airis-mcp-gateway        Up X minutes (healthy)
mindbase-postgres-dev    Up X minutes (healthy)
airis-mcp-gateway-core   Up X minutes (healthy)
```

#### 6.2 测试 API 端点

```bash
# 测试健康检查端点
curl http://localhost:9400/health

# 预期输出：
# {"status":"healthy"}
```

#### 6.3 测试 Gateway 连接

```bash
# 查询可用工具
curl http://localhost:9400/api/tools/combined | jq '.total'

# 预期输出：应该显示工具总数（15+）
```

#### 6.4 检查 Mindbase 工具

```bash
# 验证 mindbase 服务器在 gateway 中运行
docker logs airis-mcp-gateway-core 2>&1 | grep -A 3 "mindbase:"

# 预期输出应该显示：
# mindbase: [MindBase MCP] Server running on stdio
# mindbase: [MindBase MCP] Database: postgresql://mindbase:****@mindbase-postgres-dev:5432/mindbase
# mindbase: [MindBase MCP] Ollama: http://host.docker.internal:11434
```

### 步骤 7: 注册到 Claude Code

#### 7.1 注册 MCP Gateway

```bash
# 全局注册（推荐）
claude mcp add --scope user --transport sse airis-mcp-gateway http://localhost:9400/sse
```

#### 7.2 验证注册

```bash
# 检查已连接的 MCP 服务器
claude mcp list

# 预期输出应该包含：
# airis-mcp-gateway: http://localhost:9400/sse (SSE) - ✓ Connected
```

### 步骤 8: 配置 MCP 服务器（可选）

#### 8.1 禁用其他 MCP 服务器（以节省资源）

```bash
# 运行提供的脚本
./scripts/setup-mindbase.sh

# 或手动禁用
python << 'EOF'
import json
with open('/home/howie/.claude.json', 'r') as f:
    config = json.load(f)

for server in config['mcpServers']:
    if server != 'airis-mcp-gateway':
        config['mcpServers'][server]['enabled'] = False

with open('/home/howie/.claude.json', 'w') as f:
    json.dump(config, f, indent=2)

print("✅ 已禁用其他 MCP 服务器")
EOF
```

#### 8.2 重启 Claude Code 使配置生效

```bash
# 重新启动 Claude Code 应用
# 在终端中按 Ctrl+C 退出，然后重新启动
```

---

## 完整检查清单

使用此清单验证所有配置是否正确：

- [ ] Docker 和 Docker Compose 已安装
- [ ] Ollama 已安装并运行
- [ ] `nomic-embed-text` 模型已下载
- [ ] Docker Compose 栈已启动
- [ ] 所有容器显示 "healthy" 或 "Up"
- [ ] API 健康检查返回 `{"status":"healthy"}`
- [ ] Gateway 工具列表显示 15+ 个工具
- [ ] Mindbase 服务器在日志中显示已运行
- [ ] Claude Code MCP 列表包含 `airis-mcp-gateway`
- [ ] （可选）其他 MCP 服务器已禁用

---

## 配置文件说明

### docker-compose.yml

关键配置：

```yaml
# Gateway 健康检查
healthcheck:
  timeout: 30s        # 给予足够时间初始化
  retries: 10         # 增加重试次数
  start_period: 60s   # 启动宽限期
```

### mcp-config.json

定义 Process MCP 服务器（uvx/npx 启动）：
- `airis-agent` - AI 代理工具
- `context7` - 文档查询
- `tavily` - Web 搜索
- 等等（13 个服务器）

### catalogs/airis-catalog.yaml

定义 Docker Gateway MCP 服务器：
- `mindbase` - 知识图谱（13 个工具）
- `time` - 时间工具（2 个工具）

---

## 下一步

1. 阅读 [ARCHITECTURE.md](./ARCHITECTURE.md) 了解系统设计
2. 查看 [FEATURES.md](./FEATURES.md) 了解可用功能
3. 参考 [TROUBLESHOOTING.md](./TROUBLESHOOTING.md) 解决问题
4. 查看 [MAINTENANCE.md](./MAINTENANCE.md) 了解维护和扩展

---

## 时间估算

| 步骤 | 预计时间 | 说明 |
|------|---------|------|
| Docker 安装 | 15-30 分钟 | 取决于网络和操作系统 |
| Ollama 安装 | 5-10 分钟 | 主要是下载 |
| 模型下载 | 5-15 分钟 | 274MB，取决于网络速度 |
| Docker Compose 启动 | 1-2 分钟 | 包括构建 API 镜像 |
| Gateway 初始化 | 1-2 分钟 | 加载 Catalog 和服务器 |
| Claude Code 配置 | 2-5 分钟 | 注册和重启 |
| **总计** | **30-60 分钟** | 首次完整设置 |

