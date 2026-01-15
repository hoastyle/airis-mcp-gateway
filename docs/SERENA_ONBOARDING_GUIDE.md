# AIRIS MCP Gateway - Serena Onboarding 完整指南

## 文档概述

本文档记录了使用 Serena MCP（通过 airis-mcp-gateway）进行项目 onboarding 的完整经验，包括遇到的挑战、解决方案和最佳实践。

**适用场景**：
- 新项目使用 Serena 进行语义代码分析和知识管理
- 从本地 Serena 迁移到 airis-mcp-gateway 的 Serena
- 理解 Dynamic MCP 架构和工具路由机制

---

## 第一部分：架构理解

### 1.1 AIRIS MCP Gateway 架构

```
Claude Code
    ↓ SSE (http://localhost:9400/sse)
┌────────────────────────────────────────────┐
│  FastAPI Hybrid MCP Multiplexer (9400)    │
│                                            │
│  ┌──────────────────────────────────────┐ │
│  │ Docker Gateway (9390)                │ │
│  │ └─ mindbase, time (catalog)          │ │
│  └──────────────────────────────────────┘ │
│                                            │
│  ┌──────────────────────────────────────┐ │
│  │ ProcessManager (Lazy + Idle-Kill)    │ │
│  │ ├─ airis-agent (uvx) HOT             │ │
│  │ ├─ context7 (npx) COLD               │ │
│  │ ├─ memory (npx) HOT                  │ │
│  │ └─ ... 其他服务器                     │ │
│  └──────────────────────────────────────┘ │
│                                            │
│  ┌──────────────────────────────────────┐ │
│  │ Serena (Docker 容器)                 │ │
│  │ Port: 8000                           │ │
│  │ Volume: ${HOME} → /workspaces/projects│
│  └──────────────────────────────────────┘ │
└────────────────────────────────────────────┘
```

### 1.2 Dynamic MCP 模式

**核心优势**：
- Token 节省：42,000 tokens → 600 tokens (98% 减少)
- 只暴露 3 个 meta-tools：
  - `airis-find` - 搜索工具
  - `airis-exec` - 执行工具
  - `airis-schema` - 获取完整 schema

**工作流程**：
1. Claude 调用 `airis-find` 查找工具
2. Claude 调用 `airis-schema` 获取参数定义
3. Claude 调用 `airis-exec` 执行工具
4. Gateway 自动路由到正确的 MCP 服务器

---

## 第二部分：Serena 配置详解

### 2.1 配置文件结构

**mcp-config.json** (API 容器内)：
```json
{
  "mcpServers": {
    "serena": {
      "profile": "${SERENA_MODE:-serena-remote}",
      "env": {},
      "enabled": true,
      "mode": "cold"
    }
  },
  "profiles": {
    "serena-local": {
      "command": "uvx",
      "args": [
        "--from",
        "git+https://github.com/oraios/serena",
        "serena",
        "start-mcp-server",
        "--transport",
        "stdio"
      ]
    },
    "serena-remote": {
      "command": "npx",
      "args": [
        "-y",
        "mcp-remote",
        "http://serena:8000/sse",
        "--allow-http"
      ]
    }
  }
}
```

### 2.2 Docker Compose 配置

**关键配置点**：
```yaml
serena:
  container_name: airis-serena
  profiles: ["serena-remote"]  # 需要显式启动
  image: ghcr.io/oraios/serena:latest
  command:
    - serena
    - start-mcp-server
    - --transport
    - sse
    - --port
    - "8000"
    - --context
    - ide-assistant
  volumes:
    # ⚠️ 关键：必须挂载包含项目的目录
    - ${HOST_WORKSPACE_DIR:-${HOME}}:/workspaces/projects:rw
  healthcheck:
    test: ["CMD-SHELL", "curl -f http://localhost:8000/health 2>/dev/null || exit 0"]
    interval: 30s
    timeout: 10s
    retries: 3
    start_period: 30s
```

### 2.3 启动 Serena

```bash
# 方式 1：使用 profile 启动
docker compose --profile serena-remote up -d serena

# 方式 2：在 docker-compose.yml 中移除 profiles 字段（使其默认启动）

# 验证 Serena 已启动
docker compose ps serena
# 应显示 "Up XX seconds (healthy)"
```

---

## 第三部分：Serena Onboarding 流程

### 3.1 激活项目

#### 方法 A：通过 airis-mcp-gateway

