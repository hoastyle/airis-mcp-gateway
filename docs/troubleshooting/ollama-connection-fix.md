# Mindbase MCP 连接 Ollama 故障排查与解决

## 📋 问题概述

**症状**：
- Mindbase MCP 无法生成向量嵌入
- 日志错误：`Failed to generate embedding: TypeError: fetch failed`
- 根本原因：`getaddrinfo ENOTFOUND host.docker.internal`

**影响范围**：
- 所有需要向量嵌入的功能失效（对话存储、语义搜索、记忆写入等）
- Mindbase 的 13 个工具中，涉及嵌入的工具无法正常工作

**环境**：
- OS: Linux (Ubuntu/Debian)
- Docker: Linux 环境（非 Docker Desktop）
- Ollama: 本地安装，默认监听 127.0.0.1:11434
- Mindbase MCP: 通过 Docker MCP Gateway 管理

---

## 🔍 问题分析

### 问题层级

#### 1. Ollama 网络配置问题
```bash
# 检查 Ollama 监听地址
ss -tlnp | grep 11434
# 问题：LISTEN 0  4096  127.0.0.1:11434  0.0.0.0:*
# 只监听 localhost，Docker 容器无法访问
```

**原因**：Ollama 默认配置只监听 `127.0.0.1`，这意味着：
- ✅ 本机进程可以访问
- ❌ Docker 容器无法通过宿主机 IP 访问

#### 2. Docker DNS 解析问题
```bash
# 在容器内测试
docker exec airis-mcp-gateway-core getent hosts host.docker.internal
# 结果：无法解析 host.docker.internal
```

**原因**：在 Linux 的原生 Docker 环境中：
- ❌ `host.docker.internal` **不是默认功能**
- ✅ 这是 Docker Desktop (Mac/Windows) 的特有功能
- ⚠️ Linux 需要手动配置 `extra_hosts`

#### 3. Mindbase 镜像配置硬编码
```bash
# 检查镜像默认环境变量
docker inspect ghcr.io/agiletec-inc/mindbase-mcp:latest | jq -r '.[0].Config.Env[]'
# 发现：OLLAMA_URL=http://host.docker.internal:11434
```

**原因**：
- mindbase-mcp 镜像在构建时硬编码了 Ollama URL
- 即使修改 `airis-catalog.yaml` 中的环境变量配置也不生效
- Docker MCP Gateway 启动 mindbase 时没有传递自定义环境变量

---

## ✅ 解决方案

### 方案选择矩阵

| 方案 | 优点 | 缺点 | 推荐度 |
|------|------|------|--------|
| **方案 1**: 修改 Ollama 监听 + 添加 host 映射 | 通用、稳定、符合最佳实践 | 需要修改两处配置 | ⭐⭐⭐⭐⭐ |
| **方案 2**: 仅修改 catalog 配置使用 IP | 不修改 Ollama | IP 可能变化、配置不生效 | ⭐⭐ |
| **方案 3**: 使用 host 网络模式 | 简单 | 破坏容器隔离 | ⭐ |

**最终选择**：方案 1（修改 Ollama + 添加 host 映射）

---

## 🛠️ 完整解决步骤

### Step 1: 修改 Ollama 监听地址

#### 1.1 备份原配置
```bash
sudo cp /etc/systemd/system/ollama.service /etc/systemd/system/ollama.service.bak
```

#### 1.2 编辑服务配置
```bash
sudo nano /etc/systemd/system/ollama.service
```

添加以下环境变量（在 `Environment="PATH=...` 那行之后）：
```ini
[Service]
ExecStart=/usr/local/bin/ollama serve
User=ollama
Group=ollama
Restart=always
RestartSec=3
Environment="PATH=/home/howie/.autojump/bin:..."
Environment="OLLAMA_HOST=0.0.0.0:11434"  # 添加这一行
```

#### 1.3 应用配置
```bash
# 重新加载 systemd 配置
sudo systemctl daemon-reload

# 重启 Ollama 服务
sudo systemctl restart ollama

# 等待服务启动
sleep 2

# 验证监听状态
ss -tlnp | grep 11434
```

