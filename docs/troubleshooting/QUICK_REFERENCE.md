# 快速参考卡片

## 🎯 Ollama + Mindbase 配置速查

### ✅ 正确配置检查清单

```bash
# 1. Ollama 监听所有接口
ss -tlnp | grep 11434
# ✅ 预期: 0.0.0.0:11434
# ❌ 错误: 127.0.0.1:11434

# 2. Ollama 服务正常
curl http://localhost:11434/api/version
# ✅ 预期: {"version":"0.13.5"}

# 3. host.docker.internal 解析正确
docker exec airis-mcp-gateway-core getent hosts host.docker.internal
# ✅ 预期: 172.18.0.1  host.docker.internal

# 4. Mindbase 无嵌入错误
docker logs airis-mcp-gateway-core 2>&1 | grep -c "Failed to generate embedding"
# ✅ 预期: 0

# 5. Mindbase 工具全部可用
curl -s http://localhost:9400/api/tools/status | jq '.servers[] | select(.name == "mindbase") | .tools_count'
# ✅ 预期: 13
```

---

## 📋 关键配置文件

### 1. Ollama 服务配置
**位置**: `/etc/systemd/system/ollama.service`

```ini
[Service]
Environment="OLLAMA_HOST=0.0.0.0:11434"
```

**应用配置**:
```bash
sudo systemctl daemon-reload
sudo systemctl restart ollama
```

### 2. Docker Compose 配置
**位置**: `airis-mcp-gateway/docker-compose.yml`

```yaml
services:
  gateway:
    container_name: airis-mcp-gateway-core
    extra_hosts:
      - "host.docker.internal:172.18.0.1"
```

**应用配置**:
```bash
docker compose up -d gateway
```

### 3. MCP 配置（HOT 模式）
**位置**: `airis-mcp-gateway/mcp-config.json`

```json
{
  "memory": {
    "enabled": true,
    "mode": "hot"
  },
  "serena": {
    "enabled": true,
    "mode": "hot"
  },
  "mindbase": {
    "enabled": false,  // 由 Docker Gateway 管理
    "mode": "hot"
  }
}
```

---

## 🚀 一键诊断脚本

将以下内容保存为 `diagnose-ollama.sh`:

```bash
#!/bin/bash

echo "=== AIRIS MCP Gateway + Ollama 诊断 ==="
echo ""

# 颜色定义
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

check_pass() {
    echo -e "${GREEN}✅ $1${NC}"
}

check_fail() {
    echo -e "${RED}❌ $1${NC}"
}

# 检查 1: Ollama 监听
echo "[1/6] 检查 Ollama 监听状态..."
if ss -tlnp | grep 11434 | grep -q "0.0.0.0:11434"; then
    check_pass "Ollama 监听在 0.0.0.0:11434"
else
    check_fail "Ollama 未监听在 0.0.0.0:11434"
    echo "      修复: 编辑 /etc/systemd/system/ollama.service"
    echo "      添加: Environment=\"OLLAMA_HOST=0.0.0.0:11434\""
fi

# 检查 2: Ollama API
echo ""
echo "[2/6] 检查 Ollama API..."
if curl -s http://localhost:11434/api/version | grep -q "version"; then
    VERSION=$(curl -s http://localhost:11434/api/version | jq -r .version)
    check_pass "Ollama API 正常 (版本: $VERSION)"
else
    check_fail "Ollama API 无响应"
fi

# 检查 3: Docker 容器运行
echo ""
echo "[3/6] 检查 Docker 容器..."
if docker ps | grep -q "airis-mcp-gateway-core"; then
    check_pass "Docker MCP Gateway Core 运行中"
else
    check_fail "Docker MCP Gateway Core 未运行"
fi

# 检查 4: host.docker.internal 解析
echo ""
echo "[4/6] 检查 host.docker.internal 解析..."
if docker exec airis-mcp-gateway-core getent hosts host.docker.internal 2>/dev/null | grep -q "172.18.0.1"; then
    check_pass "host.docker.internal 解析正确"
else
    check_fail "host.docker.internal 解析失败"
    echo "      修复: 在 docker-compose.yml 的 gateway 服务中添加"
    echo "      extra_hosts:"
    echo "        - \"host.docker.internal:172.18.0.1\""
fi

# 检查 5: Mindbase 错误
echo ""
echo "[5/6] 检查 Mindbase 嵌入错误..."
ERROR_COUNT=$(docker logs airis-mcp-gateway-core 2>&1 | grep -c "Failed to generate embedding" || echo "0")
if [ "$ERROR_COUNT" -eq 0 ]; then
    check_pass "Mindbase 无嵌入错误"
else
    check_fail "Mindbase 有 $ERROR_COUNT 个嵌入错误"
fi

# 检查 6: Mindbase 工具
echo ""
echo "[6/6] 检查 Mindbase 工具..."
TOOLS_COUNT=$(curl -s http://localhost:9400/api/tools/status 2>/dev/null | jq '.servers[] | select(.name == "mindbase") | .tools_count' || echo "0")
if [ "$TOOLS_COUNT" -eq 13 ]; then
    check_pass "Mindbase 13 个工具全部可用"
else
    check_fail "Mindbase 工具异常 (当前: $TOOLS_COUNT)"
fi

echo ""
echo "=== 诊断完成 ==="
```

