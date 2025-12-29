# AIRIS Agent MCP 使用注意事项

**版本**: 1.0
**最后更新**: 2025-12-29
**适用范围**: AIRIS MCP Gateway 中的 AIRIS Agent MCP 服务器

---

## 概述

AIRIS Agent MCP 是一个智能编排和自动化服务器，提供项目索引、深度研究、代码生成、MCP 服务器管理等高级功能。

**服务器信息**:
- **Runner**: uvx (git+https://github.com/agiletec-inc/airis-agent)
- **Mode**: COLD（按需启动）
- **端口**: 通过 AIRIS MCP Gateway 代理
- **工具数量**: 15 个工具

---

## 常见错误和修复

### 1. API 连接失败错误

#### 错误示例

```
Error: HTTPConnectionPool(host='api.gateway.localhost', port=9400): Max retries exceeded
```

#### 原因分析

AIRIS Agent 的某些工具（如 `airis_enable_mcp_server`、`airis_disable_mcp_server`）需要连接到 Gateway API 服务器。连接失败可能是由于：
- Gateway API 未启动
- 网络配置错误
- 环境变量 `API_URL` 未正确设置

#### 修复方法

**步骤 1: 检查 Gateway API 状态**

```bash
# 检查 API 容器是否运行
docker ps | grep airis-mcp-gateway

# 检查 API 健康状态
curl http://localhost:9400/health
```

**步骤 2: 验证环境变量**

```bash
# 在 mcp-config.json 中检查 API_URL
cat mcp-config.json | jq '.mcpServers."airis-agent".env'
```

**步骤 3: 重启服务**

```bash
# 重启 Gateway
cd /path/to/airis-mcp-gateway
docker compose restart
```

---

### 2. 项目索引生成失败

#### 错误示例

```
Error: Permission denied: /path/to/repo
```

#### 原因分析

`airis_repo_index` 需要读取整个项目目录，可能遇到权限问题或路径不存在。

#### 修复方法

**步骤 1: 验证路径**

```typescript
// ❌ 错误：使用相对路径
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_repo_index",
  arguments: {
    repo_path: "./project"  // 相对路径可能失败
  }
})

// ✅ 正确：使用绝对路径
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_repo_index",
  arguments: {
    repo_path: "/home/user/projects/myproject"  // 绝对路径
  }
})
```

**步骤 2: 检查权限**

```bash
# 确保目录可读
ls -la /path/to/repo

# 如果需要，修改权限
chmod -R 755 /path/to/repo
```

---

### 3. 置信度检查失败

#### 错误示例

```
Error: Confidence score 0.65 below threshold 0.90
```

#### 原因分析

AIRIS Agent 使用 PDCA 循环和置信度门控（默认 90% 阈值）。如果系统对任务的置信度不足，会拒绝执行。

#### 修复方法

**选项 1: 调整置信度阈值**

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "execute",
    args: { target: "feature_name" },
    policy: {
      confidence_floor: 0.7  // 降低到 70%
    }
  }
})
```

**选项 2: 提供更多上下文**

```typescript
// 先进行调查，提高置信度
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "retrieve",
    args: { topic: "feature requirements" }
  }
})

