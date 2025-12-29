# AIRIS Commands MCP 使用注意事项

**版本**: 1.0
**最后更新**: 2025-12-29
**适用范围**: AIRIS MCP Gateway 中的 AIRIS Commands MCP 服务器

---

## 概述

AIRIS Commands MCP 是一个配置管理服务器，提供 MCP 服务器配置的动态管理、配置文件保存/加载、批量启用/禁用等功能。

**服务器信息**:
- **Runner**: node (内置 JavaScript 服务器)
- **Mode**: HOT（始终运行）
- **端口**: 通过 AIRIS MCP Gateway 代理
- **工具数量**: 9 个工具
- **配置文件**: `/app/mcp-config.json`
- **配置文件目录**: `/app/profiles`

---

## 常见错误和修复

### 1. 配置文件不存在错误

#### 错误示例

```
Error: Profile 'my-profile' not found
```

#### 原因分析

尝试加载不存在的配置文件。

#### 修复方法

**步骤 1: 列出所有可用配置文件**

```typescript
const profiles = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_list",
  arguments: {}
})

console.log("Available profiles:", profiles)
```

**步骤 2: 使用正确的配置文件名**

```typescript
// ❌ 错误：使用不存在的配置文件
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_load",
  arguments: {
    profile_name: "nonexistent"
  }
})

// ✅ 正确：使用已保存的配置文件
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_load",
  arguments: {
    profile_name: "development"
  }
})
```

---

### 2. 服务器名称重复错误

#### 错误示例

```
Error: Server 'my-server' already exists
```

#### 原因分析

尝试添加已存在的服务器。

#### 修复方法

**选项 1: 使用不同的名称**

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_add_server",
  arguments: {
    name: "my-server-v2",  // 使用新名称
    command: "npx",
    args: ["-y", "my-mcp-server"]
  }
})
```

**选项 2: 先删除旧服务器**

```typescript
// 删除旧服务器
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_remove_server",
  arguments: {
    server_name: "my-server"
  }
})

// 添加新服务器
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_add_server",
  arguments: {
    name: "my-server",
    command: "npx",
    args: ["-y", "my-mcp-server@latest"]
  }
})
```

---

### 3. 配置修改未生效

#### 错误示例

```
修改了配置，但服务器仍然使用旧配置
```

#### 原因分析

配置修改后需要重启 Gateway 才能生效。

#### 修复方法

```bash
# 重启 Gateway（应用新配置）
cd /path/to/airis-mcp-gateway
docker compose restart
```

---

## AIRIS Commands MCP 工具参考

### 配置查询工具

#### airis_config_get

**描述**: 获取当前 MCP 配置（所有服务器及其设置）

**参数签名**:

```json
{
  "properties": {
    "server_name": {
      "type": "string",
      "description": "可选：仅获取特定服务器的配置"
    }
  },
  "required": []
}
```

**使用示例**:

```typescript
// 获取所有配置
const config = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_get",
  arguments: {}
})

console.log("All servers:", config.mcpServers)

// 获取特定服务器配置
const tavilyConfig = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_get",
  arguments: {
    server_name: "tavily"
  }
})

console.log("Tavily config:", tavilyConfig)
```

**响应示例**:

```json
{
  "mcpServers": {
    "tavily": {
      "command": "npx",
      "args": ["-y", "mcp-remote", "https://mcp.tavily.com/..."],
      "env": { "TAVILY_API_KEY": "tvly-..." },
      "enabled": true,
      "mode": "cold"
    },
    "serena": {
      "profile": "${SERENA_MODE:-serena-remote}",
      "env": {},
      "enabled": true,
      "mode": "hot"
    }
  },
  "profiles": {
    "serena-local": { ... },
    "serena-remote": { ... }
  },
  "log": {
    "level": "info"
  }
}
```

---

### 配置修改工具

#### airis_config_set_enabled

**描述**: 启用或禁用配置文件中的服务器

**参数签名**:

```json
{
  "properties": {
    "server_name": {
      "type": "string",
      "description": "服务器名称"
    },
    "enabled": {
      "type": "boolean",
      "description": "启用状态"
    }
  },
  "required": ["server_name", "enabled"]
}
```

**使用示例**:

```typescript
// 启用服务器
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_set_enabled",
  arguments: {
    server_name: "time",
    enabled: true
  }
})

