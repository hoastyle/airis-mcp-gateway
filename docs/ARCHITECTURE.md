# 系统架构和设计

## 整体架构

```
┌─────────────────────────────────────────────────────────────────┐
│                         Claude Code                             │
│                  (IDE Integration Layer)                        │
└────────────────────────────┬────────────────────────────────────┘
                             │
                    SSE Connection (9400)
                             │
┌────────────────────────────▼────────────────────────────────────┐
│              FastAPI Gateway (airis-mcp-gateway)                │
│                   Dynamic MCP Multiplexer                       │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │  · 混合 MCP 路由（Docker + Process）                    │   │
│  │  · 动态工具发现                                         │   │
│  │  · Schema 分割（98% Token 节省）                       │   │
│  │  · Process 服务器管理（冷启动 + 闲置销毁）            │   │
│  └─────────────────────────────────────────────────────────┘   │
└────────────┬─────────────────────────────┬──────────────────────┘
             │                             │
   HTTP (9390)                    uvx/npx (lazy start)
             │                             │
   ┌─────────▼──────────┐    ┌────────────▼──────────────┐
   │ Docker MCP Gateway │    │  Process Manager (13 MCPs)│
   │   (2 servers)      │    │                           │
   │                    │    │ · airis-agent            │
   │ ┌─────────────┐    │    │ · context7               │
   │ │ mindbase    │    │    │ · sequential-thinking    │
   │ │ (13 tools)  │    │    │ · tavily (web search)   │
   │ └─────────────┘    │    │ · serena (code semantic) │
   │                    │    │ · playwright            │
   │ ┌─────────────┐    │    │ · chrome-devtools       │
   │ │ time        │    │    │ · magic (UI gen)        │
   │ │ (2 tools)   │    │    │ · 等等 (9 others)       │
   │ └─────────────┘    │    │                           │
   └────────┬───────────┘    └────────┬───────────────────┘
            │                         │
   ┌────────▼─────────────┐  ┌────────▼───────────────┐
   │ PostgreSQL + pgvector│  │ Ollama Embedding       │
   │ (mindbase 数据库)     │  │ (nomic-embed-text)    │
   └──────────────────────┘  └───────────────────────┘
```

## 关键组件

### 1. FastAPI Gateway (端口 9400)

**职责：**
- 为 Claude Code 提供 SSE 接口
- 混合 MCP 路由（Docker + Process）
- 动态工具发现和管理
- Schema 分割以减少 Token 使用

**特点：**
- **Dynamic MCP Mode**：默认启用，仅暴露 3 个元工具
  - `airis-find` - 搜索工具
  - `airis-exec` - 执行工具
  - `airis-schema` - 获取工具 schema
- **Token 优化**：约 98% 节省（42k → 600 tokens）

### 2. Docker MCP Gateway (端口 9390)

**职责：**
- 使用 Docker 管理 MCP 服务器
- 提供 `mindbase` 和 `time` 两个服务器
- 处理 SSE 传输协议

**特点：**
- 无状态设计
- 可扩展的 Catalog 系统
- 自动镜像拉取和管理

### 3. Mindbase 知识图谱

**功能：**
- 存储知识片段和实体
- 向量化语义搜索
- 会话管理和跨对话记忆
- 关系图谱管理

**组件：**
- **Node.js MCP Server**：处理 API 请求
- **PostgreSQL + pgvector**：存储数据和向量
- **Ollama Embedding**：生成向量表示

**提供的 13 个工具：**
```
存储和查询：
- store_memory           # 存储知识
- search_memories       # 语义搜索
- list_memories         # 列表查询
- delete_memory         # 删除知识

实体管理：
- create_entities       # 创建实体
- get_entity           # 获取实体
- update_entity        # 更新实体
- delete_entity        # 删除实体

图谱操作：
- create_relations     # 创建关系
- query_graph          # 查询图谱
- graph_analysis       # 图谱分析

会话管理：
- create_session       # 创建会话
- get_session          # 获取会话信息
```

### 4. Process Manager (冷启动)

**职责：**
- 管理 uvx/npx 启动的服务器
- 实现冷启动（首次使用时启动）
- 实现闲置销毁（120 秒无使用后关闭）
- 自动的工具路由

**管理的 13 个服务器：**
- **airis-agent** (uvx) - AI 代理工具
- **context7** (npx) - 官方库文档
- **sequential-thinking** (npx) - 结构化思考
- **tavily** (npx) - Web 搜索
- **serena** (uvx) - 语义代码理解
- **playwright** (npx) - 浏览器自动化
- **chrome-devtools** (npx) - Chrome 调试
- **magic** (npx) - UI 组件生成
- **morphllm-fast-apply** (npx) - LLM 应用
- 等等（3 个其他）

### 5. PostgreSQL + pgvector

**用途：**
- 存储 Mindbase 知识图谱数据
- 支持向量化搜索
- 会话和关系数据持久化

**配置：**
- 用户：`mindbase`
- 密码：`mindbase`
- 数据库：`mindbase`
- 端口：5432（内部）

### 6. Ollama + Embedding 模型

**用途：**
- 生成文本向量表示
- 支持语义相似度搜索
- 知识图谱的向量化

**配置：**
- 模型：`nomic-embed-text`
- 大小：274MB
- 地址：`http://localhost:11434`（容器内访问）

## 数据流

### 查询工具流程

```
Claude Code
    │
    ▼
SSE Connection → airis-find (搜索工具)
    │                    │
    │            返回匹配的工具列表
    │                    │
    ▼◄───────────────────┘
airis-exec (执行工具)
    │
    ├─ Docker Gateway
    │   └─ mindbase 工具
    │       └─ PostgreSQL + pgvector
    │           └─ Ollama (embedding)
    │
    └─ Process Manager
        ├─ airis-agent
        ├─ context7
        ├─ tavily
        └─ ... (10 others)
```

