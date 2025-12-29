# MindBase 完整使用指南与最佳实践

**版本**: 1.0
**创建日期**: 2025-12-29
**基于**: Commit 071835a792 MindBase verification with Ollama integration
**适用版本**: airis-mcp-gateway v2.0+, MindBase docker, Ollama with nomic-embed-text

---

## 目录

1. [核心概念](#核心概念)
2. [快速开始](#快速开始)
3. [高级用法](#高级用法)
4. [与 Serena 集成](#与-serena-集成)
5. [故障排查](#故障排查)
6. [最佳实践](#最佳实践)

---

## 核心概念

### MindBase 是什么?

MindBase 是一个**语义知识图谱系统**，能够：
- 🧠 **保存记忆** - 结构化知识和经验
- 🔍 **语义搜索** - 基于含义而非关键词的搜索
- 📊 **向量存储** - 使用向量数据库进行高效相似性检索
- 🔄 **自动 Embedding** - 自动生成文本向量表示

### 三层架构

```
应用层 (MCP Tools)
  ├─ memory_write      → INSERT ... ON CONFLICT UPDATE
  ├─ memory_read       → SELECT by name
  ├─ memory_search     → SELECT by similarity
  ├─ memory_delete     → DELETE
  └─ memory_list       ⚠️ 有限制
  ↓
存储层 (PostgreSQL + pgvector)
  ├─ memories table    → 文本内容 + 元数据
  ├─ vectors column    → 768维向量
  └─ IVFFlat index     → 快速相似性搜索
  ↓
Embedding层 (Ollama)
  └─ nomic-embed-text  → 生成 768维向量
```

### 关键数据结构

```
Memory Record:
  {
    id: UUID,
    name: "architecture/auth/jwt-flow",      # 唯一键 (per project)
    project: "my-project",                    # 项目隔离
    content: "# JWT Flow\n...",               # 文本内容
    vectors: [0.123, 0.456, ..., 0.789],    # 768维向量 (自动生成)
    metadata: {
      created_at: "2025-12-29",
      updated_at: "2025-12-29",
      similarity_score: 0.85                  # 搜索时计算
    }
  }
```

### 约束和限制

**已知限制**:
```
❌ Session Create: UUID vs Integer type mismatch (上游 bug)
   影响: 会话管理功能不可用
   绕过: 使用 Memory 代替

⚠️ Memory List: 仅返回文件系统数据
   影响: 列表不完整
   建议: 使用 memory_search 代替

✅ Memory Write/Read/Search: 100% 可用
✅ Embedding: 自动生成，768维
✅ 语义搜索: 基于 cosine similarity
```

---

## 快速开始

### 5 分钟体验

#### 1. 检查环境就绪

```bash
# 检查服务状态
curl -s http://localhost:9400/api/tools/status | \
  jq '.servers[] | select(.name == "mindbase")'

# 应看到:
# {
#   "name": "mindbase",
#   "status": "ready",
#   "tools_count": 5
# }
```

#### 2. 保存第一条记忆

```bash
airis-exec memory:memory_write --arguments '{
  "name": "getting-started/first-memory",
  "content": "这是我的第一条记忆。MindBase 可以自动为文本生成向量，支持语义搜索。",
  "project": "learning"
}'

# 响应示例:
# {
#   "success": true,
#   "memory_id": "...",
#   "embedding_generated": true,
#   "vector_dim": 768
# }
```

**关键点**:
- ✅ `name` 必须唯一 (per project)
- ✅ `content` 支持 Markdown
- ✅ `project` 用于隔离不同项目的记忆
- ✅ embedding 自动生成，无需手动指定

#### 3. 读取记忆

```bash
airis-exec memory:memory_read --arguments '{
  "name": "getting-started/first-memory",
  "project": "learning"
}'

# 返回完整的记忆内容和向量
```

#### 4. 语义搜索

```bash
airis-exec memory:memory_search --arguments '{
  "query": "如何使用 MindBase 进行语义搜索",
  "project": "learning"
}'

# 返回相似度最高的记忆
# 注意: 不需要完全匹配，语义相近即可
```

---

## 高级用法

### 场景 1: 项目级知识管理

#### 目标
为大型项目建立完整的知识库，包括架构、模式、FAQ 等。

#### 实施方案

```bash
# 1. 架构决策
airis-exec memory:memory_write --arguments '{
  "name": "architecture/system-design/microservices-vs-monolith",
  "content": "## Microservices vs Monolith\n\n### 选择: Microservices\n\n### 理由\n- 独立部署\n- 技术栈灵活\n- 团队自治\n\n### 成本\n- 运维复杂度高\n- 网络延迟\n- 数据一致性\n\n### 实施细节\n- 使用 Docker + Kubernetes\n- API Gateway 作为单一入口\n- Event-driven 通信",
  "project": "enterprise-platform"
}'

# 2. 设计模式
airis-exec memory:memory_write --arguments '{
  "name": "patterns/design/service-locator-pattern",
  "content": "## Service Locator Pattern\n\n### 定义\nService Locator 集中管理依赖注入，提供统一的服务查找接口。\n\n### 优点\n- 集中管理\n- 易于配置\n\n### 缺点\n- 隐藏依赖\n- 测试困难\n\n### 何时使用\n- 遗留系统改造\n- 大型项目重构",
  "project": "enterprise-platform"
}'

# 3. FAQ 和常见问题
airis-exec memory:memory_write --arguments '{
  "name": "faq/deployment/kubernetes-ingress-timeout",
  "content": "## Q: Kubernetes Ingress 请求超时\n\n## A: \n这通常由以下原因造成:\n1. 后端服务响应慢\n2. 网络延迟\n3. Ingress controller 配置\n\n### 解决步骤\n1. 检查后端延迟: `kubectl logs <pod>`\n2. 调整超时时间: 改 Ingress 注解\n3. 监控网络: 使用 Prometheus",
  "project": "enterprise-platform"
}'
```

#### 知识体系结构

```
project:
  ├─ architecture/          # 系统设计
  │  ├─ system-design/
  │  └─ performance/
  │
  ├─ patterns/              # 设计模式和最佳实践
  │  ├─ design/
  │  ├─ testing/
  │  └─ deployment/
  │
  ├─ faq/                   # 常见问题和解答
  │  ├─ deployment/
  │  ├─ debugging/
  │  └─ performance/
  │
  └─ decisions/             # 技术决策记录
     ├─ framework-choice/
     ├─ database-selection/
     └─ library-evaluation/
```

---

### 场景 2: 跨项目知识复用

#### 目标
在多个项目间共享通用的解决方案和最佳实践。

#### 实施方案

```bash
# 保存通用解决方案，使用 "shared" 作为项目名

# 1. 认证实现
airis-exec memory:memory_write --arguments '{
  "name": "solutions/auth/oauth2-implementation",
  "content": "## OAuth2 完整实现\n\n### 架构\n...",
  "project": "shared"
}'

# 2. 在不同项目中搜索
airis-exec memory:memory_search --arguments '{
  "query": "OAuth2 认证实现的最佳实践",
  "project": "shared"  # ← 搜索共享知识库
}'

# 3. 在特定项目中也可以搜索
airis-exec memory:memory_search --arguments '{
  "query": "认证",
  "project": "my-project"  # ← 仅搜索项目内记忆
}'
```

---

### 场景 3: 学习和知识积累

#### 目标
记录学习过程、技术深度研究、实验结果等。

#### 实施方案

```bash
# 1. 学习笔记
airis-exec memory:memory_write --arguments '{
  "name": "learning/kubernetes/operator-development",
  "content": "## Kubernetes Operator 开发笔记\n\n### 第1天: 基础概念\n- CRD (Custom Resource Definition)\n- Controller\n- Reconciliation loop\n\n### 第2天: 实战\n- 创建自定义资源\n- 实现 controller\n- 测试\n\n### 学到的关键点\n1. Operator = CRD + Controller\n2. Reconciliation 是心脏\n3. Error handling 很重要",
  "project": "personal-learning"
}'

# 2. 实验结果
airis-exec memory:memory_write --arguments '{
  "name": "experiments/performance/go-vs-rust",
  "content": "## Go vs Rust 性能对比\n\n### 实验设置\n- Task: JSON 解析 100MB 文件\n- 硬件: i7-12700, 32GB RAM\n- 重复: 10 次取平均\n\n### 结果\n| 语言 | 耗时 | 内存 |\n|------|------|------|\n| Go | 2.1s | 150MB |\n| Rust | 1.8s | 80MB |\n\n### 结论\nRust 在性能和内存上都优于 Go，但编码复杂度更高。",
  "project": "personal-learning"
}'
```

---

### 场景 4: 实时知识补充

#### 目标
在使用过程中快速记录新发现、Bug 修复、优化技巧等。

#### 实施方案

```bash
# 遇到问题 → 解决 → 立即记录

# 1. Bug 修复经验
airis-exec memory:memory_write --arguments '{
  "name": "solutions/bugs/nodejs-memory-leak-in-event-listeners",
  "content": "## Node.js 事件监听器内存泄漏\n\n### 问题\nLong-running 应用内存持续增长\n\n### 根本原因\n事件监听器未正确清除\n\n### 解决方案\n```javascript\nemitter.on(\"event\", handler);\n// ...\nemitter.off(\"event\", handler);  // ← 关键\n```\n\n### 验证\n使用 heap snapshot 对比，内存稳定",
  "project": "my-project"
}'

# 2. 性能优化技巧
airis-exec memory:memory_write --arguments '{
  "name": "tips/performance/database-query-optimization",
  "content": "## 数据库查询优化技巧\n\n### 问题\n查询时间从 100ms 降到 10ms (10倍提升)\n\n### 方案\n1. 添加复合索引: CREATE INDEX idx_user_status ON users(status, created_at)\n2. 减少返回列: SELECT id, name 而非 SELECT *\n3. 批量查询: 用 IN 代替多次 SELECT\n\n### 工具\nEXPLAIN ANALYZE 分析查询计划",
  "project": "my-project"
}'
```

---

## 与 Serena 集成

### 集成模式

```
Serena              MindBase
  ↑                   ↑
  │                   │
  └─ 代码分析          └─ 知识搜索
    │                   │
    ├─ 精确定位          ├─ 模式匹配
    ├─ 语法理解          └─ 语义理解
    └─ 结构化修改
```

### 推荐工作流

#### 工作流 1: 问题解决

```
1. 用户提问
   "如何在 Node.js 中实现优雅关闭 (graceful shutdown)"
   ↓

2. Serena 搜索代码
   找到现有的 graceful shutdown 实现
   ↓

3. MindBase 搜索知识
   airis-exec memory:memory_search --arguments '{
     "query": "优雅关闭 graceful shutdown 信号处理",
     "project": "my-project"
   }'
   → 返回相关的最佳实践和常见问题
   ↓

4. 提供给用户
   - Serena: 现有代码示例
   - MindBase: 历史解决方案和常见陷阱
   ↓

5. 实施
   用 Serena 修改代码，用 MindBase 验证是否遗漏
   ↓

6. 保存经验
   airis-exec memory:memory_write --arguments '{
     "name": "solutions/nodejs/graceful-shutdown",
     "content": "...",
     "project": "my-project"
   }'
```

#### 工作流 2: 代码重构

```
1. 识别重构机会
   Serena: 分析代码复杂度和重复度
   ↓

2. 查询类似重构
   MindBase: 搜索之前的重构经验
   airis-exec memory:memory_search --arguments '{
     "query": "重构 refactoring 代码质量改进",
     "project": "shared"
   }'
   ↓

3. 设计方案
   Serena: 生成重构建议
   MindBase: 对比之前的方案
   ↓

4. 实施
   Serena: 执行代码修改
   ↓

5. 验证
   测试, 性能基准测试
   ↓

6. 沉淀知识
   airis-exec memory:memory_write --arguments '{
     "name": "refactoring/component-extraction-pattern",
     "content": "...",
     "project": "my-project"
   }'
```

---

## 故障排查

### 问题 1: Memory Write 失败

**症状**:
```
Error: relation "memories" does not exist
或
Error: on conflict constraint not found
```

**诊断步骤**:
```bash
# 1. 检查 PostgreSQL
docker exec mindbase-postgres psql -U mindbase -d mindbase -c "\d memories"

# 2. 查看约束
docker exec mindbase-postgres psql -U mindbase -d mindbase -c \
  "SELECT constraint_name FROM information_schema.constraint_table_usage WHERE table_name = 'memories'"
```

**修复**:
```bash
# 添加缺失的约束
docker exec mindbase-postgres psql -U mindbase -d mindbase -c \
  "ALTER TABLE memories ADD CONSTRAINT memories_name_project_unique UNIQUE (name, project);"
```

---

### 问题 2: Embedding 生成失败

**症状**:
```
Error: Connection refused to ollama:11434
或
Error: Model nomic-embed-text not loaded
```

**诊断步骤**:
```bash
# 1. 检查 Ollama 容器
docker exec mindbase-ollama ollama list

# 2. 测试连接
curl http://ollama:11434/api/tags

# 3. 检查模型
curl -X POST http://ollama:11434/api/generate \
  -d '{"model":"nomic-embed-text","prompt":"test"}'
```

**修复**:
```bash
# 1. 如果容器不运行
docker compose up -d mindbase-ollama

# 2. 如果模型未加载
docker exec mindbase-ollama ollama pull nomic-embed-text
```

---

### 问题 3: 搜索无结果

**症状**:
```
搜索返回空结果，但记忆确实存在
```

**诊断步骤**:
```bash
# 1. 检查记忆是否存在
airis-exec memory:memory_read --arguments '{
  "name": "test-memory",
  "project": "test-project"
}'

