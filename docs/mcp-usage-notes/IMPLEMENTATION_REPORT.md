# Serena MCP 使用注意事项文档创建报告

**日期**: 2025-12-29
**任务**: 为 Airis Serena MCP 创建使用注意事项文档，确保下次不再犯同样的参数错误

---

## 执行摘要

已成功在多个位置创建 Serena MCP 使用注意事项文档，并建立了完善的文档发现机制。

---

## 文档创建位置

### 1. 项目级文档（airis-mcp-gateway）

**位置**: `/home/hao/Downloads/airis-mcp-gateway/docs/mcp-usage-notes/`

**创建的文件**:
- ✅ `SERENA_MCP_USAGE_NOTES.md` - Serena MCP 详细使用指南
- ✅ `README.md` - MCP 使用注意事项索引

**内容包括**:
- 常见错误和修复方法
- 工具参数签名参考
- 最佳实践
- FAQ
- 调试技巧

**集成到主文档**:
- ✅ 更新 `README.md`，添加"Documentation"章节
- ✅ 添加"Troubleshooting > MCP Tool Parameter Errors"小节

### 2. 全局快速参考（~/.claude/）

**位置**: `~/.claude/mcp-notes/`

**创建的文件**:
- ✅ `QUICK_REFERENCE.md` - 个人快速备忘录

**内容包括**:
- Serena MCP 常见错误快速修复
- 通用调试流程
- 常用 MCP 服务器列表
- 指向详细文档的链接

### 3. 全局 CLAUDE.md 增强

**位置**: `~/.claude/CLAUDE.md`

**更新内容**:
- ✅ 在"MCP 集成和增强功能"章节添加"MCP 使用注意事项"小节
- ✅ 添加通用调试流程
- ✅ 添加常见错误示例
- ✅ 链接到快速参考和详细文档

---

## 文档发现路径

用户（AI 或人类）可以通过以下路径快速找到使用注意事项：

### 路径 1: 从项目根目录

```
airis-mcp-gateway/README.md
  → Documentation 章节
    → MCP Server Usage Notes
      → Serena MCP Usage Notes (链接)
```

### 路径 2: 从 Troubleshooting

```
airis-mcp-gateway/README.md
  → Troubleshooting 章节
    → MCP Tool Parameter Errors
      → See MCP Usage Notes (链接)
```

### 路径 3: 全局快速参考

```
~/.claude/CLAUDE.md
  → MCP 集成和增强功能
    → MCP 使用注意事项
      → 快速参考: ~/.claude/mcp-notes/QUICK_REFERENCE.md
```

### 路径 4: 直接访问

```bash
# 全局快速参考
cat ~/.claude/mcp-notes/QUICK_REFERENCE.md

# 详细指南（如果在 airis-mcp-gateway 项目中）
cat docs/mcp-usage-notes/SERENA_MCP_USAGE_NOTES.md
```

---

## 核心问题记录

### 问题描述

使用 Serena MCP 的 `write_memory` 工具时，参数名称错误导致验证失败：

```
Error: Error executing tool write_memory: 1 validation error for applyArguments
memory_file_name
  Field required [type=missing, input_value={'filename': 'lcps_blackb...
```

### 根因分析

- Serena MCP 的参数名称为 `memory_file_name`
- 错误地使用了通用参数名 `filename`
- 未事先查询工具签名导致猜测参数名

### 修复方法

```typescript
// ❌ 错误调用
mcp__airis-mcp-gateway__airis-exec({
  tool: "serena:write_memory",
  arguments: {
    filename: "my_memory.md",  // 错误的参数名
    content: "..."
  }
})

// ✅ 正确调用
mcp__airis-mcp-gateway__airis-exec({
  tool: "serena:write_memory",
  arguments: {
    memory_file_name: "my_memory.md",  // 正确的参数名
    content: "..."
  }
})
```

### 预防措施

**通用调试流程**（已写入所有文档）:
```bash
1. airis-find(query: "keyword")       # 搜索工具
2. airis-schema(tool: "server:name")  # 查看参数签名
3. airis-exec(tool: "...", args: {})  # 执行工具
```

