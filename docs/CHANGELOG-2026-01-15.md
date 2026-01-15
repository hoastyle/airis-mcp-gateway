# 更新日志 - 2026-01-15

## 🎯 主要任务完成

### 1. ✅ MCP 服务器 HOT 模式激活

成功将 Memory MCP、Serena MCP 和 Mindbase MCP 从 COLD 模式转换为 HOT 模式。

**修改文件**：
- `mcp-config.json`

**更改内容**：
```json
{
  "memory": { "mode": "hot", "enabled": true },
  "serena": { "mode": "hot", "enabled": true },
  "mindbase": { "mode": "hot", "enabled": false }  // 由 Docker Gateway 管理
}
```

**最终状态**：
- Memory MCP: ✅ HOT 模式，9 个工具，Ready
- Serena MCP: ✅ HOT 模式，29 个工具，Ready
- Mindbase MCP: ✅ HOT 模式，13 个工具，通过 Docker Gateway 管理

### 2. ✅ Ollama 连接问题修复

修复了 Mindbase MCP 无法连接到本地 Ollama 服务的问题。

**根本原因**：
1. Ollama 默认只监听 `127.0.0.1:11434`，Docker 容器无法访问
2. Linux Docker 环境中 `host.docker.internal` 不是默认功能
3. mindbase-mcp 镜像硬编码了 `OLLAMA_URL=http://host.docker.internal:11434`

**解决方案**：

#### 2.1 修改 Ollama 监听地址
**文件**: `/etc/systemd/system/ollama.service`

**添加**：
```ini
Environment="OLLAMA_HOST=0.0.0.0:11434"
```

**应用**：
```bash
sudo systemctl daemon-reload
sudo systemctl restart ollama
```

#### 2.2 添加 host.docker.internal 映射
**文件**: `docker-compose.yml`

**修改**：
```yaml
services:
  gateway:
    container_name: airis-mcp-gateway-core
    extra_hosts:
      - "host.docker.internal:172.18.0.1"
```

**应用**：
```bash
docker compose up -d gateway
```

**验证结果**：
- ✅ Ollama 监听在 `0.0.0.0:11434`
- ✅ `host.docker.internal` 正确解析到 `172.18.0.1`
- ✅ Mindbase 无嵌入生成错误
- ✅ Mindbase 13 个工具全部可用

---

## 📚 新增文档

### 故障排查文档

1. **[ollama-connection-fix.md](troubleshooting/ollama-connection-fix.md)** (15KB)
   - 完整的问题分析和解决方案
   - 包含详细的步骤说明和验证方法
   - 提供架构图和配置清单

2. **[troubleshooting/README.md](troubleshooting/README.md)** (3KB)
   - 故障排查索引
   - 快速诊断命令
   - 常见问题分类

3. **[QUICK_REFERENCE.md](troubleshooting/QUICK_REFERENCE.md)** (8KB)
   - 快速参考卡片
   - 配置速查表
   - 常用命令集合
   - 一键诊断脚本

### 诊断工具

4. **[scripts/diagnose-ollama.sh](../scripts/diagnose-ollama.sh)** (5KB)
   - 自动化诊断脚本
   - 6 个检查点全面诊断
   - 彩色输出，易于阅读
   - 提供修复建议

### 主文档更新

5. **README.md** - 添加故障排查部分
   - 链接到完整故障排查指南
   - 快速诊断命令
   - Ollama 连接问题快速检查

---

## 📊 影响范围

### 配置文件修改

| 文件 | 修改内容 | 影响 |
|------|---------|------|
| `mcp-config.json` | Memory/Serena 改为 HOT 模式 | 立即预热，零冷启动 |
| `mcp-config.json` | Mindbase 禁用（重复配置） | 避免冲突，由 Docker Gateway 管理 |
| `docker-compose.yml` | 添加 `extra_hosts` | 修复 DNS 解析 |
| `catalogs/airis-catalog.yaml` | 修改 OLLAMA_URL（未生效） | 未使用（镜像硬编码） |
| `/etc/systemd/system/ollama.service` | 添加 OLLAMA_HOST | Ollama 监听所有接口 |

### 服务重启记录

| 服务 | 重启次数 | 最终状态 |
|------|---------|---------|
| ollama.service | 1 次 | ✅ 健康 (0.0.0.0:11434) |
| airis-mcp-gateway-core | 5 次 | ✅ 健康 (host.docker.internal 解析正确) |
| airis-mcp-gateway | 3 次 | ✅ 健康 (HOT 服务器已预热) |

---

## 🧪 测试验证

### 验证命令