// 然后执行任务（置信度已提高）
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "execute",
    args: { target: "feature_name" }
  }
})
```

---

## AIRIS Agent MCP 工具参考

### 核心编排工具

#### airis_do

**描述**: AIRIS 编排器 - 所有操作的单一入口点。支持 7 种意图：search.docs、search.web、edit、retrieve、record、plan、execute、summarize。使用 PDCA 循环和置信度门控（90% 阈值）。

**参数签名**:

```json
{
  "properties": {
    "intent": {
      "type": "string",
      "enum": [
        "search.docs",
        "search.web",
        "edit",
        "retrieve",
        "record",
        "plan",
        "execute",
        "summarize"
      ],
      "description": "操作意图"
    },
    "args": {
      "type": "object",
      "description": "意图特定的参数（如 edit 的 {target, change}）"
    },
    "policy": {
      "type": "object",
      "description": "执行策略",
      "properties": {
        "time_budget_ms": {
          "type": "integer",
          "default": 90000
        },
        "token_budget": {
          "type": "integer",
          "default": 30000
        },
        "confidence_floor": {
          "type": "number",
          "default": 0.9
        },
        "max_retries": {
          "type": "integer",
          "default": 3
        }
      }
    },
    "trace": {
      "type": "boolean",
      "description": "启用执行追踪以进行调试",
      "default": false
    }
  },
  "required": ["intent", "args"]
}
```

**使用示例**:

```typescript
// 搜索官方文档
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "search.docs",
    args: {
      query: "React hooks best practices",
      framework: "react"
    }
  }
})

// Web 搜索
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "search.web",
    args: {
      query: "Python async performance optimization 2025",
      max_results: 10
    }
  }
})

// 代码编辑
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "edit",
    args: {
      target: "src/components/Header.tsx",
      change: "Add dark mode toggle button"
    }
  }
})

// 检索项目信息
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "retrieve",
    args: {
      topic: "authentication implementation"
    }
  }
})

// 记录观察结果
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "record",
    args: {
      observation: "API rate limit is 100 req/min",
      context: "Performance testing"
    }
  }
})

// 生成计划
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "plan",
    args: {
      goal: "Implement user registration feature"
    }
  }
})

// 执行任务（带置信度门控）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "execute",
    args: {
      plan_id: "plan_123"
    },
    policy: {
      confidence_floor: 0.85,
      time_budget_ms: 120000
    },
    trace: true
  }
})

// 摘要生成
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "summarize",
    args: {
      content: "Long document text...",
      format: "bullet_points"
    }
  }
})
```

---

#### airis_agent

**描述**: Airis Agent 编排 - 会话控制器，协调调查、实施和审查工作流，具有强制性置信度检查。

**参数签名**:

```json
{
  "properties": {
    "task": {
      "type": "string",
      "description": "任务描述或 'session_start' 进行初始化"
    },
    "session_start": {
      "type": "boolean",
      "description": "设为 true 进行会话启动协议",
      "default": false
    }
  },
  "required": ["task"]
}
```

**使用示例**:

```typescript
// 会话启动
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_agent",
  arguments: {
    task: "session_start",
    session_start: true
  }
})

// 执行任务（完整工作流）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_agent",
  arguments: {
    task: "Implement user authentication with JWT tokens"
  }
})
```

---

### 项目分析工具

#### airis_repo_index

**描述**: 生成 PROJECT_INDEX.{md,json} 和代码库结构。可选磁盘输出。94% token 减少用于上下文。

**参数签名**:

```json
{
  "properties": {
    "repo_path": {
      "type": "string",
      "description": "仓库的绝对路径"
    },
    "mode": {
      "type": "string",
      "enum": ["quick", "full", "update"],
      "default": "full",
      "description": "索引深度"
    },
    "include_docs": {
      "type": "boolean",
      "default": true,
      "description": "包含文档文件"
    },
    "include_tests": {
      "type": "boolean",
      "default": true,
      "description": "包含测试文件"
    },
    "max_entries": {
      "type": "integer",
      "default": 10,
      "description": "每个类别的最大条目数"
    },
    "output_dir": {
      "type": "string",
      "description": "可选：写入索引文件的目录"
    }
  },
  "required": ["repo_path"]
}
```

**使用示例**:

```typescript
// 快速索引（仅顶层结构）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_repo_index",
  arguments: {
    repo_path: "/home/user/projects/myapp",
    mode: "quick"
  }
})

// 完整索引（默认）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_repo_index",
  arguments: {
    repo_path: "/home/user/projects/myapp",
    mode: "full",
    include_docs: true,
    include_tests: true
  }
})

// 增量更新索引
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_repo_index",
  arguments: {
    repo_path: "/home/user/projects/myapp",
    mode: "update"
  }
})

