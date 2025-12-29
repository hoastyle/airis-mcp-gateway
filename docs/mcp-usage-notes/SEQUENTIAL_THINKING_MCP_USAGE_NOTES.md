# Sequential-thinking MCP 使用注意事项

**版本**: 1.0
**最后更新**: 2025-12-29
**适用范围**: AIRIS MCP Gateway 中的 Sequential-thinking MCP 服务器

---

## 概述

Sequential-thinking MCP 是一个结构化思维链服务器,通过灵活的、可自我修正的逐步思考过程来解决复杂问题。它支持思维分支、回溯和动态调整思考步数。

**服务器信息**:
- **Runner**: npx (@modelcontextprotocol/server-sequential-thinking)
- **Mode**: COLD (按需启动)
- **端口**: 通过 AIRIS MCP Gateway 代理
- **工具数量**: 1 个工具
- **核心能力**: 链式推理、假设验证、思维修正、分支探索

---

## 常见错误和修复

### 1. 思考步数估计不准确

#### 错误示例

```
Started with totalThoughts: 5, but needed 15 steps
```

#### 原因分析

初始估计的思考步数不足,问题比预期复杂。

#### 修复方法

**✅ 正确做法**: 动态调整 `totalThoughts`

```typescript
// Step 1: 初始估计
{
  thought: "分析问题复杂度",
  thoughtNumber: 1,
  totalThoughts: 5,  // 初始估计
  nextThoughtNeeded: true
}

// Step 3: 发现需要更多步骤
{
  thought: "问题比预期复杂,需要更深入分析",
  thoughtNumber: 3,
  totalThoughts: 10,  // 调整估计
  needsMoreThoughts: true,
  nextThoughtNeeded: true
}
```

**关键**: `totalThoughts` 是估计值,可以随时调整。

---

### 2. 忘记设置 nextThoughtNeeded

#### 错误示例

```
Thought sequence stopped prematurely
```

#### 原因分析

过早将 `nextThoughtNeeded` 设为 `false`,导致思考链中断。

#### 修复方法

```typescript
// ❌ 错误: 过早结束
{
  thought: "初步分析完成",
  thoughtNumber: 3,
  totalThoughts: 10,
  nextThoughtNeeded: false  // 太早!
}

// ✅ 正确: 持续思考直到真正完成
{
  thought: "初步分析完成,需要验证假设",
  thoughtNumber: 3,
  totalThoughts: 10,
  nextThoughtNeeded: true  // 继续
}

// ... 更多思考步骤 ...

// 最后一步
{
  thought: "所有假设已验证,得出最终答案: [答案]",
  thoughtNumber: 10,
  totalThoughts: 10,
  nextThoughtNeeded: false  // 现在可以结束
}
```

---

### 3. 修正标记使用不当

#### 错误示例

```
Revision without specifying which thought is being revised
```

#### 原因分析

设置了 `isRevision: true` 但没有指定 `revisesThought`。

#### 修复方法

```typescript
// ❌ 错误
{
  thought: "重新考虑之前的结论",
  thoughtNumber: 8,
  totalThoughts: 10,
  isRevision: true,
  // 缺少 revisesThought!
  nextThoughtNeeded: true
}

// ✅ 正确
{
  thought: "重新考虑步骤3的假设,发现逻辑错误",
  thoughtNumber: 8,
  totalThoughts: 10,
  isRevision: true,
  revisesThought: 3,  // 明确指定修正哪一步
  nextThoughtNeeded: true
}
```

---

### 4. 分支探索不清晰

#### 错误示例

```
Multiple branches without clear tracking
```

#### 原因分析

探索多个方案但没有使用分支标识。

#### 修复方法

```typescript
// 主线思考
{
  thought: "方案A: 使用数据库缓存",
  thoughtNumber: 5,
  totalThoughts: 15,
  nextThoughtNeeded: true
}

// 探索分支B
{
  thought: "分支探索: 方案B使用Redis",
  thoughtNumber: 6,
  totalThoughts: 15,
  branchFromThought: 4,  // 从步骤4分支
  branchId: "redis-approach",
  nextThoughtNeeded: true
}

// 继续分支B
{
  thought: "分析Redis方案的性能优势",
  thoughtNumber: 7,
  totalThoughts: 15,
  branchId: "redis-approach",  // 同一分支
  nextThoughtNeeded: true
}
```

