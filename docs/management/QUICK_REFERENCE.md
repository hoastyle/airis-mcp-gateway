# airis-mcp-gateway + MindBase 实操指南

**版本**: 1.0
**创建日期**: 2025-12-29
**适用版本**: airis-mcp-gateway v2.0+, MindBase with Ollama
**维护者**: Claude Code PM Agent

---

## 🚀 快速查询 (常用场景)

### 场景 1: 部署新实例

```bash
# Step 1: 准备配置
cp .env.example .env
# 编辑 .env，确保:
#   SERENA_MODE=serena-remote
#   DATABASE_URL=postgresql://...

# Step 2: 拉取镜像 (国内需要镜像加速)
docker pull ghcr.io/oraios/serena:latest  # ← 最慢的环节，会超时

# 国内镜像加速配置 (一次性)
sudo tee /etc/docker/daemon.json <<EOF
{
  "registry-mirrors": [
    "https://docker.mirrors.ustc.edu.cn",
    "https://docker.nju.edu.cn"
  ]
}
EOF
sudo systemctl restart docker

# Step 3: 启动服务
docker compose --profile serena-remote up -d

# Step 4: 验证部署 (按这个顺序)
curl http://localhost:9400/health        # ✅ API 就绪
docker exec mindbase-postgres pg_isready # ✅ 数据库就绪
curl http://localhost:11434/api/tags     # ✅ Ollama 就绪
```

**时间估计**: 10-30 分钟 (取决于镜像下载速度)

**常见问题**:
- 镜像拉取超时 → 已配置镜像加速，重试即可
- 容器启动失败 → 检查日志: `docker logs [container] --tail 20`

---

### 场景 2: 保存项目知识

```bash
# 示例: 保存认证系统设计

airis-exec memory:memory_write --arguments '{
  "name": "architecture/auth/jwt-flow",
  "content": "# JWT 认证流程\n\n## 流程\n1. 用户登录\n2. 签发 JWT token\n3. 客户端存储 token\n4. 每个请求携带 token\n5. 服务器验证签名\n\n## 优点\n- 无状态\n- 可扩展\n\n## 缺点\n- Token 过期无法主动撤销",
  "project": "my-project"
}'
```

**命名约定**: `[category]/[subcategory]/[topic]`
- ✅ `architecture/auth/jwt-flow`
- ✅ `patterns/caching/redis-strategy`
- ✅ `api/endpoints/user-management`

---

### 场景 3: 搜索解决方案

```bash
# 搜索相似问题
airis-exec memory:memory_search --arguments '{
  "query": "JWT token 过期如何处理 refresh token",
  "project": "my-project"
}'

# 结果会返回相似度最高的记忆
# 格式:
# [
#   {
#     "name": "...",
#     "similarity": 0.85,
#     "content": "..."
#   },
#   ...
# ]
```

**搜索建议**:
- 用自然语言描述问题
- 包含关键词
- 避免过于模糊或过于具体

---

### 场景 4: 故障排查

```bash
# Step 1: 快速诊断 (30 秒)
docker compose ps                         # 容器状态
curl -s http://localhost:9400/health      # API 状态
curl -s http://localhost:9400/api/tools/status | jq '.servers[] | select(.name == "mindbase")'  # MindBase 状态

# Step 2: 按分层诊断 (按顺序)
# Level 1: 基础设施
docker logs airis-mcp-gateway --tail 20

# Level 2: 外部依赖
docker logs mindbase-postgres --tail 20
docker logs mindbase-ollama --tail 20

# Level 3: 应用逻辑
airis-exec memory:memory_write --arguments '{"name":"test","content":"test","project":"test"}'

# Level 4: 集成
airis-exec serena:search --arguments '{"query":"test","path":"/workspace"}'
```