// 禁用服务器
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_set_enabled",
  arguments: {
    server_name: "supabase",
    enabled: false
  }
})
```

---

#### airis_config_add_server

**描述**: 向配置添加新的 MCP 服务器

**参数签名**:

```json
{
  "properties": {
    "name": {
      "type": "string",
      "description": "服务器名称（唯一标识符）"
    },
    "command": {
      "type": "string",
      "description": "要运行的命令（uvx、npx、node 等）"
    },
    "args": {
      "type": "array",
      "items": {"type": "string"},
      "description": "命令参数"
    },
    "env": {
      "type": "object",
      "description": "环境变量"
    },
    "enabled": {
      "type": "boolean",
      "description": "添加时是否启用（默认：true）"
    }
  },
  "required": ["name", "command", "args"]
}
```

**使用示例**:

```typescript
// 添加 Python MCP 服务器（使用 uvx）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_add_server",
  arguments: {
    name: "my-python-server",
    command: "uvx",
    args: ["my-mcp-package"],
    env: {},
    enabled: true
  }
})

// 添加 Node.js MCP 服务器（使用 npx）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_add_server",
  arguments: {
    name: "my-node-server",
    command: "npx",
    args: ["-y", "@myorg/mcp-server@latest"],
    env: {
      API_KEY: "sk-..."
    },
    enabled: true
  }
})

// 添加远程 MCP 服务器
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_add_server",
  arguments: {
    name: "remote-server",
    command: "npx",
    args: [
      "-y",
      "mcp-remote",
      "https://api.example.com/sse",
      "--allow-http"
    ],
    env: {}
  }
})

// 添加本地脚本服务器
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_add_server",
  arguments: {
    name: "local-script",
    command: "node",
    args: ["/app/custom-servers/my-server.js"],
    env: {
      PORT: "8080"
    }
  }
})
```

---

#### airis_config_remove_server

**描述**: 从配置中删除服务器

**参数签名**:

```json
{
  "properties": {
    "server_name": {
      "type": "string",
      "description": "要删除的服务器名称"
    }
  },
  "required": ["server_name"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_remove_server",
  arguments: {
    server_name: "old-server"
  }
})
```

---

### 配置文件管理工具

#### airis_profile_save

**描述**: 将当前配置保存为命名配置文件

**参数签名**:

```json
{
  "properties": {
    "profile_name": {
      "type": "string",
      "description": "配置文件名称"
    }
  },
  "required": ["profile_name"]
}
```

**使用示例**:

```typescript
// 保存当前配置
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_save",
  arguments: {
    profile_name: "development"
  }
})
```

---

#### airis_profile_load

**描述**: 加载已保存的配置文件（替换当前配置）

**参数签名**:

```json
{
  "properties": {
    "profile_name": {
      "type": "string",
      "description": "要加载的配置文件名称"
    }
  },
  "required": ["profile_name"]
}
```

**使用示例**:

```typescript
// 加载开发配置
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_load",
  arguments: {
    profile_name: "development"
  }
})

// 加载生产配置
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_load",
  arguments: {
    profile_name: "production"
  }
})
```

---

#### airis_profile_list

**描述**: 列出所有已保存的配置文件

**参数签名**:

```json
{
  "properties": {},
  "required": []
}
```

**使用示例**:

```typescript
const profiles = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_list",
  arguments: {}
})