```javascript
// 1. 查找 Serena 工具
airis-find(query="serena")

// 2. 激活项目（容器内路径）
airis-exec(
  tool="serena:activate_project",
  arguments={
    "project": "/workspaces/projects/Software/utility/Reference/airis-mcp-gateway"
  }
)
```

**路径映射关系**：
```
宿主机: /home/howie/Software/utility/Reference/airis-mcp-gateway
    ↓ 通过 volume 挂载
容器内: /workspaces/projects/Software/utility/Reference/airis-mcp-gateway
```

#### 方法 B：直接使用本地 Serena MCP

```javascript
// 如果已在 .claude.json 中配置本地 Serena
mcp__serena__activate_project(project=".")
```

### 3.2 Onboarding 标准流程

**Step 1: 项目结构探索**
```bash
# 列出根目录
list_dir(recursive=false, relative_path=".")

# 列出关键子目录
list_dir(recursive=true, relative_path="apps")
list_dir(recursive=false, relative_path="docs")
```

**Step 2: 关键文档读取**
```bash
# 读取项目概览
Read(README.md, limit=100)
Read(ARCHITECTURE.md, limit=50)
Read(CLAUDE.md)

# 读取配置文件
Read(devbox.json)
Read(Taskfile.yml, limit=80)
Read(mcp-config.json)
```

**Step 3: 代码符号分析**
```bash
# 获取核心模块概览
get_symbols_overview(
  relative_path="apps/api/src/app/core/process_manager.py",
  depth=0
)

# 深入分析关键类
find_symbol(
  name_path_pattern="ProcessManager",
  relative_path="apps/api/src/app/core/process_manager.py",
  depth=1
)
```

**Step 4: 创建 Memory 文件**

创建以下核心 memories：

1. **project_overview.md** - 项目目的、架构、快速开始
2. **codebase_structure.md** - 目录结构、关键文件
3. **code_style_conventions.md** - 编码规范、模式
4. **development_commands.md** - 开发命令、测试流程
5. **task_completion_checklist.md** - 质量检查清单
6. **core_architecture_components.md** - 核心组件详解
7. **onboarding_summary.md** - Onboarding 总结

```bash
write_memory(
  memory_file_name="project_overview.md",
  content="[详细内容...]"
)
```

---

## 第四部分：遇到的问题与解决方案

### 4.1 问题：Serena 启动超时

**现象**：
```
[ProcessRunner] serena initialize failed:
{'code': -32603, 'message': 'Request timeout after 60.0s'}
```

**原因**：
- `serena-local` profile 需要从 GitHub 克隆并安装
- 网络或 PyPI 镜像源速度慢

**解决方案**：
1. **使用 Docker 版本**（推荐）：
   ```bash
   # 修改 mcp-config.json
   "serena": {
     "profile": "serena-remote",  # 而不是 serena-local
     ...
   }

   # 启动 Serena Docker 容器
   docker compose --profile serena-remote up -d serena
   ```

2. **本地预安装**（备选）：
   ```bash
   # 预先安装 Serena
   uvx --from git+https://github.com/oraios/serena serena --version

   # 这样后续启动会更快
   ```

### 4.2 问题：项目路径激活失败

**现象**：
```
ProjectNotFoundError - Project '/workspaces/projects/...' not found
```

**原因**：
- Docker volume 挂载路径不匹配
- Serena 容器内工作目录为 `/workspaces/serena`
- 项目路径需要相对于挂载点

**解决方案**：
```yaml
# 修改 docker-compose.yml
volumes:
  # 错误：只挂载 ${HOME}/github
  # - ${HOME}/github:/workspaces/projects:rw

  # 正确：挂载整个 HOME 目录
  - ${HOME}:/workspaces/projects:rw
```

然后使用完整路径：
```bash
# 宿主机: /home/howie/Software/utility/Reference/airis-mcp-gateway
# 容器内: /workspaces/projects/Software/utility/Reference/airis-mcp-gateway

airis-exec(
  tool="serena:activate_project",
  arguments={
    "project": "/workspaces/projects/Software/utility/Reference/airis-mcp-gateway"
  }
)
```

### 4.3 问题：Dynamic MCP 工具缓存未刷新

**现象**：
```
airis-find(query="serena") → Found 0 tools
```

**原因**：
- Serena 是 COLD 服务器，工具缓存未初始化
- Dynamic MCP 默认只缓存 HOT 服务器的工具

**解决方案**：
1. **首次调用触发启动**：
   ```bash
   # 直接调用 Serena 工具会触发服务器启动
   airis-exec(
     tool="serena:list_memories",
     arguments={}
   )
   ```