**问题决策树**:
| 现象 | 检查 | 修复 |
|------|------|------|
| Timeout 错误 | mode=HOT? | 改为 HOT 模式 |
| 0 tools | 服务启用? | `gateway_enable_server` |
| 连接失败 | 容器运行? | `docker compose restart` |
| 无搜索结果 | embedding 成功? | 重试 write 操作 |

---

## 📋 标准化检查清单

### 部署前检查

- [ ] 克隆仓库: `git clone ... && cd airis-mcp-gateway`
- [ ] 创建 .env: `cp .env.example .env && nano .env`
- [ ] 验证配置:
  - [ ] `SERENA_MODE=serena-remote`
  - [ ] `DATABASE_URL` 正确
  - [ ] `HOST_WORKSPACE_DIR` 正确
- [ ] Docker 镜像加速已配置 (国内必须)
- [ ] Serena 镜像已拉取: `docker pull ghcr.io/oraios/serena:latest`

### 部署后检查

- [ ] 4 个容器运行中 (包括 airis-serena)
  ```bash
  docker compose --profile serena-remote ps
  # 应输出: api, gateway, mindbase-postgres, airis-serena
  ```

- [ ] 环境变量正确
  ```bash
  docker exec airis-mcp-gateway env | grep SERENA
  # 应输出: SERENA_MODE=serena-remote
  ```

- [ ] API 健康检查通过
  ```bash
  curl http://localhost:9400/health
  # 应输出: {"status": "ok"}
  ```

- [ ] 工具列表充足 (>20 个)
  ```bash
  curl -s http://localhost:9400/api/tools/combined | jq '.tools_count'
  ```

- [ ] Serena 状态: ready, tools_count > 20
  ```bash
  curl -s http://localhost:9400/api/tools/status | \
    jq '.servers[] | select(.name == "serena")'
  ```

- [ ] MindBase 可用
  ```bash
  airis-exec gateway_list_servers | grep mindbase
  # 应输出: mindbase: enabled | ready | X tools
  ```

### 每周维护检查

- [ ] 日志审查 (查找错误): `docker logs api --since 7d`
- [ ] 磁盘空间 (向量库增长): `df -h`
- [ ] 容器更新检查: `docker pull ghcr.io/oraios/serena:latest`

---

## 🔧 常见问题快速修复

### 问题 1: Serena Timeout

```bash
# 症状: [ProcessRunner] serena initialize failed: Request timeout after 60.0s

# 快速修复 (2 分钟)
sed -i 's/SERENA_MODE=.*/SERENA_MODE=serena-remote/' .env
sed -i 's/"mode": "cold"/"mode": "hot"/' mcp-config.json
docker compose --profile serena-remote down
docker compose --profile serena-remote up -d --force-recreate

# 验证
docker exec airis-mcp-gateway env | grep SERENA_MODE
# 应输出: SERENA_MODE=serena-remote
```

### 问题 2: Ollama 连接失败

```bash
# 症状: Error: Connection refused to host.docker.internal:11434

# 快速修复 (1 分钟)
sed -i 's/host\.docker\.internal/ollama/g' catalogs/airis-catalog.yaml
docker compose restart mindbase

# 验证
docker exec mindbase-mcp curl http://ollama:11434/api/tags
# 应返回可用模型列表
```

### 问题 3: Memory Write 失败

```bash
# 症状: Error: relation "memories" does not exist

# 快速修复 (2 分钟)
docker exec mindbase-postgres psql -U mindbase -d mindbase -c \
  "ALTER TABLE memories ADD CONSTRAINT memories_name_project_unique UNIQUE (name, project);"

# 验证
airis-exec memory:memory_write --arguments '{
  "name": "test",
  "content": "test",
  "project": "test"
}'
```

### 问题 4: Serena 容器未启动

```bash
# 症状: docker ps 中无 airis-serena 容器

# 快速修复 (1 分钟)
docker compose --profile serena-remote up -d
docker ps | grep serena
# 应看到: airis-serena

# 或者设置环境变量防止遗忘
export COMPOSE_PROFILES=serena-remote
# 之后所有 docker compose 命令自动包含 serena-remote
```

