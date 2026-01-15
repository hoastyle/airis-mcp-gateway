# Troubleshooting Guide

故障排查指南索引

## 📚 可用文档

### [Ollama 连接问题修复](./ollama-connection-fix.md)
**问题**：Mindbase MCP 无法连接到本地 Ollama 服务，导致向量嵌入生成失败

**症状**：
- `Failed to generate embedding: TypeError: fetch failed`
- `getaddrinfo ENOTFOUND host.docker.internal`

**解决方案**：
1. 修改 Ollama 监听地址为 `0.0.0.0:11434`
2. 在 docker-compose.yml 中添加 `extra_hosts` 映射

**适用环境**：Linux 原生 Docker 环境

**完成日期**：2026-01-15

---

## 🔧 快速诊断工具

### 检查 Ollama 连接
```bash
# 1. 检查 Ollama 监听状态
ss -tlnp | grep 11434

# 2. 测试 Ollama API
curl http://localhost:11434/api/version

# 3. 从 Docker 容器测试
docker exec airis-mcp-gateway-core getent hosts host.docker.internal

# 4. 检查 Mindbase 错误日志
docker logs airis-mcp-gateway-core 2>&1 | grep -i "failed.*embedding"
```

### 检查 MCP 服务器状态
```bash
# 检查所有 MCP 服务器
curl -s http://localhost:9400/api/tools/status | jq '.servers[] | {name, status, tools_count}'

# 检查特定服务器
curl -s http://localhost:9400/process/servers | jq '.servers[] | select(.name == "mindbase")'
```

### 检查 HOT/COLD 模式
```bash
# 查看 Process Manager 中的服务器模式
curl -s http://localhost:9400/process/servers | jq '.servers[] | select(.mode == "hot") | {name, mode, state, tools_count}'
```

---

## 📋 常见问题分类

### 网络连接问题
- [x] Ollama 连接失败 → [ollama-connection-fix.md](./ollama-connection-fix.md)
- [ ] Docker 网络隔离问题
- [ ] 容器间通信问题

### 服务启动问题
- [ ] MCP 服务器启动失败
- [ ] Docker Gateway 无法连接
- [ ] Process Manager 预热失败

### 配置问题
- [x] host.docker.internal 解析失败 → [ollama-connection-fix.md](./ollama-connection-fix.md)
- [ ] 环境变量未生效
- [ ] Catalog 配置错误

### 性能问题
- [ ] 服务响应慢
- [ ] 内存占用过高
- [ ] COLD 模式冷启动延迟

---

## 🆘 获取帮助

如果您遇到未列出的问题：

1. **检查日志**：
   ```bash
   # Gateway 日志
   docker logs airis-mcp-gateway

   # Docker MCP Gateway 日志
   docker logs airis-mcp-gateway-core

   # Ollama 日志
   journalctl -u ollama -n 100
   ```

2. **收集诊断信息**：
   ```bash
   # 运行诊断脚本
   ./scripts/diagnose.sh > diagnosis.txt
   ```

3. **提交 Issue**：
   - 包含错误信息
   - 附上诊断信息
   - 说明环境配置

---

## 📝 贡献

欢迎添加新的故障排查文档！

**文档格式**：
- 使用 Markdown
- 包含问题描述、症状、解决方案、测试验证
- 添加到本 README 索引中

**命名规范**：
- 使用小写字母和连字符
- 描述性文件名（例如：`ollama-connection-fix.md`）
- 放在 `docs/troubleshooting/` 目录下