2. **修改为 HOT 模式**（可选）：
   ```json
   // mcp-config.json
   "serena": {
     "profile": "serena-remote",
     "mode": "hot"  // 改为 hot，启动时预热
   }
   ```

### 4.4 问题：Memory 迁移困难

**现象**：
- 本地 Serena 和 Docker Serena 使用不同的存储位置
- 无法直接通过 API 迁移 memories

**解决方案**：

**方案 A：共享存储目录**（推荐）
```yaml
# docker-compose.yml
serena:
  volumes:
    - ${HOME}:/workspaces/projects:rw
    - ${HOME}/.serena:/workspaces/serena/.serena:rw  # 共享 memories
```

**方案 B：手动复制**
```bash
# 本地 Serena memories 位置
~/.serena/projects/airis-mcp-gateway/memories/

# 复制到 Docker 容器（如果不共享）
docker cp ~/.serena/ airis-serena:/workspaces/serena/.serena
```

**方案 C：通过 API 重新创建**
```python
# 读取本地 memories
local_memories = mcp__serena__list_memories()

for memory in local_memories:
    content = mcp__serena__read_memory(memory)

    # 写入到 Docker Serena
    airis-exec(
        tool="serena:write_memory",
        arguments={
            "memory_file_name": memory,
            "content": content
        }
    )
```

---

## 第五部分：最佳实践

### 5.1 项目 Onboarding Checklist

- [ ] **环境检查**
  - [ ] Docker 和 Docker Compose 已安装
  - [ ] airis-mcp-gateway 正在运行 (`task docker:up`)
  - [ ] Serena 容器已启动 (`docker compose ps serena`)

- [ ] **配置验证**
  - [ ] `mcp-config.json` 中 Serena 配置正确
  - [ ] Docker volume 挂载路径包含项目目录
  - [ ] API 容器可以访问 Serena (`curl http://localhost:9400/health`)

- [ ] **项目激活**
  - [ ] 使用正确的容器内路径激活项目
  - [ ] 验证项目已激活 (`airis-exec serena:list_memories`)

- [ ] **信息收集**
  - [ ] 列出项目结构 (`list_dir`)
  - [ ] 读取关键文档 (README, ARCHITECTURE, etc.)
  - [ ] 分析代码符号 (`get_symbols_overview`, `find_symbol`)
  - [ ] 检查配置文件 (package.json, Taskfile, etc.)

- [ ] **Memory 创建**
  - [ ] project_overview.md
  - [ ] codebase_structure.md
  - [ ] code_style_conventions.md
  - [ ] development_commands.md
  - [ ] task_completion_checklist.md
  - [ ] core_architecture_components.md (如需要)
  - [ ] onboarding_summary.md

- [ ] **验证**
  - [ ] 所有 memories 已成功创建
  - [ ] 跨会话测试：重启并验证 memories 可访问

### 5.2 Memory 文件标准模板

#### project_overview.md 模板
```markdown
# [项目名] - Project Overview

## Project Purpose
[1-2段落描述项目目的和核心价值]

## Key Responsibilities
- **[职责1]**: [描述]
- **[职责2]**: [描述]

## Architecture
```
[ASCII 架构图]
```

## What It Is NOT
- [不做什么1]
- [不做什么2]

## Quick Start
```bash
[关键启动命令]
```

## Important Constraints
1. [约束1]
2. [约束2]

## Tech Stack
- **Language**: [主要语言]
- **Framework**: [框架]
- **Key Dependencies**: [关键依赖]
```

#### development_commands.md 模板
```markdown
# [项目名] - Development Commands

## Environment Setup
[环境准备命令]

## Task Runner
[任务运行器说明]

### [分类1]
```bash
command1  # 描述
command2  # 描述
```

### [分类2]
[...]

## Key Endpoints (Testing)
[API 端点列表]

## Code Changes & Restart
[代码修改后的重启流程]
```

### 5.3 Token 优化策略

**问题**：大文档读取会消耗大量 tokens

**策略**：

1. **使用 limit 参数**：
   ```bash
   Read(file_path="README.md", limit=100)  # 只读前100行
   ```

2. **分段读取**：
   ```bash
   # 第一次读取概览部分
   Read(file_path="ARCHITECTURE.md", limit=50)

   # 根据需要读取后续部分
   Read(file_path="ARCHITECTURE.md", limit=50, offset=50)
   ```

