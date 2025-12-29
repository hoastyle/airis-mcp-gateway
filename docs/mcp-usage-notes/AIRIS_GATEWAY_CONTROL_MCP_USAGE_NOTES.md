# AIRIS Gateway Control MCP 使用注意事项

**版本**: 1.0
**最后更新**: 2025-12-29
**适用范围**: AIRIS MCP Gateway 中的 AIRIS Gateway Control MCP 服务器

---

## 概述

AIRIS Gateway Control MCP 是一个内部管理服务器，**不对外暴露任何工具**。它用于 Gateway 内部的控制和协调功能。

**服务器信息**:
- **Runner**: node (内置 JavaScript 服务器)
- **Mode**: HOT（始终运行）
- **端口**: 内部使用，不通过 Gateway 代理
- **工具数量**: 0 个（内部服务器）
- **配置**:
  ```json
  {
    "command": "node",
    "args": ["/app/gateway-control/index.js"],
    "env": {
      "API_URL": "http://localhost:8000"
    },
    "enabled": true,
    "mode": "hot"
  }
  ```

---

## 服务器用途

### 内部功能

AIRIS Gateway Control 提供以下内部功能（不对外暴露为 MCP 工具）：

1. **Gateway 健康监控**: 监控 Gateway 和各 MCP 服务器的运行状态
2. **服务器生命周期管理**: 协调 COLD 服务器的启动和关闭
3. **资源使用追踪**: 监控内存、CPU 和连接使用情况
4. **内部 API 调用**: 处理 Gateway 内部的管理请求
5. **日志聚合**: 收集和聚合各服务器的日志

---

## 为什么没有暴露工具？

### 设计原则

1. **关注点分离**: 内部管理功能与用户工具分离
2. **安全性**: 避免暴露敏感的系统控制功能
3. **简化接口**: 用户只需关注功能性工具，不需要了解内部管理细节

### 功能替代

如果需要类似功能，可以使用以下工具：

| 需求 | 推荐工具 | 服务器 |
|------|---------|--------|
| 查看服务器配置 | `airis_config_get` | airis-commands |
| 启用/禁用服务器 | `airis_config_set_enabled` | airis-commands |
| 查看服务器状态 | `airis_get_mcp_server_status` | airis-agent |
| 列出所有服务器 | `airis_list_mcp_servers` | airis-agent |

---

## 常见问题 FAQ

### Q1: 为什么 `airis-find` 显示 0 个工具？

**答**: AIRIS Gateway Control 是内部服务器，不对外暴露工具。这是正常的设计行为。

---

### Q2: 如何访问 Gateway 控制功能？

**答**: 使用以下替代方案：

```typescript
// 查看所有服务器状态（使用 airis-agent）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-agent:airis_list_mcp_servers",
  arguments: {}
})

// 管理服务器配置（使用 airis-commands）
mcp__airis-mcp-gateway__airis-exec({
  tool: "airis-commands:airis_config_get",
  arguments: {}
})
```

---

### Q3: 可以禁用这个服务器吗？

**答**: 不建议禁用。AIRIS Gateway Control 是 HOT 模式服务器，提供关键的内部管理功能。禁用可能导致 Gateway 功能异常。

---

### Q4: 如何查看这个服务器的日志？

**答**:

```bash
# 查看 Gateway 日志（包含 gateway-control 的输出）
docker logs airis-mcp-gateway 2>&1 | grep gateway-control

# 或查看完整日志
docker logs -f airis-mcp-gateway
```

---

### Q5: 这个服务器消耗资源吗？

**答**: AIRIS Gateway Control 是轻量级服务器，资源消耗极低：
- **内存**: ~10-20 MB
- **CPU**: < 1%（空闲时）
- **Token 消耗**: 0（不暴露工具）

---

## 架构说明

### Gateway 内部架构

```
Claude Code
    |
    v
FastAPI API (port 9400)
    |
    +-- /sse, /mcp/* --> Docker MCP Gateway (9390)
    |                    + schema partitioning
    |                    + initialized notification fix
    |
    +-- /process/*   --> ProcessManager
    |                    + airis-agent (uvx)
    |                    + context7 (npx)
    |                    + memory (npx)
    |                    + etc.
    |
    +-- Internal     --> AIRIS Gateway Control (node)
                         + Health monitoring
                         + Lifecycle management
                         + Resource tracking
```

---

## 相关服务器对比

| 服务器 | 用途 | 工具数量 | 模式 |
|--------|------|---------|------|
| **airis-mcp-gateway-control** | 内部管理 | 0（内部） | HOT |
| **airis-commands** | 配置管理 | 9 | HOT |
| **airis-agent** | 编排和自动化 | 15 | COLD |

---

## 相关文档

- [AIRIS MCP Gateway README](../../README.md)
- [AIRIS Commands MCP 文档](./AIRIS_COMMANDS_MCP_USAGE_NOTES.md)
- [AIRIS Agent MCP 文档](./AIRIS_AGENT_MCP_USAGE_NOTES.md)
- [Gateway 架构设计](../../README.md#architecture)

---

## 版本历史

| 版本 | 日期 | 变更说明 |
|------|------|---------|
| 1.0 | 2025-12-29 | 初始版本，说明内部服务器用途和替代方案 |

---

**维护者**: 自动从使用经验中提炼
**反馈**: 如发现新的使用问题，请更新本文档