// 输出到文件
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_repo_index",
  arguments: {
    repo_path: "/home/user/projects/myapp",
    output_dir: "/home/user/projects/myapp/docs"
  }
})
```

---

#### airis_docs_optimize

**描述**: 文档优化 - 分析项目文档以检测冗余、过时内容和结构问题。

**参数签名**:

```json
{
  "properties": {
    "docs_path": {
      "type": "string",
      "description": "文档目录的路径"
    },
    "fix": {
      "type": "boolean",
      "default": false,
      "description": "自动修复检测到的问题"
    }
  },
  "required": ["docs_path"]
}
```

**使用示例**:

```typescript
// 分析文档（仅报告问题）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_docs_optimize",
  arguments: {
    docs_path: "/home/user/projects/myapp/docs"
  }
})

// 分析并自动修复
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_docs_optimize",
  arguments: {
    docs_path: "/home/user/projects/myapp/docs",
    fix: true
  }
})
```

---

### 研究工具

#### airis_deep_research

**描述**: 创建 wave/queries 计划进行多步研究。返回发现、来源和置信度分数。与 Tavily（Web 搜索）和 Context7（官方文档）集成。

**参数签名**:

```json
{
  "properties": {
    "query": {
      "type": "string",
      "description": "要调查的研究查询"
    },
    "depth": {
      "type": "string",
      "enum": ["quick", "standard", "deep", "exhaustive"],
      "default": "standard",
      "description": "研究深度级别"
    },
    "constraints": {
      "type": "array",
      "items": {"type": "string"},
      "default": [],
      "description": "额外的约束或关注领域"
    },
    "seed_sources": {
      "type": "array",
      "items": {"type": "string"},
      "default": [],
      "description": "起始来源"
    }
  },
  "required": ["query"]
}
```

**使用示例**:

```typescript
// 快速研究
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_deep_research",
  arguments: {
    query: "Best practices for React Server Components",
    depth: "quick"
  }
})

// 标准研究（默认）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_deep_research",
  arguments: {
    query: "Microservices authentication patterns",
    depth: "standard"
  }
})

// 深度研究（带约束）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_deep_research",
  arguments: {
    query: "GraphQL vs REST performance comparison",
    depth: "deep",
    constraints: [
      "Focus on large-scale applications",
      "Include real-world benchmarks"
    ]
  }
})

// 详尽研究（带种子来源）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_deep_research",
  arguments: {
    query: "Zero-trust security architecture",
    depth: "exhaustive",
    seed_sources: [
      "https://www.nist.gov/zero-trust-architecture",
      "https://www.microsoft.com/en-us/security/zero-trust"
    ]
  }
})
```

---

### 置信度和规划工具

#### airis_confidence

**描述**: 在执行前检查目标/计划的置信度。返回分数、建议操作和计划预览。

**参数签名**:

```json
{
  "properties": {
    "goal": {
      "type": "string",
      "description": "要评估的目标或任务"
    }
  },
  "required": ["goal"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_confidence",
  arguments: {
    goal: "Implement OAuth2 authentication flow"
  }
})
```

---

#### airis_confidence_check

**描述**: 实施前置信度评估。返回分数（0.0-1.0）、操作（继续/调查/拒绝）和理由。

**参数签名**:

```json
{
  "properties": {
    "task": {
      "type": "string",
      "description": "要评估的任务"
    }
  },
  "required": ["task"]
}
```

**使用示例**:

```typescript
const check = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_confidence_check",
  arguments: {
    task: "Refactor database schema to support multi-tenancy"
  }
})