---

## 📚 深度学习资源

### 理解配置体系

**配置优先级** (最高 → 最低):
1. `.env` 文件 (部署特定)
2. `docker-compose.yml` 环境变量
3. `mcp-config.json` 配置
4. 应用代码默认值

**关键规则**: 修改任何配置后，必须:
```bash
# ❌ 错误
docker compose restart api

# ✅ 正确
docker compose down
docker compose up -d
```

### 理解 Serena 模式

| 模式 | 启动时间 | 内存占用 | 适用场景 |
|------|--------|--------|---------|
| local-hot | 10-30s | 常驻 | ❌ 不推荐 (仍需等待) |
| local-cold | 10-30s | 按需 | ❌ 不推荐 (极高超时率) |
| remote-hot | < 100ms | 常驻 | ✅ **推荐** (生产环境) |
| remote-cold | 1-2s | 按需 | ✅ 可用 (开发环境) |

**结论**: 总是使用 `remote-hot`

### 理解 MindBase 架构

```
应用层 (Claude Code)
  ↓ MCP protocol
网关层 (airis-mcp-gateway)
  ↓
MindBase 应用层
  ├─ Memory management
  └─ Embedding generation (自动)
  ↓
外部服务层
  ├─ PostgreSQL (向量存储)
  └─ Ollama (embedding 模型)
```

**关键点**:
- Memory write = 自动 embedding + 数据库存储
- Memory search = 向量相似性搜索
- 维度: 768 维 (nomic-embed-text)

---

## 📞 获取帮助

### 自助排查步骤

1. 查看 `docs/MINDBASE_VERIFICATION_REPORT.md`
2. 查看 `docs/MINDBASE_TROUBLESHOOTING.md`
3. 查看本文档的"常见问题快速修复"
4. 运行诊断脚本: `scripts/diagnose-layers.sh` (待创建)

### 信息收集 (提交问题前)

```bash
# 收集诊断信息
mkdir -p ~/airis-diag
docker compose ps > ~/airis-diag/containers.txt
docker logs airis-mcp-gateway --tail 50 > ~/airis-diag/api-logs.txt
docker logs mindbase-postgres --tail 50 > ~/airis-diag/db-logs.txt
docker logs airis-serena --tail 50 > ~/airis-diag/serena-logs.txt
curl -s http://localhost:9400/health > ~/airis-diag/health.json
env | grep -E "SERENA|DATABASE" > ~/airis-diag/env-vars.txt

# 查看环境信息
uname -a > ~/airis-diag/system.txt
docker --version >> ~/airis-diag/system.txt
```

### 提交问题的最佳方式

包含以下信息:
1. 问题症状 (具体的错误消息或现象)
2. 环境信息 (OS, Docker 版本)
3. 重现步骤 (如何触发问题)
4. 诊断信息 (logs 和配置)
5. 已尝试的解决方案

---

## 🎓 学习路径

### 初级 (5 小时)
1. 理解架构: `ARCHITECTURE.md`
2. 部署实例: 按场景 1
3. 基本操作: 保存和搜索记忆

### 中级 (10 小时)
1. 理解 Serena 配置: `AIRIS_MCP_SERENA_TROUBLESHOOTING_GUIDE.md`
2. 理解 MCP 服务器管理: `AIRIS_MCP_SERVER_MANAGEMENT_GUIDE.md`
3. 故障诊断: 按分层方法

### 高级 (20 小时)
1. 修改配置和扩展功能
2. 与 Serena 集成开发
3. 性能优化和监控

---

## 版本历史

| 版本 | 日期 | 主要变化 |
|------|------|--------|
| 1.0 | 2025-12-29 | 首次发布，基于 commit 071835a792 |

---

**维护**: 此文档由 PM Agent 维护，每月更新一次或有重大变化时立即更新
**反馈**: 发现问题或改进建议，请在 GitHub issues 中提出