3. **使用 Doc Guard 工具**（如果可用）：
   ```bash
   python $HOME/.claude/commands/scripts/doc_guard.py \
     --docs "PLANNING.md,TASK.md" \
     --sections '{"docs/large_guide.md": ["Step 3", "MCP Integration"]}'
   ```

4. **优先使用符号工具**：
   ```bash
   # 不要：直接读取整个文件
   Read(file_path="process_manager.py")

   # 推荐：先获取概览，再按需读取
   get_symbols_overview(relative_path="process_manager.py", depth=0)
   find_symbol(name_path_pattern="ProcessManager", depth=1)
   ```

### 5.4 Claude Code MCP 配置管理

**推荐配置结构**：

```json
// ~/.claude.json
{
  "mcpServers": {
    "airis-mcp-gateway": {
      "type": "sse",
      "url": "http://localhost:9400/sse",
      "enabled": true
    }
  },
  "_disabled_mcpServers": {
    "serena": {
      "type": "stdio",
      "command": "uvx",
      "args": ["--from", "git+https://github.com/oraios/serena", ...]
    },
    "context7": {...},
    "sequential-thinking": {...}
  }
}
```

**优势**：
- ✅ 只保留一个 MCP 入口（airis-mcp-gateway）
- ✅ 所有工具通过 gateway 访问，统一管理
- ✅ 禁用的服务器保留在 `_disabled_mcpServers` 中，便于重新启用
- ✅ 减少 Claude Code 启动时的 MCP 服务器初始化时间

---

## 第六部分：故障排查指南

### 6.1 Serena 无法连接

**检查步骤**：

1. **验证容器状态**：
   ```bash
   docker compose ps serena
   # 应显示 "Up" 和 "healthy"
   ```

2. **检查健康检查**：
   ```bash
   docker compose logs serena | tail -20
   # 查找启动错误或健康检查失败
   ```

3. **手动测试健康端点**：
   ```bash
   # 从宿主机
   curl http://localhost:8000/health  # 应该失败（未暴露端口）

   # 从容器内
   docker exec airis-serena curl -f http://localhost:8000/health
   ```

4. **验证 API 可访问 Serena**：
   ```bash
   # 进入 API 容器
   docker exec -it airis-mcp-gateway bash
   curl http://serena:8000/health
   ```

### 6.2 工具调用失败

**问题排查**：

1. **检查工具是否可用**：
   ```bash
   curl http://localhost:9400/process/tools | jq '.[] | select(.server_name == "serena")'
   ```

2. **检查服务器状态**：
   ```bash
   curl http://localhost:9400/api/tools/status | jq '.servers[] | select(.name == "serena")'
   ```

3. **查看 API 日志**：
   ```bash
   docker compose logs api --tail 50 | grep -i serena
   ```

4. **使用 Dynamic MCP meta-tools 测试**：
   ```bash
   # 1. 查找工具
   airis-find(query="memory")

   # 2. 获取 schema
   airis-schema(tool="serena:list_memories")

   # 3. 执行工具
   airis-exec(tool="serena:list_memories", arguments={})
   ```

### 6.3 性能问题

**症状**：工具调用缓慢

**排查**：

1. **检查 COLD 服务器启动时间**：
   ```bash
   # 首次调用会触发服务器启动（可能需要30-60秒）
   docker compose logs api | grep "serena started"
   ```

2. **改为 HOT 模式**（如果经常使用）：
   ```json
   // mcp-config.json
   "serena": {
     "mode": "hot"  // 启动时预热
   }
   ```

3. **检查 idle-kill 设置**：
   ```bash
   # 默认120秒无活动后终止
   # 如需调整，设置环境变量
   PROCESS_MANAGER_IDLE_TIMEOUT=300  # 5分钟
   ```

---

## 第七部分：进阶技巧

### 7.1 自动化 Onboarding 脚本

```bash
#!/bin/bash
# auto-onboarding.sh

PROJECT_NAME=$1
PROJECT_PATH=$2

echo "Starting onboarding for $PROJECT_NAME..."

# 1. 激活项目
curl -X POST http://localhost:9400/process/tools/call \
  -H "Content-Type: application/json" \
  -d '{
    "server_name": "serena",
    "tool_name": "activate_project",
    "arguments": {"project": "'$PROJECT_PATH'"}
  }'

# 2. 检查 onboarding 状态
curl -X POST http://localhost:9400/process/tools/call \
  -H "Content-Type: application/json" \
  -d '{
    "server_name": "serena",
    "tool_name": "check_onboarding_performed",
    "arguments": {}
  }'

# 3. 如果未 onboarding，创建基础 memories
# [...]

echo "Onboarding complete!"
```