---

## 文档维护策略

### 更新触发条件

- ✅ 发现新的 MCP 工具使用问题
- ✅ 参数签名变更
- ✅ 最佳实践更新
- ✅ FAQ 新增问题

### 维护位置

1. **项目级文档**: `/home/hao/Downloads/airis-mcp-gateway/docs/mcp-usage-notes/`
   - 详细指南
   - 版本历史
   - 完整的 FAQ

2. **全局快速参考**: `~/.claude/mcp-notes/QUICK_REFERENCE.md`
   - 关键错误和修复
   - 快速查询表
   - 指向详细文档的链接

3. **全局 CLAUDE.md**: `~/.claude/CLAUDE.md`
   - 高层级提醒
   - 通用调试流程
   - 文档发现路径

---

## 检查清单

- [x] 创建详细的 Serena MCP 使用指南
- [x] 创建 MCP 使用注意事项索引
- [x] 创建全局快速参考
- [x] 更新 airis-mcp-gateway README.md
- [x] 更新全局 CLAUDE.md
- [x] 记录核心问题和修复方法
- [x] 建立文档发现路径
- [x] 定义文档维护策略

---

## 后续改进建议

### 短期（下次遇到问题时）

1. **其他 MCP 服务器**:
   - 遇到 `memory` MCP 工具错误时，创建 `MEMORY_MCP_USAGE_NOTES.md`
   - 遇到 `context7` MCP 工具错误时，创建 `CONTEXT7_MCP_USAGE_NOTES.md`

2. **自动化工具**:
   - 创建脚本自动查询所有 MCP 工具签名
   - 生成参数快速参考表

### 中期（1-3个月）

3. **集成到 CI/CD**:
   - 定期检查 MCP 工具签名变更
   - 自动更新文档中的参数定义

4. **增强搜索**:
   - 创建全文搜索索引
   - 允许按错误信息搜索解决方案

### 长期（6个月+）

5. **知识库集成**:
   - 将 MCP 使用注意事项集成到 Serena MCP 内存中
   - 实现 AI 自动查询和应用修复

6. **社区贡献**:
   - 将常见问题提交到上游 MCP 服务器文档
   - 改进 MCP 工具的错误提示

---

## 验证方法

### 人工验证

```bash
# 检查文件存在性
ls -la /home/hao/Downloads/airis-mcp-gateway/docs/mcp-usage-notes/
ls -la ~/.claude/mcp-notes/

# 查看内容
cat ~/.claude/mcp-notes/QUICK_REFERENCE.md
cat /home/hao/Downloads/airis-mcp-gateway/docs/mcp-usage-notes/README.md

# 检查链接有效性
grep -r "SERENA_MCP_USAGE_NOTES.md" /home/hao/Downloads/airis-mcp-gateway/
```

### AI 验证

在下次会话中，AI 应该能够：
- ✅ 在使用 Serena MCP 前查询 `airis-schema`
- ✅ 使用正确的参数名 `memory_file_name`
- ✅ 遇到错误时主动查阅 `~/.claude/mcp-notes/QUICK_REFERENCE.md`
- ✅ 提示用户查看详细指南

---

## 成功指标

### 立即指标（本次会话）

- ✅ 文档已创建并可访问
- ✅ 链接已添加到主文档
- ✅ 全局 CLAUDE.md 已更新

### 短期指标（下次会话）

- [ ] AI 在使用 Serena MCP 前主动查询 schema
- [ ] AI 使用正确的参数名称
- [ ] 不再出现 `memory_file_name` 参数错误

### 中期指标（1个月内）

- [ ] 遇到其他 MCP 工具错误时，能够快速查找解决方案
- [ ] 新的 MCP 使用注意事项被添加到文档
- [ ] 文档发现路径被验证有效

---

**报告完成时间**: 2025-12-29
**下次审查**: 遇到新的 MCP 工具错误时