# 2. 检查向量是否生成
docker exec mindbase-postgres psql -U mindbase -d mindbase -c \
  "SELECT name, vectors IS NOT NULL FROM memories WHERE name='test-memory';"

# 3. 测试搜索
airis-exec memory:memory_search --arguments '{
  "query": "test",
  "project": "test-project"
}'
```

**修复**:
```bash
# 1. 重新写入记忆 (重新生成向量)
airis-exec memory:memory_delete --arguments '{
  "name": "test-memory",
  "project": "test-project"
}'

airis-exec memory:memory_write --arguments '{
  "name": "test-memory",
  "content": "...",
  "project": "test-project"
}'

# 2. 重新测试搜索
```

---

## 最佳实践

### 最佳实践 1: 命名约定

**遵循分层命名**:
```
[category]/[subcategory]/[specific-topic]

✅ 好的例子:
- architecture/auth/jwt-token-refresh
- patterns/caching/redis-strategy
- solutions/bugs/memory-leak-in-listeners
- faq/deployment/kubernetes-ingress-timeout

❌ 不好的例子:
- jwt                          # 太模糊
- how-to-implement-auth        # 过长
- A001_Auth_Implementation     # 不遵循约定
```

### 最佳实践 2: 内容结构化

**使用 Markdown 头部组织内容**:
```markdown
# [标题]