### 7.2 批量项目管理

```python
# manage_projects.py
import requests

API_BASE = "http://localhost:9400"

def activate_project(project_path):
    """激活项目"""
    response = requests.post(
        f"{API_BASE}/process/tools/call",
        json={
            "server_name": "serena",
            "tool_name": "activate_project",
            "arguments": {"project": project_path}
        }
    )
    return response.json()

def list_all_memories():
    """列出所有 memories"""
    response = requests.post(
        f"{API_BASE}/process/tools/call",
        json={
            "server_name": "serena",
            "tool_name": "list_memories",
            "arguments": {}
        }
    )
    return response.json()

# 使用示例
projects = [
    "/workspaces/projects/project1",
    "/workspaces/projects/project2"
]

for project in projects:
    print(f"Processing {project}...")
    activate_project(project)
    memories = list_all_memories()
    print(f"  Found {len(memories)} memories")
```

### 7.3 Memory 模板系统

创建可重用的 memory 模板：

```bash
# templates/project_overview_template.md
# {{PROJECT_NAME}} - Project Overview

## Project Purpose
{{PROJECT_PURPOSE}}

## Key Responsibilities
{{RESPONSIBILITIES}}

## Architecture
{{ARCHITECTURE}}

## Tech Stack
- **Language**: {{PRIMARY_LANGUAGE}}
- **Framework**: {{FRAMEWORK}}
```

使用脚本填充：
```python
# generate_memory.py
import os
from string import Template

def generate_memory(template_path, output_path, variables):
    with open(template_path) as f:
        template = Template(f.read())

    content = template.substitute(**variables)

    # 写入到 Serena
    # airis-exec(tool="serena:write_memory", ...)
```

---

## 第八部分：参考资料

### 8.1 相关文档

- **airis-mcp-gateway**:
  - README.md - 快速开始和概览
  - ARCHITECTURE.md - 系统架构详解
  - docs/MIGRATION.md - 迁移指南

- **Serena**:
  - https://github.com/oraios/serena - 官方仓库
  - Serena Instructions Manual (通过 `initial_instructions` 工具)

- **Claude Code**:
  - https://code.claude.com/docs - 官方文档
  - MCP 集成指南

### 8.2 关键命令速查

```bash
# Docker 管理
task docker:up                  # 启动 gateway
task docker:restart             # 重启 API
docker compose --profile serena-remote up -d  # 启动 Serena

# 测试和验证
task test:health                # 健康检查
task test:status                # 服务器状态
curl http://localhost:9400/api/tools/combined  # 所有工具

# Serena 工具（通过 airis-mcp-gateway）
airis-find(query="serena")      # 查找 Serena 工具
airis-exec(tool="serena:activate_project", ...)  # 激活项目
airis-exec(tool="serena:list_memories", ...)     # 列出 memories
```

### 8.3 常见错误代码

| 错误代码 | 含义 | 解决方案 |
|---------|------|---------|
| -32603 | Request timeout | 检查服务器启动状态，增加超时时间 |
| -32001 | Operation aborted | 检查配置文件，重启 API 容器 |
| -32602 | Invalid params | 验证工具参数格式，使用 airis-schema 获取定义 |
| ProjectNotFoundError | 项目路径无效 | 检查 volume 挂载和容器内路径 |

---

## 总结

本次 onboarding 过程的核心经验：

1. **架构理解是基础**
   - 理解 Dynamic MCP 的 3-tool 模式
   - 理解容器间通信和路径映射
   - 理解 HOT/COLD 服务器的区别

2. **配置是关键**
   - Docker volume 挂载必须包含项目目录
   - mcp-config.json 中的 profile 设置要正确
   - .claude.json 中只保留 airis-mcp-gateway

3. **工具使用要规范**
   - 优先使用符号工具而非全文读取
   - 使用 limit 参数控制 token 消耗
   - 并行调用独立工具提高效率

4. **问题解决要系统**
   - 先验证容器状态
   - 再检查网络连通性
   - 最后查看日志定位问题

5. **Documentation 是核心输出**
   - 创建结构化的 memory 文件
   - 遵循标准模板确保一致性
   - 注重跨会话的可复用性

---

**最后更新**: 2025-12-29
**版本**: v1.0
**作者**: Onboarding Session with Serena MCP