### Mindbase 知识存储流程

```
Claude Code
    │
    ▼
store_memory (存储工具)
    │
    ▼
FastAPI Gateway
    │
    ▼
Docker MCP Gateway → mindbase-mcp (Node.js)
    │                          │
    │                  ┌───────┴──────┬──────────┐
    │                  │              │          │
    ▼                  ▼              ▼          ▼
PostgreSQL          Ollama      Text Embedding  Vector DB
(关系数据)        (Embedding)   (nomic model)   (pgvector)
```

## 通信协议

### Claude Code ↔ Gateway

**协议：** SSE (Server-Sent Events)
**端口：** 9400
**路径：** `/sse`
**特点：**
- 单向流（服务器 → 客户端）
- 自动重连
- 低延迟

### Gateway ↔ Docker Gateway

**协议：** HTTP/REST
**端口：** 9390
**特点：**
- 内部通信（Docker 网络）
- JSON 请求/响应
- RESTful API

### Gateway ↔ Process Servers

**启动方式：**
- `uvx` 命令（Python 工具）
- `npx` 命令（Node.js 工具）
- stdio 标准输入输出

**通信：** MCP 协议（JSON-RPC）

## 配置管理

### ~/.claude.json

**MCP 服务器定义：**
```json
{
  "mcpServers": {
    "sequential-thinking": {
      "type": "stdio",
      "command": "npx",
      "enabled": false
    },
    // ... 其他服务器
    "airis-mcp-gateway": {
      "type": "sse",
      "url": "http://localhost:9400/sse",
      "enabled": true
    }
  }
}
```

### mcp-config.json

**Process MCP 服务器：**
```json
{
  "mcpServers": {
    "airis-agent": {
      "command": "uvx",
      "args": ["airis-agent-mcp"],
      "enabled": true
    },
    // ... 其他 13 个服务器
  }
}
```

### catalogs/airis-catalog.yaml

**Docker MCP 服务器：**
```yaml
registry:
  mindbase:
    image: ghcr.io/agiletec-inc/mindbase-mcp:latest
    command: ["node", "dist/index.js"]
    env:
      DATABASE_URL: postgresql://mindbase:mindbase@mindbase-postgres-dev:5432/mindbase
      OLLAMA_URL: http://host.docker.internal:11434
      EMBEDDING_MODEL: nomic-embed-text
```

## 性能特性

### 资源使用

| 组件 | CPU | 内存 | 磁盘 |
|------|-----|------|------|
| PostgreSQL | 低 | 200MB | 1GB+ |
| Ollama | 中 | 500MB | 500MB |
| FastAPI | 低 | 100MB | - |
| Docker Gateway | 低 | 50MB | - |
| Process Server (活跃) | 中 | 200MB | 300MB |

### 启动时间

| 组件 | 启动时间 |
|------|---------|
| Docker Compose | 30-60 秒 |
| Gateway 初始化 | 8-10 秒 |
| Mindbase 服务器 | 2-3 秒 |
| Process Server (首次) | 3-5 秒 |
| Process Server (缓存) | <1 秒 |

### Token 优化

**启用 Dynamic MCP 时：**
- 不启用：工具列表 = 42,000 tokens
- 启用：工具列表 = 600 tokens
- **节省：** 98%

**按需加载 Schema：**
- 使用 `airis-schema` 工具获取单个 schema
- 避免一次性加载所有 schema

## 扩展性

### 添加新的 Docker MCP 服务器

1. 在 `catalogs/airis-catalog.yaml` 中定义服务器
2. 重启 Gateway：`docker compose restart gateway`
3. 自动可用于 Claude Code

### 添加新的 Process MCP 服务器

1. 在 `mcp-config.json` 中定义服务器
2. 重启 Gateway：`docker compose restart api`
3. 自动可用于 Claude Code

### 性能优化

**冷启动优化：**
- 仅在首次使用时启动 Process 服务器
- 减少初始内存占用

**闲置销毁：**
- 120 秒无使用自动关闭
- 释放系统资源

**Schema 延迟加载：**
- 仅在需要时获取 tool schema
- 减少初始化时间

## 安全性

### 隔离

- Docker 容器隔离
- 网络命名空间隔离
- 进程隔离（Process Manager）

### 认证

- 本地开发环境（无远程认证）
- PostgreSQL 基本认证
- Claude Code SSE 连接验证

### 数据保护

- PostgreSQL 磁盘持久化
- Docker volumes 数据卷
- 备份策略（见 MAINTENANCE.md）

## 故障排除架构

### 日志位置

| 组件 | 日志查看方式 |
|------|------------|
| Docker Compose | `docker compose logs -f [service]` |
| FastAPI | `docker logs airis-mcp-gateway` |
| Gateway | `docker logs airis-mcp-gateway-core` |
| PostgreSQL | `docker logs mindbase-postgres-dev` |
| Process Servers | `~/.cache/claude-code/logs/` |

### 健康检查

```bash
# 所有服务健康
docker ps --format "table {{.Names}}\t{{.Status}}"

# API 端点
curl http://localhost:9400/health

# Gateway 端点
curl http://localhost:9390/health (如果支持)

# 工具列表
curl http://localhost:9400/api/tools/combined | jq '.total'
```

---

## 下一步

- 参考 [SETUP_GUIDE.md](./SETUP_GUIDE.md) 了解安装步骤
- 查看 [TROUBLESHOOTING.md](./TROUBLESHOOTING.md) 解决常见问题
- 阅读 [MAINTENANCE.md](./MAINTENANCE.md) 了解维护和扩展