---

## 工具参考

### sequentialthinking

**描述**: 通过动态、自我反思的思维链解决问题

**参数签名**:
```typescript
{
  // 必需参数
  thought: string;           // 当前思考步骤的内容
  nextThoughtNeeded: boolean; // 是否需要下一个思考步骤
  thoughtNumber: number;      // 当前思考步骤编号 (从1开始)
  totalThoughts: number;      // 估计的总思考步数

  // 可选参数 (修正和分支)
  isRevision?: boolean;       // 是否修正之前的思考
  revisesThought?: number;    // 修正的是哪一步 (需要 isRevision: true)
  branchFromThought?: number; // 分支起点步骤编号
  branchId?: string;          // 分支标识符
  needsMoreThoughts?: boolean; // 是否需要更多思考步骤
}
```

**参数详解**:

| 参数 | 类型 | 必需 | 说明 |
|------|------|------|------|
| `thought` | string | ✅ | 当前思考内容 |
| `nextThoughtNeeded` | boolean | ✅ | 是否继续思考 |
| `thoughtNumber` | number | ✅ | 当前步骤编号 (≥1) |
| `totalThoughts` | number | ✅ | 估计总步数 (可调整) |
| `isRevision` | boolean | ❌ | 是否修正之前的思考 |
| `revisesThought` | number | ❌ | 修正哪一步 (仅当 `isRevision: true`) |
| `branchFromThought` | number | ❌ | 分支起点 |
| `branchId` | string | ❌ | 分支标识 |
| `needsMoreThoughts` | boolean | ❌ | 发现需要更多步骤 |

---

## 使用示例

### 场景 1: 简单问题的线性推理

```typescript
// 问题: 选择合适的数据库

// Step 1
await airis-exec(tool: "sequential-thinking:sequentialthinking", arguments: {
  thought: "分析项目需求: 需要高并发读写,数据结构灵活",
  thoughtNumber: 1,
  totalThoughts: 5,
  nextThoughtNeeded: true
})

// Step 2
await airis-exec(tool: "sequential-thinking:sequentialthinking", arguments: {
  thought: "候选方案: PostgreSQL (关系型) vs MongoDB (文档型)",
  thoughtNumber: 2,
  totalThoughts: 5,
  nextThoughtNeeded: true
})

// Step 3
await airis-exec(tool: "sequential-thinking:sequentialthinking", arguments: {
  thought: "评估: PostgreSQL支持JSON,性能好,生态成熟",
  thoughtNumber: 3,
  totalThoughts: 5,
  nextThoughtNeeded: true
})

// Step 4
await airis-exec(tool: "sequential-thinking:sequentialthinking", arguments: {
  thought: "评估: MongoDB灵活但缺少事务保证",
  thoughtNumber: 4,
  totalThoughts: 5,
  nextThoughtNeeded: true
})

// Step 5 (最终答案)
await airis-exec(tool: "sequential-thinking:sequentialthinking", arguments: {
  thought: "结论: 选择PostgreSQL,满足需求且稳定可靠",
  thoughtNumber: 5,
  totalThoughts: 5,
  nextThoughtNeeded: false  // 完成
})
```

---

### 场景 2: 复杂问题的动态调整

```typescript
// 问题: 设计微服务架构

// Step 1-3: 初步分析
{
  thought: "开始分析微服务架构需求",
  thoughtNumber: 1,
  totalThoughts: 8,  // 初始估计8步
  nextThoughtNeeded: true
}

// ... 步骤2-3 ...

// Step 4: 发现问题更复杂
{
  thought: "发现服务间通信、数据一致性等问题需要深入分析",
  thoughtNumber: 4,
  totalThoughts: 15,  // 调整为15步
  needsMoreThoughts: true,
  nextThoughtNeeded: true
}

// Step 5-14: 继续分析

// Step 15: 最终答案
{
  thought: "完整架构设计: API Gateway + 5个微服务 + Event Bus + 分布式数据库",
  thoughtNumber: 15,
  totalThoughts: 15,
  nextThoughtNeeded: false
}
```

---