**预期结果**：
```
LISTEN  0  4096  0.0.0.0:11434  0.0.0.0:*
```
（从 `127.0.0.1:11434` 变为 `0.0.0.0:11434`）

#### 1.4 测试连接
```bash
# 测试从 Docker 网关 IP 访问
curl http://172.18.0.1:11434/api/version
# 预期返回：{"version":"0.13.5"}

# 测试从 localhost 访问
curl http://localhost:11434/api/version
# 预期返回：{"version":"0.13.5"}
```

---

### Step 2: 添加 host.docker.internal 映射

#### 2.1 获取 Docker 网关 IP
```bash
docker network inspect airis-mcp-gateway_default | jq -r '.[0].IPAM.Config[0].Gateway'
# 结果：172.18.0.1
```

#### 2.2 修改 docker-compose.yml
编辑 `/path/to/airis-mcp-gateway/docker-compose.yml`，在 `gateway` 服务中添加 `extra_hosts`：

```yaml
services:
  gateway:
    container_name: airis-mcp-gateway-core
    image: docker/mcp-gateway:latest
    command:
      - --transport=sse
      - --port=9390
      - --watch
      - --additional-catalog=/catalogs/airis-catalog.yaml
      - --servers=time,mindbase
    expose:
      - "9390"
    extra_hosts:
      - "host.docker.internal:172.18.0.1"  # 添加这一行
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
      - ${HOST_WORKSPACE_DIR:-${HOME}/github}:/workspace:rw
      - ./catalogs:/catalogs:ro
    healthcheck:
      test: ["CMD-SHELL", "wget -qS --spider http://localhost:9390/health 2>&1 | grep -q '200'"]
      interval: 10s
      timeout: 3s
      retries: 5
    restart: unless-stopped
```

#### 2.3 重启服务
```bash
cd /path/to/airis-mcp-gateway
docker compose up -d gateway
```

#### 2.4 验证 DNS 解析
```bash
# 等待容器启动
sleep 5

# 验证 host.docker.internal 解析
docker exec airis-mcp-gateway-core getent hosts host.docker.internal
```

**预期结果**：
```
172.18.0.1  host.docker.internal  host.docker.internal
```

---

### Step 3: 验证 Mindbase 连接

#### 3.1 检查 Mindbase 配置
```bash
docker logs airis-mcp-gateway-core 2>&1 | grep "mindbase.*Ollama" | tail -5
```

**预期结果**：
```
- mindbase: [MindBase MCP] Ollama: http://host.docker.internal:11434
- mindbase: [MindBase MCP] Model: nomic-embed-text
```

#### 3.2 检查错误日志
```bash
docker logs airis-mcp-gateway-core 2>&1 | grep -i "failed\|error" | grep -i mindbase | tail -10
```

**预期结果**：无输出（没有错误）

#### 3.3 验证工具列表
```bash
curl -s http://localhost:9400/api/tools/status | jq '.servers[] | select(.name == "mindbase")'
```

**预期结果**：
```json
{
  "name": "mindbase",
  "type": "docker",
  "status": "ready",
  "tools_count": 13
}
```

---

## 📊 最终配置状态

### 系统架构图