console.log("Available profiles:", profiles)
```

**响应示例**:

```json
{
  "profiles": [
    {
      "name": "development",
      "created": "2025-12-29T10:00:00Z",
      "servers": 10
    },
    {
      "name": "production",
      "created": "2025-12-28T15:30:00Z",
      "servers": 5
    },
    {
      "name": "testing",
      "created": "2025-12-27T09:00:00Z",
      "servers": 8
    }
  ]
}
```

---

### 批量操作工具

#### airis_quick_enable

**描述**: 快速启用多个服务器（按名称）

**参数签名**:

```json
{
  "properties": {
    "servers": {
      "type": "array",
      "items": {"type": "string"},
      "description": "要启用的服务器名称列表"
    }
  },
  "required": ["servers"]
}
```

**使用示例**:

```typescript
// 启用多个服务器
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_quick_enable",
  arguments: {
    servers: ["tavily", "context7", "memory"]
  }
})
```

---

#### airis_quick_disable_all

**描述**: 禁用所有服务器（用于最小配置）

**参数签名**:

```json
{
  "properties": {},
  "required": []
}
```

**使用示例**:

```typescript
// 禁用所有服务器（节省资源）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_quick_disable_all",
  arguments: {}
})
```

---

## 完整工具列表

| 工具名称 | 描述 | 类别 |
|---------|------|------|
| airis_config_get | 获取当前 MCP 配置 | 查询 |
| airis_config_set_enabled | 启用/禁用服务器 | 修改 |
| airis_config_add_server | 添加新服务器 | 修改 |
| airis_config_remove_server | 删除服务器 | 修改 |
| airis_profile_save | 保存当前配置为配置文件 | 配置文件 |
| airis_profile_load | 加载配置文件 | 配置文件 |
| airis_profile_list | 列出所有配置文件 | 配置文件 |
| airis_quick_enable | 批量启用服务器 | 批量 |
| airis_quick_disable_all | 禁用所有服务器 | 批量 |

---

## 最佳实践

### 1. 环境特定配置

```typescript
// 开发环境：启用所有调试工具
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_quick_enable",
  arguments: {
    servers: [
      "tavily",      // Web 搜索
      "context7",    // 文档
      "memory",      // 内存
      "serena",      // 代码理解
      "playwright",  // 浏览器自动化
      "chrome-devtools"
    ]
  }
})

// 保存为开发配置
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_save",
  arguments: {
    profile_name: "development"
  }
})

// 生产环境：仅启用必要工具
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_quick_disable_all",
  arguments: {}
})

await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_quick_enable",
  arguments: {
    servers: ["memory", "serena"]  // 仅核心工具
  }
})

// 保存为生产配置
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_save",
  arguments: {
    profile_name: "production"
  }
})
```

---

### 2. 动态配置切换

```typescript
// 切换到开发模式
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_load",
  arguments: {
    profile_name: "development"
  }
})

// ... 执行开发任务 ...

// 切换回最小配置（节省资源）
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_load",
  arguments: {
    profile_name: "minimal"
  }
})
```

---

### 3. 添加和配置新服务器

```typescript
// Step 1: 添加新服务器
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_add_server",
  arguments: {
    name: "custom-mcp",
    command: "npx",
    args: ["-y", "@myorg/custom-mcp@latest"],
    env: {
      API_KEY: process.env.CUSTOM_API_KEY
    },
    enabled: true
  }
})

// Step 2: 验证配置
const config = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_get",
  arguments: {
    server_name: "custom-mcp"
  }
})

console.log("Server config:", config)

// Step 3: 重启 Gateway（应用配置）
// 在终端执行: docker compose restart
```

---

### 4. 配置备份和恢复

```typescript
// 备份当前配置
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_save",
  arguments: {
    profile_name: `backup-${new Date().toISOString().split('T')[0]}`
  }
})

// 列出所有备份
const profiles = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_list",
  arguments: {}
})

console.log("Backups:", profiles.filter(p => p.name.startsWith('backup-')))

// 恢复备份
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_load",
  arguments: {
    profile_name: "backup-2025-12-29"
  }
})
```

---

### 5. 批量服务器管理

```typescript
// 禁用所有非必要服务器
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_quick_disable_all",
  arguments: {}
})

// 仅启用研究相关工具
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_quick_enable",
  arguments: {
    servers: ["tavily", "context7", "fetch"]
  }
})

// 保存为研究配置
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_save",
  arguments: {
    profile_name: "research"
  }
})
```

---

## 常见问题 FAQ

### Q1: 配置修改后何时生效？

**答**: 配置修改会立即写入 `mcp-config.json`，但需要重启 Gateway 才能生效：

```bash
docker compose restart
```

---

### Q2: 如何查看当前启用的服务器？

**答**:

```typescript
const config = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_get",
  arguments: {}
})

