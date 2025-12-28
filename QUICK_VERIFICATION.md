# airis-mcp-gateway 工具验证方案 - 快速开始

## 🎯 验证目标

确认 airis-mcp-gateway 安装并注册到 Claude Code 后，所有工具均能正常工作。

---

## ✅ 三步验证流程

### 第一步：快速健康检查（10秒）

```bash
# 检查 Gateway 是否运行
curl -s http://localhost:9400/api/tools/status | jq '.roster.summary'

# 预期输出：
# {
#   "hot_count": 2,
#   "cold_count": 11,
#   "total_enabled": 13
# }
```

**✓ 成功标准**: 返回 JSON 数据，hot_count >= 2

---

### 第二步：工具列表验证（30秒）

```bash
# 方式1: 使用提供的快速验证脚本
bash scripts/quick-verify.sh

# 方式2: 手动检查工具列表
curl -s http://localhost:9400/api/tools/combined | jq '.tools_count'
curl -s http://localhost:9400/api/tools/combined | jq '.tools[].name'
```

**✓ 成功标准**:
- tools_count >= 15
- 所有工具都有 `name`, `description`, `inputSchema` 字段

**预期工具列表**:
```
gateway_list_servers
gateway_enable_server
gateway_disable_server
gateway_get_server_status
gateway_list_tools
gateway_health
airis_config_get
airis_config_set_enabled
airis_config_add_server
airis_config_remove_server
airis_profile_save
airis_profile_load
airis_profile_list
airis_quick_enable
airis_quick_disable_all
```

---

### 第三步：实际调用测试（1分钟）

在 Claude Code 中测试实际调用：

```bash
# 启动 Claude Code
claude
```

然后在对话中：

```
# 测试1: 列出所有 MCP 工具
请列出所有可用的 MCP 工具

# 测试2: 获取服务器状态
请使用 gateway_list_servers 工具列出所有 MCP 服务器

# 测试3: 查看配置
请使用 airis_config_get 工具获取当前 MCP 配置

# 测试4: 测试 Docker 工具（如果启用）
请使用可用的工具获取当前时间或查询数据库
```

**✓ 成功标准**:
- Claude Code 能够列出所有工具（包括 Docker 工具，如 mindbase, time）
- 能够成功调用至少 2-3 个工具
- 调用返回正确的结果，无错误

---

## 📊 完整验证报告（可选，2分钟）

如果需要详细的验证报告：

```bash
# 安装 Python 依赖
pip install httpx

# 运行完整验证
python scripts/verify-tools.py

# 查看生成的 JSON 报告
cat verification-report-*.json | jq
```

---

## 🔍 验证结论判断

### ✅ 完全成功

- [x] Gateway 健康检查通过
- [x] 发现 15+ 个工具
- [x] 所有工具 Schema 有效
- [x] Claude Code 能够列出并调用工具
- [x] Docker 工具（通过 SSE）在 Claude Code 中可用

**结论**: **所有工具正常工作** ✓

---

### ⚠️ 部分成功（可接受）

- [x] Gateway 健康检查通过
- [x] 发现 15 个工具（仅 Process 工具）
- [x] 所有 Process 工具 Schema 有效
- [ ] Docker 工具在 HTTP 端点不可见（**这是正常的**）
- [x] Claude Code 能够列出并调用工具

**结论**: **核心功能正常，Docker 工具需通过 SSE/Claude Code 测试** ⚠️

**说明**:
- HTTP 端点 (`/api/tools/combined`) 只显示 Process 服务器的工具
- Docker Gateway 的工具（mindbase, time）仅通过 SSE 流提供
- 需要在 Claude Code 中实际使用来验证 Docker 工具

---

### ❌ 验证失败（需修复）

- [ ] Gateway 不可访问
- [ ] 工具数 < 15
- [ ] Schema 验证失败
- [ ] Claude Code 无法连接

**结论**: **存在问题，需要排查** ✗

请参考 [故障排查指南](#故障排查)

---

## 🛠️ 故障排查

### 问题: Gateway 不可访问

```bash
# 检查容器状态
docker ps | grep airis-mcp-gateway

# 查看日志
docker logs airis-mcp-gateway
docker logs airis-mcp-gateway-core

# 重启服务
cd /path/to/airis-mcp-gateway
docker compose restart
```

### 问题: Claude Code 无法连接

```bash
# 检查 MCP 注册
claude mcp list

# 重新注册
claude mcp remove airis-mcp-gateway
claude mcp add --scope user --transport sse \
  airis-mcp-gateway http://localhost:9400/sse

# 重启 Claude Code
```

### 问题: 工具数为 0 或很少

这可能是正常的：
- **COLD 模式服务器**在未启动时 `tools_count: 0` 是正常的
- 实际调用时会自动启动并加载工具
- **Docker 工具**不在 `/api/tools/combined` 中，仅通过 SSE 可用

---

## 📚 完整文档

详细的验证方案和故障排查，请参考：
- [完整验证指南](../docs/VERIFICATION_GUIDE.md)
- [项目 README](../README.md)

---

## 🎉 验证通过后的下一步

1. **正常使用**: 在 Claude Code 中自由使用 MCP 工具
2. **启用/禁用服务器**: 使用 `airis_config_set_enabled` 工具
3. **配置管理**: 使用 `airis_profile_*` 工具保存/加载配置
4. **监控**: 定期运行 `quick-verify.sh` 确认健康状态

---

**创建时间**: 2025-12-28
**验证方案版本**: 1.0.0