### 场景 3: 思维修正和回溯

```typescript
// Step 1-5: 初步方案
{
  thought: "方案: 使用单体应用架构",
  thoughtNumber: 5,
  totalThoughts: 10,
  nextThoughtNeeded: true
}

// Step 6-7: 继续分析

// Step 8: 发现问题
{
  thought: "重新审视步骤5,单体架构无法满足高并发需求",
  thoughtNumber: 8,
  totalThoughts: 12,  // 调整总步数
  isRevision: true,
  revisesThought: 5,  // 修正步骤5
  nextThoughtNeeded: true
}

// Step 9: 新方向
{
  thought: "改为微服务架构,支持水平扩展",
  thoughtNumber: 9,
  totalThoughts: 12,
  nextThoughtNeeded: true
}

// ... 继续新方向的分析 ...
```

---

### 场景 4: 分支探索

```typescript
// 主线
{
  thought: "需要选择缓存方案",
  thoughtNumber: 4,
  totalThoughts: 15,
  nextThoughtNeeded: true
}

// 分支A: Redis
{
  thought: "探索分支A: Redis缓存方案",
  thoughtNumber: 5,
  totalThoughts: 15,
  branchFromThought: 4,
  branchId: "redis",
  nextThoughtNeeded: true
}

{
  thought: "Redis优势: 高性能,丰富数据结构",
  thoughtNumber: 6,
  totalThoughts: 15,
  branchId: "redis",
  nextThoughtNeeded: true
}

// 分支B: Memcached
{
  thought: "探索分支B: Memcached方案",
  thoughtNumber: 7,
  totalThoughts: 15,
  branchFromThought: 4,
  branchId: "memcached",
  nextThoughtNeeded: true
}

{
  thought: "Memcached优势: 简单,低内存占用",
  thoughtNumber: 8,
  totalThoughts: 15,
  branchId: "memcached",
  nextThoughtNeeded: true
}

// 对比结论
{
  thought: "对比两个分支: Redis功能更丰富,选择Redis",
  thoughtNumber: 9,
  totalThoughts: 15,
  nextThoughtNeeded: true
}
```

---

## 最佳实践

### 1. 估计思考步数

**指导原则**:
- **简单问题**: 3-5 步
- **中等复杂度**: 5-10 步
- **复杂问题**: 10-20 步
- **极复杂问题**: 20+ 步

**可以随时调整**: `totalThoughts` 只是估计,不是硬性限制。

---

### 2. 何时使用修正 (isRevision)

**适用场景**:
- 发现之前的假设错误
- 需要重新考虑某个决策
- 找到更好的方案

**示例**:
```typescript
{
  thought: "重新评估步骤3的性能假设,实际测试显示不准确",
  thoughtNumber: 10,
  totalThoughts: 15,
  isRevision: true,
  revisesThought: 3
}
```

---

### 3. 何时使用分支 (branchId)

**适用场景**:
- 探索多个并行方案
- A/B 对比分析
- 不确定哪个方向更好

**最佳实践**:
- 使用清晰的 `branchId` (如 "option-a", "redis-approach")
- 每个分支充分探索
- 最后合并,做出决策

---

### 4. 思考内容的质量

**好的思考内容**:
- ✅ 清晰、具体
- ✅ 包含推理过程
- ✅ 表达不确定性时诚实
- ✅ 每步聚焦一个主要观点

**避免**:
- ❌ 过于笼统
- ❌ 跳跃性太大
- ❌ 缺少逻辑连接

**示例**:

```typescript
// ❌ 不好
{ thought: "这个方案可以" }

// ✅ 好
{
  thought: "方案A使用Redis缓存,可以将读取延迟从100ms降低到10ms,满足性能需求"
}
```

---

### 5. 何时结束 (nextThoughtNeeded: false)

**结束条件**:
- ✅ 得出明确答案
- ✅ 所有假设已验证
- ✅ 考虑了主要替代方案
- ✅ 逻辑链完整

**不要过早结束**:
- ❌ 仅有初步结论
- ❌ 未验证关键假设
- ❌ 存在明显遗漏

---

## FAQ

### Q1: Sequential-thinking 和普通对话有什么区别?