const enabled = Object.entries(config.mcpServers)
  .filter(([_, server]) => server.enabled)
  .map(([name, _]) => name)

console.log("Enabled servers:", enabled)
```

---

### Q3: 配置文件保存在哪里？

**答**: 配置文件保存在 `/app/profiles/` 目录（Docker 容器内）。可以映射到主机目录持久化：

```yaml
# docker-compose.yml
services:
  api:
    volumes:
      - ./profiles:/app/profiles
```

---

### Q4: 如何创建最小配置？

**答**:

```typescript
// 禁用所有
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_quick_disable_all",
  arguments: {}
})

// 仅启用 airis-commands（配置管理）
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_set_enabled",
  arguments: {
    server_name: "airis-commands",
    enabled: true
  }
})

// 保存为最小配置
await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_profile_save",
  arguments: {
    profile_name: "minimal"
  }
})
```

---

### Q5: 如何删除配置文件？

**答**: 配置文件存储为 JSON 文件，可以直接删除：

```bash
# 在 Docker 容器中
docker exec -it airis-mcp-gateway rm /app/profiles/old-profile.json

# 或在主机（如果映射了卷）
rm ./profiles/old-profile.json
```

---

### Q6: 不同 command 类型的区别？

**答**:

| Command | 用途 | 示例 |
|---------|------|------|
| `uvx` | Python MCP 服务器 | `uvx mcp-server-package` |
| `npx` | Node.js MCP 服务器 | `npx -y @org/mcp-server` |
| `node` | 本地 JavaScript 文件 | `node /app/server.js` |
| `sh` | Shell 脚本 | `sh /app/start.sh` |

---

## 调试技巧

### 1. 验证配置文件格式

```typescript
// 获取配置并检查格式
const config = await mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_get",
  arguments: {}
})

// 验证必需字段
for (const [name, server] of Object.entries(config.mcpServers)) {
  if (!server.command || !server.args) {
    console.error(`Invalid server config: ${name}`)
  }
}
```

---

### 2. 检查配置文件写入权限

```bash
# 检查配置文件权限
docker exec -it airis-mcp-gateway ls -la /app/mcp-config.json

# 检查配置文件目录权限
docker exec -it airis-mcp-gateway ls -la /app/profiles/
```

---

### 3. 查看配置修改历史

```bash
# 如果使用 Git 管理配置
git log -p mcp-config.json

# 或使用配置文件快照
ls -lt profiles/ | head -10
```

---

## 配置示例

### 完整的 mcp-config.json 示例

```json
{
  "mcpServers": {
    "tavily": {
      "command": "npx",
      "args": ["-y", "mcp-remote", "https://mcp.tavily.com/mcp/?tavilyApiKey=${TAVILY_API_KEY}"],
      "env": {
        "TAVILY_API_KEY": "tvly-..."
      },
      "enabled": true,
      "mode": "cold"
    },
    "memory": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-memory"],
      "env": {
        "MEMORY_FILE_PATH": "/app/data/memory.json"
      },
      "enabled": true,
      "mode": "cold"
    },
    "airis-commands": {
      "command": "node",
      "args": ["/app/airis-commands/index.js"],
      "env": {
        "MCP_CONFIG_PATH": "/app/mcp-config.json",
        "PROFILES_DIR": "/app/profiles"
      },
      "enabled": true,
      "mode": "hot"
    }
  },
  "profiles": {},
  "log": {
    "level": "info"
  }
}
```

---

## 相关文档

- [AIRIS MCP Gateway README](../../README.md)
- [Dynamic MCP 文档](../dynamic-mcp.md)
- [mcp-config.json 格式规范](../../README.md#mcp-configjson-format)

---

## 版本历史

| 版本 | 日期 | 变更说明 |
|------|------|---------|
| 1.0 | 2025-12-29 | 初始版本，记录 9 个工具的完整参数签名和使用示例 |

---

**维护者**: 自动从使用经验中提炼
**反馈**: 如发现新的使用问题，请更新本文档