**使用方法**:
```bash
chmod +x diagnose-ollama.sh
./diagnose-ollama.sh
```

---

## 🔧 常用命令速查

### 服务管理

```bash
# 重启 Ollama
sudo systemctl restart ollama

# 重启 Docker Gateway
docker compose restart gateway

# 重启 AIRIS Gateway
docker compose restart api

# 完全重启所有服务
docker compose restart
```

### 日志查看

```bash
# Ollama 日志
journalctl -u ollama -f

# Docker Gateway 日志
docker logs -f airis-mcp-gateway-core

# AIRIS Gateway 日志
docker compose logs -f api

# 查看 Mindbase 相关日志
docker logs airis-mcp-gateway-core 2>&1 | grep mindbase | tail -50
```

### 状态检查

```bash
# 所有 MCP 服务器状态
curl -s http://localhost:9400/api/tools/status | jq '.servers[] | {name, status, tools_count}'

# HOT 模式服务器
curl -s http://localhost:9400/process/servers | jq '.servers[] | select(.mode == "hot") | {name, state, tools_count}'

# Mindbase 详细状态
curl -s http://localhost:9400/api/tools/status | jq '.servers[] | select(.name == "mindbase")'
```

---

## 📞 快速救援

### 问题：Mindbase 无法生成嵌入

**症状**: `Failed to generate embedding: TypeError: fetch failed`

**解决方案**:
```bash
# 1. 检查 Ollama 是否监听 0.0.0.0
ss -tlnp | grep 11434

# 2. 如果不是，修改配置
sudo nano /etc/systemd/system/ollama.service
# 添加: Environment="OLLAMA_HOST=0.0.0.0:11434"

# 3. 重启 Ollama
sudo systemctl daemon-reload
sudo systemctl restart ollama

# 4. 检查 host.docker.internal
docker exec airis-mcp-gateway-core getent hosts host.docker.internal

# 5. 如果失败，修改 docker-compose.yml
nano docker-compose.yml
# 在 gateway 服务添加:
# extra_hosts:
#   - "host.docker.internal:172.18.0.1"

# 6. 重启 gateway
docker compose up -d gateway

# 7. 验证
./diagnose-ollama.sh
```

### 问题：Gateway 启动后 Mindbase 未激活

**检查步骤**:
```bash
# 1. 查看 gateway 启动日志
docker logs airis-mcp-gateway-core | grep mindbase | head -20

# 2. 检查 catalog 配置
cat catalogs/airis-catalog.yaml | grep -A 10 "mindbase:"

# 3. 查看 Docker Gateway 命令
docker inspect airis-mcp-gateway-core | jq -r '.[0].Args'

# 4. 验证 mindbase 在启用列表中
# 应该看到: --servers=time,mindbase
```

---

## 📊 预期值速查表

| 检查项 | 命令 | 预期值 |
|-------|------|--------|
| Ollama 监听 | `ss -tlnp \| grep 11434` | `0.0.0.0:11434` |
| Ollama 版本 | `curl http://localhost:11434/api/version` | `{"version":"0.13.5"}` |
| DNS 解析 | `docker exec airis-mcp-gateway-core getent hosts host.docker.internal` | `172.18.0.1` |
| Mindbase 错误 | `docker logs ... \| grep -c "Failed to generate embedding"` | `0` |
| Mindbase 工具 | `curl ... \| jq '...tools_count'` | `13` |
| Memory 状态 | `curl .../process/servers \| jq 'select(.name=="memory")'` | `"mode": "hot", "state": "ready"` |
| Serena 状态 | `curl .../process/servers \| jq 'select(.name=="serena")'` | `"mode": "hot", "state": "ready"` |

---

## 🎓 学习资源

- **完整故障排查**: [ollama-connection-fix.md](./ollama-connection-fix.md)
- **Docker 网络文档**: https://docs.docker.com/network/
- **Ollama 文档**: https://github.com/ollama/ollama/blob/main/docs/README.md
- **MCP 协议**: https://modelcontextprotocol.io/

---

**最后更新**: 2026-01-15
**适用版本**: airis-mcp-gateway v1.x