## 问题 / 定义
[问题陈述或定义]

## 背景 / 原理
[为什么这个问题存在]

## 解决方案 / 实现
[具体步骤或代码]

## 优点 / 优势
[使用此方案的好处]

## 缺点 / 注意事项
[潜在问题或限制]

## 参考资源
[相关文档、链接]

## 标签
#authentication #security #performance
```

### 最佳实践 3: 版本管理

**为重要的记忆保留历史**:
```bash
# 当需要更新时，不直接覆盖
# 而是保存新版本

airis-exec memory:memory_write --arguments '{
  "name": "architecture/auth/jwt-flow-v2",  # ← v2 表示版本
  "content": "...",
  "project": "my-project"
}'

# 保持 v1 作为历史参考
# 这样能追踪演变过程
```

### 最佳实践 4: 定期维护

**每周清理和优化**:
```bash
# 1. 列出所有记忆 (使用搜索 workaround)
airis-exec memory:memory_search --arguments '{
  "query": "",  # 空查询返回所有
  "project": "my-project"
}'

# 2. 识别重复或过期的记忆
# 手动审查

# 3. 删除过期的
airis-exec memory:memory_delete --arguments '{
  "name": "deprecated/old-pattern",
  "project": "my-project"
}'

# 4. 合并相关的
# 删除旧的，更新新的
```

### 最佳实践 5: 与 Serena 协作

**用 MindBase 增强 Serena 的输出**:
```bash
# 当 Serena 提供代码建议时
# 自动搜索 MindBase 中的相关经验