// 响应示例:
// {
//   "score": 0.75,
//   "action": "investigate",
//   "reasoning": "Need more context about existing schema and tenant isolation requirements"
// }
```

---

#### airis_plan_preview

**描述**: 预览执行计划为 DAG（不执行）。返回步骤、依赖关系和预配置的工具。

**参数签名**:

```json
{
  "properties": {
    "goal": {
      "type": "string",
      "description": "要规划的目标"
    }
  },
  "required": ["goal"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_plan_preview",
  arguments: {
    goal: "Add logging to all API endpoints"
  }
})
```

---

#### airis_execute_step

**描述**: 从计划中执行特定步骤（用于调试/重试）。

**参数签名**:

```json
{
  "properties": {
    "plan_id": {
      "type": "string",
      "description": "计划标识符"
    },
    "step_id": {
      "type": "string",
      "description": "步骤标识符"
    }
  },
  "required": ["plan_id", "step_id"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_execute_step",
  arguments: {
    plan_id: "plan_abc123",
    step_id: "step_2"
  }
})
```

---

### MCP 服务器管理工具

#### airis_list_mcp_servers

**描述**: 列出 Gateway 管理的所有 MCP 服务器及其状态（启用/禁用）。使用此工具查看哪些服务器可用。

**参数签名**:

```json
{
  "properties": {}
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_list_mcp_servers",
  arguments: {}
})
```

---

#### airis_get_mcp_server_status

**描述**: 获取特定 MCP 服务器的详细状态，包括启用状态、描述和配置。

**参数签名**:

```json
{
  "properties": {
    "server_name": {
      "type": "string",
      "description": "MCP 服务器名称"
    }
  },
  "required": ["server_name"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_get_mcp_server_status",
  arguments: {
    server_name: "tavily"
  }
})
```

---

#### airis_enable_mcp_server

**描述**: 按名称启用 MCP 服务器。当您需要特定工具时使用此工具。启用后服务器立即可用。

**参数签名**:

```json
{
  "properties": {
    "server_name": {
      "type": "string",
      "description": "要启用的 MCP 服务器名称（如 'time'、'tavily'、'context7'）"
    },
    "gateway_api_url": {
      "type": "string",
      "description": "覆盖 Gateway API URL（可选）"
    }
  },
  "required": ["server_name"]
}
```

**使用示例**:

```typescript
// 启用 Tavily（Web 搜索）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_enable_mcp_server",
  arguments: {
    server_name: "tavily"
  }
})

// 启用 Context7（官方文档）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_enable_mcp_server",
  arguments: {
    server_name: "context7"
  }
})
```

---

#### airis_disable_mcp_server

**描述**: 按名称禁用 MCP 服务器。完成任务后使用此工具以优化 token 使用。禁用的服务器在重新启用前不会消耗上下文。

**参数签名**:

```json
{
  "properties": {
    "server_name": {
      "type": "string",
      "description": "要禁用的 MCP 服务器名称"
    },
    "gateway_api_url": {
      "type": "string",
      "description": "覆盖 Gateway API URL（可选）"
    }
  },
  "required": ["server_name"]
}
```

**使用示例**:

```typescript
// 禁用 Tavily（节省 token）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_disable_mcp_server",
  arguments: {
    server_name: "tavily"
  }
})
```

---

### 其他工具

#### airis_record

**描述**: 将观察结果记录到内存（mindbase/memory）。存储事实、学习和上下文以供将来参考。

**参数签名**:

```json
{
  "properties": {
    "observation": {
      "type": "string",
      "description": "要记录的观察或发现"
    },
    "context": {
      "type": "string",
      "description": "上下文或类别"
    },
    "metadata": {
      "type": "object",
      "description": "额外的元数据"
    }
  },
  "required": ["observation"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_record",
  arguments: {
    observation: "API endpoint /users requires authentication header",
    context: "API Documentation",
    metadata: {
      endpoint: "/users",
      method: "GET",
      auth_type: "Bearer"
    }
  }
})
```

---

#### airis_sync_manifest

**描述**: 从文件系统结构同步 manifest.toml，保留注释。发现 apps、libs 和工作区。

**参数签名**:

```json
{
  "properties": {
    "manifest_path": {
      "type": "string",
      "description": "manifest.toml 文件路径"
    }
  },
  "required": ["manifest_path"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_sync_manifest",
  arguments: {
    manifest_path: "/home/user/projects/myapp/manifest.toml"
  }
})
```

---

## 完整工具列表

| 工具名称 | 描述 | 类别 |
|---------|------|------|
| airis_do | 编排器 - 所有操作的单一入口点 | 核心 |
| airis_agent | 会话控制器 - 协调工作流 | 核心 |
| airis_repo_index | 生成项目索引（94% token 减少） | 分析 |
| airis_docs_optimize | 文档优化和结构分析 | 分析 |
| airis_deep_research | 多步研究（Tavily + Context7） | 研究 |
| airis_confidence | 目标置信度检查 | 规划 |
| airis_confidence_check | 实施前置信度评估 | 规划 |
| airis_plan_preview | DAG 计划预览（不执行） | 规划 |
| airis_execute_step | 执行特定计划步骤 | 执行 |
| airis_list_mcp_servers | 列出所有 MCP 服务器 | 管理 |
| airis_get_mcp_server_status | 获取服务器详细状态 | 管理 |
| airis_enable_mcp_server | 启用 MCP 服务器 | 管理 |
| airis_disable_mcp_server | 禁用 MCP 服务器 | 管理 |
| airis_record | 记录观察到内存 | 其他 |
| airis_sync_manifest | 同步 manifest.toml | 其他 |

---

## 最佳实践

### 1. 项目开始工作流

```typescript
// Step 1: 生成项目索引
const index = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_repo_index",
  arguments: {
    repo_path: "/home/user/projects/myapp",
    mode: "full"
  }
})