```bash
# 1. Ollama 监听验证
ss -tlnp | grep 11434
# ✅ 结果: 0.0.0.0:11434

# 2. Ollama API 验证
curl http://localhost:11434/api/version
# ✅ 结果: {"version":"0.13.5"}

# 3. DNS 解析验证
docker exec airis-mcp-gateway-core getent hosts host.docker.internal
# ✅ 结果: 172.18.0.1  host.docker.internal

# 4. Mindbase 错误检查
docker logs airis-mcp-gateway-core 2>&1 | grep -c "Failed to generate embedding"
# ✅ 结果: 0

# 5. Mindbase 工具验证
curl -s http://localhost:9400/api/tools/status | jq '.servers[] | select(.name == "mindbase") | .tools_count'
# ✅ 结果: 13

# 6. HOT 模式验证
curl -s http://localhost:9400/process/servers | jq '.servers[] | select(.mode == "hot") | {name, state, tools_count}'
# ✅ 结果:
#   memory: {name: "memory", state: "ready", tools_count: 9}
#   serena: {name: "serena", state: "ready", tools_count: 29}
```

### 自动化测试

```bash
./scripts/diagnose-ollama.sh
# ✅ 所有检查通过
```

---

## 🎓 经验总结

### 关键学习点

1. **Linux Docker 与 Docker Desktop 的差异**
   - Linux 原生 Docker 不支持 `host.docker.internal`
   - 需要手动通过 `extra_hosts` 配置 DNS 映射

2. **Docker 镜像环境变量优先级**
   - 镜像内部 Dockerfile 定义的 ENV > Docker Compose 的 environment
   - catalog 中的 env 模板可能不生效（取决于 Gateway 实现）
   - 最可靠的方式是修改 Docker 网络配置

3. **Ollama 网络配置最佳实践**
   - 监听 `0.0.0.0` 允许容器访问
   - 通过防火墙限制访问范围
   - 使用 Docker 网关 IP 作为固定访问地址

4. **HOT 模式的价值**
   - 零冷启动延迟
   - 服务常驻内存，响应更快
   - 适合频繁使用的 MCP 服务器

### 故障排查思路

1. **自顶向下**：从应用层错误入手 → 网络层 → 配置层
2. **分层诊断**：Ollama 服务 → Docker 网络 → 容器配置 → MCP Gateway
3. **验证假设**：每个修改后立即验证效果
4. **文档记录**：将排查过程和解决方案文档化

---

## 📝 待办事项（可选）

### 安全加固

- [ ] 为 Ollama 添加防火墙规则，限制只允许 Docker 网络访问
  ```bash
  sudo ufw allow from 172.18.0.0/16 to any port 11434
  sudo ufw deny 11434
  ```

### 监控告警

- [ ] 添加 Ollama 服务监控
- [ ] 添加 Mindbase 嵌入错误告警
- [ ] 监控 Docker Gateway 健康状态

### 文档完善

- [x] 创建故障排查文档
- [x] 创建快速参考卡片
- [x] 创建自动化诊断脚本
- [ ] 添加架构图（Mermaid 或图片）
- [ ] 翻译英文版本

### 自动化改进

- [ ] 创建一键修复脚本
- [ ] 添加 pre-commit hook 检查配置
- [ ] CI/CD 集成配置验证

---

## 🔗 相关资源

### 官方文档
- [Ollama Documentation](https://github.com/ollama/ollama/blob/main/docs/README.md)
- [Docker Networking](https://docs.docker.com/network/)
- [Docker Compose Extra Hosts](https://docs.docker.com/compose/compose-file/compose-file-v3/#extra_hosts)
- [Model Context Protocol](https://modelcontextprotocol.io/)

### 项目文档
- [ollama-connection-fix.md](troubleshooting/ollama-connection-fix.md)
- [QUICK_REFERENCE.md](troubleshooting/QUICK_REFERENCE.md)
- [troubleshooting/README.md](troubleshooting/README.md)

### 工具脚本
- [diagnose-ollama.sh](../scripts/diagnose-ollama.sh)

---

## 📞 支持

如有问题，请参考：
1. 故障排查文档: `docs/troubleshooting/`
2. 快速参考: `docs/troubleshooting/QUICK_REFERENCE.md`
3. 运行诊断: `./scripts/diagnose-ollama.sh`
4. 查看日志: `docker logs airis-mcp-gateway-core`

---

**日期**: 2026-01-15
**贡献者**: Claude + Howie
**工作时长**: ~3 小时
**文档总计**: 4 个新文档，1 个脚本，1 个主文档更新
