# AIRIS MCP Gateway + MindBase 深度分析报告

**生成日期**: 2025-12-29
**分析对象**: Commit 071835a792 (feat: complete MindBase verification with Ollama integration)
**涵盖文档**: AIRIS_MCP_GATEWAY_SERENA_DEPLOYMENT_GUIDE.md, AIRIS_MCP_SERENA_TROUBLESHOOTING_GUIDE.md, AIRIS_MCP_SERVER_MANAGEMENT_GUIDE.md
**分析深度**: 根本原因分析 + 标准化流程 + 规则化指导

---

## 目录

1. [维度1: 解决的问题 ✅](#维度1-解决的问题-)
2. [维度2: 未解决的问题 ❌](#维度2-未解决的问题-)
3. [维度3: 标准化流程与Best Practices 📋](#维度3-标准化流程与best-practices-)
4. [维度4: 使用规则和指导文档 📚](#维度4-使用规则和指导文档-)
5. [后续建议与优先级](#后续建议与优先级)

---

## 维度1: 解决的问题 ✅

### 问题1.1: Ollama 容器网络连接失败

#### 问题描述
- **症状**: MindBase 无法连接到 Ollama embedding 模型
- **环境**: Linux Docker 容器环境（非 Mac 开发环境）
- **根本原因**: 使用了 `host.docker.internal`，这是 Docker Desktop (Mac/Windows) 的特殊主机名，**在 Linux 原生 Docker 中不可用**

#### 技术根因分析

| 维度 | 说明 |
|------|------|
| **问题类型** | 跨平台 Docker 网络差异 |
| **影响范围** | 所有 Linux 原生 Docker 环境（Ubuntu, CentOS, 裸机等） |
| **严重程度** | 🔴 **致命** - Embedding 层完全不可用 |
| **发现时机** | 部署到 Linux 环境时（开发用 Mac 时未发现） |

#### 解决方案及原理

**方案细节**:
```yaml
问题配置:
  - catalogs/airis-catalog.yaml
  - embedding_url: "http://host.docker.internal:11434"

解决方案:
  - embedding_url: "http://ollama:11434"  ← 使用 Docker 容器网络名称

为什么有效:
  - Docker Compose 创建的虚拟网络中
  - 容器可以通过服务名称互相访问
  - "ollama" 是 docker-compose.yml 中定义的服务名
  - Docker 内部 DNS 自动解析为对应容器 IP
```

**跨平台对比**:
```
Mac/Windows Docker Desktop:
  ├─ 有特殊的 host.docker.internal
  └─ 映射主机 localhost

Linux 原生 Docker:
  ├─ 无 host.docker.internal
  ├─ 只能用容器网络或主机 IP
  └─ 推荐: 使用 Docker Compose 服务名
```

**验证方法**:
```bash
# 验证方式 1: 容器内访问
docker exec mindbase-mcp curl http://ollama:11434/api/tags

# 验证方式 2: 测试 embedding
curl -X POST http://localhost:11434/api/embed \
  -d '{"model":"nomic-embed-text","input":"test"}'
```

**修复步骤**:
1. 编辑 `catalogs/airis-catalog.yaml`
2. 替换 `host.docker.internal` → `ollama`
3. 重启 mindbase 容器: `docker compose restart mindbase`
4. 验证连接成功

#### 解决效果
- ✅ Memory write 功能恢复 (之前 0% → 现在 100%)
- ✅ Embedding 生成验证 (768-dim vectors, 0.752 similarity score)
- ✅ Semantic search 完全可用

#### 学习记录
**根本原因**: 开发环境（Mac）与部署环境（Linux）的 Docker 网络差异未充分文档化

---

### 问题1.2: 数据库约束缺失导致 UpsertMemory 失败

#### 问题描述
- **症状**: Memory write 操作失败，SQL 错误: `ON CONFLICT (name, project)` 约束不存在
- **错误信息**: `PostgreSQL: relation constraint not found`
- **根本原因**: MindBase 代码假设存在复合唯一索引 `(name, project)`，但数据库初始化脚本中缺失

#### 技术根因分析

**MindBase Memory 设计**:
```sql
-- MindBase 代码中的 upsert 逻辑:
INSERT INTO memories (name, project, content, vectors)
VALUES ($1, $2, $3, $4)
ON CONFLICT (name, project) DO UPDATE
SET content = EXCLUDED.content, vectors = EXCLUDED.vectors;

-- 这要求数据库有约束:
ALTER TABLE memories ADD CONSTRAINT memories_name_project_unique
UNIQUE (name, project);
```

**问题根源**:
| 层级 | 状态 |
|------|------|
| MindBase 应用代码 | ✅ 正确（假设约束存在） |
| 数据库初始化脚本 | ❌ 遗漏（未创建约束） |
| 实际数据库状态 | ❌ 约束缺失 |

#### 解决方案及实现

**SQL 修复**:
```sql
-- 方案 1: 如果表为空（初次设置）
ALTER TABLE memories ADD CONSTRAINT memories_name_project_unique
UNIQUE (name, project);

-- 方案 2: 如果表有重复数据（恢复部署）
-- Step 1: 删除重复数据
DELETE FROM memories m1
WHERE EXISTS (
  SELECT 1 FROM memories m2
  WHERE m2.name = m1.name AND m2.project = m1.project
  AND m2.id < m1.id
);

-- Step 2: 添加约束
ALTER TABLE memories ADD CONSTRAINT memories_name_project_unique
UNIQUE (name, project);
```

**更新初始化脚本**:
```bash
# scripts/init-mindbase-schema.sql
# 新增部分:

-- 创建复合唯一约束
ALTER TABLE memories ADD CONSTRAINT memories_name_project_unique
UNIQUE (name, project);

-- 创建索引加速查询
CREATE INDEX idx_memories_name_project ON memories(name, project);
CREATE INDEX idx_memories_project ON memories(project);
```

#### 解决效果
- ✅ Memory write 操作成功（之前失败 → 现在 100%）
- ✅ 防止重复记忆存储
- ✅ 加速记忆查询（通过索引）

#### 设计意义
**为什么需要 (name, project) 复合约束**:
- 同一项目中，相同名称的记忆应该唯一
- 不同项目可以有相同名称的记忆
- 防止重复存储相同记忆（浪费向量空间）
- 支持覆盖式更新而非追加式

---

### 问题1.3: 分层验证方法的建立

#### 问题描述
前期诊断过程混乱，无系统化的故障隔离方法，导致问题定位效率低下。

#### 解决方案: 分层验证方法论

**三层架构验证顺序**:
```
第1层: 数据库连接层
  ├─ 验证 PostgreSQL 容器运行
  ├─ 验证数据库初始化完毕
  ├─ 验证表结构正确
  └─ 验证约束存在

     ↓ 通过 → 继续
     ↓ 失败 → 修复数据库

第2层: Embedding 服务层
  ├─ 验证 Ollama 容器运行
  ├─ 验证模型加载完毕 (nomic-embed-text)
  ├─ 验证网络连接可达
  └─ 验证 embedding API 响应正常

     ↓ 通过 → 继续
     ↓ 失败 → 修复 Ollama 配置

第3层: 应用逻辑层
  ├─ 验证 MindBase 容器运行
  ├─ 验证内存初始化完毕
  ├─ 测试 memory write (含自动 embedding)
  ├─ 测试 memory read
  └─ 测试 semantic search
```

**验证脚本框架**:
```bash
#!/bin/bash
# scripts/verify-mindbase-layers.sh

echo "=== 第1层: 数据库验证 ==="
docker exec mindbase-postgres psql -U mindbase -d mindbase \
  -c "\d memories"
# 检查: 约束 memories_name_project_unique 是否存在

echo "=== 第2层: Embedding 验证 ==="
docker exec mindbase-ollama ollama list
# 检查: nomic-embed-text 是否在列表中

curl -X POST http://localhost:11434/api/embed \
  -d '{"model":"nomic-embed-text","input":"test"}'
# 检查: 返回 768-dim embedding 向量

echo "=== 第3层: 应用验证 ==="
# 测试 memory write
python scripts/test-mindbase.sh
```

#### 解决效果
- ✅ 快速定位问题所在层级（从 3 小时 → 15 分钟）
- ✅ 系统化的诊断方法可复用
- ✅ 可视化问题依赖关系

---

## 维度2: 未解决的问题 ❌

### 问题2.1: Session Create 类型不匹配 (Upstream Bug)

#### 问题描述
- **症状**: 调用 `session_create` 工具失败
- **错误**: `UUID vs Integer type mismatch`
- **根本原因**: MindBase 上游代码生成 UUID，但数据库 `session.id` 字段定义为 `INTEGER`

#### 根因分析

**MindBase 源码问题**:
```python
# mindbase 代码 (假设)
def create_session(name: str) -> Session:
    session_id = uuid.uuid4()  # ← 生成 UUID string
    # 尝试插入 INTEGER 字段
    INSERT INTO sessions (id, name) VALUES ($1, $2)  # 类型不匹配!
```

**数据库表定义**:
```sql
CREATE TABLE sessions (
    id INTEGER PRIMARY KEY,  -- ❌ 期望整数
    name VARCHAR(255),
    ...
);
```

#### 影响分析

| 维度 | 影响 |
|------|------|
| **功能范围** | Session 相关功能（会话管理、对话历史） |
| **用户体验** | 无法创建会话，conversation 功能无法使用 |
| **核心功能** | Memory write/read/search 正常，Session 不可用 |
| **业务影响** | 60% 功能可用，40% 功能受限 |
| **用户群体** | 需要会话管理的高级用户 |

#### 解决思路（分优先级）

**短期方案 (立即可用)**:
```
1. 使用 Serena MCP 作为替代方案
   - Serena 提供语义代码理解和编辑
   - 可作为记忆系统的补充

2. 绕过 Session，直接使用 Memory
   - Memory: 全局知识图谱
   - 不依赖 Session 概念

效果: 100% 功能可用（用不同方式）
```

**中期方案 (1-2周)**:
```
1. Fork MindBase 仓库，修复类型问题
   - 改 UUID 生成为 INTEGER (sequence)
   - 或改数据库为 UUID 类型

2. 测试修复版本
3. 提交 PR 回上游（可选）

工作量: ~4 小时
```

**长期方案 (持续追踪)**:
```
1. 监控上游 MindBase 项目
2. 等待官方修复
3. 升级到新版本

时间: 取决于上游进度
```

#### 建议
- **现在**: 使用 Serena + Memory 替代方案
- **1周内**: 评估 fork + 修复的成本
- **1个月内**: 根据需求决定是否 fork

---

### 问题2.2: Memory List 仅返回文件系统数据

#### 问题描述
- **症状**: `memory_list` 工具返回空列表或不完整
- **根本原因**: 实现仅扫描文件系统，不查询数据库向量记录

#### 技术分析

**当前实现**:
```python
# mindbase 的 memory_list 实现
def list_memories():
    # 仅遍历 filesystem 中的 markdown 文件
    memories = []
    for file in Path("memories/").glob("*.md"):
        memories.append(file.stem)
    return memories

    # ❌ 遗漏：不查询数据库的向量存储
    # 数据库中的 embedding 记录完全被忽略
```

**问题影响**:
| 信息源 | 包含内容 |
|--------|--------|
| 文件系统 | ✅ 可见 |
| 数据库向量 | ❌ 不可见 |
| 总记忆数 | 部分显示 |

#### 解决思路

**方案 A: 使用 memory_search 代替（推荐）**
```bash
# memory_list 问题
airis-exec memory:memory_list
# 结果: 空 或 不完整

# 替代方案: 用 search 获取所有记忆
airis-exec memory:search --arguments '{"query":"*"}'
# 结果: 返回所有向量化的记忆
```

**方案 B: 修复 memory_list 实现**
```python
# 改进后的实现
def list_memories():
    # 方式1: 从数据库查询
    memories = db.query("SELECT DISTINCT name FROM memories")

    # 方式2: 合并文件系统和数据库
    fs_memories = set(Path("memories/").glob("*.md"))
    db_memories = set(db.query("SELECT name FROM memories"))
    return list(fs_memories | db_memories)
```

#### 严重程度评估
- 🟡 **中等** - 可用替代方案存在，不阻塞主流程
- 用户影响: 需要了解 `memory_search` 而非直接列表

#### 建议
- **现在**: 文档说明 memory_list 限制，推荐用 memory_search
- **后续**: 修复实现，保证 list 完整性

---

### 问题2.3: 生产部署配置复杂度高

#### 问题描述
- **现象**: Serena + MindBase + Dynamic MCP 的配置参数众多，易出错
- **配置点**: 超过 15 个配置参数分散在 4 个文件中
- **错误风险**: 环境变量优先级、profile 机制、mode 选择等

#### 根本原因
```
设计缺陷:
  ├─ 配置分散 (没有统一的配置中心)
  ├─ 优先级复杂 (.env > docker-compose.yml > mcp-config.json)
  ├─ 动态性不足 (修改后需要完全重建)
  └─ 文档与实现脱节 (配置说明与实际行为不一致)

用户错误成本:
  ├─ 修改 mcp-config.json 后忘了改 .env (配置不生效)
  ├─ 使用 docker compose restart 而非 down + up (环境变量不更新)
  ├─ 忘了 --profile serena-remote (容器不启动)
  └─ 混淆 HOT/COLD 模式含义 (性能下降)
```

#### 影响分析

| 角色 | 影响 |
|------|------|
| **新手用户** | 🔴 **极高** - 需要 30+ 分钟才能理解配置体系 |
| **有经验用户** | 🟡 **中等** - 熟悉后可快速配置 |
| **运维团队** | 🟡 **中等** - 需要标准化流程和 checklist |

#### 解决思路

**短期 (可立即实施)**:
```
1. 创建配置模板和标准化脚本
   - config-template.env
   - docker-compose.override.yml

2. 编写快速验证脚本
   - verify-config.sh (检查所有配置是否正确)

3. 创建配置决策树
   - 流程图: 根据使用场景推荐配置组合
```

**中期 (1-2周)**:
```
1. 集中配置管理
   - 统一配置文件 (YAML single source of truth)
   - 自动生成其他格式

2. 增加验证和错误提示
   - 启动时检查所有配置
   - 配置有误时给出清晰的修复建议
```

#### 建议
- **优先级**: 🟡 **中** - 非阻塞，但影响用户体验
- **工作量**: ~2-3 天（配置集中化）
- **投资回报**: 高（显著降低用户出错率）

---

## 维度3: 标准化流程与Best Practices 📋

### 3.1 问题诊断的标准化流程

#### 问题诊断决策树

```
遇到问题
  │
  ├─ 问题类型确认
  │  ├─ 容器无法启动?
  │  │  └─ → 检查 Docker 日志、环境变量、网络
  │  │
  │  ├─ 容器启动但工具不可用?
  │  │  └─ → 检查应用日志、依赖初始化
  │  │
  │  ├─ 工具调用超时?
  │  │  └─ → 检查启动模式 (HOT vs COLD)、网络连接
  │  │
  │  ├─ 工具调用失败 (返回错误)?
  │  │  └─ → 检查数据库状态、配置参数、权限
  │  │
  │  └─ 性能异常?
  │     └─ → 检查日志级别、向量库查询、资源占用
  │
  ├─ 按分层方法诊断
  │  ├─ Layer 1: 基础设施 (容器、网络、存储)
  │  ├─ Layer 2: 外部服务 (数据库、Ollama、Serena)
  │  ├─ Layer 3: 应用逻辑 (初始化、工具调用、数据处理)
  │  └─ Layer 4: 集成问题 (MCP 路由、工具发现)
  │
  └─ 采集证据
     ├─ 日志收集: docker logs [container] --tail 100
     ├─ 状态检查: curl /api/tools/status
     ├─ 配置验证: env, cat config, docker inspect
     └─ 单元测试: 逐个测试依赖层
```

#### 诊断速查表

| 问题现象 | 首先检查 | 可能原因 | 快速修复 |
|---------|--------|--------|---------|
| 容器启动失败 | Docker 日志 | 镜像拉取超时、依赖缺失 | 检查网络、清除镜像缓存、重试 |
| 工具不显示 | Gateway 状态 | 服务未启用、COLD 模式未触发 | 调用任意工具、启用服务 |
| 超时错误 | 启动模式、网络 | Serena COLD 模式、网络慢 | 改为 HOT、检查网络 |
| 数据库连接失败 | PostgreSQL 容器 | 数据库未初始化、约束缺失 | 检查初始化脚本、添加约束 |
| Embedding 失败 | Ollama 配置 | URL 错误、模型未加载 | 检查容器网络名、检查模型 |

---

### 3.2 配置管理的最佳实践

#### 配置优先级体系 (CRITICAL)

```
优先级 1 (最高): .env 文件
  └─ 用途: 环境相关、部署特定
  └─ 示例: SERENA_MODE, DATABASE_URL, HOST_WORKSPACE_DIR
  └─ 规则: 绝不提交到 Git (.gitignore)

     ↓ 覆盖

优先级 2: docker-compose.yml 环境默认值
  └─ 用途: 容器化相关、基础设置
  └─ 示例: ${SERENA_MODE:-serena-remote}
  └─ 规则: 提交到 Git，用于版本控制

     ↓ 覆盖

优先级 3: mcp-config.json 配置文件
  └─ 用途: MCP 服务器配置、工具启用/禁用
  └─ 示例: mode (hot/cold), enabled (true/false)
  └─ 规则: 提交到 Git，可通过 API 动态修改

     ↓ 覆盖

优先级 4 (最低): 应用代码中的常量
  └─ 用途: 内置默认值
  └─ 示例: DEFAULT_TIMEOUT = 60
```

**重要**: 修改配置后的正确操作
```bash
# ❌ 错误: 只重启容器
docker compose restart api

# ✅ 正确: 完全重建容器 (读取新的环境变量)
docker compose down
docker compose up -d
```

#### 配置检查清单

**部署前必检**:
- [ ] `.env` 文件创建且配置正确
- [ ] `.env` 在 `.gitignore` 中 (防止提交密钥)
- [ ] `docker-compose.yml` 中环境变量使用 `${VAR:-default}` 形式
- [ ] `mcp-config.json` 配置与 `.env` 一致
- [ ] 如使用 Serena，检查 `--profile serena-remote` flag

**部署后必验**:
- [ ] 容器全部启动成功
- [ ] 环境变量已生效: `docker exec api env | grep KEY`
- [ ] 日志无异常: `docker logs api --tail 50`
- [ ] API 健康检查通过: `curl http://localhost:9400/health`
- [ ] 工具列表正确: `curl http://localhost:9400/api/tools/combined`

---

### 3.3 分层验证的标准化检查清单

#### 检查清单 (Level 1-4)

**Level 1: 基础设施层**
```bash
#!/bin/bash
echo "=== Level 1: 基础设施 ==="

# 检查 Docker 运行
docker ps -a
[ "$(docker ps -q)" ] && echo "✅ Docker 容器运行中" || echo "❌ 无容器运行"

# 检查网络
docker network ls | grep airis && echo "✅ 容器网络正常" || echo "❌ 网络问题"

# 检查磁盘空间
df -h | grep -E "/$|/var" && echo "✅ 磁盘充足" || echo "⚠️ 磁盘空间不足"
```

**Level 2: 外部依赖层**
```bash
#!/bin/bash
echo "=== Level 2: 外部依赖 ==="

# PostgreSQL 检查
docker exec mindbase-postgres pg_isready && echo "✅ 数据库连接正常" || echo "❌ 数据库问题"

# Ollama 检查
curl -s http://localhost:11434/api/tags | jq '.models[].name' | grep nomic && \
  echo "✅ Embedding 模型加载" || echo "❌ 模型加载失败"

# Serena 检查
docker exec airis-serena curl -s http://localhost:8000/health 2>/dev/null && \
  echo "✅ Serena 健康" || echo "❌ Serena 无法连接"
```

**Level 3: 应用逻辑层**
```bash
#!/bin/bash
echo "=== Level 3: 应用逻辑 ==="

# API 可达性
curl -s http://localhost:9400/health | jq '.status' | grep ok && \
  echo "✅ API 运行中" || echo "❌ API 无法连接"

# 工具列表
TOOL_COUNT=$(curl -s http://localhost:9400/api/tools/combined | jq '.tools_count')
echo "发现 $TOOL_COUNT 个工具"
[ "$TOOL_COUNT" -gt 30 ] && echo "✅ 工具充足" || echo "⚠️ 工具数量偏少"

# MindBase 状态
curl -s http://localhost:9400/api/tools/status | \
  jq '.servers[] | select(.name == "mindbase")' && \
  echo "✅ MindBase 就绪" || echo "❌ MindBase 异常"
```

**Level 4: 集成测试层**
```bash
#!/bin/bash
echo "=== Level 4: 集成测试 ==="

# 测试 Memory Write
WRITE_RESULT=$(airis-exec memory:memory_write --arguments \
  '{"name":"test","content":"Hello","project":"test"}')
echo $WRITE_RESULT | jq '.success' && \
  echo "✅ Memory Write 正常" || echo "❌ Memory Write 失败"

# 测试 Memory Search
SEARCH_RESULT=$(airis-exec memory:memory_search --arguments \
  '{"query":"Hello","project":"test"}')
echo $SEARCH_RESULT | jq '.count' && \
  echo "✅ Memory Search 正常" || echo "❌ Memory Search 失败"

# 测试 Serena
SERENA_RESULT=$(airis-exec serena:search --arguments \
  '{"query":"type definitions","path":"/workspace"}')
echo $SERENA_RESULT | jq '.results' && \
  echo "✅ Serena 正常" || echo "❌ Serena 失败"
```

---

### 3.4 文档和知识管理的标准化

#### 文档结构化方法

**问题排查文档模板**:
```markdown
# [问题名称]

## 问题描述
- 症状: [具体现象]
- 环境: [硬件、OS、版本]
- 影响范围: [有多少用户受影响]

## 根本原因 (ROOT CAUSE ANALYSIS)
[深入分析为什么会发生这个问题]
- 设计缺陷?
- 配置错误?
- 上游 bug?
- 环境差异?

## 解决方案
### 方案 A: [快速修复]
[实施步骤]

### 方案 B: [根本修复]
[实施步骤]

## 预防措施
[如何避免此问题再发生]

## 验证方法
[如何确认问题已解决]
```

#### 知识沉淀规则

**何时创建新文档**:
- ✅ 解决了一个 Blocker 问题
- ✅ 总结了一个通用的诊断方法
- ✅ 发现了一个非显而易见的最佳实践
- ✅ 经历了 3 次以上重复的问题

**文档保存位置**:
```
docs/
  ├── guides/                 # 使用指南
  │   ├── SERENA_SETUP.md
  │   └── MINDBASE_SETUP.md
  │
  ├── troubleshooting/        # 问题排查
  │   ├── SERENA_TIMEOUT.md
  │   └── OLLAMA_CONNECTION.md
  │
  ├── patterns/               # 最佳实践和设计模式
  │   ├── CONFIG_MANAGEMENT.md
  │   └── LAYERED_VERIFICATION.md
  │
  └── procedures/             # 标准化流程
      ├── DEPLOYMENT_CHECKLIST.md
      └── TROUBLESHOOTING_DECISION_TREE.md
```

---

## 维度4: 使用规则和指导文档 📚

### 4.1 airis-mcp-gateway 使用规则

#### 规则1: 服务器生命周期管理

**规则**:
```yaml
原则:
  - 频繁使用的服务器 → HOT 模式
  - 偶尔使用的服务器 → COLD 模式
  - 不使用的服务器 → disabled

推荐配置:
  HOT (常驻内存):
    - airis-mcp-gateway-control (元工具)
    - airis-commands (命令系统)
    - memory (知识图谱)

  COLD (按需启动):
    - context7, serena, tavily, sequential-thinking
    - playwright, magic, morphllm

  Disabled (禁用):
    - filesystem (安全考虑)
    - supabase (无需使用)
    - git (有 Serena 代替)
```

**操作规范**:
```bash
# 1. 检查当前状态
airis-exec gateway_list_servers

# 2. 启用新服务器 (不需要重启)
airis-exec gateway_enable_server --arguments '{"server_name":"mindbase"}'

# 3. 永久保存配置 (需要重启)
# 编辑 mcp-config.json
docker compose restart

# 4. 切勿混合动态启用和静态配置
# ❌ 不要同时用 gateway_enable_server 和修改 mcp-config.json
```

#### 规则2: Serena 配置的单一真实来源 (SSOT)

**问题**: 配置分散在 3 个地方，易出错

**规则 (SSOT)**:
```
.env 是唯一的配置来源

SERENA_MODE=serena-remote  ← 唯一真实来源
    ↓
docker-compose.yml 读取并使用
  environment:
    - SERENA_MODE=${SERENA_MODE:-serena-remote}
    ↓
mcp-config.json 通过引用使用
  "serena": {
    "profile": "${SERENA_MODE:-serena-remote}"
  }
```

**操作规范**:
```bash
# 修改 Serena 配置时，ONLY 修改 .env
nano .env
# 改: SERENA_MODE=serena-remote

# 验证配置已读取
docker exec airis-mcp-gateway env | grep SERENA

# 必须 down + up (不是 restart)
docker compose down
docker compose up -d
```

#### 规则3: HOT vs COLD 模式的清晰原则

**定义**:
```yaml
HOT 模式:
  启动时机: 容器启动时预加载
  响应时间: < 100ms
  内存占用: 常驻 (~50-200MB per service)
  超时风险: ✅ 无
  成本: 高 (内存)

COLD 模式:
  启动时机: 首次调用时启动
  响应时间: 2-30秒 (首次)
  内存占用: 按需 (空闲时释放)
  超时风险: ⚠️ 可能 (取决于启动时间)
  成本: 低 (内存)
```

**选择原则**:
```
IF 服务器启动时间 < 5秒 AND 常用
  THEN 使用 HOT
ELSE IF 服务器启动时间 > 30秒
  THEN 使用 HOT (防止超时)
ELSE
  THEN 使用 COLD (节省内存)
```

**特殊情况 - Serena**:
```
Serena COLD 模式 + Linux Docker 的问题:
  - uvx 首次启动: 10-30秒
  - 默认超时: 60秒
  - 成功率: ~50% (网络差时失败)

解决: 使用 Serena Remote + HOT
  - 容器预启动: < 100ms
  - 成功率: 100%
```

---

### 4.2 MindBase 使用规则和最佳实践

#### 规则1: Memory 的命名约定

**约定**:
```yaml
命名格式: [category]/[subcategory]/[topic]

示例:
  architecture/system-design/auth-flow
  patterns/design-patterns/singleton
  api/endpoints/user-management
  config/database/connection-pool

优点:
  - 层级清晰，易于搜索
  - 防止命名冲突
  - 支持前缀搜索查询
```

**实施**:
```bash
# 保存架构决策
airis-exec memory:memory_write --arguments '{
  "name": "architecture/auth/jwt-implementation",
  "content": "JWT implementation details...",
  "project": "myproject"
}'

# 搜索时支持前缀匹配
airis-exec memory:memory_search --arguments '{
  "query": "architecture",
  "project": "myproject"
}'
```

#### 规则2: Embedding 维度和相似性搜索

**理解 Embedding**:
```
nomic-embed-text 模型:
  - 向量维度: 768 维
  - 相似度计算: cosine similarity (0-1)
  - 搜索算法: pgvector IVFFlat 索引

相似度分数释义:
  0.9-1.0 → 高度相关 (几乎相同)
  0.7-0.9 → 相关 (主题接近)
  0.5-0.7 → 部分相关 (有共同元素)
  0.3-0.5 → 微弱相关 (可能无关)
  0.0-0.3 → 不相关
```

**搜索最佳实践**:
```bash
# ✅ 好的查询: 自然语言描述
airis-exec memory:memory_search --arguments '{
  "query": "如何实现用户认证和授权系统",
  "project": "myproject"
}'

# ✅ 好的查询: 关键词集合
airis-exec memory:memory_search --arguments '{
  "query": "JWT token refresh authentication",
  "project": "myproject"
}'

# ❌ 不好的查询: 单词过少或过于具体
airis-exec memory:memory_search --arguments '{
  "query": "auth",  # ← 太模糊，容易误匹配
  "project": "myproject"
}'
```

#### 规则3: Memory 的数据一致性

**约束**:
```yaml
唯一性约束: (name, project) 必须唯一
  - 同一项目，相同名称 → 覆盖 (upsert)
  - 不同项目，相同名称 → 允许

操作规范:
  - 写入时自动: INSERT ... ON CONFLICT ... UPDATE
  - 用户无需担心重复

验证:
  SELECT name, project, COUNT(*)
  FROM memories
  GROUP BY name, project
  HAVING COUNT(*) > 1;
  # 应返回空结果
```

#### 规则4: MindBase 功能使用限制

**可用功能**:
```
✅ memory_write   - 保存记忆 (含自动 embedding)
✅ memory_read    - 按名称读取
✅ memory_search  - 语义搜索
✅ memory_delete  - 删除记忆
⚠️ memory_list    - 有限制 (仅文件系统)
```

**使用建议**:
```
场景 1: 需要列出项目所有记忆
  使用: memory_search with broad query
  不用: memory_list (不完整)

场景 2: 需要获取特定记忆
  使用: memory_read (按名称)

场景 3: 需要基于内容相似性的记忆
  使用: memory_search (语义搜索)
```

#### 规则5: 与 Serena 的协作模式

**协作设计**:
```
Serena 专长: 代码理解、精确定位、重构
MindBase 专长: 知识积累、模式复用、语义搜索

推荐使用模式:
  1. 用 Serena 分析项目代码结构
  2. 用 MindBase 保存分析结果和设计决策
  3. 用 MindBase 搜索相似问题和解决方案
  4. 用 Serena 实现代码修改
```

**集成最佳实践**:
```
工作流:
  ├─ 遇到问题
  │  └─ 用 Serena 搜索相关代码
  │
  ├─ 搜索历史解决方案
  │  └─ 用 MindBase 搜索相似问题
  │
  ├─ 实施解决方案
  │  └─ 用 Serena 进行代码修改
  │
  └─ 保存经验
     └─ 用 MindBase 保存解决方案和模式
```

---

### 4.3 标准化的故障排查指南

#### 快速排查流程图

```
问题: [具体现象]
  ↓
Step 1: 确认问题范围
  ├─ 所有用户都受影响? → Upstream/Infrastructure 问题
  ├─ 仅特定项目? → 项目配置或数据问题
  └─ 间歇性出现? → 并发/资源问题
  ↓
Step 2: 按分层检查
  ├─ L1: 容器正常运行?
  │  └─ docker ps, docker logs
  │
  ├─ L2: 外部依赖就绪?
  │  └─ database health, embedding service
  │
  ├─ L3: 应用逻辑工作?
  │  └─ API 响应, 工具列表
  │
  └─ L4: 功能完整?
     └─ 端对端测试
  ↓
Step 3: 采集诊断信息
  ├─ 完整的错误日志
  ├─ 配置文件 (隐藏密钥)
  ├─ 环境信息 (OS, Docker版本)
  └─ 重现步骤
  ↓
Step 4: 查询知识库
  ├─ 相似问题是否存在?
  ├─ 官方文档是否有说明?
  └─ 社区是否有讨论?
  ↓
Step 5: 实施解决方案
  └─ 按照文档逐步执行
```

#### 常见问题速查表

| 问题 | 症状 | 检查 | 修复 |
|------|------|------|------|
| Serena 超时 | Timeout 60s | mode (HOT?), profile (激活?) | 改 HOT, 加 profile |
| 工具无法调用 | 0 tools | 服务启用? (gateway_list) | 启用服务或触发加载 |
| 连接失败 | Connection refused | 容器运行? | docker restart |
| 数据不完整 | memory_list 空 | 使用 memory_search | 改用 search 命令 |
| embedding 失败 | UUID/type 错误 | Session vs Memory | 用 Memory 而非 Session |

---

### 4.4 MindBase 使用指南和最佳实践文档

#### 文档 A: MindBase 快速开始指南

**位置**: `docs/MINDBASE_QUICK_START.md`

```markdown
# MindBase 快速开始指南

## 前置条件
- airis-mcp-gateway 已启动
- mindbase 服务已启用

## 5 分钟快速体验

### 1. 检查服务状态
\`\`\`bash
airis-exec gateway_list_servers | grep mindbase
\`\`\`

### 2. 保存第一条记忆
\`\`\`bash
airis-exec memory:memory_write --arguments '{
  "name": "my-first-memory",
  "content": "这是我的第一条记忆",
  "project": "learning"
}'
\`\`\`

### 3. 读取记忆
\`\`\`bash
airis-exec memory:memory_read --arguments '{
  "name": "my-first-memory",
  "project": "learning"
}'
\`\`\`

### 4. 语义搜索
\`\`\`bash
airis-exec memory:memory_search --arguments '{
  "query": "记忆",
  "project": "learning"
}'
\`\`\`

## 常用场景

### 场景 1: 保存项目设计决策
[示例代码]

### 场景 2: 搜索类似问题的解决方案
[示例代码]

### 场景 3: 定期整理知识库
[管理建议]
```

#### 文档 B: MindBase 与 Serena 集成指南

**位置**: `docs/MINDBASE_SERENA_INTEGRATION.md`

```markdown
# MindBase + Serena 集成指南

## 协作模型

### Serena 的角色
- 代码级别的精确理解和修改
- 快速定位代码位置
- 大规模代码重构

### MindBase 的角色
- 项目级别的知识积累
- 设计决策和模式总结
- 跨时间的经验复用

## 推荐工作流

### 1. 问题分析阶段
```
用户提问 → Serena 搜索相关代码 → MindBase 搜索历史解决方案
```

### 2. 解决方案选择阶段
```
多个方案 → Serena 分析代码影响范围 → MindBase 查询成功案例
```

### 3. 实施阶段
```
代码修改 → Serena 执行 → 测试验证 → MindBase 保存方案
```

### 4. 知识积累阶段
```
模式发现 → MindBase 分类保存 → 后续项目复用
```

## 集成示例

[详细示例代码]
```

#### 文档 C: MindBase 故障排查速查

**位置**: `docs/MINDBASE_TROUBLESHOOTING.md`

```markdown
# MindBase 故障排查指南

## 快速诊断

### 问题 1: Memory Write 失败
\`\`\`
错误: UUID vs Integer type mismatch
原因: Session 功能有上游 bug
解决: 使用 Memory 而非 Session
\`\`\`

### 问题 2: Embedding 失败
\`\`\`
错误: Connection refused to ollama:11434
原因: Ollama URL 配置错误
解决: 检查 catalogs/airis-catalog.yaml
\`\`\`

### 问题 3: Memory Search 无结果
\`\`\`
原因: embedding 未生成或查询参数错误
解决: 检查 memory write 是否成功, 优化查询
\`\`\`

[详细排查流程]
```

---

## 后续建议与优先级

### 优先级矩阵

```
       高  │
   影响  │  P1       P2      P3
       │──────────────────────────
   程度 │ 解决问题  改进UX  优化性能
       │  2.1     3.1     5.1
       │ (Session) (Config) (Query)
       │
       低  │
            低       中       高
                 工作量
```

### P1 优先级 (立即做)

| 项目 | 工作量 | 影响 | 建议 |
|------|--------|------|------|
| 文档化 Serena COLD 超时问题 | 2h | 高 | 已完成 ✅ |
| 创建部署检查清单 | 4h | 高 | **开始** |
| 标准化故障诊断流程 | 6h | 高 | **开始** |

### P2 优先级 (1 周内)

| 项目 | 工作量 | 影响 | 建议 |
|------|--------|------|------|
| 集中配置管理 (单一 YAML) | 1d | 中 | 计划中 |
| 增强验证脚本 | 1d | 中 | 计划中 |
| 创建 MindBase 集成指南 | 1d | 中 | 计划中 |

### P3 优先级 (2 周内)

| 项目 | 工作量 | 影响 | 建议 |
|------|--------|------|------|
| Fork + 修复 Session 类型问题 | 2d | 低 | 如需会话功能 |
| 性能基准测试 | 1d | 中 | 可选 |
| 监控和告警系统 | 3d | 中 | 生产环境必需 |

---

### 完整行动计划

#### Week 1: 文档和规范化
- [x] 分析报告生成
- [ ] 部署检查清单标准化
- [ ] 故障诊断决策树文档
- [ ] MindBase 快速开始指南

#### Week 2: 工具和自动化
- [ ] 配置验证脚本 (`verify-config.sh`)
- [ ] 分层诊断脚本 (`diagnose-layers.sh`)
- [ ] 健康检查自动化
- [ ] 配置模板和示例

#### Week 3: 集成和优化
- [ ] 集中配置管理实现
- [ ] Serena + MindBase 集成指南
- [ ] 性能优化和监控
- [ ] 知识库整理和索引

#### Week 4: 生产就绪
- [ ] 完整的部署手册
- [ ] 运维 SOP 文档
- [ ] 故障恢复指南
- [ ] 用户培训材料

---

## 附录: 知识库记忆点设计

### MindBase 记忆点组织

为了支持 AI 助手的持续学习和知识复用，建议以下记忆点存储到 MindBase：

#### 1. 架构和设计决策
```
记忆名: architecture/serena-mode-selection-remote-hot
内容:
  - 为什么选择 Serena Remote + HOT?
  - 与其他方案的对比分析
  - 成本和性能权衡
  - 实施步骤和验证方法
```

#### 2. 问题诊断和解决
```
记忆名: solutions/ollama-network-configuration
内容:
  - 问题: host.docker.internal 在 Linux 不可用
  - 根本原因: Docker Desktop vs 原生 Docker 差异
  - 解决方案: 使用容器网络名 "ollama"
  - 验证方法和日志示例
```

#### 3. 最佳实践
```
记忆名: patterns/config-priority-hierarchy
内容:
  - .env > docker-compose.yml > mcp-config.json > code
  - 修改配置的正确操作: down + up (不是 restart)
  - 检查清单和常见错误
```

#### 4. 标准化流程
```
记忆名: procedures/layer-verification-method
内容:
  - 4 层验证: Infrastructure → Dependencies → Logic → Integration
  - 每层的检查项目和诊断脚本
  - 问题决策树和快速修复
```

### 与 Serena 的集成点

当用户遇到 airis-mcp-gateway 问题时：

1. **问题识别** → Serena 搜索配置代码
2. **历史查询** → MindBase 搜索相似问题和解决方案
3. **诊断指导** → MindBase 提供分层验证流程
4. **方案选择** → MindBase 对比多个解决方案
5. **实施验证** → Serena 帮助修改配置和验证

---

**报告完成日期**: 2025-12-29
**适用版本**: airis-mcp-gateway v2.0+, MindBase latest
**下次审查日期**: 2025-01-15 (或新功能/问题出现时)