**答**:
- **普通对话**: 一次性给出答案
- **Sequential-thinking**: 逐步展示推理过程,可自我修正

**适用场景**:
- 复杂问题分析
- 需要透明推理过程
- 不确定性高的决策

---

### Q2: totalThoughts 必须准确吗?

**答**: 不需要。`totalThoughts` 是估计值,可以随时调整:

```typescript
// 开始估计5步
{ thoughtNumber: 1, totalThoughts: 5 }

// 发现需要更多
{ thoughtNumber: 3, totalThoughts: 10, needsMoreThoughts: true }

// 再次调整
{ thoughtNumber: 8, totalThoughts: 15 }
```

---

### Q3: 可以跳过某些步骤编号吗?

**答**: 不推荐。`thoughtNumber` 应该连续:

```typescript
// ✅ 正确
thoughtNumber: 1, 2, 3, 4, 5...

// ❌ 不推荐
thoughtNumber: 1, 3, 5, 7...  // 跳过偶数
```

---

### Q4: 如何处理多个可能的答案?

**答**: 使用分支探索每个答案,最后对比:

```typescript
// 探索答案A
{ branchId: "answer-a", ... }

// 探索答案B
{ branchId: "answer-b", ... }

// 对比并选择
{
  thought: "对比分支: 答案A更符合需求,选择A",
  nextThoughtNeeded: false
}
```

---

### Q5: 思维链会保存吗?

**答**: 每次调用都是独立的,不会自动保存历史。

**如果需要保存**:
- 使用 Memory MCP 存储关键结论
- 使用 Serena MCP 保存完整推理过程

---

### Q6: 最多可以有多少步?

**答**: 理论上没有硬性限制,但建议:
- **实用上限**: 30-50 步
- **超过50步**: 考虑拆分问题

---

## 调试技巧

### 1. 验证参数

```typescript
// 检查清单
function validateThinkingParams(params) {
  // ✅ 必需参数存在
  if (!params.thought || !params.thoughtNumber || !params.totalThoughts) {
    throw new Error("缺少必需参数")
  }

  // ✅ thoughtNumber 合理
  if (params.thoughtNumber < 1 || params.thoughtNumber > params.totalThoughts) {
    console.warn("thoughtNumber 超出范围")
  }

  // ✅ 修正参数完整
  if (params.isRevision && !params.revisesThought) {
    throw new Error("isRevision 需要 revisesThought")
  }

  // ✅ 分支参数完整
  if (params.branchId && !params.branchFromThought) {
    console.warn("建议设置 branchFromThought")
  }
}
```

---

### 2. 追踪思维链

```typescript
// 记录每一步
const thinkingChain = []

for (let i = 1; i <= totalThoughts; i++) {
  const result = await airis-exec(tool: "sequential-thinking:sequentialthinking", arguments: {
    thought: getThought(i),
    thoughtNumber: i,
    totalThoughts: totalThoughts,
    nextThoughtNeeded: i < totalThoughts
  })

  thinkingChain.push(result)
}

// 回顾完整思维链
console.log("Complete thinking chain:", thinkingChain)
```

---

### 3. 调试修正逻辑

```typescript
// 明确标记修正
{
  thought: `[REVISION of step ${revisesThought}] 重新考虑: ${newThought}`,
  isRevision: true,
  revisesThought: 5
}

// 便于后续追踪哪些步骤被修正过
```

---

## 相关文档

- **主文档**: [README.md](../../README.md)
- **MCP 索引**: [docs/mcp-usage-notes/README.md](README.md)
- **Memory MCP**: [MEMORY_MCP_USAGE_NOTES.md](MEMORY_MCP_USAGE_NOTES.md) (保存推理结果)
- **AIRIS Agent MCP**: [AIRIS_AGENT_MCP_USAGE_NOTES.md](AIRIS_AGENT_MCP_USAGE_NOTES.md) (包含深度研究工具)

---

## 版本历史

| 版本 | 日期 | 变更说明 |
|------|------|---------|
| 1.0 | 2025-12-29 | 初始版本,包含完整的思维链推理文档 |

---

**文档状态**: ✅ 已验证
**测试覆盖**: 1/1 工具已通过 `airis-schema` 验证
**最后审查**: 2025-12-29