```
┌─────────────────────────────────────────────────────────────┐
│                      Host Machine                            │
│                                                               │
│  ┌─────────────────────────────────────────────────────┐   │
│  │ Ollama Service                                       │   │
│  │ Listening: 0.0.0.0:11434                            │   │
│  │ Model: nomic-embed-text                             │   │
│  └─────────────────────────────────────────────────────┘   │
│                          ▲                                    │
│                          │                                    │
│                  172.18.0.1:11434                            │
│                          │                                    │
│  ┌────────────────────────────────────────────────────────┐ │
│  │ Docker Network: airis-mcp-gateway_default              │ │
│  │                                                          │ │
│  │  ┌──────────────────────────────────────────────────┐ │ │
│  │  │ airis-mcp-gateway-core (gateway)                 │ │ │
│  │  │ extra_hosts:                                     │ │ │
│  │  │   host.docker.internal → 172.18.0.1             │ │ │
│  │  │                                                   │ │ │
│  │  │  ├─ Manages mindbase container                  │ │ │
│  │  │  └─ Provides 15 Docker Gateway tools            │ │ │
│  │  └──────────────────────────────────────────────────┘ │ │
│  │                          │                              │ │
│  │                          ▼                              │ │
│  │  ┌──────────────────────────────────────────────────┐ │ │
│  │  │ mindbase-mcp (dynamic container)                 │ │ │
│  │  │ ENV: OLLAMA_URL=http://host.docker.internal:11434│ │ │
│  │  │ Model: nomic-embed-text                          │ │ │
│  │  │ Tools: 13 (conversation, memory, search)         │ │ │
│  │  └──────────────────────────────────────────────────┘ │ │
│  └────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

### 配置文件清单

| 文件 | 修改内容 | 作用 |
|------|---------|------|
| `/etc/systemd/system/ollama.service` | 添加 `Environment="OLLAMA_HOST=0.0.0.0:11434"` | Ollama 监听所有接口 |
| `docker-compose.yml` | 在 `gateway` 服务添加 `extra_hosts: ["host.docker.internal:172.18.0.1"]` | DNS 解析映射 |

---

## 🧪 测试验证

### 完整测试脚本

```bash
#!/bin/bash
set -e

echo "=== 测试 1: Ollama 监听状态 ==="
ss -tlnp | grep 11434 | grep "0.0.0.0:11434" && echo "✅ Ollama 监听正确" || echo "❌ Ollama 监听失败"

echo ""
echo "=== 测试 2: Ollama API 响应 ==="
curl -s http://172.18.0.1:11434/api/version | jq -r '.version' && echo "✅ Ollama API 可访问" || echo "❌ Ollama API 不可访问"

echo ""
echo "=== 测试 3: host.docker.internal 解析 ==="
docker exec airis-mcp-gateway-core getent hosts host.docker.internal | grep "172.18.0.1" && echo "✅ DNS 解析正确" || echo "❌ DNS 解析失败"

echo ""
echo "=== 测试 4: Mindbase 配置 ==="
docker logs airis-mcp-gateway-core 2>&1 | grep "mindbase.*Ollama" | tail -1 | grep "host.docker.internal:11434" && echo "✅ Mindbase 配置正确" || echo "❌ Mindbase 配置错误"

echo ""
echo "=== 测试 5: Mindbase 错误检查 ==="
ERROR_COUNT=$(docker logs airis-mcp-gateway-core 2>&1 | grep -c "Failed to generate embedding" || true)
if [ "$ERROR_COUNT" -eq 0 ]; then
    echo "✅ Mindbase 无嵌入错误"
else
    echo "❌ Mindbase 有 $ERROR_COUNT 个嵌入错误"
fi