// Step 2: 检查置信度
const confidence = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_confidence_check",
  arguments: {
    task: "Add authentication to API"
  }
})

// Step 3: 如果置信度足够，执行任务
if (confidence.score >= 0.9) {
  await mcp__airis-mcp-gateway__airis-exec({
    tool: "airis-agent:airis_do",
    arguments: {
      intent: "execute",
      args: { target: "Add authentication to API" }
    }
  })
}
```

---

### 2. 研究驱动开发

```typescript
// Step 1: 深度研究最佳实践
const research = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_deep_research",
  arguments: {
    query: "JWT authentication best practices 2025",
    depth: "deep"
  }
})

// Step 2: 基于研究结果实施
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "execute",
    args: {
      target: "Implement JWT authentication",
      context: research.findings
    }
  }
})

// Step 3: 记录实施细节
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_record",
  arguments: {
    observation: "Implemented JWT with 15min expiry and refresh tokens",
    context: "Authentication"
  }
})
```

---

### 3. MCP 服务器动态管理

```typescript
// Step 1: 列出可用服务器
const servers = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_list_mcp_servers",
  arguments: {}
})

// Step 2: 启用需要的服务器
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_enable_mcp_server",
  arguments: {
    server_name: "tavily"
  }
})

// Step 3: 使用服务器工具
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "search.web",
    args: { query: "React 19 new features" }
  }
})

// Step 4: 完成后禁用（节省 token）
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_disable_mcp_server",
  arguments: {
    server_name: "tavily"
  }
})
```

---

### 4. 置信度门控工作流

```typescript
// Step 1: 检查任务置信度
const check = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_confidence_check",
  arguments: {
    task: "Refactor authentication module"
  }
})