# 例如，Serena 建议重构时：
# 1. Serena 分析代码复杂度
# 2. MindBase 搜索类似的重构案例
# 3. 呈现给用户

# 这样结合了：
# - Serena: 精确的代码理解
# - MindBase: 历史经验和最佳实践
```

---

## 常见问题 (FAQ)

### Q1: 何时应该使用 MindBase？

**答**: 当你需要：
- 📚 积累可复用的知识
- 🔍 快速找到类似的问题解决方案
- 📊 跨项目共享最佳实践
- 🧠 建立团队的集体智慧

### Q2: Memory 和 Session 的区别？

**答**:
- **Memory**: ✅ 全局知识图谱，任何人可访问，持久化存储
- **Session**: ❌ 会话级别的上下文（当前有 bug，不推荐使用）

### Q3: 搜索时如何提高准确性？

**答**:
1. 用自然语言而非单个关键词
2. 包含上下文信息
3. 避免过于通用的查询

### Q4: 向量维度 768 是什么意思？

**答**:
- nomic-embed-text 将文本转换为 768 个数字
- 这 768 个数字代表文本的语义特征
- 用于计算文本之间的相似度

### Q5: 能否跨项目搜索记忆？

**答**:
- 不能直接跨项目搜索
- 解决方案: 使用 "shared" 作为项目名保存共享知识

---

**版本**: 1.0
**最后更新**: 2025-12-29
**维护者**: Claude Code PM Agent
