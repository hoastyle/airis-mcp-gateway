# airis-mcp-gateway 工具验证方案

本文档提供完整的工具验证方案，帮助您在安装和注册 `airis-mcp-gateway` 后，确认每个工具都能正常工作。

---

## 📋 目录

1. [前置条件](#前置条件)
2. [快速验证](#快速验证)
3. [完整验证](#完整验证)
4. [SSE 工具测试](#sse-工具测试)
5. [验证报告解读](#验证报告解读)
6. [故障排查](#故障排查)

---

## 前置条件

### 1. 确认服务已启动

```bash
# 检查容器运行状态
docker ps | grep airis-mcp-gateway

# 应该看到类似输出：
# airis-mcp-gateway        Up X minutes (healthy)
# airis-mcp-gateway-core   Up X hours (healthy)
```

### 2. 确认已注册到 Claude Code

```bash
# 查看 MCP 服务器列表
claude mcp list

# 应该看到：
# airis-mcp-gateway (sse) - http://localhost:9400/sse
```

### 3. 安装验证工具依赖

```bash
# 安装 Python 依赖（用于完整验证）
pip install httpx

# 安装 jq（用于快速验证）
# macOS
brew install jq

# Ubuntu/Debian
sudo apt-get install jq

# Fedora/RHEL
sudo dnf install jq
```

---

## 快速验证

快速验证使用 Bash 脚本，通过 HTTP 端点检查基本功能。

### 运行快速验证

```bash
cd /path/to/airis-mcp-gateway
bash scripts/quick-verify.sh
```

### 输出示例

```
========================================
  airis-mcp-gateway 快速验证
========================================

[INFO] 检查 Gateway 健康状态...
[SUCCESS] Gateway 可访问

服务器统计:
  • HOT 模式服务器: 2
  • COLD 模式服务器: 11
  • 总计: 13

工具统计:
  • 可用工具数: 15

工具列表:
  • gateway_list_servers (process)
  • gateway_enable_server (process)
  • gateway_disable_server (process)
  ... (更多工具)

验证工具 Schema...
  ✓ gateway_list_servers
  ✓ gateway_enable_server
  ✓ airis_config_get
  ... (所有工具)

[SUCCESS] 所有工具 Schema 有效 (15/15)

========================================
验证完成
========================================
```

### 快速验证的局限性

⚠️ **注意**：快速验证只能测试通过 HTTP 端点暴露的工具（Process 服务器的 HOT 模式工具）。

**无法测试的工具**：
- Docker Gateway 的工具（mindbase, time）- 仅通过 SSE 可用
- COLD 模式的 Process 工具（未启动时）

---

## 完整验证

完整验证使用 Python 脚本，提供更详细的测试和报告。

### 运行完整验证

```bash
# 基本用法
python scripts/verify-tools.py

# 跳过 Docker 服务器
python scripts/verify-tools.py --skip-docker

# 仅测试 HOT 模式服务器
python scripts/verify-tools.py --only-hot
```

### 输出示例

```
============================================================
airis-mcp-gateway 工具验证
============================================================

[INFO] 检查 Gateway 健康状态...
[SUCCESS] Gateway 健康 - HOT: 2, COLD: 11

[INFO] 发现服务器和工具...
[SUCCESS] 发现 20 个服务器, 15 个工具

开始测试服务器...

[INFO] 测试服务器: docker-gateway (docker)
[WARN]   - 服务器 docker-gateway (Docker) 的工具仅通过 SSE 可用，跳过 HTTP 测试

[INFO] 测试服务器: airis-mcp-gateway-control (process)
[SUCCESS]   ✓ 6/6 工具通过

[INFO] 测试服务器: airis-commands (process)
[SUCCESS]   ✓ 9/9 工具通过

============================================================
验证报告
============================================================

总体统计:
  • 服务器总数: 20
  • 工具总数: 15
  • 已测试工具: 15
  • 通过: 15
  • 失败: 0
  • 跳过: 0
  • 总耗时: 1.23 秒

服务器详情:

  ● airis-mcp-gateway-control
    类型: process
    模式: hot
    状态: ready
    工具数: 6
    测试结果:
      ✓ gateway_list_servers: Schema 有效
      ✓ gateway_enable_server: Schema 有效
      ✓ gateway_disable_server: Schema 有效
      ✓ gateway_get_server_status: Schema 有效
      ✓ gateway_list_tools: Schema 有效
      ✓ gateway_health: Schema 有效

  ● airis-commands
    类型: process
    模式: hot
    状态: ready
    工具数: 9
    测试结果:
      ✓ airis_config_get: Schema 有效
      ✓ airis_config_set_enabled: Schema 有效
      ... (更多工具)

============================================================
✓ 所有测试通过！
============================================================

[SUCCESS] JSON 报告已保存: verification-report-1703812345.json
```

### 验证报告文件

完整验证会生成 JSON 格式的报告文件：

```json
{
  "timestamp": "2025-12-28T10:30:45.123456",
  "total_servers": 20,
  "total_tools": 15,
  "tested_tools": 15,
  "passed_tools": 15,
  "failed_tools": 0,
  "duration_seconds": 1.23,
  "server_results": [
    {
      "server_name": "airis-mcp-gateway-control",
      "server_type": "process",
      "mode": "hot",
      "status": "ready",
      "tools_count": 6,
      "tested_tools": 6,
      "passed_tools": 6,
      "tool_results": [
        {
          "tool_name": "gateway_list_servers",
          "server_name": "process",
          "status": "PASSED",
          "message": "Schema 有效",
          "duration_ms": 0.5
        }
      ]
    }
  ]
}
```

---

## SSE 工具测试

由于 Docker Gateway 的工具仅通过 SSE 可用，您需要通过 Claude Code 实际使用来验证。

### 方法1: 在 Claude Code 中手动测试

1. **启动 Claude Code**

```bash
claude
```

2. **测试 MCP 工具**

在 Claude Code 对话中：

```
请列出所有可用的 MCP 工具
```

Claude Code 会通过 SSE 连接到 gateway，并列出所有工具，包括 Docker 工具。

3. **测试具体工具**

```
# 测试 airis-mcp-gateway-control 工具
请使用 gateway_list_servers 工具列出所有服务器

# 测试 airis-commands 工具
请使用 airis_config_get 工具获取当前配置

# 测试 Docker 工具（如果启用了 time）
请使用 time 相关工具获取当前时间
```

### 方法2: SSE 流监控（高级）

创建一个简单的 SSE 监听器：

```bash
# 监听 SSE 事件
curl -N http://localhost:9400/sse
```

输出示例：

```
event: server_status
data: {"servers":[...], "timestamp":1703812345}

event: tools_list
data: {"tools":[...], "tools_count":30, "timestamp":1703812345}

event: heartbeat
data: {"timestamp":1703812345, "client_id":"sse-1"}
```

---

## 验证报告解读

### 成功指标

✅ **完全成功**：
- 所有服务器状态为 `ready`
- 所有工具 Schema 验证通过
- 无错误和警告

### 警告情况

⚠️ **部分成功**：
- COLD 模式服务器显示 `stopped` 状态 → **正常**（懒加载）
- Docker 工具在 HTTP 端点中不可见 → **正常**（仅 SSE）
- 工具数为 0 的 COLD 服务器 → **正常**（未启动）

### 失败情况

❌ **需要修复**：
- Gateway 不可访问 → 检查 Docker 服务
- Schema 验证失败 → 工具定义错误
- 服务器状态为 `error` → 检查服务器日志

---

## 故障排查

### 问题1: Gateway 不可访问

**症状**：
```
[ERROR] Gateway 不可访问 (http://localhost:9400)
```

**解决方案**：

```bash
# 1. 检查容器是否运行
docker ps | grep airis-mcp-gateway

# 2. 如果未运行，启动服务
cd /path/to/airis-mcp-gateway
docker compose up -d

# 3. 查看容器日志
docker logs airis-mcp-gateway
docker logs airis-mcp-gateway-core

# 4. 检查端口占用
lsof -i :9400
```

### 问题2: 工具数为 0

**症状**：
所有 COLD 模式服务器显示 `tools_count: 0`

**解释**：
这是 **正常行为**。COLD 模式服务器使用懒加载：
- 启动时不加载工具（节省资源）
- 首次调用时自动启动并加载工具
- 120秒无活动后自动停止

**验证**：
在 Claude Code 中实际调用工具，服务器会自动启动。

### 问题3: Docker 工具不可见

**症状**：
快速验证或完整验证中看不到 mindbase, time 等 Docker 工具

**解释**：
这是 **设计限制**。Docker Gateway 的工具仅通过 SSE 流提供，不出现在 `/api/tools/combined` HTTP 端点。

**验证**：
使用 Claude Code 实际调用，或监听 SSE 流：

```bash
curl -N http://localhost:9400/sse | grep tools_list
```

### 问题4: Claude Code 无法连接

**症状**：
Claude Code 提示 MCP 服务器连接失败

**解决方案**：

```bash
# 1. 检查 MCP 注册
claude mcp list

# 2. 如果未注册，重新注册
claude mcp add --scope user --transport sse \
  airis-mcp-gateway http://localhost:9400/sse

# 3. 如果已注册，移除后重新注册
claude mcp remove airis-mcp-gateway
claude mcp add --scope user --transport sse \
  airis-mcp-gateway http://localhost:9400/sse

# 4. 重启 Claude Code
# 退出并重新启动 claude 命令
```

### 问题5: Schema 验证失败

**症状**：
```
✗ tool_name (缺少必需字段)
```

**解决方案**：

```bash
# 1. 查看具体错误
python scripts/verify-tools.py > report.txt

# 2. 检查工具定义
curl -s http://localhost:9400/api/tools/combined | \
  jq '.tools[] | select(.name == "工具名")'

# 3. 查看服务器日志
docker logs airis-mcp-gateway | grep ERROR

# 4. 如果是 Process 服务器，检查配置
cat mcp-config.json | jq '.mcpServers["服务器名"]'
```

---

## 总结

### 推荐验证流程

1. **快速检查**（30秒）
   ```bash
   bash scripts/quick-verify.sh
   ```

2. **完整验证**（1-2分钟）
   ```bash
   python scripts/verify-tools.py
   ```

3. **实际使用测试**（在 Claude Code 中）
   ```
   启动 Claude Code，实际调用各个工具
   ```

### 成功标准

✅ 所有 HOT 模式服务器的工具 Schema 验证通过
✅ Gateway 健康检查通过
✅ Claude Code 能够成功连接并列出工具
✅ 能够在 Claude Code 中成功调用至少一个工具

### 下一步

验证完成后，您可以：
- 在 Claude Code 中正常使用 MCP 工具
- 根据需要启用/禁用服务器
- 查看 [README.md](../README.md) 了解更多功能

---

**最后更新**: 2025-12-28
**版本**: 1.0.0