// Step 2: 根据置信度采取行动
if (check.score >= 0.9) {
  // 置信度高 - 直接执行
  await mcp__airis-mcp-gateway__airis-exec({
    tool: "airis-agent:airis_do",
    arguments: {
      intent: "execute",
      args: { target: "Refactor authentication module" }
    }
  })
} else if (check.score >= 0.7) {
  // 置信度中等 - 先调查
  const research = await mcp__airis-mcp-gateway__airis-exec({
    tool: "airis-agent:airis_deep_research",
    arguments: {
      query: "Authentication module refactoring patterns",
      depth: "standard"
    }
  })

  // 然后执行
  await mcp__airis-mcp-gateway__airis-exec({
    tool: "airis-agent:airis_do",
    arguments: {
      intent: "execute",
      args: {
        target: "Refactor authentication module",
        context: research.findings
      }
    }
  })
} else {
  // 置信度低 - 请求更多信息
  console.log("Need more context:", check.reasoning)
}
```

---

## 常见问题 FAQ

### Q1: airis_do 的不同意图有什么区别？

**答**:

| 意图 | 用途 | 示例 |
|------|------|------|
| search.docs | 搜索官方文档（Context7） | "React hooks API" |
| search.web | Web 搜索（Tavily） | "Python async best practices 2025" |
| edit | 代码编辑 | "Add error handling to API" |
| retrieve | 检索项目信息 | "How is auth implemented?" |
| record | 记录观察 | "API uses Bearer tokens" |
| plan | 生成执行计划 | "Implement user registration" |
| execute | 执行任务 | "Add logging to endpoints" |
| summarize | 生成摘要 | "Summarize meeting notes" |

---

### Q2: 如何调整置信度阈值？

**答**: 在 `policy` 中设置 `confidence_floor`：

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "execute",
    args: { target: "task" },
    policy: {
      confidence_floor: 0.75  // 75% 阈值
    }
  }
})
```

---

### Q3: airis_repo_index 生成的索引保存在哪里？

**答**: 默认返回 JSON 响应。使用 `output_dir` 参数保存到文件：

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_repo_index",
  arguments: {
    repo_path: "/path/to/repo",
    output_dir: "/path/to/repo/docs"
  }
})
// 生成: docs/PROJECT_INDEX.md 和 docs/PROJECT_INDEX.json
```

---

### Q4: airis_deep_research 的深度级别有什么区别？

**答**:

- **quick**: 1-2 个查询，基本信息（~30 秒）
- **standard**: 3-5 个查询，全面覆盖（~1 分钟）
- **deep**: 6-10 个查询，深入分析（~2 分钟）
- **exhaustive**: 10+ 个查询，详尽研究（~5 分钟）

---

### Q5: 如何启用执行追踪？

**答**: 设置 `trace: true`：

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_do",
  arguments: {
    intent: "execute",
    args: { target: "task" },
    trace: true  // 启用详细追踪
  }
})
```

---

## 调试技巧

### 1. 检查 AIRIS Agent 服务器状态

```bash
# 查看服务器日志
docker logs airis-mcp-gateway 2>&1 | grep airis-agent

# 检查服务器是否可用
curl http://localhost:9400/api/tools/status | jq '.servers."airis-agent"'
```

---

### 2. 使用计划预览调试

```typescript
// 先预览计划（不执行）
const plan = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_plan_preview",
  arguments: {
    goal: "Add caching to API"
  }
})

console.log("Steps:", plan.steps)
console.log("Dependencies:", plan.dependencies)

// 如果计划看起来正确，再执行
```

---

### 3. 逐步执行计划

```typescript
// 获取计划
const plan = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_plan_preview",
  arguments: { goal: "task" }
})

// 逐步执行（用于调试）
for (const step of plan.steps) {
  console.log("Executing step:", step.id)
  await mcp__airis-mcp-gateway__airis-exec({
    tool: "airis-agent:airis_execute_step",
    arguments: {
      plan_id: plan.id,
      step_id: step.id
    }
  })
}
```

---

## 相关文档

- [AIRIS MCP Gateway README](../../README.md)
- [AIRIS Agent GitHub](https://github.com/agiletec-inc/airis-agent)
- [Intent Routing 文档](../intent-routing.md)

---

## 版本历史

| 版本 | 日期 | 变更说明 |
|------|------|---------|
| 1.0 | 2025-12-29 | 初始版本，记录 15 个工具的完整参数签名和使用示例 |

---

**维护者**: 自动从使用经验中提炼
**反馈**: 如发现新的使用问题，请更新本文档