echo ""
echo "=== 测试 6: Mindbase 工具状态 ==="
TOOLS_COUNT=$(curl -s http://localhost:9400/api/tools/status | jq '.servers[] | select(.name == "mindbase") | .tools_count')
if [ "$TOOLS_COUNT" -eq 13 ]; then
    echo "✅ Mindbase 13 个工具全部可用"
else
    echo "❌ Mindbase 工具数量异常: $TOOLS_COUNT"
fi

echo ""
echo "=== 所有测试完成 ==="
```

### 预期输出

```
=== 测试 1: Ollama 监听状态 ===
✅ Ollama 监听正确

=== 测试 2: Ollama API 响应 ===
0.13.5
✅ Ollama API 可访问

=== 测试 3: host.docker.internal 解析 ===
✅ DNS 解析正确

=== 测试 4: Mindbase 配置 ===
✅ Mindbase 配置正确

=== 测试 5: Mindbase 错误检查 ===
✅ Mindbase 无嵌入错误

=== 测试 6: Mindbase 工具状态 ===
✅ Mindbase 13 个工具全部可用

=== 所有测试完成 ===
```

---

## 🚨 常见问题

### Q1: 为什么不能直接使用 172.18.0.1？

**A**: 虽然理论上可以，但有以下问题：
1. **镜像硬编码**：mindbase-mcp 镜像内置了 `OLLAMA_URL=http://host.docker.internal:11434`
2. **配置不生效**：Docker MCP Gateway 启动 mindbase 时不传递自定义环境变量
3. **catalog 模板失效**：`airis-catalog.yaml` 中的环境变量模板没有被应用

因此，最简单的方案是让 `host.docker.internal` 能够正确解析。

### Q2: extra_hosts 会影响其他容器吗？

**A**: 不会。`extra_hosts` 只影响定义它的容器（`gateway`），不影响：
- 其他 Docker Compose 服务
- 系统中的其他容器
- 宿主机的 DNS 解析

### Q3: Ollama 监听 0.0.0.0 安全吗？

**A**: 有一定风险，建议采取以下措施：
1. **防火墙限制**：
   ```bash
   sudo ufw allow from 172.18.0.0/16 to any port 11434
   sudo ufw deny 11434
   ```
2. **网络隔离**：Ollama 只允许 Docker 网络段访问
3. **考虑使用反向代理**：添加认证层

### Q4: Docker 网关 IP (172.18.0.1) 会变化吗？

**A**: 通常不会，除非：
- 删除并重新创建 Docker 网络
- 手动修改 Docker 网络配置
- 网络冲突时 Docker 自动调整

**建议**：定期检查并更新配置：
```bash
docker network inspect airis-mcp-gateway_default | jq -r '.[0].IPAM.Config[0].Gateway'
```

### Q5: 如何在其他 Linux 系统复现此配置？

**A**: 步骤相同，但注意：
1. **Ollama 安装方式不同**：
   - systemd 服务：按本文档操作
   - 手动运行：使用 `OLLAMA_HOST=0.0.0.0:11434 ollama serve`
   - Docker 容器：使用 `--network host` 或 `--add-host`

2. **Docker 网络可能不同**：
   - 先检查网关 IP：`docker network inspect <network_name>`
   - 替换 `172.18.0.1` 为实际的网关 IP

---

## 📚 相关资源

### 官方文档
- [Ollama Documentation](https://github.com/ollama/ollama/blob/main/docs/README.md)
- [Docker Networking](https://docs.docker.com/network/)
- [Docker Compose Extra Hosts](https://docs.docker.com/compose/compose-file/compose-file-v3/#extra_hosts)
- [Docker MCP Gateway](https://github.com/docker/mcp-gateway)

### 项目文件
- `airis-mcp-gateway/docker-compose.yml` - Docker Compose 配置
- `airis-mcp-gateway/catalogs/airis-catalog.yaml` - MCP 服务器 catalog
- `airis-mcp-gateway/mcp-config.json` - MCP 配置

### 相关 Issue
- Mindbase MCP: `OLLAMA_URL` 环境变量配置
- Docker MCP Gateway: 环境变量传递机制

---

## 📝 变更记录

| 日期 | 版本 | 变更内容 | 作者 |
|------|------|---------|------|
| 2026-01-15 | 1.0.0 | 初始版本，记录完整排查和解决过程 | Claude + Howie |

---

## 🎯 总结

**关键点**：
1. ✅ Linux Docker 环境中 `host.docker.internal` 需要手动配置
2. ✅ Ollama 必须监听 `0.0.0.0` 才能从容器访问
3. ✅ 使用 `extra_hosts` 是最简单和最稳定的解决方案
4. ✅ 镜像硬编码的环境变量难以覆盖，需要配合 DNS 映射

**适用场景**：
- 所有需要容器访问宿主机 Ollama 的场景
- 需要使用向量嵌入的 MCP 服务器
- Linux 原生 Docker 环境（非 Docker Desktop）

**维护建议**：
- 定期检查 Docker 网关 IP 是否变化
- 监控 Ollama 服务状态和性能
- 考虑为 Ollama 添加防火墙规则
- 定期更新 Ollama 和 mindbase-mcp 镜像
